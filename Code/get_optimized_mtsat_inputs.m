function paths = get_optimized_mtsat_inputs(output_path_prep)
%GET_OPTIMIZED_MTSAT_INPUTS  List cleaned MTsat images used for ANTs template prep.

    files = dir(fullfile(output_path_prep, '*cleaned*MTsat.nii*'));
    files = files(~[files.isdir]);
    keep = true(numel(files), 1);
    for k = 1:numel(files)
        if contains(files(k).name, 'Warped') || startsWith(files(k).name, 'anLR_input')
            keep(k) = false;
        end
    end
    files = files(keep);
    paths = {};

    list_path = fullfile(output_path_prep, 'input_list.txt');
    if exist(list_path, 'file')
        fid = fopen(list_path, 'r');
        listed = textscan(fid, '%s', 'Delimiter', '\n');
        fclose(fid);
        for i = 1:numel(listed{1})
            listed_name = get_file_name(listed{1}{i});
            idx = find(strcmp({files.name}, listed_name), 1);
            if ~isempty(idx)
                local_path = fullfile(files(idx).folder, files(idx).name);
                if ~any(strcmp(paths, local_path))
                    paths{end+1} = local_path; %#ok<AGROW>
                end
            elseif exist(listed{1}{i}, 'file')
                paths{end+1} = listed{1}{i}; %#ok<AGROW>
            end
        end
    end

    for k = 1:numel(files)
        local_path = fullfile(files(k).folder, files(k).name);
        if ~any(strcmp(paths, local_path))
            paths{end+1} = local_path; %#ok<AGROW>
        end
    end
end
