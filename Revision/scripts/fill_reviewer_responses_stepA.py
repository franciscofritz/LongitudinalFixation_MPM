"""Step A: populate missing author responses in the reviewer comments docx."""

from __future__ import annotations

import copy
import re
import shutil
import zipfile
from pathlib import Path
import xml.etree.ElementTree as ET

W_NS = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
NS = {"w": W_NS}
AUTHOR_COLOR = "4D94D9"
SRC = Path("Revision/ReviewersComments_CharacterisationExVivoMPM.docx")
DST = Path("Revision/ReviewersComments_CharacterisationExVivoMPM_stepA_started.docx")


def qn(tag: str) -> str:
    prefix, local = tag.split(":")
    return f"{{{NS[prefix]}}}{local}"


def para_text(para: ET.Element) -> str:
    return "".join(t.text or "" for t in para.findall(".//w:t", NS)).strip()


def para_colors(para: ET.Element) -> set[str]:
    colors: set[str] = set()
    for rpr in para.findall(".//w:rPr", NS):
        color = rpr.find("w:color", NS)
        if color is not None and f"{{{W_NS}}}val" in color.attrib:
            colors.add(color.attrib[f"{{{W_NS}}}val"].upper())
    return colors


def is_author_response(para: ET.Element) -> bool:
    return AUTHOR_COLOR in para_colors(para)


def make_response_para(text: str, bold: bool = False) -> ET.Element:
    para = ET.Element(qn("w:p"))
    run = ET.SubElement(para, qn("w:r"))
    rpr = ET.SubElement(run, qn("w:rPr"))
    ET.SubElement(rpr, qn("w:color"), {qn("w:val"): AUTHOR_COLOR})
    if bold:
        ET.SubElement(rpr, qn("w:b"))
        ET.SubElement(rpr, qn("w:bCs"))
    t = ET.SubElement(run, qn("w:t"))
    t.text = text
    if text.startswith(" ") or text.endswith(" "):
        t.set("{http://www.w3.org/XML/1998/namespace}space", "preserve")
    return para


def next_non_empty_para(body: ET.Element, anchor: ET.Element) -> ET.Element | None:
    children = list(body)
    try:
        start_idx = children.index(anchor)
    except ValueError:
        return None
    for para in children[start_idx + 1 :]:
        if para.tag != qn("w:p"):
            continue
        if para_text(para):
            return para
    return None


def insert_after(body: ET.Element, anchor: ET.Element, texts: list[str], bold_first: bool = False) -> None:
    idx = list(body).index(anchor)
    for offset, text in enumerate(texts, start=1):
        body.insert(idx + offset, make_response_para(text, bold=bold_first and offset == 1))


def replace_para_text(para: ET.Element, text: str, bold: bool = False) -> None:
    for child in list(para):
        para.remove(child)
    run = ET.SubElement(para, qn("w:r"))
    rpr = ET.SubElement(run, qn("w:rPr"))
    ET.SubElement(rpr, qn("w:color"), {qn("w:val"): AUTHOR_COLOR})
    if bold:
        ET.SubElement(rpr, qn("w:b"))
        ET.SubElement(rpr, qn("w:bCs"))
    t = ET.SubElement(run, qn("w:t"))
    t.text = text


