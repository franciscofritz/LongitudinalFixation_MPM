function validate_brain_config_paths(brain_path_or_config, options)
%VALIDATE_BRAIN_CONFIG_PATHS Validate and optionally update brain config paths
%
%   validate_brain_config_paths(BRAIN_PATH_OR_CONFIG, OPTIONS)
%
%   This function validates that the paths in a brain_config.mat file are
%   correctly resolved based on where the brain folder is located. This is
%   useful when:
%   - Downloading/cloning the repository to a new location
%   - Moving brain folders to a different location
%   - Ensuring config files work correctly on a new system
%
%   Inputs:
%       brain_path_or_config - Path to BrainX folder (e.g., 'Brain1') OR
%                              path to brain_config.mat file, OR
%                              'all' to validate all brain folders in current directory
%       options - Optional structure with fields:
%           .update_if_needed - If true, updates config file if paths need fixing (default: false)
%           .verbose - If true, prints detailed information (default: true)
%
%   Example usage:
%       % Validate one brain folder
%       validate_brain_config_paths('Brain1');
%
%       % Validate and update if needed
%       validate_brain_config_paths('Brain1', struct('update_if_needed', true));
%
%       % Validate all brains in current directory
%       validate_brain_config_paths('all');
%
%   Note: This function does NOT require the preprocessing folders (*_TissueReg)
%   to exist - it only validates that the base paths (Nii_MPM, config files) are correct.

    % Default options
    if nargin < 2
        options = struct();
    end
    if ~isfield(options, 'update_if_needed')
        options.update_if_needed = false;
    end
    if ~isfield(options, 'verbose')
        options.verbose = true;
    end
    
    % Handle 'all' case
    if ischar(brain_path_or_config) && strcmpi(brain_path_or_config, 'all')
        % Find all Brain folders in current directory
        current_dir = pwd;
        brain_folders = dir(fullfile(current_dir, 'Brain*'));
        brain_folders = brain_folders([brain_folders.isdir]);
        
        if isempty(brain_folders)
            fprintf('No Brain folders found in current directory: %s\n', current_dir);
            return;
        end
        
        fprintf('Validating %d brain folder(s)...\n\n', length(brain_folders));
        all_valid = true;
        for i = 1:length(brain_folders)
            brain_path = fullfile(brain_folders(i).folder, brain_folders(i).name);
            is_valid = validate_brain_config_paths(brain_path, options);
            all_valid = all_valid && is_valid;
            fprintf('\n');
        end
        
        if all_valid
            fprintf('✓ All brain configs are valid!\n');
        else
            fprintf('✗ Some brain configs need attention.\n');
        end
        return;
    end
    
    % Determine brain folder and config file path
    if ischar(brain_path_or_config) || isstring(brain_path_or_config)
        input_path = char(brain_path_or_config);
        % Check if it's a config file path
        if endsWith(input_path, 'brain_config.mat')
            config_file = get_absolute_path(input_path);
            [brain_folder, ~, ~] = fileparts(config_file);
        else
            % It's a brain folder path
            brain_folder = get_absolute_path(input_path);
            config_file = fullfile(brain_folder, 'brain_config.mat');
        end
    else
        error('Invalid input: must be a path string or ''all''');
    end
    
    % Check if config file exists
    if ~exist(config_file, 'file')
        error('Brain config file not found: %s\nPlease ensure the brain_config.mat file exists in the brain folder.', config_file);
    end
    
    [~, brain_name, ~] = fileparts(brain_folder);
    
    if options.verbose
        fprintf('Validating config for: %s\n', brain_name);
        fprintf('  Brain folder: %s\n', brain_folder);
        fprintf('  Config file: %s\n', config_file);
    end
    
    % Load config (this will resolve paths)
    try
        S = load(config_file, 'brain_config');
        brain_config = S.brain_config;
    catch ME
        error('Failed to load config file: %s', ME.message);
    end
    
    % Verify structure
    if ~isfield(brain_config, 'folder_names')
        error('Invalid brain_config structure in %s', config_file);
    end
    
    % Check if paths are relative or absolute (new vs old format)
    has_relative_paths = isfield(brain_config, 'nii_mpm_folder_name');
    
    % Validate key paths
    issues = {};
    warnings_list = {};
    
    % Check Nii_MPM folder exists
    if has_relative_paths && isfield(brain_config, 'nii_mpm_folder_name')
        nii_mpm_path = fullfile(brain_folder, brain_config.nii_mpm_folder_name);
    else
        nii_mpm_path = fullfile(brain_folder, 'Nii_MPM');  % Default
    end
    
    if ~exist(nii_mpm_path, 'dir')
        issues{end+1} = sprintf('Nii_MPM folder not found: %s', nii_mpm_path);
    else
        if options.verbose
            fprintf('  ✓ Nii_MPM folder exists\n');
        end
    end
    
    % Check folder_paths validity (if they exist)
    if isfield(brain_config, 'folder_paths')
        % Resolve paths based on current location
        num_valid_paths = 0;
        num_invalid_paths = 0;
        
        for i = 1:length(brain_config.folder_paths)
            % Resolve relative path
            if has_relative_paths
                % Check if path is relative
                rel_path = brain_config.folder_paths{i};
                if ~((ispc && length(rel_path) >= 2 && rel_path(2) == ':') || ...
                     (~ispc && length(rel_path) >= 1 && rel_path(1) == '/'))
                    % Relative path - resolve it
                    resolved_path = fullfile(brain_folder, rel_path);
                else
                    % Already absolute
                    resolved_path = rel_path;
                end
            else
                % Old format - use absolute path as-is
                resolved_path = brain_config.folder_paths{i};
            end
            
            % Check if folder exists (for folders in Nii_MPM, they might not exist yet)
            % We only check if the parent directory structure is valid
            [parent_path, ~, ~] = fileparts(resolved_path);
            if exist(parent_path, 'dir')
                num_valid_paths = num_valid_paths + 1;
            else
                num_invalid_paths = num_invalid_paths + 1;
                if num_invalid_paths <= 3  % Only show first few
                    warnings_list{end+1} = sprintf('Folder path parent directory not found: %s', parent_path);
                end
            end
        end
        
        if options.verbose
            fprintf('  Folder paths: %d valid parent directories, %d invalid\n', ...
                    num_valid_paths, num_invalid_paths);
        end
    end
    
    % Check transformation file (optional)
    if isfield(brain_config, 'transformation_file') && ~isempty(brain_config.transformation_file)
        if has_relative_paths
            transform_path = fullfile(brain_folder, brain_config.transformation_file);
        else
            transform_path = brain_config.transformation_file;
        end
        
        if exist(transform_path, 'file')
            if options.verbose
                fprintf('  ✓ Transformation file exists\n');
            end
        else
            warnings_list{end+1} = sprintf('Transformation file not found (optional): %s', transform_path);
            if options.verbose
                fprintf('  ⚠ Transformation file not found (this is optional)\n');
            end
        end
    end
    
    % Summary
    is_valid = isempty(issues);
    
    if options.verbose
        fprintf('\nValidation summary:\n');
        if is_valid
            fprintf('  ✓ Config file is valid and paths resolve correctly\n');
            if ~isempty(warnings_list)
                fprintf('  ⚠ Warnings:\n');
                for i = 1:length(warnings_list)
                    fprintf('    - %s\n', warnings_list{i});
                end
            end
        else
            fprintf('  ✗ Issues found:\n');
            for i = 1:length(issues)
                fprintf('    - %s\n', issues{i});
            end
            if ~isempty(warnings_list)
                fprintf('  ⚠ Warnings:\n');
                for i = 1:length(warnings_list)
                    fprintf('    - %s\n', warnings_list{i});
                end
            end
        end
    end
    
    % Update config if needed and requested
    if options.update_if_needed && ~is_valid
        if options.verbose
            fprintf('\nUpdating config file...\n');
        end
        
        % Re-resolve all paths based on current brain folder location
        brain_config = resolve_config_paths(brain_config, brain_folder);
        
        % Save updated config
        save(config_file, 'brain_config', '-v7.3');
        
        if options.verbose
            fprintf('  ✓ Config file updated\n');
        end
        is_valid = true;  % After update, should be valid
    end
    
