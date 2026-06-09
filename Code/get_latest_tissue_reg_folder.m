function [folder_name, yyymmdd] = get_latest_tissue_reg_folder(brain_path)
%GET_LATEST_TISSUE_REG_FOLDER Find the latest YYMMDD_TissueReg folder by date
%
%   [FOLDER_NAME, YYMMDD] = get_latest_tissue_reg_folder(BRAIN_PATH)
%
%   Searches for folders matching *_TissueReg in the brain folder,
%   parses the YYMMDD prefix, and returns the one with the latest date.
%   If 260108_TissueReg and 250515_TissueReg exist, returns 260108_TissueReg.
%
%   Inputs:
%       brain_path - Path to brain folder (e.g. Brain1)
%
%   Outputs:
%       folder_name - Name of the latest TissueReg folder (e.g. '260108_TissueReg')
%       yyymmdd    - Date string (e.g. '260108') or empty if none found

    folder_name = '';
    yyymmdd = '';

    brain_abs = get_absolute_path(brain_path);
    list = dir(fullfile(brain_abs, '*_TissueReg'));

    if isempty(list)
        return;
    end

    % Keep only directories
    list = list([list.isdir]);
    names = {list.name};

    % Parse YYMMDD from folder name (first 6 chars, e.g. 260108_TissueReg)
    dates = zeros(1, numel(names));
    valid = false(1, numel(names));
    for k = 1:numel(names)
        n = names{k};
        if length(n) >= 6
            d = n(1:6);
            if all(isstrprop(d, 'digit'))
                dates(k) = str2double(d);
                valid(k) = true;
            end
        end
    end

    if ~any(valid)
        % Fallback: use first folder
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
