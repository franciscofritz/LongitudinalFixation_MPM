function [output_folder, cleanup_previous] = create_data_version_control(base_folder, step_name, force_clean)
%CREATE_DATA_VERSION_CONTROL Create versioned output folder to prevent data reuse issues
%
%   [OUTPUT_FOLDER, CLEANUP_PREVIOUS] = create_data_version_control(BASE_FOLDER, STEP_NAME, FORCE_CLEAN)
%
%   This function addresses the issue where:
%   1. SPM modifies headers during processing, making files different from originals
%   2. Previous analysis results might be incorrectly reused
%   3. Need to ensure clean output directories
%
%   Inputs:
%       BASE_FOLDER - Base folder where output should be created
%       STEP_NAME - Name of processing step (e.g., 'ThresholdMPM')
%       FORCE_CLEAN - If true, always clean previous versions
%
%   Outputs:
%       OUTPUT_FOLDER - Full path to versioned output folder
%       CLEANUP_PREVIOUS - Cell array of folders that should be cleaned up
%
%   Strategy:
%   - Creates timestamped folder name: STEP_NAME_TIMESTAMP
%   - If FORCE_CLEAN, removes all previous STEP_NAME_* folders
%   - Returns path to new folder and list of old folders for cleanup
%
%   This ensures:
%   1. Each run creates fresh output (no contamination from previous runs)
%   2. Old versions can be archived or removed
%   3. Header modifications from SPM don't affect future processing

    if nargin < 3
        force_clean = true;
    end
    
    % Create timestamp for this run
    timestamp = datestr(now, 'yyyymmdd_HHMMSS');
    output_folder = fullfile(base_folder, [step_name '_' timestamp]);
    
    cleanup_previous = {};
    
    if force_clean
        % Find all previous versions
        if exist(base_folder, 'dir')
            all_items = dir(base_folder);
            for i = 1:length(all_items)
                if all_items(i).isdir && ~strcmp(all_items(i).name, '.') && ...
                   ~strcmp(all_items(i).name, '..') && ...
                   startsWith(all_items(i).name, step_name) && ...
                   ~strcmp(all_items(i).name, [step_name '_' timestamp])
                    cleanup_previous{end+1} = fullfile(base_folder, all_items(i).name);
                end
            end
            
            % Remove previous versions
            for i = 1:length(cleanup_previous)
                if exist(cleanup_previous{i}, 'dir')
                    fprintf('Removing previous version: %s\n', cleanup_previous{i});
                    try
                        rmdir(cleanup_previous{i}, 's');
                    catch ME
                        warning('Could not remove %s: %s', cleanup_previous{i}, ME.message);
                    end
                end
            end
        end
    end
    
    % Create new output folder
    if ~exist(output_folder, 'dir')
        mkdir(output_folder);
        fprintf('Created output folder: %s\n', output_folder);
    end
    
end

