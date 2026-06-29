function tissue_classes_folder = ensure_step6_reference_tissue_classes( ...
        tissue_reg_root, brain_path, threshold_mpm_root)
%ENSURE_STEP6_REFERENCE_TISSUE_CLASSES TPMs on native TissueReg reference grid.
%
%   Location: TissueReg/{ref_tp}/tissue_classes
%   ref_tp = in-situ if present, else first PFA (Brain5).
%   B1: ThresholdMPM synthseg_seg -> resample to native anLR_*MTsat in TissueReg.
%   B2: SPM on native anLR_*MTsat in TissueReg.

    brain_config = load_brain_config(brain_path);
    ref_tp = resolve_tissue_reg_reference_timepoint(brain_config);
    ref_tissue_reg_dir = fullfile(tissue_reg_root, ref_tp);
    tissue_classes_folder = fullfile(ref_tissue_reg_dir, 'tissue_classes');

    if has_shrinkage_tpm_classes(tissue_classes_folder)
        disp(['Step 6: Using reference tissue_classes: ' tissue_classes_folder]);
        return;
    end

    if ~exist(ref_tissue_reg_dir, 'dir')
        error('ensure_step6_reference_tissue_classes:MissingTissueRegFolder', ...
            'TissueReg reference folder not found: %s. Run Step 4-N first.', ref_tissue_reg_dir);
    end

    ref_mtsat = resolve_anlr_mtsat_in_tissue_reg(tissue_reg_root, ref_tp);
    threshold_ref_dir = fullfile(threshold_mpm_root, ref_tp);
    [~, basename_prefix] = fileparts(strip_nii_ext(get_file_name(ref_mtsat)));

    seg_file = '';
    if exist(threshold_ref_dir, 'dir')
        seg_file = resolve_synthseg_seg_file(threshold_ref_dir);
    end

    if ~isempty(seg_file)
        disp(['Step 6: Creating tissue_classes from synthseg_seg for ' ref_tp]);
        build_tpms_from_synthseg_seg(seg_file, tissue_classes_folder, basename_prefix, ref_mtsat);
    else
        disp(['Step 6: Creating tissue_classes via SPM on native anLR MTsat for ' ref_tp]);
        run_spm_mtsat_shrinkage_tpms(ref_mtsat, tissue_classes_folder);
    end

    if ~has_shrinkage_tpm_classes(tissue_classes_folder)
        error('ensure_step6_reference_tissue_classes:BuildFailed', ...
            'Could not create tissue_classes under %s.', tissue_classes_folder);
    end
end
