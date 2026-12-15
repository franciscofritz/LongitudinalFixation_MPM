function [folder_name, time_days, fixative_name] = ...
        get_latest_eligible_pfa_timepoint(brain_config, brain_name)
%GET_LATEST_ELIGIBLE_PFA_TIMEPOINT Last PFA in brain_config after exclusions.
%   Among fixative labels containing 'PFA', exclude get_dates_to_remove
%   folders, then take max days_hh. Does not check that the folder exists
%   on disk (caller must, per option B).

    brain_name = char(string(brain_name));

    if ~isfield(brain_config, 'folder_names') || ~isfield(brain_config, 'days_hh')
        error('get_latest_eligible_pfa_timepoint:MissingConfig', ...
            'brain_config must contain folder_names and days_hh.');
    end

    folder_names = brain_config.folder_names;
    if ~iscell(folder_names)
        folder_names = cellstr(folder_names);
    end
    folder_names = folder_names(:);

    days_hh = double(brain_config.days_hh(:));

    if isfield(brain_config, 'fixative')
        if iscell(brain_config.fixative)
            fixative_names = brain_config.fixative(:);
        else
            fixative_names = cellstr(brain_config.fixative);
            fixative_names = fixative_names(:);
        end
    else
        error('get_latest_eligible_pfa_timepoint:MissingFixative', ...
            'brain_config has no fixative field.');
    end

    if numel(folder_names) ~= numel(days_hh) || numel(folder_names) ~= numel(fixative_names)
        error('get_latest_eligible_pfa_timepoint:LengthMismatch', ...
            'folder_names, days_hh, and fixative must have the same length.');
    end

    is_pfa = false(numel(folder_names), 1);
    for i = 1:numel(folder_names)
        is_pfa(i) = contains(string(fixative_names{i}), 'PFA', 'IgnoreCase', true);
    end

    [eligible_folders, ~] = filter_timepoint_folders_by_dates_to_remove( ...
        folder_names(is_pfa), brain_name);
    if isempty(eligible_folders)
        error('get_latest_eligible_pfa_timepoint:NoEligiblePFA', ...
            'No eligible PFA timepoints for %s after get_dates_to_remove.', ...
            brain_name);
    end

    eligible_mask = ismember(string(folder_names), string(eligible_folders)) & is_pfa;
    eligible_days = days_hh(eligible_mask);
    eligible_idx = find(eligible_mask);
    [time_days, local_idx] = max(eligible_days);
    cfg_idx = eligible_idx(local_idx);

    folder_name = folder_names{cfg_idx};
    fixative_name = char(string(fixative_names{cfg_idx}));
end
