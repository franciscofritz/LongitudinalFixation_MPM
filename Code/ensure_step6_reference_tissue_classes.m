function tissue_classes_folder = ensure_step6_reference_tissue_classes( ...
        tissue_reg_root, brain_path, threshold_mpm_root)
%ENSURE_STEP6_REFERENCE_TISSUE_CLASSES TPMs on native TissueReg reference grid.
%
%   Location: TissueReg/{ref_tp}/tissue_classes
%   ref_tp = in-situ if present, else first PFA (Brain5).
%   SPM segmentation on native anLR_*MTsat in TissueReg (soft TPMs).

    brain_config = load_brain_config(brain_path);
    ref_tp = resolve_tissue_reg_reference_timepoint(brain_config);
    ref_tissue_reg_dir = fullfile(tissue_reg_root, ref_tp);
    tissue_classes_folder = fullfile(ref_tissue_reg_dir, 'tissue_classes');

    if has_shrinkage_tpm_classes(tissue_classes_folder)
        warning('ensure_step6_reference_tissue_classes:UsingCachedTPMs', ...
            ['Using cached Step 6 tissue_classes in %s. Delete this folder to rebuild ', ...
             'with SPM soft tissue probability maps.'], tissue_classes_folder);
        disp(['Step 6: Using reference tissue_classes: ' tissue_classes_folder]);
        return;
    end

    if ~exist(ref_tissue_reg_dir, 'dir')
        error('ensure_step6_reference_tissue_classes:MissingTissueRegFolder', ...
            'TissueReg reference folder not found: %s. Run Step 4-N first.', ref_tissue_reg_dir);
    end

    ref_mtsat = resolve_anlr_mtsat_in_tissue_reg(tissue_reg_root, ref_tp);

    disp(['Step 6: Creating tissue_classes via SPM on native anLR MTsat for ' ref_tp]);
    run_spm_mtsat_shrinkage_tpms(ref_mtsat, tissue_classes_folder);

    if ~has_shrinkage_tpm_classes(tissue_classes_folder)
        error('ensure_step6_reference_tissue_classes:BuildFailed', ...
            'Could not create tissue_classes under %s.', tissue_classes_folder);
    end
end
