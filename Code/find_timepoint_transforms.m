function [aff, wrp] = find_timepoint_transforms(opt_mtsat, genericTransf_files, warpFwd_files)
%FIND_TIMEPOINT_TRANSFORMS  Pair affine and forward warp with an optimized MTsat.

    aff = '';
    wrp = '';
    if isempty(opt_mtsat)
        return;
    end
    opt_base = strip_nii_ext(get_file_name(opt_mtsat));
    generic_names = {genericTransf_files.name};
    warp_names = {warpFwd_files.name};
    candidate_bases = {opt_base, strrep(opt_base, '_headerRepaired', '')};
    if ~contains(opt_base, '_headerRepaired')
        candidate_bases{end+1} = strrep(opt_base, '_MTsat', '_headerRepaired_MTsat');
    end
    idx_aff = [];
    idx_wrp = [];
    for k = 1:numel(candidate_bases)
        idx_aff = find(contains(generic_names, candidate_bases{k}), 1);
        idx_wrp = find(contains(warp_names, candidate_bases{k}), 1);
        if ~isempty(idx_aff) && ~isempty(idx_wrp)
            break;
        end
    end
    if ~isempty(idx_aff)
        aff = fullfile(genericTransf_files(idx_aff).folder, genericTransf_files(idx_aff).name);
    end
    if ~isempty(idx_wrp)
        wrp = fullfile(warpFwd_files(idx_wrp).folder, warpFwd_files(idx_wrp).name);
    end
end
