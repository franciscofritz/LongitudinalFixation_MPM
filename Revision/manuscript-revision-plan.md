# Manuscript revision plan — Phase 1 response matrix

**Paper:** Longitudinal whole-human-brain quantitative MRI (MPM) during postmortem fixation  
**Sources merged:** `ReviewersComments_CharacterisationExVivoMPM.docx`, `chatgpt_revision.docx`, `LongitudinalRelaxometry_Manuscript_FJ25.docx`  
**Date:** 2026-06-12 (updated 2026-06-12)  
**Scope:** Phase 1 complete; **Phase 2 unlocked** (responses in reviewer doc, then manuscript)

---

## Goal

Produce a supervisor-reviewable, point-by-point matrix that maps every reviewer comment to a planned action, draft response, manuscript location, status, and risk — before any changes are applied to the main manuscript.

---

## Workflow (locked)

```text
[1] This matrix (Phase 1) → [2] Fill ReviewersComments doc → [3] Supervisor sign-off
→ [4] Manuscript edits (track changes, batched) → [5] Cross-check numbers/figures
→ [6] Export response letter
```

---

## Status legend

| Status | Meaning |
|--------|---------|
| **Draft** | Blue response exists in `ReviewersComments_...docx`; needs polish/supervisor review |
| **WIP** | Work started but incomplete (e.g. Figure 1 marked `[WIP]`) |
| **Missing** | No adequate response or manuscript change yet |
| **Partial** | Some text/analysis exists in manuscript but does not fully address the comment |
| **Cluster** | Addressed together with other IDs (see clusters below) |

## Action types

`Text` | `Limitation` | `Figure/Table` | `Analysis` | `Refs` | `Typos`

## Risk

- **Low** — Wording/clarification only; unlikely to invite new reviewer questions  
- **Medium** — Reframes claims or adds limitations; may prompt “why not measure X?”  
- **High** — New analysis, title change, or structural Results change; supervisor decision required

---

## Five strategic decisions (supervisor gate)

Resolve these **before** finalizing responses. ChatGPT matrix recommends all five; default here is **minimal-invasive**.

| ID | Decision | Recommended (minimal-invasive) | Risk if wrong | Reviewers |
|----|----------|------------------------------|---------------|-----------|
| **S1** | Tone down **autolysis** in title/abstract/objectives | Keep autolysis in Introduction as context; foreground **immersion fixation + PBS wash-out + volume change** | Medium — R2 liked autolysis framing | R2.1, R3.1, R3.3 |
| **S2** | **Temperature** as central limitation | Add Methods + Limitations paragraphs: room temperature, no monitoring, cite Berger/Birkl/Thavarajah; models = **phenomenological trajectories** | Medium — may ask why not measured | R2.4, R3.3, R3.10 |
| **S3** | **Statistics** → descriptive | Report exact p-values; remove “significant” as main conclusion; keep tests as exploratory | Low–Medium | R3.2, R1.13, R3.9 |
| **S4** | **In vivo** cohort role | **Qualitative reference only** (do not remove data unless supervisor prefers) | Medium if removed (figures) | R3.4, R1.7 |
| **S5** | Soften **R1 / MTsat / shrinkage** claims | “Reproducible under our protocol” not “robust marker”; R1–shrinkage **compatible**, not proven shared mechanism | Low | R3.10, R1.16–17, R1.14 |

**Supervisor sign-off:** ☑ S1 ☑ S2 ☑ S3 ☑ S4 ☑ S5 — **approved 2026-06-12**

### Locked decisions (approved)

| ID | Approved approach |
|----|-------------------|
| **S1** | Reframe title/abstract/objectives around immersion fixation + PBS wash-out + volume change; keep autolysis in Introduction only |
| **S2** | Temperature as central limitation; models described as phenomenological trajectories |
| **S3** | Descriptive statistics; exact p-values; no inferential “significance” claims |
| **S4** | In vivo cohort retained as **qualitative reference only** (not removed) |
| **S5** | Soften R1/MTsat/shrinkage claims; R1–shrinkage association = compatible, not proven shared mechanism |

