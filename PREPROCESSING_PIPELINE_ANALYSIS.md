# Preprocessing Pipeline Analysis

This note records the main cleanup conclusions for the preprocessing pipeline.

## Current Focus
- Entry point: `Code/run_longitudinal_preprocessing_pipeline.m`.
- Path handling is centralized through `Code/paths_config.m` and SPM/hMRI detection helpers.
- Brain metadata is expected in each brain folder through `brain_config.mat`.
- Active preprocessing steps are configured in `Code/build_preprocessing_step_options.m`.

## Key Risks
- External tools must be available: MATLAB, SPM12, hMRI toolbox, FreeSurfer SynthSeg, ANTs/FSL as needed.
- Brain folders must contain the expected `Nii_MPM` timepoint structure.
- Generated result folders should remain out of source control.

## Active Cleanup Decisions
- Unused MATLAB functions were moved out of `Code/` into `UnusedCode/`.
- Root docs are intentionally concise; use code comments and function names as the primary reference.
- Keep generated data out of commits.

## Validation Checklist
- Run `paths_config()`.
- Verify `brain_config.mat` exists for each brain folder.
- Run the intended pipeline step on one brain before batch processing.