function fp = find_timepoint_folder(folder_list, tp_name)
%FIND_TIMEPOINT_FOLDER  Match a timepoint folder name in a folder_list cell.

    fp = '';
    for k = 1:numel(folder_list)
        candidate = char(folder_list{k});
        [~, name] = fileparts(candidate);
        if strcmp(name, tp_name)
            fp = candidate;
            return;
        end
    end
end
