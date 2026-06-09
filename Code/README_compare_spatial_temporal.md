# Spatial-Temporal Model Comparison

This function compares spatial correlation slopes (from voxelwise correlation analyses) with temporal median ratios (from TableSummaryMPMs) and temporal model predictions (from Fitted_Params) to assess agreement between different analysis approaches.

## Usage

```matlab
% Define brain folders
brain_folders = {
    fullfile(pwd, 'Brain1'),
    fullfile(pwd, 'Brain3'),
    fullfile(pwd, 'Brain5'),
    fullfile(pwd, 'Brain6')
};

% Load or prepare correlation results
% The correlation_results struct should have the following structure:
correlation_results = struct();

% For each comparison (e.g., insitu_vs_firstPFA):
correlation_results.insitu_vs_firstPFA = struct();
correlation_results.insitu_vs_firstPFA.per_brain = struct();

% Per-brain results should have tissue-class-specific slopes:
for b = 1:num_brains
    correlation_results.insitu_vs_firstPFA.per_brain(b).name = 'Brain1';  % etc.
    correlation_results.insitu_vs_firstPFA.per_brain(b).R1.dGM.slope = 1.411;
    correlation_results.insitu_vs_firstPFA.per_brain(b).R1.cGM.slope = 1.385;
    correlation_results.insitu_vs_firstPFA.per_brain(b).R1.WM.slope = 1.398;
    % Similar for R2s and MTsat
end

% Or if tissue-class-specific slopes are not available, whole-brain slopes:
correlation_results.insitu_vs_firstPFA.per_brain(b).R1.slope = 1.395;  % whole-brain

% Run comparison
results_folder = fullfile(pwd, 'Results');
output_dir = fullfile(pwd, 'Results', 'SpatialTemporalComparison');

comparison_results = compare_spatial_temporal_models(...
    brain_folders, correlation_results, results_folder, output_dir);
```

## Required Correlation Results Structure

The `correlation_results` struct should contain fields for each comparison:

- `invivo_vs_insitu`
- `insitu_vs_firstPFA`
- `firstPFA_vs_day30` (optional)
- `firstPFA_vs_day90` (optional)
- `lastPFA_vs_PBS`

Each comparison should have:
- `per_brain`: array of structs, one per brain
  - Each brain struct should have:
    - `name`: brain name (e.g., 'Brain1')
    - `R1`, `R2s`, `MTsat`: structs with either:
      - Tissue-class-specific: `.dGM.slope`, `.cGM.slope`, `.WM.slope`
      - Or whole-brain: `.slope`

## Output

The function creates two figures:

1. **Figure 1** (`*_SpatialTemporalComparison_AllBrains.svg`):
   - 1×3 layout (one subplot per tissue class: dGM, cGM, WM)
   - X-axis: different comparisons
   - Y-axis: % difference
   - Three markers per comparison (R₁, R₂*, MTsat) showing mean ± SD across all brains
   - For fixation comparisons (day 30, day 90), also shows model comparison (hollow markers)
   - Uses BuGn color scheme from ColorBrewer

2. **Figure 2** (`*_SpatialTemporalComparison_PerBrain.svg`):
   - 3×3 layout (rows: R₁, R₂*, MTsat; columns: dGM, cGM, WM)
   - X-axis: different comparisons
   - Y-axis: % difference
   - Per-brain differences shown with different colors
   - Uses Dark2 color scheme from ColorBrewer (different from Figure 1)

## Data Requirements

1. **TableSummaryMPMs files**: 
   - Location: `BrainX/250515_Analysis/*_TableSummaryMPMs_UPDATED_wTS.mat`
   - Should contain `TableTissue` with columns: `Brain_Name`, `MPM-Contrast`, `ROI`, `Time`, `Fixative`, `Median_Region`

2. **Fitted_Params file**:
   - Location: `Results/*_Fitted_Params.mat`
   - Should contain `Fitted_Params.FittedModels_functions_Sorted`
   - Structure: 4×3 cell array (rows: R1, R2s, MTsat, A; columns: dGM, cGM, WM)
   - Each cell contains a function handle: `@(t) f(t)` where t is time in days

## Notes

- The function automatically finds the latest TableSummaryMPMs and Fitted_Params files based on date
- Tissue-class-specific slopes are preferred, but whole-brain slopes can be used as fallback
- For fixation comparisons (day 30, day 90), the function also compares spatial slopes with temporal model predictions
- Some brains (e.g., Brain2) may only have data for certain comparisons (e.g., in situ and PFA day 0)

