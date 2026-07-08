function mtsat_path = resolve_spm_resamp_reference_mtsat(longreg_root, first_pfa_folder)
%RESOLVE_SPM_RESAMP_REFERENCE_MTSAT Autoalign RESAMP MTsat for SPM shrinkage TPMs.
% Prefers cleaned*MTsat*RESAMP* (no leading r); accepts legacy r*MTsat*RESAMP*.

    tp_folder = fullfile(longreg_root, first_pfa_folder);
    [~, mtsat_path] = find_longreg_resampled_mtsat(tp_folder);
    if isempty(mtsat_path)
        error('resolve_spm_resamp_reference_mtsat:NotFound', ...
            ['No cleaned*MTsat*RESAMP* (or legacy r*MTsat*RESAMP*) under LongReg/%s. ' ...
            'Run Step 5 autoalign first.'], first_pfa_folder);
    end
end
