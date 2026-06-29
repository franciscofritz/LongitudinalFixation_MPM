function file_path = first_matching_path(folder_path, patterns)
%FIRST_MATCHING_PATH First file matching any glob pattern in folder_path.

    file_path = '';
    if nargin < 2 || isempty(folder_path) || ~exist(folder_path, 'dir')
        return;
    end
    for k = 1:numel(patterns)
        files = dir(fullfile(folder_path, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            file_path = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
end
