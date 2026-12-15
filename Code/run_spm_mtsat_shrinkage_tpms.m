function run_spm_mtsat_shrinkage_tpms(mtsat_source, tpm_output_folder)
%RUN_SPM_MTSAT_SHRINKAGE_TPMS SPM single-channel segmentation -> c1-c3 TPMs.

    spm('defaults', 'FMRI');

    paths = paths_config();
    segmentation_batch = load_and_fix_job_paths( ...
        {fullfile(paths.job_folder, 'get_tpms_from_mtsat_resamp_for_shrinkage_job.m')});

    [mtsat_nii, temp_dir] = prepare_mtsat_in_output_folder(mtsat_source, tpm_output_folder);
    if ~isempty(temp_dir)
        c = onCleanup(@() rmdir(temp_dir, 's')); %#ok<NASGU>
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

    error('run_spm_mtsat_shrinkage_tpms:UnsupportedMTsat', ...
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