**Proposed title (S1):** *Longitudinal whole-human-brain quantitative MRI of immersion fixation, PBS wash-out, and fixation-associated volume change*

---

## Comment clusters (work once, cite in multiple responses)

| Cluster | IDs | Single action |
|---------|-----|---------------|
| **C-Term** | R1.G3, R1.3, R2.5 | Methods subsection + global replace: in vivo / ex vivo-in situ (unfixed) / ex vivo-ex situ PFA / ex vivo-ex situ PBS; remove “in situ-after rehydration” |
| **C-Temp** | R2.4, R3.3, R3.10, R1.14 (part) | Methods “Temperature conditions” + expanded Limitations + Discussion tempering of R1 kinetics |
| **C-Lit** | R1.4–6, R3.1, R1.9 | Introduction/Discussion: histology validation refs, perfusion nuance, Neuhaus 2025, PBS rationale |
| **C-Proto** | R1.8–10, R2.8, R3.6, R3.8 | Table 1, Figure 1, Methods 2.1: PFA/PBS days, scan counts, vendor, missing brains, extraction |
| **C-Stats** | R3.2, R1.13, R3.9, R2.6 | Descriptive stats language; Figure 3/4 annotations; Abstract–Results–Fig 3 number audit |
| **C-Vol** | R1.18–19, R2.3, R3.5 | Clarify reference = first PFA scan; holder/air; optional PBS volumetry or justify omission; WMH/regional limitation |
| **C-Conf** | R1.11, R3.7, R1.12 | Bubble QC in Methods; media/susceptibility; registration/segmentation bias; diffusion gradients |

---

## Reviewer 1 — point-by-point matrix

### General

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.G1** | Grammar; long sentences | Partial | Text | Global | Full language pass; break Methods/Discussion long sentences (e.g. L276–281 area still broken in manuscript) | We revised the manuscript for grammar, sentence length, and readability throughout. | Low |
| **R1.G2** | Literature review; fixation vs rehydration rationale | Missing | Text + Refs | Introduction | Expand mechanistic paragraph: aldehyde cross-linking, water redistribution, susceptibility, PBS wash-out; link to qMRI physics | We added a revised literature review explaining expected MRI consequences of fixation and PBS wash-out (Introduction). | Medium |
| **R1.G3** | Confusing terminology (measurements/time points; in situ) | Missing | Text | Methods + global | **C-Term**: standardized nomenclature; prefer “MRI scan” where appropriate | We adopted standardized terminology throughout (Methods: Terminology and experimental states). | Low |

### Abstract

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.1** | What does NA mean? | Missing | Text | Abstract, Methods 2.2 | Define NA = normalized uncalibrated PD amplitude (median fluid-mask A) | We clarified that NA denotes normalized A, an uncalibrated proton-density proxy (Abstract; Methods). | Low |
| **R1.2** | Abstract differs from submission vs text | Missing | Text | Abstract | Reconcile with journal submission version; ensure single canonical abstract | We corrected the abstract so it matches the revised manuscript. | Low |
| **R1.3** | “In situ-after rehydration” — impossible | Missing | Text | Abstract L28 | **C-Term**: rehydrated = ex vivo-ex situ (PBS), not in situ | We corrected this conceptual error; rehydrated specimens were ex vivo-ex situ in PBS. | Low |

