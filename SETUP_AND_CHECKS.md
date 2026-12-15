# Setup and checks (GitHub clone)

Code-only repository for longitudinal fixation MPM analysis. **Brain volumes and analysis tables are not in GitHub.**

## Requirements

- MATLAB R2020b+ (tested with R2025b locally; powerslave uses `/usr/local/bin/matlab`)
- SPM12 + hMRI toolbox on the MATLAB path
- ANTs / related shell helpers as used by the preprocessing pipeline
- Brain folders with `brain_config.mat`, `*_TissueReg`, `*_Analysis` (e.g. `260108_Analysis`), and preprocessing caches where Revision figures need them

## Entry points

| Goal | How |
|------|-----|
| Full preprocess + figures | [`MainCode_PreProcessing_Analysis_and_Figures.m`](MainCode_PreProcessing_Analysis_and_Figures.m) |
| Tissue-stage analysis / LOOCV | `Code/run_tissue_stage_analysis_and_figures.m` (via MainCode) |
| Last PFA vs PBS voxel boxes | `Revision/lastPFA_PBS_violins/run_lastPFA_PBS_voxel_violins.m` |
| PMI vs MPM (first PFA / in situ) | `Revision/pmi_vs_mpm/run_first_pfa_figure_batch.m` or call the `get_figure_*.m` functions |
| Bubble-masking QC | `Revision/report_bubble_masking_qc_from_cache.m`, `Revision/report_bubble_masking_effect_from_cache.m` |
| Temperature assessment | `Revision/temperature_assesment/get_figure_MD_ADC_temperature_assessment.m` |

## Checklist after `git pull`

1. `addpath(genpath('Code'))` and ensure SPM/hMRI resolve (`paths_config` / installation checks).
2. Point data at your brain root (repo root on powerslave data tree, or `params.data_root` for standalone Revision scripts, e.g. `G:\LongitudinalDeformations_HHBrains`).
3. Confirm analysis folder name (`260108_Analysis` by default in MainCode).
4. Review `analysis_options.only_pfa_modeling` in MainCode (`true` = fixation LOOCV/plots use PFA only, no in situ).
5. Do **not** commit `Results/`, `*.avi`, voxel `*.mat` caches, or manuscript binaries.
6. For last-PFA/PBS boxes: first extract builds a cache; set `force_reextract=false` for fast replot.
7. On powerslave (`/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains`): keep **Brain\*** data; sync **Code/** and Revision **scripts** from branch `refactored` after each pull (that tree is not a git repo by default).

## Powerslave sync (after updating GitHub)

```bash
# From a clone of refactored, or rsync from your Windows working copy:
# Backup first, then overwrite Code + script folders only — never delete Brain*.
```

MATLAB smoke check:

```bash
cd /projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains
matlab -nodesktop -nosplash -batch "addpath(genpath('Code')); addpath(genpath('Revision')); assert(exist('run_tissue_stage_analysis_and_figures','file')==2); assert(exist('get_figure_lastPFA_PBS_voxel_violins','file')==2); assert(exist('get_figure_pmi_vs_mpm_first_pfa','file')==2); disp('DRY_RUN_OK');"
```

## Out of scope in this repo

- Raw NIfTI / TissueReg volumes  
- Large figure caches and videos  
- Manuscript Word/PDF drafts under `Revision/`
