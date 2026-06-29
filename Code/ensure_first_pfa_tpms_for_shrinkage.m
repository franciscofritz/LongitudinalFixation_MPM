function tpm_folder = ensure_first_pfa_tpms_for_shrinkage( ...
        threshold_mpm_folder, tpm_output_folder, brain_path, tissue_reg_root, params)
%ENSURE_FIRST_PFA_TPMS_FOR_SHRINKAGE Resolve c1-c3 TPMs for tissue shrinkage (first PFA).
%
%   Resolution order:
%     (A) Step 4-N {TissueReg}/{first_pfa}/tissue_classes
%     (B0) Existing tpms_first_pfa cache
%     (B1) Step-3 synthseg_seg -> build_tpms_from_synthseg_seg in tpms_first_pfa
%     (B2) SPM single-channel MTsat segmentation (ex-vivo TPM job)
%
%   Requires Step 4-N outputs (tissue_reg_root, ANTs composites validated upstream).
%   Does not call mri_synthseg.

    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    first_pfa_folder = shrinkage_ctx.first_pfa_folder;

    step4_tissue_classes = fullfile(tissue_reg_root, first_pfa_folder, 'tissue_classes');
    if has_shrinkage_tpm_classes(step4_tissue_classes)
        disp(['. Using Step 4 tissue_classes for shrinkage: ' step4_tissue_classes]);
        tpm_folder = step4_tissue_classes;
        return;
    end

    if ~exist(tpm_output_folder, 'dir')
        mkdir(tpm_output_folder);
    end
    if has_shrinkage_tpm_classes(tpm_output_folder)
        disp(['. Using cached first-PFA TPMs in ' tpm_output_folder]);
        tpm_folder = tpm_output_folder;
        return;
    end

    first_pfa_threshold_dir = fullfile(threshold_mpm_folder, first_pfa_folder);
    if ~exist(first_pfa_threshold_dir, 'dir')
        error('ensure_first_pfa_tpms_for_shrinkage:MissingThresholdFolder', ...
            'ThresholdMPM folder not found: %s', first_pfa_threshold_dir);
    end

    seg_file = resolve_synthseg_seg_file(first_pfa_threshold_dir);
    if ~isempty(seg_file)
        basename_prefix = resolve_tpm_basename_prefix( ...
            tissue_reg_root, first_pfa_folder, first_pfa_threshold_dir);
        disp(['. Building shrinkage TPMs from synthseg_seg (B1): ' seg_file]);
        build_tpms_from_synthseg_seg(seg_file, tpm_output_folder, basename_prefix);
        if has_shrinkage_tpm_classes(tpm_output_folder)
            tpm_folder = tpm_output_folder;
            return;
        end
    end

    mtsat_file = find_first_mtsat_file(first_pfa_threshold_dir);
    disp(['. Building shrinkage TPMs via SPM single-channel segmentation (B2): ' mtsat_file]);
    run_spm_mtsat_shrinkage_tpms(mtsat_file, tpm_output_folder);

    if ~has_shrinkage_tpm_classes(tpm_output_folder)
        error('ensure_first_pfa_tpms_for_shrinkage:TpmBuildFailed', ...
            'Could not create c1-c3 TPMs for first PFA %s. Check Step 3/4-N outputs.', first_pfa_folder);
    end
    tpm_folder = tpm_output_folder;
end

function basename_prefix = resolve_tpm_basename_prefix(tissue_reg_root, first_pfa_folder, threshold_dir)
    ref_out_dir = fullfile(tissue_reg_root, first_pfa_folder);
    ref_mpm = first_matching_mpm_in_folder(ref_out_dir);
    if ~isempty(ref_mpm)
        basename_prefix = strip_nii_ext(get_file_name(ref_mpm));
        return;
    end
    mtsat_file = find_first_mtsat_file(threshold_dir);
    [~, basename_prefix] = fileparts(strip_nii_ext(get_file_name(mtsat_file)));
end

function ref_mpm = first_matching_mpm_in_folder(folder_path)
    ref_mpm = '';
    if ~exist(folder_path, 'dir')
        return;
    end
    patterns = {
        'anLR_*MTsat.nii*', 'optAntsLR*MTsat*.nii*', ...
        'anLR_*R1.nii*', 'optAntsLR*R1*.nii*'};
    for k = 1:numel(patterns)
        files = dir(fullfile(folder_path, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            ref_mpm = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
end

function mtsat_file = find_first_mtsat_file(folder)
    patterns = {'cleaned_masked_tr_*MTsat.nii*', 'cleaned_masked_th_*MTsat.nii*', 'cleaned_*MTsat.nii*'};
    for k = 1:numel(patterns)
        files = dir(fullfile(folder, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            mtsat_file = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
    error('ensure_first_pfa_tpms_for_shrinkage:NoMTsat', ...
        'No cleaned MTsat found in %s.', folder);
end

function run_spm_mtsat_shrinkage_tpms(mtsat_source, tpm_output_folder)
    spm('defaults', 'FMRI');

    paths = paths_config();
    segmentation_batch = load_and_fix_job_paths( ...
        {fullfile(paths.job_folder, 'batch_seg_mtsat_shrinkage_job.m')});

    [mtsat_nii, temp_dir] = prepare_mtsat_in_output_folder(mtsat_source, tpm_output_folder);
    if ~isempty(temp_dir)
        cleanup_temp = onCleanup(@() rmdir(temp_dir, 's'));
    end

    inputs = { {mtsat_nii} };
    spm_jobman('run', segmentation_batch, inputs{:});

    compress_shrinkage_tissue_classes(tpm_output_folder);
end

function [mtsat_nii, temp_dir] = prepare_mtsat_in_output_folder(mtsat_source, tpm_output_folder)
    temp_dir = '';
    if endsWith(mtsat_source, '.gz')
        [uncompressed, temp_dir] = decompress_nifti_gz(mtsat_source);
        [~, base_name, ~] = fileparts(uncompressed);
        mtsat_nii = fullfile(tpm_output_folder, [base_name '.nii']);
        copyfile(uncompressed, mtsat_nii);
        return;
    end

    [~, base_name, ext] = fileparts(mtsat_source);
    if strcmp(ext, '.nii')
        mtsat_nii = fullfile(tpm_output_folder, [base_name ext]);
        if ~strcmp(mtsat_source, mtsat_nii)
            copyfile(mtsat_source, mtsat_nii);
        end
        return;
    end

    error('ensure_first_pfa_tpms_for_shrinkage:UnsupportedMTsat', ...
        'Expected .nii or .nii.gz MTsat file: %s', mtsat_source);
end

function compress_shrinkage_tissue_classes(tpm_output_folder)
    segments = dir(fullfile(tpm_output_folder, 'c*.nii'));
    for seg_idx = 1:numel(segments)
        seg_path = fullfile(segments(seg_idx).folder, segments(seg_idx).name);
        seg_name = segments(seg_idx).name;
        if startsWith(seg_name, 'c1') || startsWith(seg_name, 'c2') || startsWith(seg_name, 'c3')
            gzip(seg_path);
            delete(seg_path);
        end
    end
end