### Introduction

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.4** | No histology validation refs (L117–124); fixation mechanisms | Missing | Refs + Text | Introduction | Add 2–4 citations on in vivo vs fixed tissue / histology validation; brief fixation→MRI mechanism | We expanded the Introduction with references and mechanistic context for fixation-related MRI changes. | Low |
| **R1.5** | “Perfusion not feasible in human brains” — outdated | Missing | Refs + Text | Introduction L34 | Nuance: human perfusion fixation exists but is logistically limited; immersion common in brain banks | We revised the statement to acknowledge human perfusion fixation (McFadden et al., 2019; Maranzano et al., 2020; Insausti et al., 2023; Frigon et al., 2024; Garrood et al., 2025) and clarify why immersion remains relevant. | Low |
| **R1.6** | Shrinkage: Quester vs Neuhaus; paraffin vs fixation | Missing | Refs + Text | Introduction | Distinguish embedding dehydration from immersion fixation; add Neuhaus et al. 2025 (PMID 39250425) | We nuanced shrinkage literature and added Neuhaus et al. (2025). | Low |

### Methods 2.1

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.7** | In vivo clinical data; WMH screening | Draft | Text + Limitation | Methods 2.1 | Expand cohort description; state WMH not systematically screened if true | We expanded inclusion criteria (neurological/psychiatric screening, ethics ref.) and note Emmenegger et al. 2021 prior use. WMH screening stated or limitation added. | Low |
| **R1.8** | How long in PFA? | Draft | Text + Table | Methods 2.1, Table 1 | Per-brain PFA duration (8–603 days) explicit in text + Table 1 | PFA duration per specimen is in Table 1 and Methods (range 8–603 days). | Low |
| **R1.9** | Why rehydrate? Weak Minassian & Huang ref | Missing | Text + Refs | Introduction + Methods 2.1 | **C-Lit**: PBS wash-out rationale (fixative removal, medium change, preservation); modern refs | We added rationale for PBS immersion and discuss expected MRI effects and limitations. | Medium |
| **R1.10** | Table 1 / Figure 1 unclear; scans vs time points; PBS duration | WIP | Figure/Table + Text | Table 1, Fig 1, caption | Complete **[WIP]** items: hydration scan count column; total time points definition; optional hydration timeline in Fig 1 | Table 1 and Figure 1 were revised to report scan counts, PFA/PBS durations, and definitions of time points (caption markers ***, (iv)). | Medium |

### Methods 2.2

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.11** | Air bubbles — discuss bias / QC | Missing | Text | Methods 2.2 (+ Supp) | **C-Conf**: move bubble masking summary from Supp; % voxels masked; limitation | We expanded air-bubble masking (ε-map, Otsu) and added QC discussion (Methods 2.2; Supplementary). | Low |

### Results

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.12** | PBS only 1 time point; 9–24 days — justify earlier | Missing | Text | Methods 2.1, Results 3.1 | State single post-PFA PBS scan per brain; duration variability; not longitudinal hydration series | We clarified that PBS/rehydration comprised one post-PFA scan per available brain, with PBS duration 9–24 days. | Low |
| **R1.13** | Figure 4: mono- vs bi-exponential unclear | Missing | Figure/Table + Text | Results 3.2, Fig 4 | Label models on panels; Methods/Results paragraph on AICc/ER; note weak preference cases (Supp S3) | Figure 4 labeling improved; model selection explained (AICc/ER; equally plausible models noted). | Low |

### Discussion

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R1.14** | Expected fixation plateau (R1); time range too short? | Missing | Text | Discussion | Discuss plateau literature vs continued R1 rise to 90+ days; 150-day analysis window | We added discussion of plateau timing and whether whole-brain immersion requires longer follow-up. | Low |
| **R1.15** | WM vs GM differential fixation effects | Missing | Text | Discussion | Short mechanistic paragraph: myelin, iron, diffusion distance | We added tissue-class-specific interpretation for WM and GM. | Low |
| **R1.16** | PBS R1 increase — hypotheses; recommend PBS wash-out? | Missing | Text | Discussion | Hypotheses (cross-link maturation, osmotic shifts, temperature); **do not** recommend universal PBS protocol | We discuss possible mechanisms and recommend standardized reporting rather than a universal wash-out period. | Medium |
| **R1.17** | MTsat non-significance may reflect high inter-subject variability | Partial | Limitation | Discussion, Limitations | Temper “MTsat preserved contrast”; add variability limitation | We tempered MTsat interpretation and note inter-specimen variability (Discussion; Limitations). | Low |
| **R1.18** | In situ vs ex situ volumetry unreliable (extraction artifact) | Partial | Text + Limitation | Discussion L174, Methods 2.5 | Clarify volume referenced to **first fixation scan**; exploratory in situ→day-0 if feasible else limitation | Relative volume change reflects ex situ fixation phase referenced to first PFA scan, not in situ extraction. | Medium |
| **R1.19** | Shrinkage regional/WMH bias | Missing | Limitation | Limitations | Acknowledge lobar averaging; older donors WMH not assessed | We acknowledge regional heterogeneity and that WMH burden was not systematically assessed. | Low |

