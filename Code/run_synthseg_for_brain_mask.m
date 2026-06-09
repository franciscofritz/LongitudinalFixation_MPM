function [mask_file, seg_file] = run_synthseg_for_brain_mask(mtsat_file, output_folder, brain_path, options)
%RUN_SYNTHSEG_FOR_BRAIN_MASK Run mri_synthseg to create brain mask from MTsat image
%
%   [mask_file, seg_file] = run_synthseg_for_brain_mask(mtsat_file, output_folder, brain_path, options)
%
%   Inputs:
%       mtsat_file - Full path to thresholded MTsat .nii file (can be .nii or .nii.gz)
%       output_folder - Folder where mask and segmentation will be saved
%       brain_path - Path to brain folder (for loading brain_config)
%       options - Structure with optional fields:
%           .synthseg_cmd - Command to run mri_synthseg (default: 'mri_synthseg')
%           .exclude_csf - Exclude CSF/ventricles from mask (default: true)
%           .num_threads - Number of threads (default: 8)
%           .use_robust - Use robust mode (default: true)
%           .use_ct_mode - Use CT mode (default: false)
%           .additional_flags - Additional command-line flags (default: '')
%           .is_exvivo - Whether data is ex vivo (auto-detected if not provided)
%           .fill_cerebellum_gaps - Fill cerebellum gaps for ex vivo (default: true)
%           .dilation_radius - Dilation radius for gap filling (default: 4)
%           .intensity_range_expansion - Intensity range expansion factor (default: 0.2)
%           .verbose - Verbose output (default: false)
%
%   Outputs:
%       mask_file - Full path to brain mask file (brainMask_synthseg.nii.gz)
%       seg_file - Full path to segmentation file (synthseg_seg.nii.gz)
%
%   This function:
%       1. Runs mri_synthseg on the MTsat image
%       2. Creates a brain mask from the segmentation
%       3. For ex vivo data, applies gap filling to capture cerebellum/brainstem
%       4. Resamples mask back to original MTsat resolution
%       5. Saves mask and segmentation files

    % Default options
    if nargin < 4 || isempty(options)
        options = struct();
    end
    
    if ~isfield(options, 'synthseg_cmd')
        options.synthseg_cmd = 'mri_synthseg';
    end
    if ~isfield(options, 'exclude_csf')
        options.exclude_csf = true;
    end
    if ~isfield(options, 'num_threads')
        options.num_threads = 8;
    end
    if ~isfield(options, 'use_robust')
        options.use_robust = true;
    end
    if ~isfield(options, 'use_ct_mode')
        options.use_ct_mode = false;
    end
    if ~isfield(options, 'additional_flags')
        options.additional_flags = '';
    end
    if ~isfield(options, 'verbose')
        options.verbose = false;
    end
    
    % Detect if ex vivo from brain_config
    if ~isfield(options, 'is_exvivo')
        options.is_exvivo = detect_exvivo_from_config(brain_path);
    end
    if ~isfield(options, 'fill_cerebellum_gaps')
        options.fill_cerebellum_gaps = true;
    end
    if ~isfield(options, 'dilation_radius')
        options.dilation_radius = 4;
    end
    if ~isfield(options, 'intensity_range_expansion')
        options.intensity_range_expansion = 0.2;
    end
    
    % Output filenames
    [~, base_name, ~] = fileparts(mtsat_file);
    if endsWith(base_name, '.nii')
        base_name = erase(base_name, '.nii');
    end
    
    seg_file = fullfile(output_folder, 'synthseg_seg.nii');
    mask_file = fullfile(output_folder, 'brainMask_synthseg.nii');
    
    % Check if file is compressed
    need_decompress = false;
    temp_file = '';
    mtsat_fullpath = mtsat_file;
    
    if endsWith(mtsat_file, '.gz')
        if options.verbose
            fprintf('  Decompressing .nii.gz file for synthseg...\n');
        end
        [temp_dir, ~, ~] = fileparts(mtsat_file);
        temp_file = fullfile(temp_dir, ['temp_' base_name '.nii']);
        gunzip(mtsat_file, temp_dir);
        [~, temp_name, ~] = fileparts(temp_file);
        temp_file = fullfile(temp_dir, [temp_name '.nii']);
        mtsat_fullpath = temp_file;
        need_decompress = true;
    end
    
    try
        % #region agent log
        debug_log('run_synthseg_for_brain_mask.m:100', 'Synthseg setup', struct('mtsat_file', mtsat_fullpath, 'output_folder', output_folder, 'synthseg_cmd', options.synthseg_cmd, 'is_exvivo', options.is_exvivo), 'E', 'run1');
        % #endregion
        % Save original image info for resampling
        original_img_info = niftiinfo(mtsat_fullpath);
        original_resolution = original_img_info.PixelDimensions(1:3);
        original_dimensions = original_img_info.ImageSize;
        % #region agent log
        debug_log('run_synthseg_for_brain_mask.m:104', 'MTsat info loaded', struct('resolution', original_resolution, 'dimensions', original_dimensions), 'E', 'run1');
        % #endregion
        
        if options.verbose
            fprintf('  Original image resolution: %.2f x %.2f x %.2f mm\n', original_resolution);
            fprintf('  Original image dimensions: %d x %d x %d\n', original_dimensions);
        end
        
        % Run mri_synthseg
        cmd_parts = {options.synthseg_cmd, '--i', mtsat_fullpath, '--o', seg_file};
        
        % Add flags
        if options.use_robust
            cmd_parts{end+1} = '--robust';
        end
        if options.use_ct_mode
            cmd_parts{end+1} = '--ct';
        end
        if options.num_threads > 1
            cmd_parts{end+1} = '--threads';
            cmd_parts{end+1} = num2str(options.num_threads);
        end
        if ~isempty(options.additional_flags)
            additional_parts = strsplit(options.additional_flags);
            cmd_parts = [cmd_parts, additional_parts];
        end
        
        cmd = strjoin(cmd_parts, ' ');
        % #region agent log
        debug_log('run_synthseg_for_brain_mask.m:322', 'Executing synthseg', struct('command', cmd, 'output_file', seg_file), 'E', 'run1');
        % #endregion
        
        if options.verbose
            fprintf('  Running: %s\n', cmd);
        end
        
        [status, cmdout] = system(cmd);
        % #region agent log
        debug_log('run_synthseg_for_brain_mask.m:329', 'Synthseg command completed', struct('status', status, 'cmdout_length', numel(cmdout), 'output_exists', exist(seg_file, 'file')), 'E', 'run1');
        % #endregion
        
        if status ~= 0
            % #region agent log
            debug_log('run_synthseg_for_brain_mask.m:332', 'Synthseg command failed', struct('status', status, 'cmdout', cmdout), 'E', 'run1');
            % #endregion
            error('mri_synthseg failed: %s', cmdout);
        end
        
        % Verify segmentation was created
        if ~exist(seg_file, 'file')
            error('Segmentation file was not created: %s', seg_file);
        end
        
        % Load segmentation
        seg_info = niftiinfo(seg_file);
        seg_data = niftiread(seg_file);
        
        if options.verbose
            synthseg_resolution = seg_info.PixelDimensions(1:3);
            fprintf('  Synthseg output resolution: %.2f x %.2f x %.2f mm\n', synthseg_resolution);
        end
        
        % Create brain mask from segmentation
        % Exclude CSF (label 4 in FreeSurfer segmentation: ventricles)
        % Exclude label 0 (background) and label 4 (CSF/ventricles) if requested
        if options.exclude_csf
            mask_data = (seg_data > 0) & (seg_data ~= 4) & (seg_data < 1000);  % Exclude CSF (4) and background (0)
        else
            mask_data = (seg_data > 0) & (seg_data < 1000);  % Include all non-background brain tissue
        end
        mask_data = double(mask_data);
        
        if options.verbose
            fprintf('  Initial mask voxels: %d\n', sum(mask_data(:) > 0));
        end
        
        % For ex vivo data, apply gap filling for cerebellum/brainstem
        if options.is_exvivo && options.fill_cerebellum_gaps
            if options.verbose
                fprintf('  Applying gap filling for ex vivo data...\n');
            end
            
            % Resample MTsat to synthseg resolution for intensity analysis
            mtsat_resampled = resample_to_reference_space(mtsat_fullpath, seg_info);
            
            % Fill gaps with intensity constraint
            mask_data = fill_gaps_with_intensity_constraint(mask_data, mtsat_resampled, options);
            
            if options.verbose
                fprintf('  After gap filling mask voxels: %d\n', sum(mask_data(:) > 0));
            end
        end
        
        % Resample mask back to original resolution if needed
        if any(abs(seg_info.PixelDimensions(1:3) - original_resolution) > 0.01)
            if options.verbose
                fprintf('  Resampling mask back to original resolution...\n');
            end
            % Use orthonormal target info so SPM's reference (and its output) avoid rounded qform
            target_info_for_reslice = original_img_info;
            if ~check_nifti_orthonormal(mtsat_fullpath)
                target_info_for_reslice = orthonormalize_nifti_info(original_img_info, mtsat_fullpath);
            end
            mask_resampled = resample_mask_to_reference(mask_data, seg_info, target_info_for_reslice);
            mask_data = mask_resampled;
        end
        
        % Ensure mask dimensions match original
        if ~isequal(size(mask_data), original_dimensions)
            error('Mask dimensions (%d x %d x %d) do not match original (%d x %d x %d)', ...
                  size(mask_data), original_dimensions);
        end
        
        % Save mask with original image header (same as MTsat; fix sform only if MTsat was non-orthonormal)
        mask_info = original_img_info;
        mask_info.Datatype = 'uint8';
        mask_info.BitsPerPixel = 8;
        % Clear scaling/offset to avoid data type issues
        if isfield(mask_info, 'AdditiveOffset')
            mask_info = rmfield(mask_info, 'AdditiveOffset');
        end
        if isfield(mask_info, 'MultiplicativeScaling')
            mask_info = rmfield(mask_info, 'MultiplicativeScaling');
        end
        if ~check_nifti_orthonormal(mtsat_fullpath)
            mask_info = orthonormalize_nifti_info(mask_info, mtsat_fullpath);
        end

        mask_data_uint8 = uint8(mask_data > 0);
        niftiwrite(mask_data_uint8, mask_file, mask_info, 'Compressed', true);
        mask_file = [mask_file '.gz'];
        if ~check_nifti_orthonormal(mtsat_fullpath)
            fix_nifti_orthonormal(mask_file);
        end
        
        % Save segmentation (compressed)
        niftiwrite(seg_data, seg_file, seg_info, 'Compressed', true);
        seg_file = [seg_file '.gz'];
        
        if options.verbose
            fprintf('  Mask saved: %s\n', mask_file);
            fprintf('  Segmentation saved: %s\n', seg_file);
        end
        
    catch ME
        % Cleanup temp file if decompressed
        if need_decompress && exist(temp_file, 'file')
            delete(temp_file);
        end
        rethrow(ME);
    end
    
    % Cleanup temp file if decompressed
    if need_decompress && exist(temp_file, 'file')
        delete(temp_file);
    end
