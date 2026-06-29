# Handoff: Step 5.5 shrinkage TPM split & Step 6 reference tissue_classes

**Branch:** `refactored`  
**Audience:** Another machine / Cursor session continuing preprocessing or debugging  
**Scope:** Changes under `Code/` for tissue shrinkage (Step 5.5) and analysis TPMs (Step 6)

---

## Why this change

Step 5.5 previously used **one** `tissue_classes` folder for both SPM and ANTs relative-volume (rV) estimation. That mixed incompatible grids:

| Method | Jacobian space | Correct TPM grid |
|--------|----------------|------------------|
| **ANTs rV** | Native first-PFA MTsat (`JacDet -R` from optimizedAntsTemplate) | `cleaned_masked_th_tr_*MTsat` (ThresholdMPM / first PFA) |
| **SPM rV** | LongReg RESAMP (1.5 mm) | `r*MTsat*RESAMP` from autoalign (Step 5) |

Step 6 analysis TPMs are a **third** role: native **reference longitudinal** grid in TissueReg (in-situ if present, else first PFA / Brain5 first fixation).

`get_TissueShrinkage.m` no longer identity-reslices Jacobians onto the wrong TPM grid; it **errors** on grid mismatch.

---

## Spatial model (three TPM locations)

```
ThresholdMPM (native per TP, th_tr after Step 3)
        │
        ├─ Step 4-N ──► TissueReg/{ref_tp}/anLR_*  (all TPs warped to ref native grid)
        │                    └── tissue_classes/     ◄── Step 6 ONLY
        │
        ├─ Step 5.5 ANTs ──► ShrinkageToFirstPFA/tpms_ants_native/
        │
        └─ Step 5 autoalign ──► LongReg/.../RESAMP/r*MTsat*RESAMP
                                    └── ShrinkageToFirstPFA/tpms_spm_resamp/
```

**Reference timepoint rules**

- **Step 6 `ref_tp`:** in-situ folder if in `brain_config`; else first PFA (Brain5: first timepoint is PFA).
- **Step 5.5 ANTs / SPM shrinkage:** first PFA (in-situ excluded from shrinkage tables via `resolve_shrinkage_timepoints`).

When in-situ exists, Step 6 TPM grid ≠ Step 5.5 ANTs TPM grid — by design.

---

## New files

| File | Role |
|------|------|
| `resolve_tissue_reg_reference_timepoint.m` | In-situ or first PFA for TissueReg / Step 6 |
| `resolve_native_first_pfa_mtsat.m` | Native first-PFA MTsat for ANTs Jacobians / ANTs TPMs |
| `resolve_anlr_mtsat_in_tissue_reg.m` | Native `anLR_*MTsat` in `TissueReg/{ref_tp}/` |
| `resolve_spm_resamp_reference_mtsat.m` | `r*MTsat*RESAMP` under LongReg |
| `ensure_tpms_for_ants_shrinkage.m` | Build/cache `tpms_ants_native` |
| `ensure_tpms_for_spm_shrinkage.m` | Build/cache `tpms_spm_resamp` |
| `ensure_step6_reference_tissue_classes.m` | Create-if-missing Step 6 TPMs |
| `build_shrinkage_zero_rows.m` | All-zero rV when a method was not run |
| `run_spm_mtsat_shrinkage_tpms.m` | Shared SPM single-channel seg fallback |
| `first_matching_path.m` | Shared glob helper |
| `JobFolder/batch_seg_mtsat_shrinkage_job.m` | SPM job for MTsat-only segmentation |
| `build_shrinkage_zero_rows.m`, `build_shrinkage_transform_chain_to_first_pfa.m`, `build_shrinkage_ants_apply_chain.m`, `build_ants_apply_cmd.m`, `nifti_volumes_share_grid.m` | ANTs shrinkage / grid utilities (earlier session) |

**Removed:** `ensure_first_pfa_tpms_for_shrinkage.m` (do not restore).

---

## Modified behavior

### `get_shrinkage_work_paths.m`

- `tpms_ants_native` — ANTs shrinkage TPM cache  
- `tpms_spm_resamp` — SPM shrinkage TPM cache  
- `tpms_first_pfa` — legacy alias → `tpms_ants_native`

### `compute_tissue_shrinkage_step.m`

- Resolves **two** TPM folders; passes each to `get_TissueShrinkage` with matching Jacobians.
- Reads `params.steps_to_execute` from pipeline.
- **Skipped steps:** Step 4 not in run → all-zero `rV_ANTs`; Step 5 not in run → all-zero `rV_SPM`.
- **5.5-only rerun** (`steps_to_execute = 5.5`): uses existing Jacobians on disk if present.
- Correlation figure only when **both** methods computed (not zero-filled).
- Removed forced `rV = 1` on first-PFA row.