RESPONSES: list[tuple[str, list[str]]] = [
    (
        "Grammar and language form must be revised",
        [
            "Thank you for this comment. We revised the manuscript for grammar, sentence length, and readability throughout, with particular attention to long Methods and Discussion sentences."
        ],
    ),
    (
        "Literature review, context and rationale of their study should be revised",
        [
            "Thank you for this comment. We expanded the Introduction to better explain the expected MRI consequences of immersion fixation and PBS wash-out, including aldehyde cross-linking, water redistribution, susceptibility changes, and their relevance for qMRI parameters."
        ],
    ),
    (
        'The authors use some confusing words or turn of phrase throughout the text',
        [
            "Thank you for this comment. We standardized terminology throughout the manuscript. We now distinguish in vivo, ex vivo-in situ (unfixed), ex vivo-ex situ during PFA fixation, and ex vivo-ex situ during PBS wash-out/rehydration, and we prefer the term MRI scan where appropriate (Methods: terminology subsection)."
        ],
    ),
    (
        "but what does NA stand for",
        [
            "Thank you for this comment. We clarified that NA denotes normalized A, i.e. the median A value within a fluid mask used as an uncalibrated proton-density proxy (Abstract; Methods 2.2)."
        ],
    ),
    (
        "The abstract in the submission is not the same version",
        [
            "Thank you for this comment. We harmonized the abstract with the revised manuscript text so that a single canonical version is used throughout."
        ],
    ),
    (
        "What do you mean by in situ after rehydration",
        [
            "Thank you for this comment. This was a conceptual error. Rehydrated specimens were ex vivo-ex situ in PBS and were not in situ. We corrected this wording throughout the manuscript."
        ],
    ),
    (
        "No literature review has been provided regarding histology validation",
        [
            "Thank you for this comment. We expanded the Introduction with additional references and mechanistic context on differences between in vivo and postmortem fixed tissue and on how fixation-related tissue changes can affect MRI contrast."
        ],
    ),
    (
        "perfusion fixation is used in animal experiments because it is fast",
        [
            "Thank you for this comment. We revised the statement to acknowledge that human perfusion fixation is now used in several brain-banking workflows (McFadden et al., 2019; Maranzano et al., 2020; Insausti et al., 2023; Frigon et al., 2024; Garrood et al., 2025), while clarifying why immersion fixation remains relevant for our study design."
        ],
    ),
    (
        "old study regarding tissue shrinkage (Quester and Schr",
        [
            "Thank you for this comment. We nuanced the shrinkage discussion by distinguishing paraffin-embedding dehydration from immersion fixation effects and added Neuhaus et al. (2025; PMID 39250425) to the Introduction and Discussion."
        ],
    ),
    (
        "It is unclear why the authors rehydrate the brains",
        [
            "Thank you for this comment. We expanded the rationale for PBS immersion after fixation, including fixative wash-out, medium change for long-term storage, and expected consequences for qMRI readouts. We also discuss the limitations of extrapolating from older ultrastructural studies to whole-brain MPM at the organ level (Introduction; Methods 2.1)."
        ],
    ),
    (
        "maps were transformed because the estimated value is severely high in areas with air bubbles",
        [
            "Thank you for this comment. We expanded the description of air-bubble quality control in Methods 2.2, including masking based on high-error regions in the parameter maps (epsilon-maps), and we discuss the potential impact of residual bubbles as a limitation (Supplementary material)."
        ],
    ),
    (
        "hydration process was only 1 time point",
        [
            "Thank you for this comment. We clarified earlier in Methods 2.1 and Results 3.1 that PBS wash-out/rehydration comprised one post-PFA MRI scan per available brain, with PBS duration ranging from 9 to 24 days, rather than a longitudinal hydration series."
        ],
    ),
    (
        "why some of the plots are mono-exponential while others are bi-exponential",
        [
            "Thank you for this comment. We improved Figure 4 labeling and added text in Methods 2.4 and Results 3.2 explaining model selection using AICc and evidence ratios, including cases in which mono- and bi-exponential models were equally plausible (Supplementary Table S3)."
        ],
    ),
    (
        'expected a discussion on the moment where you would expect to reach a "plateau"',
        [
            "Thank you for this comment. We added Discussion text comparing our trajectories with prior reports of early rapid R1 decreases followed by plateau behavior, and we note that our 150-day analysis window and whole-brain immersion protocol may not fully capture late plateau effects."
        ],
    ),
    (
        "discussion of the differences obtained in WM vs GM regions",
        [
            "Thank you for this comment. We added tissue-class-specific interpretation in the Discussion, including differential effects of fixation on myelin-rich white matter versus gray matter."
        ],
    ),
    (
        "suggests additional mechanisms beyond simple fixative wash-out",
        [
            "Thank you for this comment. We expanded the Discussion with possible mechanisms for the post-PBS R1 increase, including ongoing cross-link maturation, osmotic shifts, and temperature-related effects. We do not recommend a universal PBS wash-out protocol, but rather standardized reporting of fixation and wash-out conditions."
        ],
    ),
    (
        "MTsat was not significantly different across the groups",
        [
            "Thank you for this comment. We tempered the MTsat interpretation and added a limitation noting substantial inter-specimen variability, which limits strong inferential conclusions for this parameter (Discussion; Limitations)."
        ],
    ),
    (
        "comparison between in situ (fresh tissue) and ex situ (immersed in fixative solution) isn't reliable in terms of volumetry",
        [
            "Thank you for this comment. We clarified that relative volume change was referenced to the first ex situ PFA scan rather than to in situ extraction, and we discuss brain extraction, CSF loss, and tissue distortion as limitations for direct in situ-to-ex situ volumetric comparison (Methods 2.5; Discussion)."
        ],
    ),
    (
        "Tissue shrinkage may also vary across lobes",
        [
            "Thank you for this comment. We acknowledge regional heterogeneity and the possibility that lobar averaging masks local shrinkage differences. We also note that white-matter hyperintensity burden was not systematically assessed in the older postmortem donors (Limitations)."
        ],
    ),
    (
        "Autolysis effects: The manuscript places considerable emphasis",
        [
            "Thank you for this comment. We revised the framing so that autolysis is no longer emphasized in the title and abstract/objectives, while retaining it as contextual background in the Introduction. We added exploratory comparisons between in situ and first ex situ PFA scans in Figure 3 (dark green bars) and discuss PMI associations descriptively in Results 3.1, noting limited statistical power with n = 5.",
        ],
    ),
    (
        "One of the five brain specimens lacked in situ MRI",
        [
            "Thank you for this comment. We added complete-case sensitivity analyses restricted to brains with available in situ and longitudinal ex situ data, and we report that the main descriptive trends were preserved. Brain5 lacked in situ MRI and was excluded from those comparisons.",
        ],
    ),
    (
        "Were any volume changes observed between in situ and ex situ measurements",
        [
            "Thank you for this comment. We expanded the volumetric discussion in Results 3.3 and Limitations. Because deformation-based volumetry before the first ex situ PFA scan is affected by extraction-related tissue distortion, we treat in situ-to-day-0 volume comparisons as exploratory and focus the main shrinkage analysis on the ex situ fixation phase referenced to the first PFA scan. We also discuss non-linear alternatives to the linear correlation model.",
        ],
    ),
    (
        "Temperature is a major factor in post mortem imaging, both in situ and ex situ",
        [
            "Thank you for this comment. We added a dedicated temperature subsection in Methods, expanded the Limitations, and revised the Introduction and Discussion to emphasize temperature as a major confound. We cite Thavarajah et al. (2012) and related work, and we describe fitted temporal trajectories as phenomenological descriptors rather than pure fixation kinetics.",
        ],
    ),
    (
        '"in situ-after rehydration" appears to be a typographical error',
        [
            "Thank you for this comment. We corrected this wording throughout the manuscript; rehydrated specimens are described as ex vivo-ex situ in PBS.",
        ],
    ),
    (
        "Increasing the font size, marker size, and line weight would improve readability",
        [
            "Thank you for this comment. We increased font size, marker size, and line weight in Figure 3 to improve readability.",
        ],
    ),
    (
        "Consider adjusting the scaling to allow the data fits to be more clearly visible",
        [
            "Thank you for this comment. We adjusted Figure 4 axis scaling and panel layout so that fitted curves are more clearly visible.",
        ],
    ),
    (
        "Please provide more information on the fixatives (e.g. vendor)",
        [
            "Thank you for this comment. We added fixative and PBS preparation details in Methods 2.1, including vendor/source where available, concentration, buffer composition, renewal schedule during early fixation, and container setup.",
        ],
    ),
    (
        "methodological inconsistencies, statistical overinterpretation, insufficient treatment of key confounds",
        [
            "Thank you for this overall assessment. We substantially revised the methodology description, statistical framing, temperature limitations, and volumetric interpretation throughout the manuscript in response to the detailed comments below.",
        ],
    ),
    (
        "does not accurately position itself within the current literature",
        [
            "Thank you for this comment. We revised the Introduction and Discussion to better position our work relative to recent whole-brain postmortem MRI studies, including Neuhaus et al. (2025; PMID 39250425). Our novelty is now stated as dense longitudinal whole-brain MPM across immersion fixation and PBS wash-out, rather than as the first whole-brain postmortem MRI study.",
        ],
    ),
    (
        "Statistical inference is therefore not justified",
        [
            "Thank you for this comment. Given n = 5 and heterogeneous sampling, we reframed statistical testing as exploratory and descriptive. We report exact p-values where shown, avoid inferential significance language in the Abstract, Results, and Conclusions, and discuss limited identifiability of bi-exponential models (Methods 2.3-2.5; Limitations).",
        ],
    ),
    (
        "temperature is likely to vary across multiple dimensions of the experimental design",
        [
            "Thank you for this comment. We expanded the temperature limitation throughout Methods and Limitations, including room-temperature storage and scanning without continuous monitoring, differences across in vivo, in situ, and ex vivo conditions, and possible RF-related heating during repeated scanning (Berger et al., 2022; Birkl et al., 2016; Berger et al., 2023). We no longer interpret R1 as a robust fixation-progression marker independent of temperature.",
        ],
    ),
    (
        "It would therefore be advisable either to remove the in vivo data or to restrict its use to a purely qualitative reference",
        [
            "Thank you for this comment. We retained the in vivo dataset but now present it only as a qualitative contextual reference. We explicitly discuss age mismatch, scanner differences, and temperature as confounds and avoid quantitative in vivo-versus-postmortem attribution (Methods 2.1; Results; Limitations).",
        ],
    ),
    (
        "volumetric analysis is restricted to the fixation phase and does not include the rehydration (PBS) stage",
        [
            "Thank you for this comment. In addition to the holder clarification already added in Methods 2.1, we expanded the Discussion and Limitations on air proximity, susceptibility effects, and comparison with prior holder setups (Boonstra et al., 2021; Neuhaus et al., 2025). Reliable PBS-stage volumetry was not feasible with the available single post-PBS scan per brain and the same holder-related constraints; this is now stated explicitly.",
        ],
    ),
    (
        "Several potential physical confounds are not adequately addressed",
        [
            "Thank you for this comment. We expanded Methods 2.2 and the Limitations to discuss medium changes between PFA and PBS, susceptibility effects on R2* and MTsat, air bubbles/inclusions, diffusion-limited fixation gradients, and potential bias from longitudinal registration and single-timepoint segmentation propagated across large contrast changes.",
        ],
    ),
    (
        "presentation of the results requires improved clarity and consistency",
        [
            "Thank you for this comment. We performed a full number audit and revised the Abstract, Results, and Figure 3 so that reported directions and magnitudes of change are consistent. Exact percentages are now used instead of approximate wording where feasible.",
        ],
    ),
    (
        "interpretation of the results should be refined to better reflect the study",
        [
            "Thank you for this comment. We tempered mechanistic interpretation in the Discussion, especially for R1-shrinkage associations and MTsat stability. These patterns are now described as compatible with fixation-related processes under our experimental conditions, while acknowledging temperature and other confounds and considering alternative explanations.",
        ],
    ),
]