end

function is_exvivo = detect_exvivo_from_config(brain_path)
%DETECT_EXVIVO_FROM_CONFIG Determine if data is ex vivo based on brain_config.mat
    try
        brain_config = load_brain_config(brain_path);
        
        if isfield(brain_config, 'fixative') && ~isempty(brain_config.fixative)
            if iscell(brain_config.fixative)
                fixative_names = brain_config.fixative;
            else
                fixative_names = {brain_config.fixative};
            end
            
            fixative_str = string(fixative_names);
            fixative_combined = strjoin(fixative_str, ' ');
            
            is_exvivo = contains(fixative_combined, 'PFA', 'IgnoreCase', true) || ...
                       contains(fixative_combined, 'PBS', 'IgnoreCase', true);
            
            if contains(fixative_combined, 'in situ', 'IgnoreCase', true) || ...
               contains(fixative_combined, 'In-Situ', 'IgnoreCase', true)
                is_exvivo = false;
            end
        else
            warning('Fixative information not found in brain_config. Defaulting to in situ.');
            is_exvivo = false;
        end
    catch ME
        warning('Could not load brain_config.mat to detect ex vivo: %s. Defaulting to in situ.', ME.message);
        is_exvivo = false;
    end
end

function mtsat_resampled = resample_to_reference_space(mtsat_file, target_info)
%RESAMPLE_TO_REFERENCE_SPACE Resample MTsat to match target space (synthseg resolution)
    try
        mtsat_info = niftiinfo(mtsat_file);
        mtsat_data = double(niftiread(mtsat_file));
        
        % Create temporary files for SPM reslicing
        temp_dir = tempname;
        mkdir(temp_dir);
        temp_mtsat = fullfile(temp_dir, 'temp_mtsat.nii');
        temp_target = fullfile(temp_dir, 'temp_target.nii');
        
        % Save MTsat with proper info
        mtsat_info_copy = mtsat_info;
        mtsat_info_copy.Datatype = 'double';
        mtsat_info_copy.BitsPerPixel = 64;
        niftiwrite(mtsat_data, temp_mtsat, mtsat_info_copy);
        
        % Create reference file with target space
        target_data = niftiread(target_info);
        niftiwrite(target_data, temp_target, target_info);
        
        P = {temp_target; temp_mtsat};
        flags = struct();
        flags.mean = 0;
        flags.interp = 1;
        flags.which = 1;
        flags.wrap = [0 0 0];
        flags.prefix = 'r';
        
        % SPM's nifti write can emit "QFORM0 representation has been rounded"; suppress backtrace only
        wbt = warning('off', 'backtrace');
        try
            spm_reslice(P, flags);
        catch ME
            warning(wbt);
            rethrow(ME);
        end
        warning(wbt);
        
        [~, name, ext] = fileparts(temp_mtsat);
        resliced_file = fullfile(temp_dir, ['r' name ext]);
        
        if exist(resliced_file, 'file')
            % SPM may write with rounded qform; fix so header is orthonormal for downstream
            fix_nifti_orthonormal(resliced_file);
            mtsat_resampled = niftiread(resliced_file);
            delete(resliced_file);
        else
            error('SPM reslicing failed');
        end
        
        if exist(temp_mtsat, 'file'), delete(temp_mtsat); end
        if exist(temp_target, 'file'), delete(temp_target); end
        rmdir(temp_dir);
        
    catch ME
        warning('Failed to resample MTsat to synthseg space: %s. Using original.', ME.message);
        mtsat_resampled = double(mtsat_data);
        if exist('temp_mtsat', 'var') && exist(temp_mtsat, 'file'), delete(temp_mtsat); end
        if exist('temp_target', 'var') && exist(temp_target, 'file'), delete(temp_target); end
        if exist('temp_dir', 'var') && exist(temp_dir, 'dir'), rmdir(temp_dir); end
    end
