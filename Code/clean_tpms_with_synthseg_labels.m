function [tpm_folder, cleanup_applied] = clean_tpms_with_synthseg_labels( ...
        tpm_folder, input_image, brain_path, method_label, synthseg_options)
%CLEAN_TPMS_WITH_SYNTHSEG_LABELS Remove non-cerebral structures from Step 5.5 TPMs.
%
%   Uses SynthSeg label outputs to exclude cerebellum, brainstem, and
%   ventricles from c1-c3 TPMs used by tissue shrinkage.

    cleanup_applied = false;

    if nargin < 5 || isempty(synthseg_options)
        synthseg_options = default_step55_synthseg_options();
    end

    if ~has_shrinkage_tpm_classes(tpm_folder)
        warning('clean_tpms_with_synthseg_labels:MissingTPMs', ...
            'No c1-c3 TPMs found in %s. SynthSeg cleanup skipped.', tpm_folder);
        return;
    end

    marker_path = get_cleanup_marker_path(tpm_folder);
    if isfile(marker_path)
        cleanup_applied = true;
        return;
    end

    [label_path, cleanup_note] = resolve_step55_synthseg_label( ...
        tpm_folder, input_image, brain_path, method_label, synthseg_options);
    if isempty(label_path)
        warning('clean_tpms_with_synthseg_labels:FallbackToDefaultTPMs', ...
            ['Step 5.5 [%s]: SynthSeg cleanup skipped. %s ', ...
             'Default TPMs will be used.'], method_label, cleanup_note);
        return;
    end

    exclusion_mask = build_exclusion_mask_from_labels(label_path);
    apply_exclusion_mask_to_tpms(tpm_folder, exclusion_mask);
    write_cleanup_marker(marker_path, method_label, input_image, label_path, cleanup_note);
    cleanup_applied = true;
end

function options = default_step55_synthseg_options()
    options = struct();
    options.synthseg_cmd = 'mri_synthseg';
    options.num_threads = 8;
    options.use_robust = true;
    options.use_ct_mode = false;
    options.additional_flags = '';
    options.verbose = false;
    options.ants_apply_cmd = 'antsApplyTransforms';
    options.command_runner = 'auto';
    options.exclude_csf = true;
    options.fill_cerebellum_gaps = true;
    options.dilation_radius = 4;
    options.intensity_range_expansion = 0.2;
end

function marker_path = get_cleanup_marker_path(tpm_folder)
    marker_path = fullfile(tpm_folder, '.step55_synthseg_cleanup_applied.txt');
end

function [label_path, note] = resolve_step55_synthseg_label( ...
        tpm_folder, input_image, brain_path, method_label, synthseg_options)

    original_label_path = resolve_nifti_output_path(fullfile(tpm_folder, 'synthseg_seg.nii.gz'));
    resampled_label_path = resolve_nifti_output_path(fullfile(tpm_folder, 'synthseg_seg_desc-resampledToInput.nii.gz'));
    if isempty(original_label_path)
        original_label_path = fullfile(tpm_folder, 'synthseg_seg.nii.gz');
    end
    if isempty(resampled_label_path)
        resampled_label_path = fullfile(tpm_folder, 'synthseg_seg_desc-resampledToInput.nii.gz');
    end
    can_run_synthseg = synthseg_command_is_available(synthseg_options.synthseg_cmd);

    if can_run_synthseg
        if isfile(original_label_path)
            warning('clean_tpms_with_synthseg_labels:OverwritingSynthSeg', ...
                'Step 5.5 [%s]: Overwriting existing SynthSeg 1 mm label output in %s.', ...
                method_label, tpm_folder);
        end
        [~, label_path] = run_synthseg_for_brain_mask(input_image, tpm_folder, brain_path, synthseg_options);
        label_path = resample_synthseg_label_to_input(label_path, input_image, resampled_label_path, synthseg_options);
        note = 'SynthSeg rerun on branch input image and label resampled to TPM grid.';
        return;
    end

    if isfile(original_label_path)
        warning('clean_tpms_with_synthseg_labels:SynthSegUnavailableUsingOriginal', ...
            ['Step 5.5 [%s]: mri_synthseg is unavailable. Using existing 1 mm label output ', ...
             'and resampling it to the TPM grid.'], method_label);
        label_path = resample_synthseg_label_to_input(original_label_path, input_image, resampled_label_path, synthseg_options);
        note = 'mri_synthseg unavailable; reused existing 1 mm label output.';
        return;
    end

    if isfile(resampled_label_path)
        warning('clean_tpms_with_synthseg_labels:SynthSegUnavailableUsingResampled', ...
            ['Step 5.5 [%s]: mri_synthseg is unavailable and no 1 mm label output exists. ', ...
             'Using existing resampled label output directly.'], method_label);
        label_path = resampled_label_path;
        note = 'mri_synthseg unavailable; reused existing resampled label output.';
        return;
    end

    label_path = '';
    note = 'mri_synthseg is unavailable and no label outputs exist.';
