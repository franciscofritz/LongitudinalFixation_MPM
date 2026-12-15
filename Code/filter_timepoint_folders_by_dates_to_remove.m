function [kept_folders, removed_folders] = ...
        filter_timepoint_folders_by_dates_to_remove(timepoint_folders, brain_name)
%FILTER_TIMEPOINT_FOLDERS_BY_DATES_TO_REMOVE Drop get_dates_to_remove entries.
%   Matches exact folder name or YYMMDD prefix (e.g. 181102_is vs 181102).

    timepoint_folders = timepoint_folders(:);
    remove_lists = get_dates_to_remove(string(brain_name));
    blocked = string(remove_lists{1});
    if isempty(blocked)
        kept_folders = timepoint_folders;
        removed_folders = {};
        return;
    end

    keep = true(numel(timepoint_folders), 1);
    for i = 1:numel(timepoint_folders)
        folder_name = string(timepoint_folders{i});
        date_token = extract_folder_date_token(folder_name);
        if any(blocked == folder_name) || ...
                (~ismissing(date_token) && any(blocked == date_token))
            keep(i) = false;
        end
    end

    kept_folders = timepoint_folders(keep);
    removed_folders = timepoint_folders(~keep);
end

function date_token = extract_folder_date_token(folder_name)
    folder_name = char(folder_name);
    if numel(folder_name) >= 6 && all(isstrprop(folder_name(1:6), 'digit'))
        date_token = string(folder_name(1:6));
    else
        date_token = string(missing);
    end
end