end

function mask_resampled = resample_mask_to_reference(mask_data, source_info, target_info)
%RESAMPLE_MASK_TO_REFERENCE Resample mask from source to target space
    try
        % Create temporary files
        temp_dir = tempname;
        mkdir(temp_dir);
        temp_mask = fullfile(temp_dir, 'temp_mask.nii');
        temp_target = fullfile(temp_dir, 'temp_target.nii');
        
        % Save mask
        source_info_copy = source_info;
        source_info_copy.Datatype = 'double';
        source_info_copy.BitsPerPixel = 64;
        if isfield(source_info_copy, 'AdditiveOffset')
            source_info_copy = rmfield(source_info_copy, 'AdditiveOffset');
        end
        if isfield(source_info_copy, 'MultiplicativeScaling')
            source_info_copy = rmfield(source_info_copy, 'MultiplicativeScaling');
        end
        niftiwrite(double(mask_data), temp_mask, source_info_copy);
        
        % Save target
        target_data = niftiread(target_info);
        niftiwrite(target_data, temp_target, target_info);
        
        % Reslice
        P = {temp_target; temp_mask};
        flags = struct();
        flags.mean = 0;
        flags.interp = 0;  % Nearest neighbor for mask
        flags.which = 1;
        flags.wrap = [0 0 0];
        flags.prefix = 'r';
        
        % SPM's nifti write can emit "QFORM0 representation has been rounded"; suppress backtrace only
        wbt = warning('off', 'backtrace');
        try
            spm_reslice(P, flags);
        catch ME
            warning(wbt);
            rethrow(ME);
        end
        warning(wbt);
        
        [~, name, ext] = fileparts(temp_mask);
        resliced_file = fullfile(temp_dir, ['r' name ext]);
        
        if exist(resliced_file, 'file')
            % SPM may write with rounded qform; fix so header is orthonormal for downstream
            fix_nifti_orthonormal(resliced_file);
            mask_resampled = niftiread(resliced_file);
            mask_resampled = double(mask_resampled > 0.5);  % Binarize
            delete(resliced_file);
        else
            error('SPM reslicing failed');
        end
        
        if exist(temp_mask, 'file'), delete(temp_mask); end
        if exist(temp_target, 'file'), delete(temp_target); end
        rmdir(temp_dir);
        
    catch ME
        warning('SPM reslicing failed, using imresize3 interpolation: %s', ME.message);
        % Fallback to imresize3
        target_dim = target_info.ImageSize;
        mask_resampled = imresize3(mask_data, target_dim, 'nearest');
        mask_resampled = double(mask_resampled > 0.5);
        if exist('temp_mask', 'var') && exist(temp_mask, 'file'), delete(temp_mask); end
        if exist('temp_target', 'var') && exist(temp_target, 'file'), delete(temp_target); end
        if exist('temp_dir', 'var') && exist(temp_dir, 'dir'), rmdir(temp_dir); end
    end
