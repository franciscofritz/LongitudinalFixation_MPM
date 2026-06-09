% ============================================================
% QUICK RUN: compare_spatial_temporal_models.m
% ============================================================
% Copy and paste these commands into MATLAB

% 1. Set up paths
base_dir = 'D:\LongitudinalFixation_Paper\LongitudinalFixation_MPM';
addpath(fullfile(base_dir, 'Code'));

% 2. Define brain folders (adjust as needed)
brain_folders = {
    fullfile(base_dir, 'Brain1');
    fullfile(base_dir, 'Brain3');
    fullfile(base_dir, 'Brain5');
    fullfile(base_dir, 'Brain6')
};

% 3. Define paths
results_folder = fullfile(base_dir, 'Results');
invivo_path = fullfile(base_dir, 'Code', 'InVivo_3T');
registered_data_path = fullfile(base_dir, 'Results', 'InSitu2MNI');

% 4. Run all correlation functions (no plots)
correlation_results = struct();
correlation_results.invivo_vs_insitu = apply_y_deformations_and_correlate_invivo(brain_folders, invivo_path, registered_data_path, [], false);
correlation_results.insitu_vs_firstPFA = voxelwise_corr_insitu_vs_firstPFA(brain_folders, [], false);
correlation_results.firstPFA_vs_day30 = voxelwise_corr_PFA_first_vs_day30(brain_folders, [], false);
correlation_results.firstPFA_vs_day90 = voxelwise_corr_PFA_first_vs_day90(brain_folders, 90, [], false);
correlation_results.lastPFA_vs_PBS = voxelwise_corr_lastPFA_vs_PBS(brain_folders, [], false);

% 5. Run comparison
comparison_results = compare_spatial_temporal_models(brain_folders, correlation_results, results_folder, fullfile(results_folder, 'SpatialTemporalComparison'));

% 6. (Optional) Save results
save(fullfile(results_folder, 'correlation_results_all.mat'), 'correlation_results', '-v7.3');