### Minor typos (R1.20–R1.27)

| ID | Issue | Status | Manuscript check | Draft response | Risk |
|----|-------|--------|------------------|----------------|------|
| R1.20 | Extra space L97 “the early” | Draft | Verify in current MS | Corrected. | Low |
| R1.21 | L127 brackets for i.e. | Draft | Verify | Corrected for consistency. | Low |
| R1.22 | L188 “And” at sentence start | Draft | Verify | Removed. | Low |
| R1.23 | L276–281 long sentence | Draft | **Still broken in manuscript** (L101) — re-apply fix | Sentence streamlined (see reviewer doc for proposed wording). | Low |
| R1.24 | L325 “of the each” | Draft | Verify | Removed “the”. | Low |
| R1.25 | L533 volume shrinkage wording | Draft | Verify | Sentence separation applied. | Low |
| R1.26 | L586 red characters | Draft | Verify global | Formatting normalized. | Low |
| R1.27 | L656 however → although | Draft | Verify | Revised per suggestion. | Low |

---

## Reviewer 2 — point-by-point matrix

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R2.1** | Autolysis overclaimed; missing in situ vs fixation day 0 stats; PMI relation | Partial | Analysis + Text | Title, Abstract, Results 3.1, Fig 3 | **S1** reframe autolysis; add day-0 vs in situ comparison in Fig 3 (dark green % — draft caption exists); exploratory PMI correlation | We revised framing of autolysis and added exploratory in situ-to-first-PFA comparisons and PMI associations (Results; Figure 3). | **High** (analysis) |
| **R2.2** | Brain5 no in situ; sensitivity analysis; why Brain2 8 days | Draft | Analysis + Text | Methods 2.1, Results/Supp | Complete-case analysis (3–4 brains); Brain2 histology rationale (text drafted) | Complete-case sensitivity analyses added; Brain2 short fixation explained (histology; unrelated study). | Medium |
| **R2.3** | In situ→day-0 volume? Non-linear MPM–volume models? | Missing | Analysis + Limitation | Results 3.3, Methods 2.5 | Report if deformation unreliable pre-PFA; discuss non-linear alternatives to linear r | We expanded volumetric discussion; in situ-to-first-PFA deformation limitations stated; correlation model choices discussed. | Medium |
| **R2.4** | Temperature underemphasized | Missing | Text + Refs | Intro, Methods, Discussion | **C-Temp** + Thavarajah 2012 (already in refs) | Temperature discussed as major confound; trajectories not pure fixation kinetics. | Medium |
| **R2.5** | Typo “in situ-after rehydration” | Missing | Text | Abstract | **C-Term** (= R1.3) | Corrected. | Low |
| **R2.6** | Figure 3 readability; significance stars | Missing | Figure/Table | Figure 3 | Larger fonts/markers; align with **S3** (descriptive p-values / revise stars) | Figure 3 readability improved; statistical annotations revised. | Low |
| **R2.7** | Figure 4 scaling | Missing | Figure/Table | Figure 4 | Adjust axes or split panels; model labels | Figure 4 scaling and labeling revised. | Low |
| **R2.8** | Fixative vendor/details | Missing | Text | Methods 2.1 | Vendor, buffer, pH/osmolarity if known; renewal schedule; container | Fixative and PBS preparation details added (Methods 2.1). | Low |

