function synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix, reference_image_path, resample_opts)
%SYNTHSEG_TO_SPM_TISSUE_CLASSES Convert SynthSeg output to SPM-style tissue classes (c1-c5)
%
%   synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix)
%   synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix, reference_image_path)
%   synthseg_to_spm_tissue_classes(..., resample_opts)
%
%   resample_opts (optional struct):
%     .ants_apply_cmd, .command_runner
%
%   Reads a SynthSeg segmentation (FreeSurfer aseg labels) and writes SPM-like
%   tissue class probability maps:
%     c1: cerebral cortical gray matter
%     c2: cerebral white matter
%     c3: deep gray matter (subcortical)
%     c4: whole cerebellum
%     c5: CSF + ventricles
%
%   Inputs:
%     seg_file             - Path to synthseg_seg.nii or .nii.gz
%     output_folder        - Folder to write c1_, c2_, c3_, c4_, c5_*.nii
%     basename_prefix      - Optional prefix for output (e.g. cleaned_masked_tr_...MTsat)
%                             If empty, uses 'synthseg'. Output: c1_<prefix>.nii, etc.
%     reference_image_path - Optional. If provided, c1-c5 are resampled to this image's
%                             size/resolution (e.g. warped MTsat in TissueReg) so TPMs
%                             match the pipeline's working space instead of SynthSeg's 1 mm.

    if nargin < 3 || isempty(basename_prefix)
        basename_prefix = 'synthseg';
    end
    if nargin < 4
        reference_image_path = '';
    end
    if nargin < 5 || isempty(resample_opts)
        resample_opts = struct();
    end
    if ~isfield(resample_opts, 'ants_apply_cmd') || isempty(resample_opts.ants_apply_cmd)
        resample_opts.ants_apply_cmd = 'antsApplyTransforms';
    end
    if ~isfield(resample_opts, 'command_runner') || isempty(resample_opts.command_runner)
        resample_opts.command_runner = 'auto';
    end

    % FreeSurfer aseg labels -> SPM tissue classes (per FreeSurferColorLUT)
    c1_labels = [3, 42];   % cortical GM (left/right cerebral cortex)
    c2_labels = [2, 41];   % cerebral WM
    c3_labels = [10, 11, 12, 13, 17, 18, 26, 28, 48, 49, 50, 51, 52, 58, 60];  % deep GM (excl. 47 = Right-Cerebellum-Cortex)
    c4_labels = [6, 7, 8, 45, 46, 47];   % cerebellum: 6/45 Exterior, 7/46 WM, 8/47 cortex (left/right)
    c5_labels = [4, 5, 14, 15, 24, 31, 43, 44, 63];  % CSF + ventricles

    decompress_temp_dir = '';
    if endsWith(seg_file, '.gz')
        [seg_file, decompress_temp_dir] = decompress_nifti_gz(seg_file);
    end

    try
        seg_info = niftiinfo(seg_file);
        seg_data = double(niftiread(seg_file));

        use_reference = ~isempty(reference_image_path) && isfile(reference_image_path);
        if use_reference
            target_info = niftiinfo(reference_image_path);
            if ~isequal(seg_info.ImageSize(1:3), target_info.ImageSize(1:3)) || ...
               any(abs(seg_info.PixelDimensions(1:3) - target_info.PixelDimensions(1:3)) > 0.01)
                do_resample = true;
            else
                do_resample = false;
            end
        else
            do_resample = false;
        end

        if ~exist(output_folder, 'dir')
            mkdir(output_folder);
        end

        for ci = 1:5
            switch ci
                case 1, labels = c1_labels;
                case 2, labels = c2_labels;
                case 3, labels = c3_labels;
                case 4, labels = c4_labels;
                case 5, labels = c5_labels;
            end
            mask = false(size(seg_data));
            for L = labels
                mask = mask | (seg_data == L);
            end
            mask = double(mask);

            if do_resample
                vol_resampled = resample_volume_to_reference(mask, seg_info, reference_image_path, resample_opts);
                out_info = target_info;
                out_info.Datatype = 'single';
                out_info.BitsPerPixel = 32;
                if isfield(out_info, 'AdditiveOffset'), out_info = rmfield(out_info, 'AdditiveOffset'); end
                if isfield(out_info, 'MultiplicativeScaling'), out_info = rmfield(out_info, 'MultiplicativeScaling'); end
            else
                vol_resampled = mask;
                out_info = seg_info;
                out_info.Datatype = 'single';
                out_info.BitsPerPixel = 32;
            end

            out_name = sprintf('c%d_%s.nii', ci, basename_prefix);
            out_path = fullfile(output_folder, out_name);
            niftiwrite(single(vol_resampled), out_path, out_info);
        end
    finally
        if ~isempty(decompress_temp_dir) && exist(decompress_temp_dir, 'dir')
            rmdir(decompress_temp_dir, 's');
        end
    end
end

function vol_resampled = resample_volume_to_reference(vol_data, source_info, reference_nii, resample_opts)
    temp_dir = tempname;
    mkdir(temp_dir);
    temp_vol = fullfile(temp_dir, 'tissue_segspace.nii');
    out_nii = fullfile(temp_dir, 'tissue_resliced.nii');

    source_info_copy = source_info;
    source_info_copy.Datatype = 'uint8';
    source_info_copy.BitsPerPixel = 8;
    if isfield(source_info_copy, 'AdditiveOffset'), source_info_copy = rmfield(source_info_copy, 'AdditiveOffset'); end
    if isfield(source_info_copy, 'MultiplicativeScaling'), source_info_copy = rmfield(source_info_copy, 'MultiplicativeScaling'); end
    niftiwrite(uint8(vol_data > 0), temp_vol, source_info_copy);
    if ~isfile(temp_vol)
        error('Failed to write temporary tissue map: %s', temp_vol);
    end

    try
        out_path = ants_reslice_to_reference(temp_vol, reference_nii, out_nii, 'NearestNeighbor', resample_opts);
        vol_resampled = double(niftiread(out_path));
        if max(vol_resampled(:)) > 1
            vol_resampled = double(vol_resampled > 0.5);
        end
    catch ME
        warning('synthseg_to_spm_tissue_classes: ANTs resample failed (%s), keeping seg resolution', ME.message);
        vol_resampled = vol_data;
    end
    if exist(temp_dir, 'dir')
        rmdir(temp_dir, 's');
    end
end
