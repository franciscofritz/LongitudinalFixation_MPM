function brain_config = make_config_paths_relative(brain_config, brain_folder_abs)
%MAKE_CONFIG_PATHS_RELATIVE Convert absolute paths to relative paths in config
%
%   BRAIN_CONFIG = make_config_paths_relative(BRAIN_CONFIG, BRAIN_FOLDER_ABS)
%
%   Converts absolute paths in brain_config to relative paths (relative to
%   brain folder) for portability. This allows config files to be shared
%   and work in any location.
%
%   Inputs:
%       brain_config - Brain config structure (may have absolute paths)
%       brain_folder_abs - Absolute path to brain folder
%
%   Outputs:
%       brain_config - Config with relative paths

    if nargin < 2 || isempty(brain_folder_abs)
        % Try to get from config
        if isfield(brain_config, 'brain_path_absolute')
            brain_folder_abs = brain_config.brain_path_absolute;
        else
            warning('Cannot convert paths to relative: brain folder path not provided');
            return;
        end
    end
    
    % Convert folder_paths to relative
    if isfield(brain_config, 'folder_paths')
        num_folders = length(brain_config.folder_paths);
        for i = 1:num_folders
            abs_path = brain_config.folder_paths{i};
            % Convert absolute path to relative
            rel_path = get_relative_path(abs_path, brain_folder_abs);
            brain_config.folder_paths{i} = rel_path;
        end
    end
    
    % Convert transformation_file to relative
    if isfield(brain_config, 'transformation_file') && ~isempty(brain_config.transformation_file)
        abs_path = brain_config.transformation_file;
        rel_path = get_relative_path(abs_path, brain_folder_abs);
        brain_config.transformation_file = rel_path;
    end
    
    % Convert analysis_folder_path to relative name
    if isfield(brain_config, 'analysis_folder_path') && ~isempty(brain_config.analysis_folder_path)
        abs_path = brain_config.analysis_folder_path;
        [~, folder_name, ~] = fileparts(abs_path);
        brain_config.analysis_folder_name = folder_name;
        % Keep absolute path for immediate use, but also store relative name
    end
    
    % Remove absolute path fields (they will be recomputed on load)
    if isfield(brain_config, 'brain_path_absolute')
        brain_config = rmfield(brain_config, 'brain_path_absolute');
    end
    if isfield(brain_config, 'nii_mpm_path_absolute')
        brain_config = rmfield(brain_config, 'nii_mpm_path_absolute');
    end
end

function rel_path = get_relative_path(abs_path, base_path)
%GET_RELATIVE_PATH Convert absolute path to relative path
    % Normalize paths
    abs_path = get_absolute_path(abs_path);
    base_path = get_absolute_path(base_path);
    
    % Check if abs_path is within base_path
    if contains(abs_path, base_path)
        % Extract relative portion
        rel_path = abs_path(length(base_path)+2:end);  % +2 to skip path separator
        % Normalize to use forward slashes (MATLAB's fullfile will handle this)
        if ispc
            rel_path = strrep(rel_path, '\', '/');
        end
    else
        % Path is outside base - keep filename only or relative from base
        [~, name, ext] = fileparts(abs_path);
        rel_path = [name, ext];
    end
end