### `prepare_or_apply_ants_template_registration.m`

- `tissue_classes` written under **`ref_folder`** (in-situ when `insitu_to_template` exists), not first fixation only.
- `build_tpms_from_synthseg_seg(..., reference_image_path)` resamples to native `anLR_*MTsat` in that folder.

### `summarize_tissuewise_mpm_metrics_in_template_space.m`

- Requires `params.reference_tissue_classes_folder` (set by pipeline after `ensure_step6_reference_tissue_classes`).

### `run_longitudinal_preprocessing_pipeline.m`

- Step 6: calls `ensure_step6_reference_tissue_classes` before analysis.
- Step 5.5: passes `steps_to_execute`; validation relaxed when Step 4/5 not in run.
- Step 6 validation: checks `TissueReg/{ref_tp}/` exists.

### ANTs composite Jacobian (unchanged intent, documented in log)

`ComposeMultiTransform` order after `-R` = first-PFA native MTsat:

1. TP warp  
2. TP affine  
3. PFA inverse warp  
4. `-i` PFA affine  

See `Brain*/tmp_preprocessing_folder/*_ShrinkageToFirstPFA/ants_transform_chains.log`.

---

## TPM build priority

### ANTs (`ensure_tpms_for_ants_shrinkage`)

1. Cached `tpms_ants_native`  
2. B1: `ThresholdMPM/{first_pfa}/synthseg_seg` → resample to native first-PFA MTsat  
3. B2: SPM on native `cleaned_masked_th_tr_*MTsat`  
4. **Does not** use `TissueReg/.../tissue_classes`

### SPM (`ensure_tpms_for_spm_shrinkage`)

1. Cached `tpms_spm_resamp`  
2. Autoalign `c1–c3` under `LongReg/{first_pfa}` → resample to `r*MTsat*RESAMP` if needed  
3. B2: SPM on `r*MTsat*RESAMP`

### Step 6 (`ensure_step6_reference_tissue_classes`)

1. Existing `TissueReg/{ref_tp}/tissue_classes`  
2. B1: ThresholdMPM SynthSeg → resample to native `anLR_*MTsat` in TissueReg  
3. B2: SPM on native `anLR_*MTsat` in TissueReg

---

## Re-run / migration (existing brains)

After pulling this branch on another machine:

1. **MATLAB path:** add repo `Code/` (as usual).
2. **Dependencies:** SPM12, ANTs, hMRI, SynthSeg (Step 3), `batch_seg_mtsat_shrinkage_job.m` in `Code/JobFolder/`.
3. **Recommended rerun (e.g. Brain1):** Steps **4-N (apply)** → **5** → **5.5** → **6**.
4. **Delete stale caches** if rV overlays still look wrong:
   - `tmp_preprocessing_folder/*_ShrinkageToFirstPFA/tpms_first_pfa/` (old name)
   - Regenerate into `tpms_ants_native/` and `tpms_spm_resamp/`
5. **Step 6 tissue_classes:** if old files lived under **first PFA** but reference is **in-situ**, delete wrong `tissue_classes` and re-run Step 4-N apply or Step 6 (creates under correct `ref_tp`).
6. **Verify:** no `get_TissueShrinkage:GridMismatch` warnings; JacDet time series stable on native anatomy; `ants_transform_chains.log` compose order as above.

---

## Pipeline validation summary

| Step in run | Requirement |
|-------------|-------------|
| 4 + 5.5 | TissueReg folder + ANTs composite Jacobians |
| 5 + 5.5 | LongReg / RESAMP for SPM TPMs; SPM Jacobians for non-zero rV_SPM |
| 5.5 only | Existing Jacobians on disk; else zeros for missing method |
| 6 | Latest `*_TissueReg`; `TissueReg/{ref_tp}/` must exist |

---

## Cursor / agent context

- Design discussion and code review: agent transcript `b73e6103-f235-40d1-bcab-0f9484b4d55a` (tissue shrinkage TPM split).
- Related workspace rule: `.cursor/rules/scientific-writing-defaults.mdc` (manuscript work only).
- **Brain5:** no in-situ; first timepoint = first PFA; autoalign segmentation index `indx_folder == 1` (vs `== 2` when in-situ exists).

---

## Quick file lookup

```
run_longitudinal_preprocessing_pipeline.m   # validation, Step 5.5/6 wiring
compute_tissue_shrinkage_step.m             # Step 5.5 orchestration
ensure_tpms_for_ants_shrinkage.m
ensure_tpms_for_spm_shrinkage.m
ensure_step6_reference_tissue_classes.m
get_TissueShrinkage.m                       # strict grid match
get_shrinkage_work_paths.m                  # cache folder names
```