end

function brain_config = resolve_config_paths(brain_config, brain_folder)
%RESOLVE_CONFIG_PATHS Resolve all paths in config relative to brain folder
    % This ensures paths are correctly formatted relative to brain folder
    
    % Update folder_paths to be relative
    if isfield(brain_config, 'folder_paths')
        for i = 1:length(brain_config.folder_paths)
            abs_path = brain_config.folder_paths{i};
            % Convert to relative if not already
            if (ispc && length(abs_path) >= 2 && abs_path(2) == ':') || ...
               (~ispc && length(abs_path) >= 1 && abs_path(1) == '/')
                % Absolute path - convert to relative
                rel_path = get_relative_path(abs_path, brain_folder);
                brain_config.folder_paths{i} = rel_path;
            end
        end
    end
    
    % Ensure nii_mpm_folder_name exists
    if ~isfield(brain_config, 'nii_mpm_folder_name')
        brain_config.nii_mpm_folder_name = 'Nii_MPM';
    end
    
    % Update transformation_file to be relative
    if isfield(brain_config, 'transformation_file') && ~isempty(brain_config.transformation_file)
        abs_path = brain_config.transformation_file;
        if (ispc && length(abs_path) >= 2 && abs_path(2) == ':') || ...
           (~ispc && length(abs_path) >= 1 && abs_path(1) == '/')
            % Absolute path - convert to relative
            [~, name, ext] = fileparts(abs_path);
            brain_config.transformation_file = [name, ext];
        end
    end
end

function rel_path = get_relative_path(abs_path, base_path)
%GET_RELATIVE_PATH Convert absolute path to relative path
    abs_path_norm = get_absolute_path(abs_path);
    base_path_norm = get_absolute_path(base_path);
    
    % Check if abs_path is within base_path
    if contains(abs_path_norm, base_path_norm)
        % Extract relative portion
        if length(abs_path_norm) > length(base_path_norm)
            rel_path = abs_path_norm(length(base_path_norm)+2:end);  % +2 to skip separator
            % Normalize separators (MATLAB's fullfile will handle platform-specific)
            if ispc
                rel_path = strrep(rel_path, '\', '/');
            end
        else
            rel_path = '';
        end
    else
        % Path is outside base - use filename only
        [~, name, ext] = fileparts(abs_path_norm);
        rel_path = [name, ext];
    end
end