end

function mask_filled = fill_gaps_with_intensity_constraint(mask_data, mtsat_data, options)
%FILL_GAPS_WITH_INTENSITY_CONSTRAINT Fill gaps in mask using morphological ops + intensity constraints
    mask_binary = mask_data > 0;
    brain_intensities = mtsat_data(mask_binary);
    if isempty(brain_intensities)
        warning('No brain intensities found, skipping gap filling');
        mask_filled = mask_data;
        return;
    end
    
    intensity_min = prctile(brain_intensities, 0.5);
    intensity_max = prctile(brain_intensities, 99.5);
    intensity_range = intensity_max - intensity_min;
    intensity_min_expanded = max(0, intensity_min - options.intensity_range_expansion * intensity_range);
    intensity_max_expanded = intensity_max + options.intensity_range_expansion * intensity_range;
    
    wm_like_threshold = prctile(brain_intensities, 75);
    if intensity_max_expanded < wm_like_threshold * 1.2
        intensity_max_expanded = wm_like_threshold * 1.2;
    end
    
    if options.verbose
        fprintf('    Intensity range (expanded): [%.3f, %.3f]\n', intensity_min_expanded, intensity_max_expanded);
    end
    
    se_dilate = strel('sphere', options.dilation_radius);
    mask_dilated = imdilate(mask_binary, se_dilate);
    
    intensity_mask = mtsat_data >= intensity_min_expanded & mtsat_data <= intensity_max_expanded;
    intensity_mask = intensity_mask & (mtsat_data > 0);
    
    mask_constrained = mask_dilated & intensity_mask;
    
    % Fill holes
    for z = 1:size(mask_constrained, 3)
        mask_constrained(:, :, z) = imfill(mask_constrained(:, :, z), 'holes');
    end
    
    % Morphological closing
    se_close = strel('sphere', 1);
    mask_filled = imclose(mask_constrained, se_close);
    mask_filled = double(mask_filled);
end