FIGURE1_WIP_OLD = "Meanwhile in Figure 1, [...]."
FIGURE1_WIP_NEW = (
    "Meanwhile in Figure 1, we added separate timelines for PFA fixation and PBS wash-out, "
    "indicated the number of MRI scans acquired in each phase, and aligned brain labels and "
    "missing-data annotations with Table 1 (in situ unavailable for Brain5; hydration unavailable for Brain2)."
)

APPEND_AFTER_EXISTING = [
    (
        "Now Figure 3 adds the percentual difference between in situ and fixation at day 0",
        [
            "In addition, we revised the title, abstract, and objectives to foreground immersion fixation, PBS wash-out, and fixation-associated volume change, while retaining autolysis only as contextual background in the Introduction. PMI associations are reported descriptively as exploratory given n = 5."
        ],
    ),
]


def main() -> None:
    shutil.copy2(SRC, DST)

    with zipfile.ZipFile(DST, "r") as zin:
        xml = zin.read("word/document.xml")

    root = ET.fromstring(xml)
    body = root.find("w:body", NS)
    assert body is not None

    paras = body.findall("w:p", NS)
    inserted = 0
    replaced = 0

    for para in paras:
        text = para_text(para)
        if FIGURE1_WIP_OLD in text:
            replace_para_text(para, FIGURE1_WIP_NEW)
            replaced += 1

    for para in body.findall("w:p", NS):
        text = para_text(para)
        if not text:
            continue

        nxt = next_non_empty_para(body, para)
        if nxt is not None and is_author_response(nxt):
            continue

        for needle, response_blocks in RESPONSES:
            if needle.lower() in text.lower():
                insert_after(body, para, response_blocks)
                inserted += 1
                break

    for para in body.findall("w:p", NS):
        text = para_text(para)
        if not is_author_response(para):
            continue
        for needle, response_blocks in APPEND_AFTER_EXISTING:
            if needle.lower() in text.lower():
                nxt = next_non_empty_para(body, para)
                if nxt is not None and is_author_response(nxt):
                    if response_blocks[0].lower() in para_text(nxt).lower():
                        break
                insert_after(body, para, response_blocks)
                inserted += 1
                break

    out_xml = ET.tostring(root, encoding="utf-8", xml_declaration=True)

    with zipfile.ZipFile(DST, "r") as zin:
        with zipfile.ZipFile(DST.with_suffix(".tmp.docx"), "w", compression=zipfile.ZIP_DEFLATED) as zout:
            for item in zin.infolist():
                data = zin.read(item.filename)
                if item.filename == "word/document.xml":
                    data = out_xml
                zout.writestr(item, data)

    DST.with_suffix(".tmp.docx").replace(DST)
    print(f"Wrote {DST}")
    print(f"Inserted {inserted} response block(s); replaced {replaced} WIP placeholder(s).")


if __name__ == "__main__":
    main()
