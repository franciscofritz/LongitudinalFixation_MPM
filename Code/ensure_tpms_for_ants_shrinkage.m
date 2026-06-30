function tpm_folder = ensure_tpms_for_ants_shrinkage( ...
        threshold_mpm_root, tpm_output_folder, brain_path, preprocessing_work_dir, analysis_date_prefix)
%ENSURE_TPMS_FOR_ANTS_SHRINKAGE c1-c3 on native first-PFA grid (ANTs JacDet -R).
%
%   B1: ThresholdMPM synthseg_seg resampled to native first-PFA MTsat.
%   B2: SPM segmentation on native first-PFA cleaned_masked_th_tr MTsat.
%   Does not use TissueReg tissue_classes (different grid / purpose).

    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    first_pfa_folder = shrinkage_ctx.first_pfa_folder;

    if ~exist(tpm_output_folder, 'dir')
        mkdir(tpm_output_folder);
    end
    if has_shrinkage_tpm_classes(tpm_output_folder)
        log_step55_segmentation_inputs('ANTs', 'using cached tissue classes', tpm_output_folder);
        tpm_folder = tpm_output_folder;
        return;
    end

    ref_mtsat = resolve_native_first_pfa_mtsat( ...
        threshold_mpm_root, first_pfa_folder, preprocessing_work_dir, analysis_date_prefix);
    first_pfa_threshold_dir = fullfile(threshold_mpm_root, first_pfa_folder);

    seg_file = resolve_synthseg_seg_file(first_pfa_threshold_dir);
    if ~isempty(seg_file)
        [~, basename_prefix] = fileparts(strip_nii_ext(get_file_name(ref_mtsat)));
        log_step55_segmentation_inputs('ANTs', ...
            'SynthSeg label map -> SPM tissue classes', seg_file, ref_mtsat);
        build_tpms_from_synthseg_seg(seg_file, tpm_output_folder, basename_prefix, ref_mtsat);
        if has_shrinkage_tpm_classes(tpm_output_folder)
            tpm_folder = tpm_output_folder;
            return;
        end
    end

    log_step55_segmentation_inputs('ANTs', ...
        'SPM single-channel segmentation on native MTsat', ref_mtsat, ref_mtsat);
    run_spm_mtsat_shrinkage_tpms(ref_mtsat, tpm_output_folder);

    if ~has_shrinkage_tpm_classes(tpm_output_folder)
        error('ensure_tpms_for_ants_shrinkage:TpmBuildFailed', ...
            'Could not create c1-c3 TPMs for ANTs shrinkage (first PFA %s).', first_pfa_folder);
    end
    tpm_folder = tpm_output_folder;
end
