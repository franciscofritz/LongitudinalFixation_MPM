function tpm_folder = ensure_tpms_for_spm_shrinkage( ...
        longreg_root, tpm_output_folder, brain_path)
%ENSURE_TPMS_FOR_SPM_SHRINKAGE c1-c3 on LongReg RESAMP grid (cleaned*MTsat*RESAMP).
%
%   Prefers autoalign c1-c3 under LongReg/{first_pfa}; resamples to RESAMP
%   reference if needed. Fallback: SPM on cleaned*MTsat*RESAMP, then optional
%   SynthSeg label cleanup of cerebellum, brainstem, and ventricles.

    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    first_pfa_folder = shrinkage_ctx.first_pfa_folder;

    if ~exist(tpm_output_folder, 'dir')
        mkdir(tpm_output_folder);
    end

    ref_mtsat = resolve_spm_resamp_reference_mtsat(longreg_root, first_pfa_folder);
    source_tpm_dir = find_autoalign_tpm_source_dir(longreg_root, first_pfa_folder);

    if has_shrinkage_tpm_classes(tpm_output_folder)
        warning('ensure_tpms_for_spm_shrinkage:UsingCachedTPMs', ...
            'Using cached SPM shrinkage TPMs in %s. Delete this folder to rebuild.', tpm_output_folder);
        log_step55_segmentation_inputs('SPM', 'using cached tissue classes', tpm_output_folder);
        [tpm_folder, ~] = clean_tpms_with_synthseg_labels( ...
            tpm_output_folder, ref_mtsat, brain_path, 'SPM');
        return;
    end

    if ~isempty(source_tpm_dir) && has_shrinkage_tpm_classes(source_tpm_dir)
        autoalign_files = list_tpm_class_files_in_dir(source_tpm_dir);
        log_step55_segmentation_inputs('SPM', ...
            'autoalign tissue classes (resampled to RESAMP grid if needed)', ...
            autoalign_files, ref_mtsat);
        copy_or_resample_tpm_classes(source_tpm_dir, tpm_output_folder, ref_mtsat);
        [tpm_output_folder, ~] = clean_tpms_with_synthseg_labels( ...
            tpm_output_folder, ref_mtsat, brain_path, 'SPM');
        if has_shrinkage_tpm_classes(tpm_output_folder)
            tpm_folder = tpm_output_folder;
            return;
        end
    end

    log_step55_segmentation_inputs('SPM', ...
        'SPM single-channel segmentation on RESAMP MTsat', ref_mtsat, ref_mtsat);
    run_spm_mtsat_shrinkage_tpms(ref_mtsat, tpm_output_folder);
    [tpm_output_folder, ~] = clean_tpms_with_synthseg_labels( ...
        tpm_output_folder, ref_mtsat, brain_path, 'SPM');

    if ~has_shrinkage_tpm_classes(tpm_output_folder)
        error('ensure_tpms_for_spm_shrinkage:TpmBuildFailed', ...
            'Could not create c1-c3 TPMs for SPM shrinkage (first PFA %s).', first_pfa_folder);
    end
    tpm_folder = tpm_output_folder;
end

function source_dir = find_autoalign_tpm_source_dir(longreg_root, first_pfa_folder)
    source_dir = '';
    candidate_dirs = {
        fullfile(longreg_root, first_pfa_folder, 'derivatives', 'RESAMP')
        fullfile(longreg_root, first_pfa_folder)};

    for dir_idx = 1:numel(candidate_dirs)
        if has_shrinkage_tpm_classes(candidate_dirs{dir_idx})
            source_dir = candidate_dirs{dir_idx};
            return;
        end
    end

    nested_c1 = dir(fullfile(longreg_root, first_pfa_folder, '**', 'c1*.nii*'));
    nested_c1 = nested_c1(~[nested_c1.isdir]);
    if ~isempty(nested_c1)
        source_dir = nested_c1(1).folder;
    end
end

function paths = list_tpm_class_files_in_dir(tpm_dir)
    class_prefixes = {'c1', 'c2', 'c3'};
    paths = cell(1, numel(class_prefixes));
    for class_idx = 1:numel(class_prefixes)
        files = dir(fullfile(tpm_dir, [class_prefixes{class_idx} '*.nii*']));
        files = files(~[files.isdir]);
        if ~isempty(files)
            paths{class_idx} = fullfile(files(1).folder, files(1).name);
        else
            paths{class_idx} = '';
        end
    end
    paths = paths(~cellfun(@isempty, paths));
end

function copy_or_resample_tpm_classes(source_dir, output_dir, ref_mtsat)
    if ~exist(output_dir, 'dir')
        mkdir(output_dir);
    end

    class_prefixes = {'c1', 'c2', 'c3'};
    [~, ref_base, ref_ext] = fileparts(ref_mtsat);
    if strcmp(ref_ext, '.gz')
        [~, ref_base, ~] = fileparts(ref_base);
    end

    for class_idx = 1:numel(class_prefixes)
        src_files = dir(fullfile(source_dir, [class_prefixes{class_idx} '*.nii*']));
        src_files = src_files(~[src_files.isdir]);
        if isempty(src_files)
            error('ensure_tpms_for_spm_shrinkage:MissingClass', ...
                'No %s tissue class in %s.', class_prefixes{class_idx}, source_dir);
        end
        src_path = fullfile(src_files(1).folder, src_files(1).name);
        out_path = fullfile(output_dir, [class_prefixes{class_idx} '_' ref_base '.nii']);

        if nifti_volumes_share_grid(src_path, ref_mtsat)
            copyfile(src_path, out_path);
        else
            ants_reslice_to_reference(src_path, ref_mtsat, out_path, 'NearestNeighbor');
        end
        if exist(out_path, 'file')
            gzip(out_path);
            delete(out_path);
        end
    end
end
