# Refactoring Summary

## Completed
- Renamed the preprocessing entry point to `run_longitudinal_preprocessing_pipeline`.
- Renamed the analysis/figure entry point to `run_tissue_stage_analysis_and_figures`.
- Centralized preprocessing step options in `build_preprocessing_step_options`.
- Moved unused MATLAB code out of `Code/` into `UnusedCode/`.
- Added consistent region-stat selection through `get_region_value_column`.

## Main Design Choices
- Prefer explicit pipeline option structs over scattered script variables.
- Keep hard renames only; no backward-compatibility wrappers for old MATLAB names.
- Keep code paths tied to repository-local helpers and `paths_config`.

## Still Worth Testing
- One full preprocessing pass on a small brain/timepoint subset.
- One full analysis/figure pass with `params.stats = 'Median'` and, if needed, `params.stats = 'Mean'`.