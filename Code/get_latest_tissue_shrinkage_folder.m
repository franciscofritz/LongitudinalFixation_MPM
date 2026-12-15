function [folder_name, yyymmdd] = get_latest_tissue_shrinkage_folder(brain_path)
%GET_LATEST_TISSUE_SHRINKAGE_FOLDER Latest YYMMDD_TissueShrinkage folder in a brain directory.

    folder_name = '';
    yyymmdd = '';

    brain_abs = get_absolute_path(brain_path);
    list = dir(fullfile(brain_abs, '*_TissueShrinkage'));
    if isempty(list)
        return;
    end

    list = list([list.isdir]);
    names = {list.name};

    dates = zeros(1, numel(names));
    valid = false(1, numel(names));
    for k = 1:numel(names)
        name = names{k};
        if length(name) >= 6
            date_prefix = name(1:6);
            if all(isstrprop(date_prefix, 'digit'))
                dates(k) = str2double(date_prefix);
                valid(k) = true;
            end
        end
    end

    if ~any(valid)
        folder_name = names{1};
        if length(folder_name) >= 6
            yyymmdd = folder_name(1:6);
        end
        return;
    end

    dates = dates(valid);
    names = names(valid);
    [~, idx] = max(dates);
    folder_name = names{idx};
    yyymmdd = folder_name(1:6);
end
