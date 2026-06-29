function mtsat_path = resolve_spm_resamp_reference_mtsat(longreg_root, first_pfa_folder)
%RESOLVE_SPM_RESAMP_REFERENCE_MTSAT Autoalign r*MTsat*RESAMP for SPM shrinkage TPMs.

    search_roots = {
        fullfile(longreg_root, first_pfa_folder, 'derivatives', 'RESAMP')
        fullfile(longreg_root, first_pfa_folder)};

    patterns = {'r*MTsat*RESAMP.nii*', 'r*MTsat*RESAMP.nii'};
    for root_idx = 1:numel(search_roots)
        mtsat_path = first_matching_path(search_roots{root_idx}, patterns);
        if ~isempty(mtsat_path)
            return;
        end
        nested = dir(fullfile(search_roots{root_idx}, '**', 'r*MTsat*RESAMP.nii*'));
        nested = nested(~[nested.isdir]);
        if ~isempty(nested)
            mtsat_path = fullfile(nested(1).folder, nested(1).name);
            return;
        end
    end

    error('resolve_spm_resamp_reference_mtsat:NotFound', ...
        'No r*MTsat*RESAMP found under LongReg/%s. Run Step 5 autoalign first.', first_pfa_folder);
end
