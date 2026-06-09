function brain_config = extend_brain_config_for_analysis(brain_path, analysis_folder)
%EXTEND_BRAIN_CONFIG_FOR_ANALYSIS Extend brain config with analysis folder information
% Uses get_absolute_path.m helper function
%
%   BRAIN_CONFIG = extend_brain_config_for_analysis(BRAIN_PATH, ANALYSIS_FOLDER)
%
%   Extends the brain configuration with analysis folder metadata and
%   prepares it for table creation. This links the config file with
%   the analysis results.
%
%   Inputs:
%       brain_path - Path to brain folder
%       analysis_folder - Path to analysis folder (e.g., '250515_TissueReg')
%
%   Adds to brain_config:
%       - analysis_folder_path: Full path to analysis folder
%       - analysis_folders_used: Which folders from Nii_MPM are used in analysis
%       - table_info: Metadata about tables created
%       - ready_for_analysis: Boolean indicating if config is ready for table creation

    % Load existing config
    brain_config = load_brain_config(brain_path);
    
    % Get absolute path of brain folder (from config or parameter)
    if isfield(brain_config, 'brain_path_absolute')
        brain_path_abs = brain_config.brain_path_absolute;
    else
        brain_path_abs = get_absolute_path(brain_path);
    end
    
    % Get analysis folder path (prefer latest YYMMDD_TissueReg by date)
    if isempty(analysis_folder)
        [analysis_folder, ~] = get_latest_tissue_reg_folder(brain_path_abs);
        if isempty(analysis_folder)
            error('No *_TissueReg folder found in %s', brain_path_abs);
        end
        fprintf('Using latest TissueReg folder: %s\n', analysis_folder);
    end
    
    % Store analysis folder as relative name (for portability)
    brain_config.analysis_folder_name = analysis_folder;
    % But also store absolute path for immediate use
    brain_config.analysis_folder_path = fullfile(brain_path_abs, analysis_folder);
    
    if ~exist(brain_config.analysis_folder_path, 'dir')
        warning('Analysis folder does not exist: %s', brain_config.analysis_folder_path);
        brain_config.ready_for_analysis = false;
        return;
    end
    
    % Check which folders are actually used in analysis
    % Look for existing table files to determine which folders were processed
    table_files = dir(fullfile(brain_config.analysis_folder_path, '*_TableSummaryMPMs*.mat'));
    
    analysis_folders_used = false(size(brain_config.folder_names));
    if ~isempty(table_files)
        % Load latest table to see which folders are included
        [~, idx_latest] = max([table_files.datenum]);
        latest_table = load(fullfile(table_files(idx_latest).folder, table_files(idx_latest).name), 'TableTissue');
        
        if isfield(latest_table, 'TableTissue')
            % Get unique folder names from table
            if ismember('FolderName', latest_table.TableTissue.Properties.VariableNames)
                table_folders = unique(string(latest_table.TableTissue.FolderName));
                
                % Match to config folder names
                for i = 1:length(brain_config.folder_names)
                    if ismember(string(brain_config.folder_names{i}), table_folders)
                        analysis_folders_used(i) = true;
                    end
                end
            end
        end
    end
    
    % If no tables exist, assume all folders marked as in_analysis are used
    if ~any(analysis_folders_used)
        analysis_folders_used = brain_config.in_analysis;
    end
    
    brain_config.analysis_folders_used = analysis_folders_used;
    
    % Get analysis folder subfolders (timepoint folders)
    analysis_subfolders = dir(brain_config.analysis_folder_path);
    analysis_subfolders = analysis_subfolders([analysis_subfolders.isdir] & ...
                              ~ismember({analysis_subfolders.name}, {'.', '..'}));
    brain_config.analysis_subfolders = {analysis_subfolders.name}';
    
    % Table metadata
    brain_config.table_info = struct();
    brain_config.table_info.table_files_found = {table_files.name}';
    brain_config.table_info.last_table_date = '';
    if ~isempty(table_files)
        [~, idx_latest] = max([table_files.datenum]);
        brain_config.table_info.last_table_date = table_files(idx_latest).name(1:6); % Extract date
    end
    
    brain_config.ready_for_analysis = true;
    
    % Save updated config (will store relative paths)
    config_file = fullfile(brain_path_abs, 'brain_config.mat');
    % Before saving, convert absolute paths back to relative for portability
    brain_config = make_config_paths_relative(brain_config, brain_path_abs);
    save(config_file, 'brain_config', '-v7.3');
    
    fprintf('Extended brain config for analysis:\n');
    fprintf('  Analysis folder: %s\n', brain_config.analysis_folder_path);
    fprintf('  Folders used in analysis: %d/%d\n', sum(analysis_folders_used), length(analysis_folders_used));
    fprintf('  Tables found: %d\n', length(table_files));
    
end


