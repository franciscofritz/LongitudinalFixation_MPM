function create_brain_config_file(brain_path, output_filename)
%CREATE_BRAIN_CONFIG_FILE Create consolidated configuration file for a brain
%
%   create_brain_config_file(BRAIN_PATH, OUTPUT_FILENAME)
%
%   Creates a consolidated structure containing:
%   - List of all folders from Nii_MPM
%   - Fixative names from TissueFixativeNames.mat
%   - Days from timepoints_brain.mat (or calculated)
%   - Transformation matrices from manual_transformation.mat (if exists)
%   - Boolean flags for folder location and analysis usage
%
%   Inputs:
%       brain_path - Path to BrainX folder (e.g., 'Brain1')
%       output_filename - Optional. Default: 'brain_config.mat' in brain_path
%
%   Output structure fields:
%       brain_config.folder_names - Cell array of folder names (from Nii_MPM)
%       brain_config.folder_paths - Cell array of RELATIVE paths (relative to brain folder)
%       brain_config.in_nii_mpm - Logical array, true if folder exists in Nii_MPM
%       brain_config.in_analysis - Logical array, true if folder used in analysis
%       brain_config.fixative - Cell array of fixative names (TissueFixative)
%       brain_config.days_hh - Array of days from first timepoint
%       brain_config.transformation_matrices - Cell array of 4x4 transformation matrices
%       brain_config.has_transformations - Logical, true if transformations exist
%       brain_config.transformation_file - Relative path to transformation file
%       brain_config.num_folders - Number of folders
%       brain_config.brain_name - Brain name (e.g., 'Brain1')
%       brain_config.nii_mpm_folder_name - Name of Nii_MPM folder ('Nii_MPM')
%
%   Note: All paths are stored RELATIVE to the brain folder for portability.
%   They will be resolved to absolute paths when loading the config file.

    if nargin < 2 || isempty(output_filename)
        output_filename = fullfile(brain_path, 'brain_config.mat');
    end
    
    [~, brain_name] = fileparts(brain_path);
    fprintf('Creating configuration file for %s...\n', brain_name);
    
    % Initialize structure
    brain_config = struct();
    brain_config.brain_name = brain_name;
    
    % Get absolute path of brain_path for reproducibility
    brain_path_abs = get_absolute_path(brain_path);
    
    % Get all folders from Nii_MPM
    nii_mpm_path = fullfile(brain_path_abs, 'Nii_MPM');
    if ~exist(nii_mpm_path, 'dir')
        error('Nii_MPM folder not found in %s', brain_path_abs);
    end
    
    nii_folders = dir(nii_mpm_path);
    nii_folders = nii_folders([nii_folders.isdir] & ...
                              ~ismember({nii_folders.name}, {'.', '..'}));
    nii_folder_names = {nii_folders.name}';
    
    % Sort by date (assuming folder names are dates like '180423')
    % Try to parse as dates
    try
        dates = datenum(nii_folder_names, 'yymmdd');
        [~, sort_idx] = sort(dates);
        nii_folder_names = nii_folder_names(sort_idx);
    catch
        % If parsing fails, just sort alphabetically
        nii_folder_names = sort(nii_folder_names);
    end
    
    % Get folders from analysis folder (250515_TissueReg or similar)
    analysis_folders = {};
    analysis_folder_names = {};
    analysis_path = dir(fullfile(brain_path_abs, '*_TissueReg'));
    if ~isempty(analysis_path) && exist(fullfile(brain_path_abs, analysis_path(1).name), 'dir')
        analysis_base = fullfile(brain_path_abs, analysis_path(1).name);
        analysis_subfolders = dir(analysis_base);
        analysis_subfolders = analysis_subfolders([analysis_subfolders.isdir] & ...
                                                  ~ismember({analysis_subfolders.name}, {'.', '..'}));
        analysis_folder_names = {analysis_subfolders.name}';
    end
    
    % Combine all unique folder names
    all_folder_names = unique([nii_folder_names; analysis_folder_names], 'stable');
    num_folders = length(all_folder_names);
    
    brain_config.folder_names = all_folder_names;
    brain_config.folder_paths = cell(num_folders, 1);
    brain_config.in_nii_mpm = false(num_folders, 1);
    brain_config.in_analysis = false(num_folders, 1);
    
    % Get absolute path of brain_path for file loading (but store relative paths in config)
    brain_path_abs = get_absolute_path(brain_path);
    nii_mpm_path_abs = get_absolute_path(nii_mpm_path);
    
    % Store paths RELATIVE to brain folder (for portability)
    % This allows config files to be shared and work in any location
    for i = 1:num_folders
        folder_name = all_folder_names{i};
        
        % Check if in Nii_MPM
        if ismember(folder_name, nii_folder_names)
            brain_config.in_nii_mpm(i) = true;
            % Store relative path: 'Nii_MPM/folder_name'
            brain_config.folder_paths{i} = fullfile('Nii_MPM', folder_name);
        else
            % Store relative path: just folder name (relative to brain folder)
            brain_config.folder_paths{i} = folder_name;
        end
        
        % Check if in analysis
        if ismember(folder_name, analysis_folder_names)
            brain_config.in_analysis(i) = true;
        end
    end
    
    % Store base folder names (not absolute paths) for portability
    % These will be resolved relative to config file location when loading
    brain_config.brain_name = brain_name;
    brain_config.nii_mpm_folder_name = 'Nii_MPM';  % Standard folder name
    
    brain_config.num_folders = num_folders;
    
    % Load or calculate days_hh (use absolute paths)
    timepoints_file = fullfile(brain_path_abs, 'timepoints_brain.mat');
    if exist(timepoints_file, 'file')
        fprintf('  Loading days from %s\n', timepoints_file);
        S = load(timepoints_file, 'days_hh');
        if isfield(S, 'days_hh')
            days_hh = S.days_hh(:);
        else
            warning('days_hh not found in %s, calculating from folder names', timepoints_file);
            days_hh = calculate_days_from_folders(nii_folder_names);
        end
    else
        fprintf('  Calculating days from folder names\n');
        days_hh = calculate_days_from_folders(nii_folder_names);
    end
    
    % Special handling for same-day acquisitions (Brain3, Brain6)
    if numel(days_hh) > 1 && days_hh(2) == days_hh(1)
        days_hh(2) = days_hh(2) + 0.5;
        fprintf('  Adjusted day 2 by +0.5 (same-day acquisition)\n');
    end
    
    % Match days_hh to folder_names (assuming order matches Nii_MPM folders)
    brain_config.days_hh = NaN(num_folders, 1);
    for i = 1:length(nii_folder_names)
        idx = strcmp(all_folder_names, nii_folder_names{i});
        if any(idx)
            brain_config.days_hh(idx) = days_hh(i);
        end
    end
    
    % Load fixative names (use absolute paths)
    fixative_file = fullfile(brain_path_abs, 'TissueFixativeNames.mat');
    if exist(fixative_file, 'file')
        fprintf('  Loading fixative names from %s\n', fixative_file);
        S = load(fixative_file, 'TissueFixative');
        if isfield(S, 'TissueFixative')
            TissueFixative = S.TissueFixative;
            if iscell(TissueFixative)
                fixative_names = TissueFixative(:);
            else
                fixative_names = cellstr(TissueFixative);
            end
        else
            warning('TissueFixative not found in %s', fixative_file);
            fixative_names = cell(num_folders, 1);
        end
    else
        warning('TissueFixativeNames.mat not found in %s', brain_path);
        fixative_names = cell(num_folders, 1);
    end
    
    % Match fixative to folders (assuming order matches)
    brain_config.fixative = cell(num_folders, 1);
    num_fixative = min(length(fixative_names), length(nii_folder_names));
    for i = 1:num_fixative
        idx = strcmp(all_folder_names, nii_folder_names{i});
        if any(idx)
            brain_config.fixative{idx} = fixative_names{i};
        end
    end
    
    % Load transformation matrices (store relative path for portability)
    transform_file_abs = fullfile(brain_path_abs, 'manual_transformation.mat');
    if exist(transform_file_abs, 'file')
        fprintf('  Loading transformation matrices from %s\n', transform_file_abs);
        S = load(transform_file_abs);
        if isfield(S, 'Mat')
            Mat = S.Mat;
            brain_config.has_transformations = true;
            brain_config.transformation_matrices = Mat;
            % Store relative path (just filename, relative to brain folder)
            brain_config.transformation_file = 'manual_transformation.mat';
            fprintf('    Found %d transformation matrices\n', length(Mat));
        elseif isfield(S, 'mat')
            Mat = S.mat;
            brain_config.has_transformations = true;
            brain_config.transformation_matrices = Mat;
            % Store relative path (just filename, relative to brain folder)
            brain_config.transformation_file = 'manual_transformation.mat';
            fprintf('    Found %d transformation matrices\n', length(Mat));
        else
            warning('No Mat or mat variable found in %s', transform_file_abs);
            brain_config.has_transformations = false;
            brain_config.transformation_matrices = {};
            brain_config.transformation_file = '';
        end
    else
        fprintf('  No transformation file found (optional)\n');
        brain_config.has_transformations = false;
        brain_config.transformation_matrices = {};
        brain_config.transformation_file = '';
    end
    
    % Check for inconsistencies
    fprintf('\nChecking for inconsistencies...\n');
    inconsistencies = {};
    
    % Check days_hh vs folder count
    nii_count = sum(brain_config.in_nii_mpm);
    if length(days_hh) ~= nii_count
        inconsistencies{end+1} = sprintf('days_hh has %d elements but %d Nii_MPM folders', ...
            length(days_hh), nii_count);
    end
    
    % Check fixative vs folder count
    if length(fixative_names) ~= nii_count
        inconsistencies{end+1} = sprintf('TissueFixative has %d elements but %d Nii_MPM folders', ...
            length(fixative_names), nii_count);
    end
    
    % Check transformations vs folder count
    if brain_config.has_transformations
        num_transforms = length(brain_config.transformation_matrices);
        if num_transforms ~= nii_count && num_transforms ~= nii_count - 1 && num_transforms ~= nii_count + 1
            inconsistencies{end+1} = sprintf('Transformation matrices have %d elements but %d Nii_MPM folders (expected %d, %d-1, or %d+1)', ...
                num_transforms, nii_count, nii_count, nii_count, nii_count);
        end
    end
    
    if ~isempty(inconsistencies)
        fprintf('WARNING: Found inconsistencies for %s:\n', brain_name);
        for i = 1:length(inconsistencies)
            fprintf('  - %s\n', inconsistencies{i});
        end
        brain_config.inconsistencies = inconsistencies;
    else
        fprintf('No inconsistencies found.\n');
        brain_config.inconsistencies = {};
    end
    
    % Save configuration file (paths are already relative, so config is portable)
    if ~isempty(fileparts(output_filename))
        output_filename_abs = get_absolute_path(output_filename);
    else
        output_filename_abs = fullfile(brain_path_abs, output_filename);
    end
    
    fprintf('\nSaving configuration to %s\n', output_filename_abs);
    fprintf('  (Paths stored relative to brain folder for portability)\n');
    save(output_filename_abs, 'brain_config', '-v7.3');
    fprintf('Configuration file created successfully!\n');
    
end


function days_hh = calculate_days_from_folders(folder_names)
    % Calculate days from folder names (assumed to be dates in yymmdd format)
    try
        dates = datenum(folder_names, 'yymmdd');
        first_date = dates(1);
        days_hh = dates - first_date;
    catch
        % If parsing fails, return sequential days
        days_hh = (0:length(folder_names)-1)';
        warning('Could not parse folder names as dates, using sequential days');
    end
end

