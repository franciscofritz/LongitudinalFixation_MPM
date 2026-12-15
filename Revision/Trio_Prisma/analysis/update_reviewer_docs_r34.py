"""Update reviewer response docx files for R3.4 Trio-Prisma supplementary analysis."""

from __future__ import annotations

from pathlib import Path

from docx import Document
from docx.oxml import OxmlElement
from docx.shared import RGBColor
from docx.text.paragraph import Paragraph

REVISION = Path(__file__).resolve().parents[2]

RESPONSE = (
    "Thank you for this comment. We retained the in vivo dataset but now present it only as a "
    "qualitative contextual reference. We explicitly discuss age mismatch, scanner differences, "
    "and temperature as confounds and avoid quantitative in vivo-versus-postmortem attribution "
    "(Methods 2.1; Results; Limitations). To address scanner-platform bias specifically, we added "
    "Supplementary Figure S4 and accompanying Supplementary Material describing a same-subject "
    "Siemens Trio versus Prisma MPM comparison (Trio: 2016-01-19; Prisma: 2018-02-26) acquired "
    "with matched MPM sequence parameters, processed with the same hMRI pipeline, registered to a "
    "common pairwise mean-template space, and summarized descriptively using tissue-wise symmetric "
    "median percent differences "
    "[Δmed (%) = 100 × (medianPrisma − medianTrio) / mean(medianPrisma, medianTrio)]. "
    "This analysis indicates that Trio–Prisma differences were small relative to the tissue and "
    "fixation-related MPM effects reported in the manuscript and are unlikely to represent a "
    "dominant source of bias for the qualitative in vivo reference comparison."
)

SUPP_TEXT = (
    "Supplementary Material - Trio versus Prisma scanner-platform check (S4 / R3.4). "
    "To assess whether scanner platform differences could bias the qualitative in vivo reference "
    "comparison, we performed a same-subject MPM comparison between Siemens Trio and Prisma "
    "acquisitions obtained approximately two years apart using matched MPM sequence parameters. "
    "The Trio and Prisma maps were processed with the same hMRI pipeline, registered to a common "
    "pairwise mean-template space, and compared within cortical gray matter, deep gray matter, and "
    "white matter masks derived from the mean registered MTsat image. Scanner-related differences "
    "were summarized descriptively using the symmetric median percent difference, defined as "
    "100 × (medianPrisma − medianTrio) / mean(medianPrisma, medianTrio), for each MPM contrast "
    "and tissue class. This analysis provides a scanner-platform check indicating that Trio–Prisma "
    "differences were small relative to the tissue and fixation-related MPM effects discussed in "
    "the manuscript."
)


def style_response(paragraph) -> None:
    for run in paragraph.runs:
        run.font.color.rgb = RGBColor(0x4D, 0x94, 0xD9)


def insert_paragraph_after(paragraph, text: str = "") -> Paragraph:
    new_p = OxmlElement("w:p")
    paragraph._element.addnext(new_p)
    new_para = Paragraph(new_p, paragraph._parent)
    if text:
        new_para.add_run(text)
    return new_para


def update_step_a_started(path: Path) -> None:
    doc = Document(path)
    doc.paragraphs[141].text = RESPONSE
    style_response(doc.paragraphs[141])
    if not any("Trio versus Prisma scanner-platform check" in p.text for p in doc.paragraphs):
        supp_p = insert_paragraph_after(doc.paragraphs[141], SUPP_TEXT)
        style_response(supp_p)
    doc.save(path)


def update_main_doc(path: Path) -> None:
    doc = Document(path)
    insert_at = None
    for i, para in enumerate(doc.paragraphs):
        if para.text.strip().startswith("5. Mechanical constraints"):
            insert_at = i
            break
    if insert_at is None:
        raise RuntimeError("Could not find insertion point in main reviewer doc")
    if any("Supplementary Figure S4" in p.text for p in doc.paragraphs):
        return
    ref = doc.paragraphs[insert_at]
    supp_p = ref.insert_paragraph_before(SUPP_TEXT)
    response_p = ref.insert_paragraph_before(RESPONSE)
    style_response(response_p)
    style_response(supp_p)
    doc.save(path)


def main() -> None:
    update_step_a_started(REVISION / "ReviewersComments_CharacterisationExVivoMPM_stepA_started.docx")
    update_main_doc(REVISION / "ReviewersComments_CharacterisationExVivoMPM.docx")
    print("Updated reviewer response documents for R3.4.")


if __name__ == "__main__":
    main()
