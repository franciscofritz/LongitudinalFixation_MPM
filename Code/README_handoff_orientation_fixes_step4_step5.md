# Handoff: Step 4-N / Step 5 orientation & deformation pairing fixes

**Branch:** `refactored`  
**Audience:** Another machine / Cursor session (Linux for ANTs/SPM re-runs)  
**Related:** `README_handoff_tissue_shrinkage_step55_step6.md` (Step 5.5 TPM split — still valid)

---

## What was broken (Brain1 test data, `260108_*` runs)

### Step 4-N — `fslmerge` / TissueReg orientation mismatch
- **Symptom:** `fslmerge` fails on `260108_TissueReg` time series; in-situ `180420` looks rotated vs all PFA timepoints.
- **Root cause:** Reference timepoint (in-situ for Brain1–4) was **`copyfile`d** with native oblique NIfTI header. All other timepoints were **`antsApplyTransforms`**-resampled onto `insitu_to_template/*InverseWarped` grid.
- **Evidence (nibabel):** `180420` affine ≠ all other TPs; `insitu_to_template/*Warped` matches non-reference grid.

### Step 5 — first PFA composite / `wcleaned` risk
- **Symptom:** User reported rotated first-PFA output in `TissueShrinkage`; correlation check on existing run showed first PFA **not** a global outlier (r≈0.994 vs others).
- **Root cause (code):** `compute_spm_longitudinal_shrinkage_to_first_fixation.m` paired `deform_files(def_indx)` with `files_to_deform(def_indx)` by **array index**. `dir()` order ≠ sorted first-PFA-first order. Inverse deformation ran at `def_indx==1` (filesystem order), not necessarily first PFA.
- **Not changed:** Per-timepoint hMRI auto-reorient in `autoalign_maps_before_spm_longitudinal_registration.m` — intentional for manually rotated acquisitions (e.g. `180526`).

### Step 5.5 — already healthy when ANTs Jacobians exist
- Folder: `tmp_preprocessing_folder/260108_ShrinkageToFirstPFA/`
- ANTs JacDet grid matches `tpms_ants_native`; SPM JacDet matches `tpms_spm_resamp`.
- `rVANTs_wTS.mat` / `rVSPM_wTS.mat` produced when upstream data is consistent.

---

## Code changes (this commit)

| File | Change |
|------|--------|
| `prepare_or_apply_ants_template_registration.m` | Removed reference `copyfile`. All TPs use `antsApplyTransforms` with `[ref_inverse, ref_fwd_warp, ref_fwd_affine]`. New `find_reference_forward_transforms` (in-situ: `insitu_to_template`; Brain5: `input0000`). |
| `compute_spm_longitudinal_shrinkage_to_first_fixation.m` | Loop over sorted `files_to_deform`; match `y_*RESAMP` by filename (`resolve_y_deform_for_resamp`); inverse + composite use **first PFA** (index 1), not `dir()` order. |
| `ensure_tpms_for_ants_shrinkage.m`, `ensure_tpms_for_spm_shrinkage.m` | Console logging via `log_step55_segmentation_inputs.m`. |
| `log_step55_segmentation_inputs.m` | New helper for Step 5.5 TPM source printout. |

---

## Re-run order (Linux)

1. **Step 4-N** — `prepare_or_apply_ants_template_registration` apply pass (`N`). Rebuild `BrainX/260108_TissueReg` (or delete affected TP folders first).
2. **Verify Step 4-N:** All `anLR*MTsat*` in TissueReg should share the same affine (in-situ included). `fslmerge` across time should succeed.
3. **Step 5** — autoalign + `compute_spm_longitudinal_shrinkage_to_first_fixation`. Rebuild `LongReg` / `TissueShrinkage` as needed.
4. **Step 5.5** — optional if Jacobians/TPMs cached; delete `ShrinkageToFirstPFA` to force full refresh after Step 4-N.
5. **Step 6** — after TissueReg `tissue_classes` on reference TP grid.

**Windows:** ANTs / SynthSeg not available — inspect inputs/outputs only; run apply on Linux.

---

## Quick verification commands

```bash
# TissueReg grid consistency (Python + nibabel)
python -c "
import glob,os,nibabel as nib,numpy as np
root='Brain1/260108_TissueReg'
for tp in sorted(os.listdir(root)):
    fs=glob.glob(f'{root}/{tp}/anLR*cleaned*MTsat*.nii*')
    if not fs: continue
    a=np.round(nib.load(fs[0]).affine[:3,:3].ravel(),3)
    print(tp, a)
"

# wcleaned vs cohort mean (optional)
# See correlation script in session notes; expect all PFA ~0.99+, in-situ lower if present.
```

---

## Test data copied locally (Brain1)

```
Brain1/tmp_preprocessing_folder/260108_ThresholdMPM
Brain1/tmp_preprocessing_folder/260108_LongReg
Brain1/tmp_preprocessing_folder/260108_ShrinkageToFirstPFA   # Step 5.5 work
Brain1/260108_TissueReg
Brain1/260108_TissueShrinkage                                 # Step 5 SPM outputs
Brain1/tmp_preprocessing_folder/260108_optimizedAntsTemplate  # transforms + insitu_to_template
```

Reference timepoints Brain1: **180420** = in-situ (Step 4-N ref), **180423** = first PFA (Step 5 / 5.5 ref).
