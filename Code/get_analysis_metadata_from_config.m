function metadata = get_analysis_metadata_from_config(brain_config, folder_indices)
%GET_ANALYSIS_METADATA_FROM_CONFIG Get metadata for analysis from brain config
%
%   METADATA = get_analysis_metadata_from_config(BRAIN_CONFIG, FOLDER_INDICES)
%
%   Extracts analysis-ready metadata from brain config for specified folders.
%   This provides Time, Fixative, and FolderName information needed for
%   populating analysis tables.
%
%   Inputs:
%       brain_config - Brain configuration structure
%       folder_indices - Indices of folders to get metadata for (optional)
%                        If not provided, uses all folders marked for analysis
%
%   Outputs:
%       metadata - Structure with:
%           .time_days - Array of days (days_hh)
%           .fixative - Cell array of fixative names
%           .folder_names - Cell array of folder names
%           .folder_paths - Cell array of folder paths
%           .indices - Indices used (for reference)
%
%   This function ensures consistency: all analysis tables use the same
%   Time, Fixative, and FolderName values from the config file.

    if nargin < 2 || isempty(folder_indices)
        % Use folders marked for analysis
        if isfield(brain_config, 'analysis_folders_used')
            folder_indices = find(brain_config.analysis_folders_used);
        else
            % Fall back to in_analysis flag
            folder_indices = find(brain_config.in_analysis);
            if isempty(folder_indices)
                % Use all Nii_MPM folders if nothing marked
                folder_indices = find(brain_config.in_nii_mpm);
            end
        end
    end
    
    invalid_indices = folder_indices(folder_indices < 1 | ...
        folder_indices > numel(brain_config.folder_names));
    if ~isempty(invalid_indices)
        error('get_analysis_metadata_from_config:InvalidIndices', ...
            ['Invalid folder indices (%s). Map TissueReg folder names to ' ...
            'brain_config.folder_names before indexing metadata.'], ...
            mat2str(invalid_indices(:)'));
    end

    % Extract metadata for specified indices
    metadata = struct();
    metadata.time_days = brain_config.days_hh(folder_indices);
    
    % Handle fixative (can be cell array or other format)
    if iscell(brain_config.fixative)
        metadata.fixative = brain_config.fixative(folder_indices);
    else
        metadata.fixative = cellstr(brain_config.fixative(folder_indices));
    end
    
    metadata.folder_names = brain_config.folder_names(folder_indices);
    metadata.folder_paths = brain_config.folder_paths(folder_indices);
    metadata.indices = folder_indices;
    
    % Validate that we have complete data
    fixative_empty = cellfun(@isempty, metadata.fixative);
    folder_empty = cellfun(@isempty, metadata.folder_names);
    
    valid_mask = ~isnan(metadata.time_days) & ...
                 ~fixative_empty & ...
                 ~folder_empty;
    
    if any(~valid_mask)
        warning('Some folders have incomplete metadata. Using only complete entries.');
        valid_indices = find(valid_mask);
        metadata.time_days = metadata.time_days(valid_indices);
        metadata.fixative = metadata.fixative(valid_indices);
        metadata.folder_names = metadata.folder_names(valid_indices);
        metadata.folder_paths = metadata.folder_paths(valid_indices);
        metadata.indices = folder_indices(valid_indices);
    end
    
end

