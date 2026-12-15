function opt_mtsat = find_optimized_mtsat_for_timepoint(opt_mtsat_paths, tp_name, cleaned)
%FIND_OPTIMIZED_MTSAT_FOR_TIMEPOINT  Match optimized-template MTsat to a timepoint.

    opt_mtsat = '';
    if isempty(opt_mtsat_paths)
        return;
    end
    names = cellfun(@get_file_name, opt_mtsat_paths, 'UniformOutput', false);
    idx = find_preferred_mtsat_match(names, contains(names, [tp_name '_']));
    if isempty(idx) && nargin >= 3 && ~isempty(cleaned)
        cleaned_base = strip_nii_ext(cleaned(1).name);
        idx = find_preferred_mtsat_match(names, contains(names, cleaned_base));
    end
    if isempty(idx) && nargin >= 3 && ~isempty(cleaned)
        cleaned_base = strrep(strip_nii_ext(cleaned(1).name), '_MTsat', '_headerRepaired_MTsat');
        idx = find_preferred_mtsat_match(names, contains(names, cleaned_base));
    end
    if ~isempty(idx)
        opt_mtsat = opt_mtsat_paths{idx};
    end
end

function idx = find_preferred_mtsat_match(names, mask)
    idx_all = find(mask);
    idx = [];
    if isempty(idx_all)
        return;
    end
    idx_repaired = idx_all(contains(names(idx_all), '_headerRepaired'));
    if ~isempty(idx_repaired)
        idx = idx_repaired(1);
    else
        idx = idx_all(1);
    end
end
