function [spm_path, hmri_config_path, hmri_b1_config_path, spm_tpm_path] = check_spm_hmri_installation(verbose)
%CHECK_SPM_HMRI_INSTALLATION Check if SPM12 and hMRI toolbox are installed
%
%   [SPM_PATH, HMRI_CONFIG_PATH, HMRI_B1_CONFIG_PATH, SPM_TPM_PATH] = ...
%       check_spm_hmri_installation(VERBOSE)
%
%   Inputs:
%       VERBOSE - Optional boolean. If true (default), prints verification messages.
%                 If false, suppresses output (useful for subsequent calls).
%
%   Outputs:
%       SPM_PATH - Full path to SPM12 installation
%       HMRI_CONFIG_PATH - Full path to hmri_local_exvivo_defaults.m
%       HMRI_B1_CONFIG_PATH - Full path to hmri_b1_local_exvivo_defaults.m
%       SPM_TPM_PATH - Full path to SPM TPM.nii file
%
%   This function checks for SPM12 installation by:
%   1. Checking if SPM is in MATLAB path (which('spm'))
%   2. Checking environment variable SPM_PATH
%   3. Searching common installation locations
%
%   Then checks for hMRI toolbox in SPM/toolbox/hMRI-toolbox/
%
%   Results are cached after first call to avoid redundant checks.

    % Persistent cache to avoid re-checking on subsequent calls
    persistent cached_spm_path cached_hmri_config_path cached_hmri_b1_config_path cached_spm_tpm_path
    
    % Default to verbose if not specified
    if nargin < 1
        verbose = true;
    end
    
    % If we have cached results, use them
    if ~isempty(cached_spm_path)
        spm_path = cached_spm_path;
        hmri_config_path = cached_hmri_config_path;
        hmri_b1_config_path = cached_hmri_b1_config_path;
        spm_tpm_path = cached_spm_tpm_path;
        
        % If verbose and cached, just print summary
        if verbose
            fprintf('SPM12 found in MATLAB path: %s\n', spm_path);
            fprintf('hMRI toolbox found at: %s\n', fullfile(spm_path, 'toolbox', 'hMRI-toolbox'));
            fprintf('SPM TPM found at: %s\n', spm_tpm_path);
            fprintf('All required tools found successfully! (using cached results)\n');
        end
        return;
    end

    % Check if SPM is already in path
    spm_exe = which('spm');
    if ~isempty(spm_exe)
        [spm_path, ~, ~] = fileparts(spm_exe);
        % Verify it's SPM12
        if exist(fullfile(spm_path, 'spm.m'), 'file')
            if verbose
                fprintf('SPM12 found in MATLAB path: %s\n', spm_path);
            end
        else
            spm_path = [];
        end
    else
        spm_path = [];
    end
    
    % If not in path, check environment variable
    if isempty(spm_path)
        env_spm = getenv('SPM_PATH');
        if ~isempty(env_spm) && exist(env_spm, 'dir')
            if exist(fullfile(env_spm, 'spm.m'), 'file')
                spm_path = env_spm;
                if verbose
                    fprintf('SPM12 found via SPM_PATH environment variable: %s\n', spm_path);
                end
                % Add to path if not already there
                if isempty(which('spm'))
                    addpath(spm_path);
                    if verbose
                        fprintf('Added SPM12 to MATLAB path\n');
                    end
                end
            end
        end
    end
    
    % If still not found, search common locations
    if isempty(spm_path)
        if ispc
            common_paths = {
                fullfile(getenv('PROGRAMFILES'), 'MATLAB', 'spm12');
                fullfile(getenv('PROGRAMFILES(X86)'), 'MATLAB', 'spm12');
                'C:\spm12';
                fullfile(getenv('USERPROFILE'), 'Documents', 'MATLAB', 'spm12');
                fullfile(getenv('USERPROFILE'), 'MATLAB', 'spm12');
            };
        elseif ismac
            common_paths = {
                '/Applications/MATLAB/spm12';
                fullfile(getenv('HOME'), 'Documents', 'MATLAB', 'spm12');
                fullfile(getenv('HOME'), 'MATLAB', 'spm12');
                '/usr/local/spm12';
                '/opt/spm12';
            };
        else % Linux/Unix
            common_paths = {
                fullfile(getenv('HOME'), 'Documents', 'MATLAB', 'spm12');
                fullfile(getenv('HOME'), 'MATLAB', 'spm12');
                '/usr/local/spm12';
                '/opt/spm12';
                '/home/lagos/Documents/MATLAB/spm12'; % Original hardcoded path as fallback
            };
        end
        
        % Remove empty paths
        common_paths(cellfun(@isempty, common_paths)) = [];
        
        for i = 1:length(common_paths)
            if exist(common_paths{i}, 'dir') && exist(fullfile(common_paths{i}, 'spm.m'), 'file')
                spm_path = common_paths{i};
                if verbose
                    fprintf('SPM12 found in common location: %s\n', spm_path);
                end
                % Add to path
                if isempty(which('spm'))
                    addpath(spm_path);
                    if verbose
                        fprintf('Added SPM12 to MATLAB path\n');
                    end
                end
                break;
            end
        end
    end
    
    % If SPM still not found, throw error
    if isempty(spm_path)
        error(['SPM12 not found! Please either:\n' ...
               '1. Add SPM12 to MATLAB path\n' ...
               '2. Set SPM_PATH environment variable\n' ...
               '3. Install SPM12 in a standard location\n']);
    end
    
    % Verify SPM12 is loaded/initialized
    try
        spm('defaults', 'FMRI');
    catch ME
        if verbose
            warning('SPM defaults not set. Attempting to add SPM to path...');
        end
        addpath(genpath(spm_path));
        spm('defaults', 'FMRI');
    end
    
    % Check for hMRI toolbox
    hmri_toolbox_path = fullfile(spm_path, 'toolbox', 'hMRI-toolbox');
    if ~exist(hmri_toolbox_path, 'dir')
        error(['hMRI toolbox not found at: %s\n' ...
               'Please install hMRI toolbox in SPM12/toolbox/hMRI-toolbox/\n'], ...
               hmri_toolbox_path);
    end
    
    if verbose
        fprintf('hMRI toolbox found at: %s\n', hmri_toolbox_path);
    end
    
    % Check for hMRI config files
    hmri_config_path = fullfile(hmri_toolbox_path, 'config', 'local', ...
        'hmri_local_exvivo_defaults.m');
        if ~exist(hmri_config_path, 'file')
        if verbose
            warning('hmri_local_exvivo_defaults.m not found. Searching for alternatives...');
        end
        % Search for any hmri*defaults*.m in config/local
        config_dir = fullfile(hmri_toolbox_path, 'config', 'local');
        alt_configs = dir(fullfile(config_dir, 'hmri*defaults*.m'));
        if ~isempty(alt_configs)
            hmri_config_path = fullfile(config_dir, alt_configs(1).name);
            if verbose
                fprintf('Using alternative config: %s\n', hmri_config_path);
            end
        else
            error(['hMRI config file not found at: %s\n' ...
                   'Please create hmri_local_exvivo_defaults.m\n'], hmri_config_path);
        end
    end
    
    % Check for B1 config file
    hmri_b1_config_path = fullfile(hmri_toolbox_path, 'config', 'local', ...
        'hmri_b1_local_exvivo_defaults.m');
        if ~exist(hmri_b1_config_path, 'file')
        if verbose
            warning('hmri_b1_local_exvivo_defaults.m not found. Searching for alternatives...');
        end
        b1_config_dir = fullfile(hmri_toolbox_path, 'config', 'local');
        alt_b1_configs = dir(fullfile(b1_config_dir, 'hmri_b1*defaults*.m'));
        if ~isempty(alt_b1_configs)
            hmri_b1_config_path = fullfile(b1_config_dir, alt_b1_configs(1).name);
            if verbose
                fprintf('Using alternative B1 config: %s\n', hmri_b1_config_path);
            end
        else
            % Try to find any B1 config
            alt_b1_configs = dir(fullfile(b1_config_dir, '*b1*defaults*.m'));
            if ~isempty(alt_b1_configs)
                hmri_b1_config_path = fullfile(b1_config_dir, alt_b1_configs(1).name);
                if verbose
                    fprintf('Using alternative B1 config: %s\n', hmri_b1_config_path);
                end
            else
                error(['hMRI B1 config file not found. Please create ' ...
                       'hmri_b1_local_exvivo_defaults.m\n']);
            end
        end
    end
    
    % Get SPM TPM path
    spm_tpm_path = fullfile(spm_path, 'tpm', 'TPM.nii');
    if ~exist(spm_tpm_path, 'file')
        error(['SPM TPM.nii not found at: %s\n' ...
               'Please ensure SPM12 is properly installed\n'], spm_tpm_path);
    end
    
    if verbose
        fprintf('SPM TPM found at: %s\n', spm_tpm_path);
        fprintf('All required tools found successfully!\n');
    end
    
    % Cache results for subsequent silent calls
    cached_spm_path = spm_path;
    cached_hmri_config_path = hmri_config_path;
    cached_hmri_b1_config_path = hmri_b1_config_path;
    cached_spm_tpm_path = spm_tpm_path;
end

