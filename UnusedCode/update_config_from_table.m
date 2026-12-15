function brain_config = update_config_from_table(brain_path, table_file_path)
%UPDATE_CONFIG_FROM_TABLE Update brain config with information from analysis table
%
%   BRAIN_CONFIG = update_config_from_table(BRAIN_PATH, TABLE_FILE_PATH)
%
%   Updates the brain configuration file with information extracted from
%   an analysis table. This creates a bidirectional link: config -> table,
%   and table -> config.
%
%   Inputs:
%       brain_path - Path to brain folder
%       table_file_path - Path to TableSummaryMPMs file
%
%   Updates brain_config with:
%       - Which folders were actually used in the table
%       - Table creation date
%       - Links to table files
%
%   This is useful for:
%       - Validating that config and tables are consistent
%       - Recovering folder metadata from existing tables
%       - Ensuring config reflects actual analysis state

    % Load existing config
    brain_config = load_brain_config(brain_path);
    
    if ~exist(table_file_path, 'file')
        error('Table file not found: %s', table_file_path);
    end
    
    % Load table
    S = load(table_file_path, 'TableTissue');
    if ~isfield(S, 'TableTissue')
        error('TableTissue not found in %s', table_file_path);
    end
    
    TableTissue = S.TableTissue;
    
    % Extract folder information from table
    if ismember('FolderName', TableTissue.Properties.VariableNames)
        table_folders = unique(string(TableTissue.FolderName), 'stable');
        
        % Update which folders are marked as used in analysis
        brain_config.analysis_folders_used = false(size(brain_config.folder_names));
        for i = 1:length(brain_config.folder_names)
            if ismember(string(brain_config.folder_names{i}), table_folders)
                brain_config.analysis_folders_used(i) = true;
                brain_config.in_analysis(i) = true;
            end
        end
        
        fprintf('Updated config from table:\n');
        fprintf('  Folders in table: %d\n', length(table_folders));
        fprintf('  Folders matched in config: %d\n', sum(brain_config.analysis_folders_used));
    end
    
    % Extract time and fixative information to validate/update config
    if ismember('Time', TableTissue.Properties.VariableNames) && ...
       ismember('Fixative', TableTissue.Properties.VariableNames)
        
        % Get unique combinations
        unique_rows = TableTissue(:, {'FolderName', 'Time', 'Fixative'});
        unique_rows = unique(unique_rows, 'rows');
        
        % Update config with table information (if missing)
        for i = 1:size(unique_rows, 1)
            folder_name = string(unique_rows.FolderName(i));
            folder_time = unique_rows.Time(i);
            folder_fixative = string(unique_rows.Fixative(i));
            
            % Find matching folder in config
            folder_idx = find(strcmp(brain_config.folder_names, folder_name), 1);
            
            if ~isempty(folder_idx)
                % Validate/update days_hh
                if isnan(brain_config.days_hh(folder_idx)) || ...
                   abs(brain_config.days_hh(folder_idx) - folder_time) > 0.1
                    fprintf('  Updating days_hh for %s: %.2f -> %.2f\n', ...
                        folder_name, brain_config.days_hh(folder_idx), folder_time);
                    brain_config.days_hh(folder_idx) = folder_time;
                end
                
                % Validate/update fixative
                if isempty(brain_config.fixative{folder_idx}) || ...
                   ~strcmp(brain_config.fixative{folder_idx}, folder_fixative)
                    fprintf('  Updating fixative for %s: %s -> %s\n', ...
                        folder_name, brain_config.fixative{folder_idx}, folder_fixative);
                    brain_config.fixative{folder_idx} = char(folder_fixative);
                end
            end
        end
    end
    
    % Store table file information
    [~, table_name, ~] = fileparts(table_file_path);
    brain_config.table_info = struct();
    brain_config.table_info.last_table_file = table_name;
    brain_config.table_info.last_table_date = table_name(1:min(6, length(table_name)));
    brain_config.table_info.last_table_path = table_file_path;
    
    % Save updated config
    config_file = fullfile(brain_path, 'brain_config.mat');
    save(config_file, 'brain_config', '-v7.3');
    
    fprintf('Config updated and saved.\n');
    
end

