function synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix, reference_image_path)
%SYNTHSEG_TO_SPM_TISSUE_CLASSES Convert SynthSeg output to SPM-style tissue classes (c1-c5)
%
%   synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix)
%   synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix, reference_image_path)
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

    % FreeSurfer aseg labels -> SPM tissue classes (per FreeSurferColorLUT)
    c1_labels = [3, 42];   % cortical GM (left/right cerebral cortex)
    c2_labels = [2, 41];   % cerebral WM
    c3_labels = [10, 11, 12, 13, 17, 18, 26, 28, 48, 49, 50, 51, 52, 58, 60];  % deep GM (excl. 47 = Right-Cerebellum-Cortex)
    c4_labels = [6, 7, 8, 45, 46, 47];   % cerebellum: 6/45 Exterior, 7/46 WM, 8/47 cortex (left/right)
    c5_labels = [4, 5, 14, 15, 24, 31, 43, 44, 63];  % CSF + ventricles

    if endsWith(seg_file, '.gz')
        gunzip(seg_file);
        seg_file = strrep(seg_file, '.gz', '');
    end

    seg_info = niftiinfo(seg_file);
    seg_data = double(niftiread(seg_file));

    use_reference = ~isempty(reference_image_path) && exist(reference_image_path, 'file');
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
            % Resample to reference image size (same as brain mask in step 3)
            vol_resampled = resample_volume_to_reference(mask, seg_info, target_info);
            out_info = target_info;
            out_info.Datatype = 'single';
            out_info.BitsPerPixel = 32;
            if isfield(out_info, 'AdditiveOffset'), out_info = rmfield(out_info, 'AdditiveOffset'); end
            if isfield(out_info, 'MultiplicativeScaling'), out_info = rmfield(out_info, 'MultiplicativeScaling'); end
            if ~check_nifti_orthonormal(reference_image_path)
                out_info = orthonormalize_nifti_info(out_info, reference_image_path);
            end
        else
            vol_resampled = mask;
            out_info = seg_info;
            out_info.Datatype = 'single';
            out_info.BitsPerPixel = 32;
        end

        out_name = sprintf('c%d_%s.nii', ci, basename_prefix);
        out_path = fullfile(output_folder, out_name);
        niftiwrite(single(vol_resampled), out_path, out_info);
        fix_nifti_orthonormal(out_path);
    end
end

function vol_resampled = resample_volume_to_reference(vol_data, source_info, target_info)
% Resample vol_data (source space) to target_info space via SPM reslice. Nearest neighbor.
    try
        temp_dir = tempname;
        mkdir(temp_dir);
        temp_vol = fullfile(temp_dir, 'temp_vol.nii');
        temp_target = fullfile(temp_dir, 'temp_target.nii');

        source_info_copy = source_info;
        source_info_copy.Datatype = 'double';
        source_info_copy.BitsPerPixel = 64;
        if isfield(source_info_copy, 'AdditiveOffset'), source_info_copy = rmfield(source_info_copy, 'AdditiveOffset'); end
        if isfield(source_info_copy, 'MultiplicativeScaling'), source_info_copy = rmfield(source_info_copy, 'MultiplicativeScaling'); end
        niftiwrite(double(vol_data), temp_vol, source_info_copy);

        target_data = niftiread(target_info);
        niftiwrite(target_data, temp_target, target_info);

        P = {temp_target; temp_vol};
        flags = struct('mean', 0, 'interp', 0, 'which', 1, 'wrap', [0 0 0], 'prefix', 'r');
        wbt = warning('off', 'backtrace');
        try
            spm_reslice(P, flags);
        catch ME
            warning(wbt);
            rethrow(ME);
        end
        warning(wbt);

        [~, tname, text] = fileparts(temp_vol);
        resliced_file = fullfile(temp_dir, ['r' tname text]);
        if exist(resliced_file, 'file')
            fix_nifti_orthonormal(resliced_file);
            vol_resampled = double(niftiread(resliced_file));
            if max(vol_resampled(:)) > 1, vol_resampled = double(vol_resampled > 0.5); end
            delete(resliced_file);
        else
            error('SPM reslicing failed');
        end
        if exist(temp_vol, 'file'), delete(temp_vol); end
        if exist(temp_target, 'file'), delete(temp_target); end
        rmdir(temp_dir);
    catch ME
        warning('synthseg_to_spm_tissue_classes: resample failed (%s), writing at seg resolution', ME.message);
        vol_resampled = vol_data;
    end
end
