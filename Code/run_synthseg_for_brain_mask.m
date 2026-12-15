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
%           .ants_apply_cmd - antsApplyTransforms command (default: 'antsApplyTransforms')
%           .command_runner - 'auto', 'unix', or 'system' (default: 'auto')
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
    if ~isfield(options, 'ants_apply_cmd')
        options.ants_apply_cmd = 'antsApplyTransforms';
    end
    if ~isfield(options, 'command_runner')
        options.command_runner = 'auto';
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
    seg_file = fullfile(output_folder, 'synthseg_seg.nii');
    mask_file = fullfile(output_folder, 'brainMask_synthseg.nii');
    
    decompress_temp_dir = '';
    if endsWith(mtsat_file, '.gz')
        if options.verbose
            fprintf('  Decompressing .nii.gz file for synthseg...\n');
        end
        [mtsat_fullpath, decompress_temp_dir] = decompress_nifti_gz(mtsat_file);
    else
        mtsat_fullpath = mtsat_file;
    end
    
    try
        % Save original image info for resampling
        original_img_info = niftiinfo(mtsat_fullpath);
        original_resolution = original_img_info.PixelDimensions(1:3);
        original_dimensions = original_img_info.ImageSize;
        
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
        
        if options.verbose
            fprintf('  Running: %s\n', cmd);
        end
        
        [status, cmdout] = run_synthseg_command(cmd, options);
        
        if status ~= 0
            if synthseg_segmentation_is_usable(seg_file)
                warning(['mri_synthseg exited with status %d but segmentation output exists; ', ...
                    'continuing with written file: %s'], status, seg_file);
            else
                error('mri_synthseg failed: %s', cmdout);
            end
        end
        
        % Verify segmentation was created
        if ~synthseg_segmentation_is_usable(seg_file)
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
            mtsat_resampled = resample_to_reference_space(mtsat_fullpath, seg_file, options);
            
            % Fill gaps with intensity constraint
            mask_data = fill_gaps_with_intensity_constraint(mask_data, mtsat_resampled, options);
            
            if options.verbose
                fprintf('  After gap filling mask voxels: %d\n', sum(mask_data(:) > 0));
            end
        end
        
        % Resample mask back to original resolution if needed
        if any(abs(seg_info.PixelDimensions(1:3) - original_resolution) > 0.01) || ...
                ~isequal(seg_info.ImageSize(1:3), original_dimensions)
            if options.verbose
                fprintf('  Resampling mask back to original resolution (ANTs)...\n');
            end
            mask_resampled = resample_mask_to_reference(mask_data, seg_info, mtsat_fullpath, options);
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
        mask_data_uint8 = uint8(mask_data > 0);
        niftiwrite(mask_data_uint8, mask_file, mask_info, 'Compressed', true);
        mask_file = [mask_file '.gz'];
        
        % Save segmentation (compressed)
        niftiwrite(seg_data, seg_file, seg_info, 'Compressed', true);
        seg_file = [seg_file '.gz'];
        
        if options.verbose
            fprintf('  Mask saved: %s\n', mask_file);
            fprintf('  Segmentation saved: %s\n', seg_file);
        end
        
    catch ME
        cleanup_decompress_temp_dir(decompress_temp_dir);
        rethrow(ME);
    end

    cleanup_decompress_temp_dir(decompress_temp_dir);
end

function cleanup_decompress_temp_dir(temp_dir)
    if ~isempty(temp_dir) && exist(temp_dir, 'dir')
        rmdir(temp_dir, 's');
    end
end

function tf = synthseg_segmentation_is_usable(seg_file)
%SYNTHSEG_SEGMENTATION_IS_USABLE True when SynthSeg wrote a readable segmentation.
    tf = false;
    if ~isfile(seg_file)
        return;
    end
    try
        info = niftiinfo(seg_file);
        data = niftiread(info);
        tf = ~isempty(data) && nnz(data > 0) > 0;
    catch
        tf = false;
    end
end

function [status, cmdout] = run_synthseg_command(cmd, options)
    runner = 'auto';
    if isfield(options, 'command_runner') && ~isempty(options.command_runner)
        runner = lower(options.command_runner);
    end
    if strcmp(runner, 'auto')
        if isunix
            runner = 'unix';
        else
            runner = 'system';
        end
    end
    switch runner
        case 'unix'
            [status, cmdout] = unix(cmd);
        case 'system'
            [status, cmdout] = system(cmd);
        otherwise
            error('Unknown command_runner: %s', options.command_runner);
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

function mtsat_resampled = resample_to_reference_space(mtsat_file, reference_nii, options)
%RESAMPLE_TO_REFERENCE_SPACE Resample MTsat to match reference NIfTI grid (ANTs).
    mtsat_data = double(niftiread(mtsat_file));
    cmd_opts = ants_cmd_opts_from_synthseg(options);
    temp_dir = tempname;
    mkdir(temp_dir);
    out_nii = fullfile(temp_dir, 'mtsat_resliced.nii');
    try
        out_path = ants_reslice_to_reference(mtsat_file, reference_nii, out_nii, 'Linear', cmd_opts);
        mtsat_resampled = double(niftiread(out_path));
    catch ME
        warning('Failed to resample MTsat to reference space: %s. Using original.', ME.message);
        mtsat_resampled = mtsat_data;
    end
    if exist(temp_dir, 'dir')
        rmdir(temp_dir, 's');
    end
end

function mask_resampled = resample_mask_to_reference(mask_data, source_info, reference_nii, options)
%RESAMPLE_MASK_TO_REFERENCE Resample mask from SynthSeg grid to reference MTsat (ANTs).
    cmd_opts = ants_cmd_opts_from_synthseg(options);
    temp_dir = tempname;
    mkdir(temp_dir);
    temp_mask = fullfile(temp_dir, 'mask_segspace.nii');
    out_nii = fullfile(temp_dir, 'mask_resliced.nii');

    source_info_copy = source_info;
    source_info_copy.Datatype = 'uint8';
    source_info_copy.BitsPerPixel = 8;
    if isfield(source_info_copy, 'AdditiveOffset')
        source_info_copy = rmfield(source_info_copy, 'AdditiveOffset');
    end
    if isfield(source_info_copy, 'MultiplicativeScaling')
        source_info_copy = rmfield(source_info_copy, 'MultiplicativeScaling');
    end
    niftiwrite(uint8(mask_data > 0), temp_mask, source_info_copy);
    if ~isfile(temp_mask)
        error('Failed to write temporary SynthSeg mask: %s', temp_mask);
    end

    try
        out_path = ants_reslice_to_reference(temp_mask, reference_nii, out_nii, 'NearestNeighbor', cmd_opts);
        mask_resampled = double(niftiread(out_path));
        mask_resampled = double(mask_resampled > 0.5);
    catch ME
        warning('ANTs mask reslice failed, using imresize3: %s', ME.message);
        target_info = niftiinfo(reference_nii);
        mask_resampled = imresize3(mask_data, target_info.ImageSize, 'nearest');
        mask_resampled = double(mask_resampled > 0.5);
    end
    if exist(temp_dir, 'dir')
        rmdir(temp_dir, 's');
    end
end

function cmd_opts = ants_cmd_opts_from_synthseg(options)
    cmd_opts = struct();
    cmd_opts.ants_apply_cmd = options.ants_apply_cmd;
    cmd_opts.command_runner = options.command_runner;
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