end

function tf = synthseg_command_is_available(synthseg_cmd)
    probe_cmd = sprintf('%s --help', synthseg_cmd);
    try
        [status, ~] = run_external_probe_command(probe_cmd);
        tf = (status == 0);
    catch
        tf = false;
    end
end

function [status, cmdout] = run_external_probe_command(cmd)
    if isunix
        [status, cmdout] = unix(cmd);
    else
        [status, cmdout] = system(cmd);
    end
end

function resampled_label_path = resample_synthseg_label_to_input( ...
        label_path, input_image, requested_output_path, synthseg_options)

    output_nii = requested_output_path;
    if endsWith(output_nii, '.gz')
        output_nii = output_nii(1:end-3);
    end
    if isfile(requested_output_path)
        delete(requested_output_path);
    end
    if isfile(output_nii)
        delete(output_nii);
    end

    cmd_opts = struct();
    cmd_opts.ants_apply_cmd = synthseg_options.ants_apply_cmd;
    cmd_opts.command_runner = synthseg_options.command_runner;
    ants_reslice_to_reference(label_path, input_image, output_nii, 'NearestNeighbor', cmd_opts);
    resampled_label_path = resolve_nifti_output_path(output_nii);
    if isempty(resampled_label_path)
        error('clean_tpms_with_synthseg_labels:MissingResampledLabel', ...
            'Resampled SynthSeg label output was not created: %s', requested_output_path);
    end
    if endsWith(requested_output_path, '.nii.gz') && ~endsWith(resampled_label_path, '.nii.gz')
        gzip(resampled_label_path);
        delete(resampled_label_path);
        resampled_label_path = [resampled_label_path '.gz'];
    end
end

function exclusion_mask = build_exclusion_mask_from_labels(label_path)
    label_vol = double(niftiread(label_path));
    cerebellum_labels = [6, 7, 8, 45, 46, 47];
    ventricle_labels = [4, 5, 14, 15, 43, 44];
    brainstem_label = 16;
    excluded_labels = [cerebellum_labels, ventricle_labels, brainstem_label];
    exclusion_mask = ismember(label_vol, excluded_labels);
end

function apply_exclusion_mask_to_tpms(tpm_folder, exclusion_mask)
    class_prefixes = {'c1', 'c2', 'c3'};
    keep_mask = ~exclusion_mask;

    for class_idx = 1:numel(class_prefixes)
        tpm_path = resolve_first_matching_file(tpm_folder, [class_prefixes{class_idx} '*.nii*']);
        if isempty(tpm_path)
            error('clean_tpms_with_synthseg_labels:MissingTPMClass', ...
                'Missing %s tissue class in %s.', class_prefixes{class_idx}, tpm_folder);
        end
        tpm_info = niftiinfo(tpm_path);
        tpm_vol = double(niftiread(tpm_path));

        if ~isequal(size(tpm_vol), size(keep_mask))
            error('clean_tpms_with_synthseg_labels:GridMismatch', ...
                'SynthSeg label grid does not match TPM grid for %s.', tpm_path);
        end

        tpm_vol(~keep_mask) = 0;
        write_tpm_volume(tpm_path, tpm_info, tpm_vol);
    end
end

function tpm_path = resolve_first_matching_file(folder_path, pattern)
    files = dir(fullfile(folder_path, pattern));
    files = files(~[files.isdir]);
    if isempty(files)
        tpm_path = '';
        return;
    end
    tpm_path = fullfile(files(1).folder, files(1).name);
end

function write_tpm_volume(target_path, info, vol)
    output_nii = target_path;
    compressed = endsWith(target_path, '.gz');
    if compressed
        output_nii = target_path(1:end-3);
    end

    if isfield(info, 'AdditiveOffset')
        info = rmfield(info, 'AdditiveOffset');
    end
    if isfield(info, 'MultiplicativeScaling')
        info = rmfield(info, 'MultiplicativeScaling');
    end
    info.Datatype = 'single';
    info.BitsPerPixel = 32;

    if isfile(target_path)
        delete(target_path);
    end
    if isfile(output_nii)
        delete(output_nii);
    end

    niftiwrite(single(vol), output_nii, info, 'Compressed', compressed);
end

function write_cleanup_marker(marker_path, method_label, input_image, label_path, cleanup_note)
    fid = fopen(marker_path, 'w');
    if fid < 0
        error('clean_tpms_with_synthseg_labels:MarkerWriteFailed', ...
            'Could not write cleanup marker: %s', marker_path);
    end
    cleanup_obj = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fprintf(fid, 'method=%s\n', method_label);
    fprintf(fid, 'input_image=%s\n', input_image);
    fprintf(fid, 'label_path=%s\n', label_path);
    fprintf(fid, 'note=%s\n', cleanup_note);
end
