function mtsat_path = resolve_anlr_mtsat_in_tissue_reg(tissue_reg_root, ref_tp_folder)
%RESOLVE_ANLR_MTSAT_IN_TISSUE_REG Native reference MTsat in TissueReg (anLR_* copy).

    ref_dir = fullfile(tissue_reg_root, ref_tp_folder);
    if ~exist(ref_dir, 'dir')
        error('resolve_anlr_mtsat_in_tissue_reg:MissingFolder', ...
            'TissueReg folder not found: %s', ref_dir);
    end

    patterns = {
        'anLR_*MTsat.nii*'
        'optAntsLR*MTsat*.nii*'
        'anLR_*R1.nii*'
        'optAntsLR*R1*.nii*'};
    mtsat_path = first_matching_path(ref_dir, patterns);
    if isempty(mtsat_path)
        error('resolve_anlr_mtsat_in_tissue_reg:NoReferenceMPM', ...
            'No anLR reference MPM found in %s.', ref_dir);
    end
end