---

## Reviewer 3 — point-by-point matrix

| ID | Comment (summary) | Status | Action | Manuscript target | Planned change | Draft response | Risk |
|----|-------------------|--------|--------|-------------------|----------------|----------------|------|
| **R3.G1** | Global: methods, stats, temperature, volumetry | Missing | Cluster | Multiple | Address via S1–S5 + clusters | We substantially revised methodology description, statistical framing, and limitation sections. | Medium |
| **R3.1** | Literature positioning; line ~155 outdated; Neuhaus | Missing | Refs + Text | Introduction, Discussion | Sharpen novelty: dense longitudinal whole-brain **MPM**, not “first whole-brain PM MRI” | Novelty statement revised; Neuhaus et al. and related work cited (Introduction; Discussion). | Low |
| **R3.2** | n=5: no statistical inference; p descriptive; model overfitting | Missing | Text | Methods 2.3–2.5, Results, Abstract | **S3**: remove significance claims; AICc/bi-exp identifiability limitation | p-values reported descriptively; limited sample and uneven sampling acknowledged. | Medium |
| **R3.3** | Temperature not monitored; R1 ~250% not interpretable alone | Partial | Limitation | Methods, Limitations, Discussion | **C-Temp**; cite Berger 2022, Birkl 2016, Berger 2023; soften “R1 robust marker” | Temperature limitation expanded; R1 interpreted as empirical descriptor under our conditions. | Medium |
| **R3.4** | In vivo confounded (age, scanner, temperature) | Partial | Text + Limitation | Methods, Results, Limitations | **S4**: qualitative reference only; expand age/scanner caveat | In vivo data presented as contextual reference; quantitative in vivo–postmortem comparisons avoided. | Medium |
| **R3.5** | Holder constrains shrinkage; no PBS volumetry | Partial | Limitation + Analysis? | Methods 2.1, Discussion | Holder text **drafted**; discuss air proximity; PBS volumetry or justify omission; Boonstra/Neuhaus refs | Holder clarification added; volumetric limitations expanded; PBS-stage volumetry [added / not feasible because …]. | Medium |
| **R3.6** | n=5 vs 6 brains; Brain4; PMI 8–24 h vs Table 1; 150 vs 603 days | Partial | Figure/Table + Text | Table 1, Fig 1, Methods | Brain4 removed from caption; missing data text **drafted**; justify 150-day model window | Dataset description harmonized across Table 1, Figure 1, and Methods. | Medium |
| **R3.7** | PFA vs PBS medium; bubbles; diffusion gradients; registration bias | Missing | Text | Methods 2.2, Limitations | **C-Conf** | Physical confounds and registration/segmentation limitations expanded (Methods 2.2; Limitations). | Low |
| **R3.8** | Brain extraction details | Draft | Text | Methods 2.1 | Surgeon info **drafted**: leptomeninges, vessels, saw cuts | Extraction and handling subsection added (Methods 2.1). | Low |
| **R3.9** | Abstract/Results/Fig 3 numerical inconsistencies | Missing | Text + Figure/Table | Abstract, Results 3.1, Fig 3 | Full number audit; exact % and direction | All reported values aligned across Abstract, Results, and Figure 3. | Medium |
| **R3.10** | Soften R1–shrinkage mechanism; MTsat stability | Partial | Text | Discussion | **S5**; phenomenological models paragraph | Associations described as compatible, not definitive; MTsat stability tempered. | Low |

---

## Gap analysis: draft responses vs manuscript (as of FJ25 extract)

Items marked **Draft** in reviewer doc but **not yet reflected** in main manuscript (priority for Phase 2):

