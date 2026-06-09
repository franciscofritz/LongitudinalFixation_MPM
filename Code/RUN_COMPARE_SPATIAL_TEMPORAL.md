# MATLAB Commands to Run compare_spatial_temporal_models.m

## Step-by-Step Commands

```matlab
% ============================================================
% STEP 1: Set up paths and define brain folders
% ============================================================

% Set your base directory (adjust to your actual path)
base_dir = 'D:\LongitudinalFixation_Paper\LongitudinalFixation_MPM';

% Add Code directory to path
addpath(fullfile(base_dir, 'Code'));

% Define brain folders (adjust brain names as needed)
brain_folders = {
    fullfile(base_dir, 'Brain1');
    fullfile(base_dir, 'Brain3');
    fullfile(base_dir, 'Brain5');
    fullfile(base_dir, 'Brain6')
    % Add Brain2 if needed (note: Brain2 may only have in situ and PFA day 0)
};

% Define paths for results and in vivo data
results_folder = fullfile(base_dir, 'Results');
invivo_path = fullfile(base_dir, 'Code', 'InVivo_3T');
registered_data_path = fullfile(base_dir, 'Results', 'InSitu2MNI');

% ============================================================
% STEP 2: Run all correlation functions (with do_plot = false)
% ============================================================

% Initialize correlation_results struct
correlation_results = struct();

% 2a. In vivo vs In situ correlation
fprintf('\n=== Running: In vivo vs In situ ===\n');
correlation_results.invivo_vs_insitu = apply_y_deformations_and_correlate_invivo(...
    brain_folders, invivo_path, registered_data_path, [], false);

% 2b. In situ vs First PFA correlation
fprintf('\n=== Running: In situ vs First PFA ===\n');
correlation_results.insitu_vs_firstPFA = voxelwise_corr_insitu_vs_firstPFA(...
    brain_folders, [], false);

% 2c. First PFA vs Day 30 correlation
fprintf('\n=== Running: First PFA vs Day 30 ===\n');
correlation_results.firstPFA_vs_day30 = voxelwise_corr_PFA_first_vs_day30(...
    brain_folders, [], false);

% 2d. First PFA vs Day 90 correlation
fprintf('\n=== Running: First PFA vs Day 90 ===\n');
correlation_results.firstPFA_vs_day90 = voxelwise_corr_PFA_first_vs_day90(...
    brain_folders, 90, [], false);

% 2e. Last PFA vs PBS correlation
fprintf('\n=== Running: Last PFA vs PBS ===\n');
correlation_results.lastPFA_vs_PBS = voxelwise_corr_lastPFA_vs_PBS(...
    brain_folders, [], false);

% ============================================================
% STEP 3: Run the spatial-temporal comparison
% ============================================================

fprintf('\n=== Running: Spatial-Temporal Model Comparison ===\n');
comparison_results = compare_spatial_temporal_models(...
    brain_folders, ...
    correlation_results, ...
    results_folder, ...
    fullfile(results_folder, 'SpatialTemporalComparison'));

% ============================================================
% STEP 4: (Optional) Save correlation_results for future use
% ============================================================

save(fullfile(results_folder, 'correlation_results_all.mat'), 'correlation_results', '-v7.3');
fprintf('\nSaved correlation_results to: %s\n', ...
    fullfile(results_folder, 'correlation_results_all.mat'));

% ============================================================
% DONE! Figures should be saved in:
% Results/SpatialTemporalComparison/
% ============================================================
```

## Notes:

1. **Brain Folders**: Adjust the `brain_folders` cell array to match your actual brain folder names and paths.

2. **Brain2**: If Brain2 only has in situ and PFA day 0 data, it will only appear in the `insitu_vs_firstPFA` comparison. The code handles missing data gracefully.

3. **do_plot = false**: All correlation functions are called with `do_plot = false` to skip figure generation (since we only need the correlation statistics). If you want to see the correlation plots, set `do_plot = true` for individual functions.

4. **voxelwise_corr_PFA_first_vs_day30**: This is a wrapper function that may not have a `do_plot` parameter. If it errors, check its signature and adjust accordingly.

5. **Output Location**: Figures will be saved in `Results/SpatialTemporalComparison/` with names:
   - `yymmdd_SpatialTemporalComparison_AllBrains.svg`
   - `yymmdd_SpatialTemporalComparison_PerBrain.svg`

6. **Error Handling**: If any correlation function fails for a specific brain, the comparison function will skip that brain for that comparison but continue with others.

