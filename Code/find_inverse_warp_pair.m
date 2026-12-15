function inv_warp = find_inverse_warp_pair(forward_warp)
%FIND_INVERSE_WARP_PAIR  Resolve the inverse warp file for a forward warp.

    folder = fileparts(forward_warp);
    name = get_file_name(forward_warp);
    inv_name = strrep(name, '1Warp', '1InverseWarp');
    inv_path = fullfile(folder, inv_name);
    if exist(inv_path, 'file')
        inv_warp = inv_path;
        return;
    end

    candidates = dir(fullfile(folder, '*InverseWarp.nii*'));
    if isempty(candidates)
        error('find_inverse_warp_pair:MissingInverseWarp', ...
            'No inverse warp found for %s.', forward_warp);
    end

    base = strip_nii_ext(name);
    idx = find(contains({candidates.name}, base(1:min(20, end))), 1);
    if isempty(idx)
        idx = 1;
    end
    inv_warp = fullfile(candidates(idx).folder, candidates(idx).name);
end
