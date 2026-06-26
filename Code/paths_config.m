function paths = paths_config()
%PATHS_CONFIG Get all path configurations for the pipeline
%
%   PATHS = paths_config()
%
%   Returns a structure with all paths needed by the pipeline:
%       paths.spm_path - SPM12 installation path
%       paths.hmri_config - hMRI config file path
%       paths.hmri_b1_config - hMRI B1 config file path
%       paths.spm_tpm - SPM TPM.nii path
%       paths.project_root - Project root directory
%       paths.code_folder - Code folder path
%       paths.job_folder - JobFolder path
%       paths.atlas_folder - Atlases folder path
%       paths.ants_script - ANTS registration script path
%       paths.spm_canonical - SPM canonical images folder
%       paths.tpm_exvivo_folder - Ex-vivo TPM priors folder (Code/TPM_ExVivo)
%       paths.spm_avg152_template - SPM avg152T1.nii canonical template path
%
%   This function uses check_spm_hmri_installation() to get SPM paths
%   and builds all other paths relative to the script location.

    % Get current script location (this file)
    current_file = mfilename('fullpath');
    [code_folder, ~, ~] = fileparts(current_file);
    
    % Project root is parent of Code folder
    paths.project_root = fileparts(code_folder);
    
    % Project paths (relative to project root)
    paths.code_folder = code_folder;
    paths.job_folder = fullfile(code_folder, 'JobFolder');
    paths.atlas_folder = fullfile(code_folder, 'Atlases');
    paths.ants_script = fullfile(code_folder, 'antsRegistrationSyN.sh');
    
    % Check SPM and hMRI installation
    % Use silent mode (false) to suppress output on subsequent calls
    % First call should be made explicitly with verbose=true at pipeline start
    [spm_path, hmri_config, hmri_b1_config, spm_tpm] = ...
        check_spm_hmri_installation(false);
    
    paths.spm_path = spm_path;
    paths.hmri_config = hmri_config;
    paths.hmri_b1_config = hmri_b1_config;
    paths.spm_tpm = spm_tpm;
    paths.spm_canonical = fullfile(spm_path, 'canonical');
    paths.tpm_exvivo_folder = fullfile(code_folder, 'TPM_ExVivo');
    paths.spm_avg152_template = fullfile(paths.spm_canonical, 'avg152T1.nii');
    
    % Verify critical paths exist
    if ~exist(paths.job_folder, 'dir')
        warning('JobFolder not found at: %s', paths.job_folder);
    end
    
    if ~exist(paths.tpm_exvivo_folder, 'dir')
        warning(['Ex-vivo TPM folder not found at: %s. ', ...
            'Steps using ex-vivo segmentation priors will fail until it is present.'], ...
            paths.tpm_exvivo_folder);
    end
    
    if ~exist(paths.ants_script, 'file') && exist([paths.ants_script '.sh'], 'file')
        paths.ants_script = [paths.ants_script '.sh'];
    end
    
end

