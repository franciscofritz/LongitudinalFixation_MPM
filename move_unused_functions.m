% Script to move unused functions to FunctionsToRemove folder
% Run this from the project root directory

unused_functions = {
    'Code/Complete_DataAnalysis_perBrain.m'
    'Code/Thresholding_and_BiasCorrecting.m'
    'Code/FittingModels_LongRelaxometry.m'
    'Code/FittingModels_LongRelaxometry_LOOCV.m'
    'Code/FittingModels_LongRelaxometry_LOOCVafterModelSelection.m'
    'Code/get_figure_BIC_comparison.m'
    'Code/get_figure_BIC_comparison_wLOOCV.m'
    'Code/get_figure_BIC_comparison_onlyFittedModel.m'
    'Code/get_figure_temporal_fixation.m'
    'Code/get_figure_tissue_stage_comparison_4points_curve_PBS.m'
    'Code/get_figure_tissue_stage_comparison_4points_PBS.m'
    'Code/get_figure_tissue_stage_comparison_5points_curve_without_Na_PBS.m'
    'Code/get_figure_tissue_stage_comparison_5points_PBS.m'
    'Code/get_figure_WM_pipeline_full.m'
    'Code/get_nRMSE_fit_per_brain.m'
    'Code/apply_transform_to_MPM.m'
    'Code/apply_manual_alignment_for_ANTs_nonReg.m'
    'Code/apply_manual_alignment_for_segment_and_AbCorrected.m'
    'Code/estimate_and_apply_coregistration.m'
    'Code/run_ants_nonLinearRegistration.m'
    'Code/get_TPM_after_antsNonLinRegTemplate.m'
    'Code/get_inverseWarped_tpms.m'
    'Code/get_common_tissueClasses.m'
    'Code/get_volume_change.m'
    'Code/correlation_shrinkage_MPM.m'
    'Code/get_timescales_and_gradient_figure1.m'
    'Code/get_jacobians_optAnts.m'
    'Code/get_figure_ranking_wLOOCV.m'
    'Code/get_figure_nRMSE_tau_LOOCV.m'
    'Code/RenameNiiFiles_Brain6_200303_to_200304_ve.m'
    'Code/RenameNiiFiles.m'
    'Code/CorrectXIndicesFixative.m'
    'Code/StandardDeviationParams_lsqnonlin.m'
    'Code/reload_volume.m'
    'Code/saveNii_from_analysis.m'
    'Code/visualize_temporal_MPMs.m'
    % .asv backup files
    'Code/LongitudinalRegistration_Analysis_Pipeline.asv'
    'Code/get_segmentation_for_ANTsTemplate.asv'
    'Code/get_spatial_figure_tissue_comparison.asv'
    'Code/get_microstructure_from_pipeline.asv'
    'Code/Thresholding_and_BiasCorrecting.asv'
    'Code/apply_transform.asv'
};

target_folder = 'Code/FunctionsToRemove';

% Create target folder if it doesn't exist
if ~exist(target_folder, 'dir')
    mkdir(target_folder);
end

fprintf('Moving %d unused functions to %s...\n', length(unused_functions), target_folder);

moved = 0;
not_found = 0;

for i = 1:length(unused_functions)
    source_file = unused_functions{i};
    [~, filename, ext] = fileparts(source_file);
    
    if exist(source_file, 'file')
        target_file = fullfile(target_folder, [filename ext]);
        
        % Handle conflicts
        if exist(target_file, 'file')
            fprintf('  Warning: %s already exists in target, skipping\n', [filename ext]);
            continue;
        end
        
        % Move file
        try
            movefile(source_file, target_file);
            fprintf('  Moved: %s\n', filename);
            moved = moved + 1;
        catch ME
            fprintf('  Error moving %s: %s\n', filename, ME.message);
        end
    else
        fprintf('  Not found: %s\n', source_file);
        not_found = not_found + 1;
    end
end

fprintf('\nDone! Moved %d files, %d not found.\n', moved, not_found);

