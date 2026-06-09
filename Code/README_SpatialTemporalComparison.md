# Spatial-Temporal Comparison Analysis

This analysis compares tissue-class-specific spatial correlation slopes with temporal mean ratios from Figure 1 (TableSummaryMPMs) and Figure 2 (Fitted_Params).

## Overview

The analysis quantifies the relationship between:
- **Spatial analysis**: Voxel-wise correlation slopes (from Figure 5)
- **Temporal analysis**: Mean value ratios (from Figures 1 and 2)

This comparison reveals:
- When spatial and temporal analyses agree (uniform changes)
- When they disagree (spatial heterogeneity)

## Files

1. **`compare_spatial_slopes_with_temporal_ratios.m`**: Main function that performs the comparison
2. **`extract_tissue_class_slopes_from_correlations.m`**: Helper to extract tissue-class-specific slopes
3. **`run_spatial_temporal_comparison.m`**: Example script showing how to run the analysis

## Usage

### Basic Usage

```matlab
% Define paths
brain_folders = {
    fullfile(pwd, 'Brain1'),
    fullfile(pwd, 'Brain3'),
    fullfile(pwd, 'Brain5'),
    fullfile(pwd, 'Brain6')
};
results_folder = fullfile(pwd, 'Results');
invivo_path = fullfile(pwd, 'InVivoData');
output_dir = fullfile(pwd, 'Results', 'SpatialTemporalComparison');

% Prepare correlation results (see below for structure)
correlation_results = struct();
% ... populate correlation_results ...

% Run comparison
comparison_results = compare_spatial_slopes_with_temporal_ratios(...
    brain_folders, correlation_results, results_folder, invivo_path, output_dir);
```

### Correlation Results Structure

The `correlation_results` struct should have the following structure:

```matlab
correlation_results.invivo_vs_insitu.R1.dGM.slope = 1.021;
correlation_results.invivo_vs_insitu.R1.cGM.slope = 0.998;
correlation_results.invivo_vs_insitu.R1.WM.slope = 1.045;
% ... similar for R2s and MTsat ...

correlation_results.insitu_vs_firstPFA.R1.dGM.slope = 1.411;
% ... etc for all comparisons ...
```

### Required Comparisons

The function expects correlation results for these comparisons:
1. `invivo_vs_insitu`: In vivo vs In situ
2. `insitu_vs_firstPFA`: In situ vs First PFA (day 0)
3. `firstPFA_vs_day30`: First PFA vs Day 30
4. `firstPFA_vs_day90`: First PFA vs Day 90
5. `lastPFA_vs_PBS`: Last PFA vs PBS

### Computing Tissue-Class-Specific Slopes

If your correlation functions don't output tissue-class-specific slopes, you can compute them by modifying the correlation functions to include:

```matlab
% In your correlation function, after computing whole-brain correlation:
% Compute tissue-class-specific correlations
for t = 1:3  % dGM, cGM, WM
    tissue_mask = all_masks_c{t};  % Your tissue masks
    x_tissue = x_all(tissue_mask);
    y_tissue = y_all(tissue_mask);
    
    stats_tissue = local_fit_and_stats(x_tissue, y_tissue);
    corr_results.R1.(tissue_classes{t}) = stats_tissue;
end
```

## Output

The function creates two figures:

1. **Figure 1**: Differences using TableSummaryMPMs means
   - Shows: `(spatial_slope - mean_ratio_table) / mean_ratio_table × 100%`
   - One subplot per tissue class (dGM, cGM, WM)
   - Grouped bars for each comparison and contrast

2. **Figure 2**: Differences using Fitted_Params model predictions
   - Shows: `(spatial_slope - model_ratio) / model_ratio × 100%`
   - Only for firstPFA vs day30 and firstPFA vs day90
   - One subplot per tissue class

### Interpretation

- **<10% difference**: Good agreement (uniform spatial changes)
- **10-30% difference**: Moderate heterogeneity
- **≥30% difference**: Substantial spatial heterogeneity

## Data Requirements

### TableSummaryMPMs_UPDATED_wTS.mat
- Location: `BrainFolder/250515_Analysis/`
- Should contain: `TableTissue` with columns:
  - `MPM-Contrast`: 'R_1', 'R_2*', 'MTsat'
  - `ROI`: 'dGM', 'cGM', 'WM'
  - `Time`: Time in days
  - `Fixative`: 'In-Situ', 'PFA', 'PBS'
  - `Mean_Region`: Mean values per region

### Fitted_Params.mat
- Location: `Results/`
- Should contain: `Fitted_Params.FittedModels_Functions_Sorted`
  - 4×3 cell array (rows: R1, R2s, MTsat, A; columns: dGM, cGM, WM)
  - Each cell contains a function handle: `@(t) f(t)`

### Mean_Sd_CohortInVivo_Table.mat
- Location: `invivo_path/`
- Should contain: `CohortInVivo_Table` with in vivo reference means

## Troubleshooting

### Missing Tissue-Class-Specific Slopes

If your correlation functions don't output tissue-class-specific slopes, you have two options:

1. **Modify correlation functions** to compute them (recommended)
2. **Use whole-brain slopes** as a fallback (less ideal, but functional)

### Missing Timepoints

If certain timepoints are missing from TableSummaryMPMs:
- The function will skip those comparisons
- Warnings will be displayed
- NaN values will be used in the results

### Model Predictions

If Fitted_Params.mat is not found:
- Figure 2 will not be created
- Only Figure 1 (TableSummaryMPMs comparison) will be generated

## Example Output Structure

```matlab
comparison_results.spatial_slopes.invivo_vs_insitu.R1.dGM = 1.021;
comparison_results.mean_ratios_table.invivo_vs_insitu.R1.dGM = 0.998;
comparison_results.differences_table.invivo_vs_insitu.R1.dGM = 2.3;  % percentage
```

## Notes

- The function uses a threshold of 0.8 for tissue class masks (adjustable in code)
- Timepoint selection follows the same logic as the correlation functions
- Model predictions are only used for firstPFA vs day30 and day90 comparisons
- In vivo vs in situ uses the in vivo reference table, not TableSummaryMPMs

