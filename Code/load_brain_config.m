function brain_config = load_brain_config(brain_path, config_filename)
%LOAD_BRAIN_CONFIG Load brain configuration file and resolve relative paths
%
%   BRAIN_CONFIG = load_brain_config(BRAIN_PATH, CONFIG_FILENAME)
%
%   Loads the consolidated brain configuration file. The config file MUST exist.
%   All relative paths in the config are resolved to absolute paths based on
%   the config file's location. This allows config files to be portable.
%
%   Inputs:
%       brain_path - Path to BrainX folder (or path containing config file)
%       config_filename - Optional. Default: 'brain_config.mat' in brain_path
%                        Can also be full path to config file
%
%   Returns brain_config structure with all metadata and resolved absolute paths
%
%   Note: The config file stores relative paths for portability. This function
%   resolves them to absolute paths based on where the config file is located.

    if nargin < 2 || isempty(config_filename)
        config_filename = fullfile(brain_path, 'brain_config.mat');
    end
    
    % Get absolute path of config file
    config_filename = get_absolute_path(config_filename);
    
    % Check if config file exists - it MUST exist
    if ~exist(config_filename, 'file')
        error(['Brain configuration file not found: %s\n' ...
               'Please create it first using: create_brain_config_file(''%s'')'], ...
               config_filename, brain_path);
    end
    
    % Get the directory where config file is located (this is the brain folder)
    [config_dir, ~, ~] = fileparts(config_filename);
    brain_folder_abs = config_dir;
    
    % Load configuration
    S = load(config_filename, 'brain_config');
    brain_config = S.brain_config;
    
    % Verify structure
    if ~isfield(brain_config, 'folder_names')
        error('Invalid brain_config structure in %s', config_filename);
    end
    
    % Resolve relative paths to absolute paths based on config file location
    % This makes the config file portable - works regardless of where it's located
    
    % Check if paths are already absolute (backward compatibility with old config files)
    paths_are_absolute = false;
    if isfield(brain_config, 'brain_path_absolute') && ...
       ~isempty(brain_config.brain_path_absolute) && ...
       exist(brain_config.brain_path_absolute, 'dir')
        % Old format with absolute paths - check if they're still valid
        paths_are_absolute = true;
    end
    
    if ~paths_are_absolute
        % New format with relative paths - resolve them
        % Resolve folder_paths
        if isfield(brain_config, 'folder_paths')
            num_folders = length(brain_config.folder_paths);
            for i = 1:num_folders
                % Check if already absolute path (backward compatibility)
                if (ispc && length(brain_config.folder_paths{i}) >= 2 && ...
                    brain_config.folder_paths{i}(2) == ':') || ...
                   (~ispc && length(brain_config.folder_paths{i}) >= 1 && ...
                    brain_config.folder_paths{i}(1) == '/')
                    % Already absolute, keep as is
                    continue;
                else
                    % Relative path - resolve it
                    brain_config.folder_paths{i} = fullfile(brain_folder_abs, brain_config.folder_paths{i});
                end
            end
        end
        
        % Resolve transformation_file path
        if isfield(brain_config, 'transformation_file') && ~isempty(brain_config.transformation_file)
            % Check if already absolute
            if ~((ispc && length(brain_config.transformation_file) >= 2 && ...
                  brain_config.transformation_file(2) == ':') || ...
                 (~ispc && length(brain_config.transformation_file) >= 1 && ...
                  brain_config.transformation_file(1) == '/'))
                % Relative path - resolve it
                brain_config.transformation_file = fullfile(brain_folder_abs, brain_config.transformation_file);
            end
        end
    end
    
    % Store resolved absolute paths for convenience (computed on load, not stored)
    brain_config.brain_path_absolute = brain_folder_abs;
    if isfield(brain_config, 'nii_mpm_folder_name')
        brain_config.nii_mpm_path_absolute = fullfile(brain_folder_abs, brain_config.nii_mpm_folder_name);
    elseif ~isfield(brain_config, 'nii_mpm_path_absolute') || isempty(brain_config.nii_mpm_path_absolute)
        % Fallback: construct from brain_path
        brain_config.nii_mpm_path_absolute = fullfile(brain_folder_abs, 'Nii_MPM');
    end
    
end