| Priority | Item | Evidence in manuscript |
|----------|------|------------------------|
| P0 | Remove “in situ-after rehydration” | Still in Abstract L28 |
| P0 | Terminology standardization | Still “in situ” without PBS distinction; “measurements” common |
| P0 | Define NA in Abstract | Abstract uses “proton density proxy (NA)” without definition |
| P1 | Complete Table 1 / Figure 1 (**WIP**) | Table 1 caption incomplete vs draft response |
| P1 | Brain5 / Brain2 / extraction text | Methods L39 still has merge errors (“autopsywere”, incomplete sentences) |
| P1 | Temperature as central limitation | Only brief mention Limitations L179 |
| P1 | Descriptive statistics framing | Results still uses “significantly” (e.g. L140–141) |
| P1 | In vivo qualitative-only statement | Not explicit |
| P2 | Perfusion fixation nuance | L34 unchanged |
| P2 | Neuhaus 2025 / literature update | Not in references list |
| P2 | PBS rationale expansion | Minimal |
| P2 | Bubble QC in main Methods | Detail still mainly in Supplement |
| P2 | Figure 3 day-0 comparison | Caption in reviewer doc draft ≠ current Fig 3 caption in MS |
| P2 | Soften “R1 most robust marker” | Still in Discussion L169, Conclusions L183 |

---

## Multi-agent review summary (Phase 1)

| Role | Verdict |
|------|---------|
| **Primary designer** | Two-document workflow approved; ChatGPT matrix is a sound backbone |
| **Skeptic** | Do not promise PBS volumetry or full temperature disentanglement without data; R2.1 PMI analysis may be underpowered — frame as exploratory |
| **Constraint guardian** | Batch manuscript edits: (1) terminology/protocol, (2) limitations/stats language, (3) figures after number freeze |
| **User advocate** | Supervisor needs clear **S1–S5** checkboxes before Phase 2 |
| **Integrator** | **APPROVED** Phase 1 matrix; **REVISE** before Phase 2: close all **WIP**, resolve **P0** gaps |

---

## Phase 2 task checklist (in progress)

**Order:** responses first → supervisor review of responses → manuscript batches.

### Step A — Reviewer response document (no manuscript yet)

- [x] **Started** in `ReviewersComments_CharacterisationExVivoMPM_stepA_started.docx` (original left unchanged)
- [x] Draft responses inserted for previously **Missing** items (S1–S5 wording; C-Temp, C-Lit, C-Stats clusters)
- [x] Figure 1 **[WIP]** placeholder replaced with draft timeline/caption text
- [ ] **Your pass:** polish wording, merge duplicates, align line numbers after manuscript edits
- [ ] **Your pass:** expand/polish existing partial drafts (R1.7–R1.10, R2.1–R2.2, R3.5–R3.8)
- [ ] Supervisor review of completed response document

### Step B — Manuscript (after response doc approved)

- [ ] Run number audit (R3.9) before editing Results prose
- [ ] **Batch 1:** C-Term, typos, Methods 2.1 protocol (P0–P1)
- [ ] **Batch 2:** C-Temp, C-Lit, C-Stats language (S2, S3, S4, S5)
- [ ] **Batch 3:** Figures 3–4, Abstract + title (S1)
- [ ] Traceability pass: each response cites section/figure/line

---

## Done when (Phase 1)

- [x] Every R1/R2/R3 comment has an ID, status, action, target, and draft or planned response
- [x] ChatGPT matrix merged and gaps flagged
- [x] Strategic decisions S1–S5 listed for supervisor
- [x] Clusters defined to minimize redundant edits
- [x] Supervisor has reviewed this file and signed S1–S5 *(approved 2026-06-12)*

---

## Notes

- `/writer` (LibreOffice) is **not** required for Phase 1; Word remains the editing surface for responses and tracked manuscript changes.
- Extracted plain text for cross-checking lives in `Revision/_extracted/` (regenerate with docx XML script if files update).
- When drafting responses in Word, prefer: **Thank you → action taken → where in manuscript** (1 short paragraph per major point).
