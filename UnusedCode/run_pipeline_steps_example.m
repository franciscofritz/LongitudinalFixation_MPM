% Example script to run preprocessing pipeline steps independently
% This demonstrates how to run individual steps or combinations of steps
%
% Usage:
%   1. For server execution: Modify paths and settings below, then run
%   2. Steps can be run independently or in sequence
%   3. Debug mode can be enabled by: setenv('DEBUG_MODE', '1');

clc; clear; close all;

% Add Code folder to path
addpath(genpath(fullfile(pwd,'Code')));

% ============================================================================
% CONFIGURATION - MODIFY THESE FOR YOUR SERVER
% ============================================================================

% Brain folder path (e.g., 'Brain1', 'Brain2', etc.)
brain_folder_name = 'Brain1';  % CHANGE THIS
brain_path = fullfile(pwd, brain_folder_name);

% Steps to execute (can be any combination or single step)
% Available steps: 0 (denoising), 1 (MPM creation), 2 (apply transformations), 
%                  3 (threshold + synthseg), 4 (ANTs template), 
%                  5 (SPM longitudinal registration), 6 (analysis)
% NOTE: Step 2 should be run after step 1 and before step 3
steps_to_run = [0, 1, 2, 3];  % CHANGE THIS - recommended: [0, 1, 2, 3]

% Analysis date prefix (optional, leave empty for current date)
analysis_date = '';  % e.g., '250515' or '' for current date

% Filter to specific timepoint folders (optional, leave empty for all)
analyse_only = {};  % e.g., {'180423', '180425'} or {} for all

% Synthseg command (if using module system or custom path)
% Examples:
%   'mri_synthseg'  (default, if in PATH)
%   'netapp freesurfer --version=7.4.1 mri_synthseg'  (module system)
synthseg_cmd = 'mri_synthseg';  % CHANGE THIS if needed

% ============================================================================
% PREPARE PARAMETERS
% ============================================================================

params_from_main_code = struct();
params_from_main_code.steps_to_execute = steps_to_run;
params_from_main_code.analysis_date = analysis_date;
params_from_main_code.analyse_only = analyse_only;
params_from_main_code.clean_tmp_dir = 0;  % Set to 1 to clean tmp folder after completion

% For step 6 (analysis) only:
params_from_main_code.tissue_class_analysis_only = 1;
params_from_main_code.sub_space_analysis = 0;

% ============================================================================
% SET SYNTHSEG OPTIONS (for step 3)
% ============================================================================

% This will be passed through build_preprocessing_step_options, but you can also
% set it here if you need custom options:
% To customize synthseg options after params are retrieved:
%   params_struct.synthseg_options.synthseg_cmd = synthseg_cmd;
%   params_struct.synthseg_options.num_threads = 8;
%   params_struct.synthseg_options.dilation_radius = 5;  % For more cerebellum coverage
%   params_struct.synthseg_options.intensity_range_expansion = 0.3;  % For more brainstem

% ============================================================================
% VALIDATION
% ============================================================================

% Check if brain folder exists
if ~exist(brain_path, 'dir')
    error('Brain folder does not exist: %s\nPlease modify brain_folder_name or brain_path', brain_path);
end

% Check if Nii_MPM folder exists (required for all steps)
nii_mpm_path = fullfile(brain_path, 'Nii_MPM');
if ~exist(nii_mpm_path, 'dir')
    error('Nii_MPM folder does not exist: %s\nPlease ensure the brain folder structure is correct', nii_mpm_path);
end

% Check if brain_config.mat exists (required for step 3)
if any(steps_to_run == 3)
    config_path = fullfile(brain_path, 'brain_config.mat');
    if ~exist(config_path, 'file')
        warning('brain_config.mat not found. Creating it now...');
        try
            create_brain_config_file(brain_folder_name);
            fprintf('brain_config.mat created successfully.\n');
        catch ME
            error('Failed to create brain_config.mat: %s\nPlease create it manually or run create_brain_config_file first', ME.message);
        end
    end
end

% ============================================================================
% RUN PIPELINE
% ============================================================================

fprintf('========================================\n');
fprintf('Running preprocessing pipeline\n');
fprintf('========================================\n');
fprintf('Brain: %s\n', brain_folder_name);
fprintf('Steps to execute: %s\n', mat2str(steps_to_run));
fprintf('Analysis date: %s\n', analysis_date);
if ~isempty(analyse_only)
    fprintf('Filtering to timepoints: %s\n', strjoin(analyse_only, ', '));
end
fprintf('Synthseg command: %s\n', synthseg_cmd);
fprintf('========================================\n\n');

try
    % Run the pipeline
    run_longitudinal_preprocessing_pipeline(brain_path, params_from_main_code);
    
    fprintf('\n========================================\n');
    fprintf('Pipeline completed successfully!\n');
    fprintf('========================================\n');
    
catch ME
    fprintf('\n========================================\n');
    fprintf('Pipeline failed with error:\n');
    fprintf('  Message: %s\n', ME.message);
    fprintf('  Identifier: %s\n', ME.identifier);
    fprintf('========================================\n');
    rethrow(ME);
end
