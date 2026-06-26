function [timepoint_names, config_indices, ignored_names] = resolve_tissue_reg_timepoints_for_analysis(tissue_reg_path, config_folder_names)
%RESOLVE_TISSUE_REG_TIMEPOINTS_FOR_ANALYSIS Map TissueReg subfolders to brain_config indices.
%
%   Keeps only timepoint-like folder names (yymmdd with optional _suffix),
%   then maps them to indices in config_folder_names (brain_config.folder_names).

    fprintf('Step 6: Reading timepoints from %s\n', tissue_reg_path);

    all_folder_names = list_subdirectory_names(tissue_reg_path);
    is_timepoint_name = cellfun(@(name) ~isempty(regexp(name, '^\d{6}([_a-zA-Z]+)?$', 'once')), all_folder_names);
    ignored_names = all_folder_names(~is_timepoint_name);
    timepoint_names = all_folder_names(is_timepoint_name);

    if ~isempty(ignored_names)
        fprintf('Step 6: ignoring %d non-timepoint folder(s) under TissueReg:\n', numel(ignored_names));
        for idx = 1:numel(ignored_names)
            fprintf('  - %s\n', ignored_names{idx});
        end
    end

    config_folder_names = cellstr(config_folder_names(:));
    [is_in_config, config_indices] = ismember(timepoint_names, config_folder_names);

    if any(~is_in_config)
        unmatched = timepoint_names(~is_in_config);
        warning('Step 6: skipping %d TissueReg timepoint(s) not in brain_config.folder_names.', numel(unmatched));
        for idx = 1:numel(unmatched)
            fprintf('  - %s\n', unmatched{idx});
        end
        timepoint_names = timepoint_names(is_in_config);
        config_indices = config_indices(is_in_config);
    end
end
