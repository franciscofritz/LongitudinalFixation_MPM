function tpm_folder = ensure_tpms_for_ants_shrinkage( ...
        threshold_mpm_root, tpm_output_folder, brain_path, preprocessing_work_dir, analysis_date_prefix)
%ENSURE_TPMS_FOR_ANTS_SHRINKAGE c1-c3 on native first-PFA grid (ANTs JacDet -R).
%
%   SPM single-channel segmentation on native first-PFA cleaned_masked_th_tr MTsat,
%   followed by optional SynthSeg label cleanup of cerebellum, brainstem, and ventricles.

    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    first_pfa_folder = shrinkage_ctx.first_pfa_folder;

    if ~exist(tpm_output_folder, 'dir')
        mkdir(tpm_output_folder);
    end

    ref_mtsat = resolve_native_first_pfa_mtsat( ...
        threshold_mpm_root, first_pfa_folder, preprocessing_work_dir, analysis_date_prefix);

    if has_shrinkage_tpm_classes(tpm_output_folder)
        warning('ensure_tpms_for_ants_shrinkage:UsingCachedTPMs', ...
            ['Using cached ANTs shrinkage TPMs in %s. Delete this folder to rebuild ', ...
             'with SPM soft tissue probability maps.'], tpm_output_folder);
        log_step55_segmentation_inputs('ANTs', 'using cached tissue classes', tpm_output_folder);
        [tpm_folder, ~] = clean_tpms_with_synthseg_labels( ...
            tpm_output_folder, ref_mtsat, brain_path, 'ANTs');
        return;
    end

    log_step55_segmentation_inputs('ANTs', ...
        'SPM single-channel segmentation on native MTsat', ref_mtsat, ref_mtsat);
    run_spm_mtsat_shrinkage_tpms(ref_mtsat, tpm_output_folder);
    [tpm_output_folder, ~] = clean_tpms_with_synthseg_labels( ...
        tpm_output_folder, ref_mtsat, brain_path, 'ANTs');

    if ~has_shrinkage_tpm_classes(tpm_output_folder)
        error('ensure_tpms_for_ants_shrinkage:TpmBuildFailed', ...
            'Could not create c1-c3 TPMs for ANTs shrinkage (first PFA %s).', first_pfa_folder);
    end
    tpm_folder = tpm_output_folder;
end
