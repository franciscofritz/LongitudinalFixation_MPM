function threshold_mask_and_bias_correct_mpm_maps(folder_list,folder_list_out,params)

nrun = numel(folder_list);

% Get synthseg options from params (with defaults)
% Note: build_preprocessing_step_options(3) should set these, but we provide defaults here
% as fallback in case step 3 is called directly
if ~isfield(params, 'synthseg_options')
    params.synthseg_options = struct();
end
if ~isfield(params.synthseg_options, 'synthseg_cmd')
    params.synthseg_options.synthseg_cmd = 'mri_synthseg';  % Default, override if using module system
end
if ~isfield(params.synthseg_options, 'exclude_csf')
    params.synthseg_options.exclude_csf = true;
end
if ~isfield(params.synthseg_options, 'num_threads')
    params.synthseg_options.num_threads = 8;
end
if ~isfield(params.synthseg_options, 'use_robust')
    params.synthseg_options.use_robust = true;
end
if ~isfield(params.synthseg_options, 'use_ct_mode')
    params.synthseg_options.use_ct_mode = false;
end
if ~isfield(params.synthseg_options, 'verbose')
    params.synthseg_options.verbose = false;  % Default to false for production
end
if ~isfield(params.synthseg_options, 'additional_flags')
    params.synthseg_options.additional_flags = '';
end

% Get brain path for loading config
if isfield(params, 'brain_path')
    brain_path = params.brain_path;
else
    % Fallback: derive from folder_list_out (go up to Brain folder)
    % folder_list_out{1} is like: BrainX/tmp_preprocessing_folder/.../timepoint
    % We need: BrainX
    temp_path = folder_list_out{1};
    for i = 1:3  % Go up 3 levels: timepoint -> ThresholdMPM -> tmp_preprocessing_folder -> BrainX
        temp_path = fileparts(temp_path);
    end
    brain_path = temp_path;
end

% Job file for bias correction (batches 5-6 only)
if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'get_AmapBiasCorrected_and_BrainMasked_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(5, nrun);  % Updated to 5 inputs: masked MTsat, masked A, batch 6 inputs (A + bias field), output filename, output directory
spm('defaults', 'FMRI');

prefix_data = 'Lcpca*';

% Store filenames for cleanup
mtsat_filenames = cell(nrun, 1);
a_filenames = cell(nrun, 1);

% Track decompressed files from input folder (step 2) for cleanup
% These files are temporarily decompressed from .nii.gz for processing
decompressed_input_files = cell(nrun, 1);  % Cell array to store list of decompressed files per timepoint

% Note: Transformations are now applied in step 2 (before thresholding)
% So we expect files to already have 'tr_' prefix if transformed, or be in original orientation
% Check for transformed files first, then fall back to non-transformed
for indx_folder = 1:nrun
    [~, timepoint_folder] = fileparts(folder_list{indx_folder});

    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    else
        rmdir(folder_list_out{indx_folder},'s');
        mkdir(folder_list_out{indx_folder});
    end

    disp(['. Thresholding all MPMs from folder ' timepoint_folder]);
    
    % Helper function to preserve tr_ prefix if present (add th_ before tr_ if exists, otherwise just th_)
    add_th_prefix = @(name) regexprep(name, '^(tr_)?', 'th_$1', 'once');
    % Helper function to find and decompress file if needed
    % Note: folder_list{indx_folder} is captured in the closure, so this function only needs the pattern
    current_folder = folder_list{indx_folder};  % Capture in a local variable for the closure
    find_and_decompress = @(pattern) find_file_and_decompress(current_folder, pattern);
    
    % Check if MPM files are already transformed (from step 2)
    % Look for 'tr_' prefix first (both .nii and .nii.gz), then fall back to regular prefix
    prefix_to_use = prefix_data;
    % Search for transformed files - check both .nii and .nii.gz
    tr_prefix_check_nii = dir(fullfile(folder_list{indx_folder}, ['tr_' prefix_data params.MPM_names{1} '*.nii']));
    % Filter out .gz files from .nii search (dir returns both .nii and .nii.gz when searching for *.nii)
    if ~isempty(tr_prefix_check_nii)
        is_gz = cellfun(@(x) endsWith(x, '.gz'), {tr_prefix_check_nii.name});
        tr_prefix_check_nii = tr_prefix_check_nii(~is_gz);
    end
    tr_prefix_check_gz = dir(fullfile(folder_list{indx_folder}, ['tr_' prefix_data params.MPM_names{1} '*.nii.gz']));
    
    if ~isempty(tr_prefix_check_nii) || ~isempty(tr_prefix_check_gz)
        prefix_to_use = ['tr_' prefix_data];
        disp(['  Detected transformed MPM files (tr_ prefix)']);
    end
    
    % Track decompressed files for this timepoint
    decompressed_input_files{indx_folder} = {};
    
    % R1 thresholding - use find_and_decompress to handle both .nii and .nii.gz
    R1_pattern = [prefix_to_use params.MPM_names{2} '*.nii'];
    R1_nii = find_and_decompress(R1_pattern);  % folder_list{indx_folder} is already captured in the anonymous function
    if isempty(R1_nii)
        % Try without tr_ prefix as fallback
        R1_pattern_fallback = [prefix_data params.MPM_names{2} '*.nii'];
        R1_nii = find_and_decompress(R1_pattern_fallback);
    end
    % Track if file was decompressed (check if .nii.gz version exists)
    if ~isempty(R1_nii)
        gz_version = fullfile(R1_nii.folder, [R1_nii.name '.gz']);
        if exist(gz_version, 'file')
            decompressed_input_files{indx_folder}{end+1} = fullfile(R1_nii.folder, R1_nii.name);
        end
    end
    if ~isempty(R1_nii)
        % Get the actual filename (without path) for output naming
        % If file was .gz, it should have been decompressed, so R1_nii.name should be .nii
        % But to be safe, handle both cases
        [~, R1_base_name, R1_ext] = fileparts(R1_nii.name);
        if isempty(R1_ext) || strcmp(R1_ext, '.nii')
            R1_full_name = R1_nii.name;  % Already .nii
        else
            % File still has .gz extension - use base name (without .gz)
            R1_full_name = R1_base_name;
        end
        output_name = add_th_prefix(R1_full_name);
        % Use the actual file path from R1_nii (which should be decompressed if it was .gz)
        input_file_path = fullfile(R1_nii.folder, R1_nii.name);
        % Verify file exists
        if ~exist(input_file_path, 'file')
            error('R1 file not found at expected path: %s', input_file_path);
        end
        system(['fslmaths ' input_file_path ' -thr 0 -uthr 10 ' ...
            fullfile(folder_list_out{indx_folder}, output_name)]);
    else
        % Debug: list what files ARE in the folder
        if ~exist(folder_list{indx_folder}, 'dir')
            error('Folder does not exist: %s', folder_list{indx_folder});
        end
        all_files_in_folder = dir(folder_list{indx_folder});
        all_files_in_folder = all_files_in_folder(~ismember({all_files_in_folder.name}, {'.', '..'}));
        file_list_debug = strjoin({all_files_in_folder.name}, ', ');
        error('R1 map not found for %s in folder %s.\nSearched for patterns: %s and %s\nFiles in folder: %s', ...
              timepoint_folder, folder_list{indx_folder}, R1_pattern, R1_pattern_fallback, file_list_debug);
    end
    
    % R2s thresholding
    R2s_pattern = [prefix_to_use params.MPM_names{3} '*.nii'];
    R2s_nii = find_and_decompress(R2s_pattern);  % folder_list{indx_folder} is already captured in the anonymous function
    if isempty(R2s_nii)
        R2s_nii = find_and_decompress([prefix_data params.MPM_names{3} '*.nii']);
    end
    % Track if file was decompressed
    if ~isempty(R2s_nii)
        gz_version = fullfile(R2s_nii.folder, [R2s_nii.name '.gz']);
        if exist(gz_version, 'file')
            decompressed_input_files{indx_folder}{end+1} = fullfile(R2s_nii.folder, R2s_nii.name);
        end
    end
    if ~isempty(R2s_nii)
        % Get the actual filename (without path) for output naming
        [~, R2s_base_name, R2s_ext] = fileparts(R2s_nii.name);
        if isempty(R2s_ext) || strcmp(R2s_ext, '.nii')
            R2s_full_name = R2s_nii.name;  % Already .nii
        else
            % File still has .gz extension - use base name (without .gz)
            R2s_full_name = R2s_base_name;
        end
        output_name = add_th_prefix(R2s_full_name);
        input_file_path = fullfile(R2s_nii.folder, R2s_nii.name);
        % Verify file exists
        if ~exist(input_file_path, 'file')
            error('R2s file not found at expected path: %s', input_file_path);
        end
        system(['fslmaths ' input_file_path ' -thr 0 -uthr 100 ' ...
            fullfile(folder_list_out{indx_folder}, output_name)]);
    else
        error('R2s map not found for %s', timepoint_folder);
    end
    
    % Error map thresholding
    ErrorR2s_pattern = [prefix_to_use params.MPM_names{5} '*.nii'];
    ErrorR2s_nii = find_and_decompress(ErrorR2s_pattern);
    if isempty(ErrorR2s_nii)
        ErrorR2s_nii = find_and_decompress([prefix_data params.MPM_names{5} '*.nii']);
    end
    % Track if file was decompressed
    if ~isempty(ErrorR2s_nii)
        gz_version = fullfile(ErrorR2s_nii.folder, [ErrorR2s_nii.name '.gz']);
        if exist(gz_version, 'file')
            decompressed_input_files{indx_folder}{end+1} = fullfile(ErrorR2s_nii.folder, ErrorR2s_nii.name);
        end
    end
    if ~isempty(ErrorR2s_nii)
        % Get the actual filename (without path) for output naming
        [~, ErrorR2s_base_name, ErrorR2s_ext] = fileparts(ErrorR2s_nii.name);
        if isempty(ErrorR2s_ext) || strcmp(ErrorR2s_ext, '.nii')
            ErrorR2s_full_name = ErrorR2s_nii.name;  % Already .nii
        else
            % File still has .gz extension - use base name (without .gz)
            ErrorR2s_full_name = ErrorR2s_base_name;
        end
        output_name = add_th_prefix(ErrorR2s_full_name);
        input_file_path = fullfile(ErrorR2s_nii.folder, ErrorR2s_nii.name);
        % Verify file exists
        if ~exist(input_file_path, 'file')
            error('ErrorR2s file not found at expected path: %s', input_file_path);
        end
        system(['fslmaths ' input_file_path ' -thr 0 -uthr 10000 ' ...
            fullfile(folder_list_out{indx_folder}, output_name)]);
    end
    
    % A map thresholding
    A_pattern = [prefix_to_use params.MPM_names{4} '*.nii'];
    A_nii = find_and_decompress(A_pattern);
    if isempty(A_nii)
        A_nii = find_and_decompress([prefix_data params.MPM_names{4} '*.nii']);
    end
    % Track if file was decompressed
    if ~isempty(A_nii)
        gz_version = fullfile(A_nii.folder, [A_nii.name '.gz']);
        if exist(gz_version, 'file')
            decompressed_input_files{indx_folder}{end+1} = fullfile(A_nii.folder, A_nii.name);
        end
    end
    if ~isempty(A_nii)
        % Get the actual filename (without path) for output naming
        [~, A_base_name, A_ext] = fileparts(A_nii.name);
        if isempty(A_ext) || strcmp(A_ext, '.nii')
            A_full_name = A_nii.name;  % Already .nii
        else
            % File still has .gz extension - use base name (without .gz)
            A_full_name = A_base_name;
        end
        output_name = add_th_prefix(A_full_name);
        input_file_path = fullfile(A_nii.folder, A_nii.name);
        % Verify file exists
        if ~exist(input_file_path, 'file')
            error('A file not found at expected path: %s', input_file_path);
        end
        system(['fslmaths ' input_file_path ' -thr 0 -uthr 50000 ' ...
            fullfile(folder_list_out{indx_folder}, output_name)]);
    else
        error('A map not found for %s', timepoint_folder);
    end

    % MTsat thresholding
    MTsat_pattern = [prefix_to_use params.MPM_names{1} '*.nii'];
    MTsat_nii = find_and_decompress(MTsat_pattern);
    if isempty(MTsat_nii)
        MTsat_nii = find_and_decompress([prefix_data params.MPM_names{1} '*.nii']);
    end
    % Track if file was decompressed
    if ~isempty(MTsat_nii)
        gz_version = fullfile(MTsat_nii.folder, [MTsat_nii.name '.gz']);
        if exist(gz_version, 'file')
            decompressed_input_files{indx_folder}{end+1} = fullfile(MTsat_nii.folder, MTsat_nii.name);
        end
    end
    if ~isempty(MTsat_nii)
        % Get the actual filename (without path) for output naming
        [~, MTsat_base_name, MTsat_ext] = fileparts(MTsat_nii.name);
        if isempty(MTsat_ext) || strcmp(MTsat_ext, '.nii')
            MTsat_full_name = MTsat_nii.name;  % Already .nii
        else
            % File still has .gz extension - use base name (without .gz)
            MTsat_full_name = MTsat_base_name;
        end
        output_name = add_th_prefix(MTsat_full_name);
        input_file_path = fullfile(MTsat_nii.folder, MTsat_nii.name);
        % Verify file exists
        if ~exist(input_file_path, 'file')
            error('MTsat file not found at expected path: %s', input_file_path);
        end
        system(['fslmaths ' input_file_path ' -thr 0 -uthr 5 ' ...
            fullfile(folder_list_out{indx_folder}, output_name)]);
    else
        error('MTsat map not found for %s', timepoint_folder);
    end

    % Files are already transformed (from step 2), so look for th_tr_* files first, then th_* files
    % Search for thresholded transformed files first (th_tr_*)
    mtsat_compressed = dir(fullfile(folder_list_out{indx_folder},'th_tr_*MTsat.nii.gz'));
    if isempty(mtsat_compressed)
        mtsat_compressed = dir(fullfile(folder_list_out{indx_folder},'th_tr_*MTsat.nii'));
    end
    % Fallback to th_* if no th_tr_* found
    if isempty(mtsat_compressed)
        mtsat_compressed = dir(fullfile(folder_list_out{indx_folder},'th_*MTsat.nii.gz'));
    end
    if isempty(mtsat_compressed)
        mtsat_compressed = dir(fullfile(folder_list_out{indx_folder},'th_*MTsat.nii'));
    end
    
    if isempty(mtsat_compressed)
        error('MTsat thresholded file not found for %s (looked for th_tr_*MTsat and th_*MTsat)', timepoint_folder);
    elseif endsWith(mtsat_compressed(1).name, '.gz')
        % Decompress .gz file
        gunzip(fullfile(mtsat_compressed(1).folder, mtsat_compressed(1).name));
        % Remove .gz extension from filename
        mtsat_for_masking = erase(mtsat_compressed(1).name, '.gz');
    else
        mtsat_for_masking = mtsat_compressed(1).name;
    end

    % Search for thresholded transformed A files first (th_tr_*)
    a_compressed = dir(fullfile(folder_list_out{indx_folder},'th_tr_*A.nii.gz'));
    if isempty(a_compressed)
        a_compressed = dir(fullfile(folder_list_out{indx_folder},'th_tr_*A.nii'));
    end
    % Fallback to th_* if no th_tr_* found
    if isempty(a_compressed)
        a_compressed = dir(fullfile(folder_list_out{indx_folder},'th_*A.nii.gz'));
    end
    if isempty(a_compressed)
        a_compressed = dir(fullfile(folder_list_out{indx_folder},'th_*A.nii'));
    end
    
    if isempty(a_compressed)
        error('A thresholded file not found for %s (looked for th_tr_*A and th_*A)', timepoint_folder);
    elseif endsWith(a_compressed(1).name, '.gz')
        % Decompress .gz file
        gunzip(fullfile(a_compressed(1).folder, a_compressed(1).name));
        % Remove .gz extension from filename
        a_for_unbiasing = erase(a_compressed(1).name, '.gz');
    else
        a_for_unbiasing = a_compressed(1).name;
    end

    % ===== STEP 1: Run mri_synthseg to create brain mask =====
    % Check if mask already exists (skip option - temporary until pipeline is stable)
    mask_file_nii = fullfile(folder_list_out{indx_folder}, 'brainMask_synthseg.nii');
    mask_file_gz = fullfile(folder_list_out{indx_folder}, 'brainMask_synthseg.nii.gz');
    
    if exist(mask_file_nii, 'file') || exist(mask_file_gz, 'file')
        % Mask already exists, skip synthseg computation
        disp(['. Mask already exists for ' timepoint_folder ' - skipping synthseg computation']);
        if exist(mask_file_gz, 'file') && ~exist(mask_file_nii, 'file')
            % Decompress .gz file
            gunzip(mask_file_gz);
            if ~exist(mask_file_nii, 'file')
                error('Failed to decompress mask file: %s', mask_file_gz);
            end
        end
        mask_file = mask_file_nii;
        seg_file = fullfile(folder_list_out{indx_folder}, 'synthseg_seg.nii');
        if ~exist(seg_file, 'file')
            seg_file = fullfile(folder_list_out{indx_folder}, 'synthseg_seg.nii.gz');
        end
        % #region agent log
        debug_log('threshold_mask_and_bias_correct_mpm_maps.m:114', 'Synthseg skipped - mask exists', struct('mask_file', mask_file_nii, 'mask_exists', exist(mask_file_nii, 'file')), 'E', 'run1');
        % #endregion
    else
        % Mask doesn't exist, run synthseg
        disp(['. Running mri_synthseg for brain masking on folder ' timepoint_folder]);
        mtsat_file_fullpath = fullfile(folder_list_out{indx_folder}, mtsat_for_masking);
        % #region agent log
        debug_log('threshold_mask_and_bias_correct_mpm_maps.m:114', 'Synthseg entry', struct('folder_idx', indx_folder, 'mtsat_file', mtsat_file_fullpath, 'file_exists', exist(mtsat_file_fullpath, 'file')), 'E', 'run1');
        % #endregion
        
        % Run synthseg
        try
            [mask_file, seg_file] = run_synthseg_for_brain_mask(mtsat_file_fullpath, ...
                                                                folder_list_out{indx_folder}, ...
                                                                brain_path, ...
                                                                params.synthseg_options);
            % #region agent log
            debug_log('threshold_mask_and_bias_correct_mpm_maps.m:121', 'Synthseg completed', struct('mask_file', mask_file, 'seg_file', seg_file, 'mask_exists', exist(mask_file, 'file')), 'E', 'run1');
            % #endregion
        catch ME
            % #region agent log
            debug_log('threshold_mask_and_bias_correct_mpm_maps.m:125', 'Synthseg failed', struct('error_msg', ME.message, 'error_id', ME.identifier), 'E', 'run1');
            % #endregion
            rethrow(ME);
        end
        
        % Decompress mask if needed
        if endsWith(mask_file, '.gz')
            gunzip(mask_file);
            mask_file_nii = erase(mask_file, '.gz');
            % Verify decompressed file exists
            if ~exist(mask_file_nii, 'file')
                error('Mask file decompression failed: %s -> %s', mask_file, mask_file_nii);
            end
        else
            mask_file_nii = mask_file;
        end
    end
    
    % Verify mask file exists before loading (should always exist after skip/run section above)
    if ~exist(mask_file_nii, 'file')
        error('Mask file not found: %s', mask_file_nii);
    end
    
    % ===== STEP 2: Apply mask to MTsat and A maps manually =====
    disp(['. Applying synthseg mask to MTsat and A maps from folder ' timepoint_folder]);
    
    % Load mask
    mask_info = niftiinfo(mask_file_nii);
    mask_data_raw = niftiread(mask_file_nii);
    
    % Mask should be saved as uint8 with values 0 and 1 (or 0 and 255)
    % Convert to double and normalize to 0-1 range
    mask_data = double(mask_data_raw);
    
    % Check if mask values are in 0-1 range or 0-255 range
    mask_max = max(mask_data(:));
    if mask_max > 1.5
        % Likely 0-255 range, normalize to 0-1
        mask_data = mask_data / 255;
    end
    
    % Verify mask has non-zero values after loading
    mask_nonzero = sum(mask_data(:) > 0);
    if mask_nonzero == 0
        error('Mask is empty (all zeros) for %s. Check synthseg output at: %s', timepoint_folder, mask_file_nii);
    end
    fprintf('  Mask loaded: %d non-zero voxels (%.2f%% of volume)\n', mask_nonzero, 100*mask_nonzero/numel(mask_data));
    
    % Binarize mask (values > 0.5 are brain)
    mask_binary = mask_data > 0.5;
    
    % Verify mask_binary has non-zero values
    if sum(mask_binary(:)) == 0
        error('Mask binary is empty (all zeros) for %s. Mask may be too low intensity.', timepoint_folder);
    end
    
    % Clean mask (keep largest connected component)
    CC = bwconncomp(mask_binary, 6);
    if CC.NumObjects > 0
        numPixels = cellfun(@numel, CC.PixelIdxList);
        [~, idx] = max(numPixels);
        mask_binary = zeros(size(mask_binary));
        mask_binary(CC.PixelIdxList{idx}) = 1;
    end
    
    % Verify mask still has values after cleaning
    if sum(mask_binary(:)) == 0
        error('Mask became empty after cleaning for %s. Check mask quality.', timepoint_folder);
    end
    
    % Mask MTsat (save it)
    mtsat_file_path = fullfile(folder_list_out{indx_folder}, mtsat_for_masking);
    if ~exist(mtsat_file_path, 'file')
        error('MTsat file not found: %s', mtsat_file_path);
    end
    
    mtsat_info = niftiinfo(mtsat_file_path);
    mtsat_data = double(niftiread(mtsat_file_path));
    if isfield(mtsat_info, 'MultiplicativeScaling') && ~isempty(mtsat_info.MultiplicativeScaling)
        mtsat_data = mtsat_data * mtsat_info.MultiplicativeScaling;
    end
    if isfield(mtsat_info, 'AdditiveOffset') && ~isempty(mtsat_info.AdditiveOffset)
        mtsat_data = mtsat_data + mtsat_info.AdditiveOffset;
    end
    
    % Verify dimensions match
    if ~isequal(size(mtsat_data), size(mask_binary))
        error('Dimension mismatch: MTsat (%d x %d x %d) vs mask (%d x %d x %d) for %s', ...
              size(mtsat_data), size(mask_binary), timepoint_folder);
    end
    
    mtsat_masked = mtsat_data .* double(mask_binary);

    % Verify masked data has non-zero values
    mtsat_masked_nonzero = sum(mtsat_masked(:) ~= 0);
    if mtsat_masked_nonzero == 0
        warning('Masked MTsat is empty for %s. Check mask alignment and MTsat values.', timepoint_folder);
        fprintf('  Debug: MTsat data range: [%.2f, %.2f], non-zero voxels: %d\n', ...
                min(mtsat_data(:)), max(mtsat_data(:)), sum(mtsat_data(:) ~= 0));
        fprintf('  Debug: Mask binary non-zero voxels: %d\n', sum(mask_binary(:)));
        fprintf('  Debug: Overlap (both non-zero): %d\n', sum((mtsat_data(:) ~= 0) & mask_binary(:)));
    else
        fprintf('  Masked MTsat: %d non-zero voxels (%.2f%% of volume)\n', ...
                mtsat_masked_nonzero, 100*mtsat_masked_nonzero/numel(mtsat_masked));
    end
    masked_mtsat_filename = ['masked_' mtsat_for_masking];
    mtsat_info.Datatype = 'double';
    mtsat_info.BitsPerPixel = 64;
    % If source MTsat is already orthonormal, masked output keeps same header; else fix for ANTs/ITK
    if check_nifti_orthonormal(mtsat_file_path)
        mtsat_info_out = mtsat_info;
    else
        mtsat_info_out = orthonormalize_nifti_info(mtsat_info, mtsat_file_path);
    end
    masked_mtsat_path = fullfile(folder_list_out{indx_folder}, masked_mtsat_filename);
    niftiwrite(mtsat_masked, masked_mtsat_path, mtsat_info_out);
    fix_nifti_orthonormal(masked_mtsat_path);  % Ensure orthonormal for ANTs/ITK (idempotent if already ok)
    
    % Mask A (temporary - for bias correction, will be deleted later)
    a_file_path = fullfile(folder_list_out{indx_folder}, a_for_unbiasing);
    if ~exist(a_file_path, 'file')
        error('A map file not found: %s', a_file_path);
    end
    
    a_info = niftiinfo(a_file_path);
    a_data = double(niftiread(a_file_path));
    if isfield(a_info, 'MultiplicativeScaling') && ~isempty(a_info.MultiplicativeScaling)
        a_data = a_data * a_info.MultiplicativeScaling;
    end
    if isfield(a_info, 'AdditiveOffset') && ~isempty(a_info.AdditiveOffset)
        a_data = a_data + a_info.AdditiveOffset;
    end
    
    % Verify dimensions match
    if ~isequal(size(a_data), size(mask_binary))
        error('Dimension mismatch: A map (%d x %d x %d) vs mask (%d x %d x %d) for %s', ...
              size(a_data), size(mask_binary), timepoint_folder);
    end
    
    a_masked = a_data .* double(mask_binary);
    
    % Verify masked data has non-zero values
    a_masked_nonzero = sum(a_masked(:) ~= 0);
    if a_masked_nonzero == 0
        warning('Masked A map is empty for %s. Check mask alignment and A map values.', timepoint_folder);
        fprintf('  Debug: A map data range: [%.2f, %.2f], non-zero voxels: %d\n', ...
                min(a_data(:)), max(a_data(:)), sum(a_data(:) ~= 0));
        fprintf('  Debug: Mask binary non-zero voxels: %d\n', sum(mask_binary(:)));
        fprintf('  Debug: Overlap (both non-zero): %d\n', sum((a_data(:) ~= 0) & mask_binary(:)));
    else
        fprintf('  Masked A map: %d non-zero voxels (%.2f%% of volume)\n', ...
                a_masked_nonzero, 100*a_masked_nonzero/numel(a_masked));
    end
    masked_a_filename = ['masked_' a_for_unbiasing];
    masked_a_path = fullfile(folder_list_out{indx_folder}, masked_a_filename);
    a_info.Datatype = 'double';
    a_info.BitsPerPixel = 64;
    % Orthonormal header for A so SPM/ANTs see consistent geometry (same as masked_MTsat)
    if check_nifti_orthonormal(a_file_path)
        a_info_out = a_info;
    else
        a_info_out = orthonormalize_nifti_info(a_info, a_file_path);
    end
    niftiwrite(a_masked, masked_a_path, a_info_out);
    fix_nifti_orthonormal(masked_a_path);  % Ensure orthonormal for SPM/ANTs/ITK (idempotent if already ok)
    
    % Store filenames for cleanup
    mtsat_filenames{indx_folder} = mtsat_for_masking;
    a_filenames{indx_folder} = a_for_unbiasing;
    
    % Prepare inputs for bias correction (5 inputs total)
    % File paths need to include volume index for SPM: 'path/to/file.nii,1'
    masked_mtsat_file_path = fullfile(folder_list_out{indx_folder}, masked_mtsat_filename);
    masked_a_file_path = fullfile(folder_list_out{indx_folder}, masked_a_filename);
    original_a_file_path = fullfile(folder_list_out{indx_folder}, a_for_unbiasing);
    
    % Input 1: Masked MTsat for batch 1 channel 1 (no ',1' suffix - will be added by SPM or job file)
    inputs{1, indx_folder} = {masked_mtsat_file_path};
    
    % Input 2: Masked A for batch 1 channel 2 (bias correction target)
    inputs{2, indx_folder} = {masked_a_file_path};
    
    % Input 3: Will be set after batch 1 runs (contains original A and bias field file paths)
    % Placeholder for now - will be filled after batch 1 execution finds the bias field file
    inputs{3, indx_folder} = {original_a_file_path};  % Temporary - will be updated after batch 1
    
    % Input 4: Output filename for bias-corrected A
    inputs{4, indx_folder} = ['bc_' a_for_unbiasing];
    
    % Input 5: Output directory
    inputs{5, indx_folder} = folder_list_out(indx_folder);
end

% ===== STEP 3: Run bias correction (batches 1-2, originally 5-6) =====
disp('. Running bias correction on masked A maps...');
for indx_job = 1:nrun
    % #region agent log
    debug_log('threshold_mask_and_bias_correct_mpm_maps.m:200', 'Bias correction entry', struct('job_idx', indx_job, 'job_file', jobs{indx_job}), 'F', 'run1');
    % #endregion
    % Load job file
    job_batch = load_and_fix_job_paths(jobs{indx_job});
    % #region agent log
    debug_log('threshold_mask_and_bias_correct_mpm_maps.m:205', 'Job batch loaded', struct('num_batches', length(job_batch)), 'F', 'run1');
    % #endregion
    
    % Modified job file now contains only batches 5-6 (renumbered as 1-2)
    % Batch 1 (original 5): Bias correction on masked A - generates bias field
    % Batch 2 (original 6): Apply bias field to original A
    
    % Step 3a: Verify batch 1 has correct write settings for bias field
    % Check that channel(2).write is set to save bias field
    if ~isfield(job_batch{1}, 'spm') || ~isfield(job_batch{1}.spm, 'spatial') || ...
       ~isfield(job_batch{1}.spm.spatial, 'preproc') || ~isfield(job_batch{1}.spm.spatial.preproc, 'channel') || ...
       length(job_batch{1}.spm.spatial.preproc.channel) < 2
        error('Job batch 1 does not have the expected channel structure');
    end
    
    % Ensure channel 2 has write settings to save bias field
    % Note: In multi-channel segmentation, SPM creates a unified bias field estimate
    % The bias field is typically saved based on the channel with write(1) = 1
    % However, if channel 1 has a much higher biasreg value, SPM might save it based on channel 1
    % To be safe, ensure channel 2 (which has the target A map) has write enabled
    
    % Check channel 2 write settings
    if isfield(job_batch{1}.spm.spatial.preproc.channel(2), 'write')
        if job_batch{1}.spm.spatial.preproc.channel(2).write(1) ~= 1
            fprintf('  WARNING: Channel 2 write(1) is not set to 1. Setting to [1 0] to save bias field.\n');
            job_batch{1}.spm.spatial.preproc.channel(2).write = [1 0];
        end
    else
        fprintf('  WARNING: Channel 2 write field not found. Setting to [1 0] to save bias field.\n');
        job_batch{1}.spm.spatial.preproc.channel(2).write = [1 0];
    end
    
    % Also check if channel 1 has higher biasreg - if so, we might need to enable write on channel 1 too
    % This ensures the bias field is saved regardless of which channel SPM uses for output
    if isfield(job_batch{1}.spm.spatial.preproc.channel(1), 'biasreg') && ...
       isfield(job_batch{1}.spm.spatial.preproc.channel(2), 'biasreg')
        biasreg_ch1 = job_batch{1}.spm.spatial.preproc.channel(1).biasreg;
        biasreg_ch2 = job_batch{1}.spm.spatial.preproc.channel(2).biasreg;
        if biasreg_ch1 > biasreg_ch2 && biasreg_ch1 > 0.1
            % Channel 1 has stronger bias correction, might be used for bias field output
            fprintf('  Note: Channel 1 has stronger bias correction (biasreg=%.3f vs %.3f).\n', biasreg_ch1, biasreg_ch2);
            fprintf('  Ensuring channel 1 also has write enabled to save bias field...\n');
            if isfield(job_batch{1}.spm.spatial.preproc.channel(1), 'write')
                job_batch{1}.spm.spatial.preproc.channel(1).write = [1 0];
            else
                job_batch{1}.spm.spatial.preproc.channel(1).write = [1 0];
            end
        end
    end
    
    % Step 3b: Run batch 1 (segmentation/bias correction) first
    % Inputs for batch 1: masked MTsat and masked A (file paths without ',1' - SPM will handle it)
    batch1_inputs = {inputs{1, indx_job}, inputs{2, indx_job}};
    
    % Create a temporary job structure with only batch 1
    batch1_job = {job_batch{1}};
    
    % Display input file info for debugging
    fprintf('  Running batch 1 (segmentation/bias correction) for job %d/%d...\n', indx_job, nrun);
    fprintf('    Channel 1 input: %s\n', inputs{1, indx_job}{1});
    fprintf('    Channel 2 input: %s\n', inputs{2, indx_job}{1});
    fprintf('    Channel 2 write settings: [%d %d]\n', job_batch{1}.spm.spatial.preproc.channel(2).write);
    
    % Run batch 1
    spm_jobman('run', batch1_job, batch1_inputs{:});
    
    % Fix SPM-written NIfTIs (Segment can write rounded qform -> non-orthonormal; ITK/ANTs reject)
    output_folder = folder_list_out{indx_job};
    spm_nii_batch1 = [dir(fullfile(output_folder, 'BiasField_*.nii')); dir(fullfile(output_folder, 'm*.nii'))];
    for f = 1:numel(spm_nii_batch1)
        fp = fullfile(spm_nii_batch1(f).folder, spm_nii_batch1(f).name);
        fix_nifti_orthonormal(fp);
    end
    
    % Step 3c: Find the bias field file created by batch 1
    % SPM saves bias fields with pattern: BiasField_<input_filename>.nii
    % The input for channel 2 was the masked A file
    % First, let's list all files in the output folder to see what was created
    output_folder = folder_list_out{indx_job};
    all_files = dir(output_folder);
    all_filenames = {all_files(~[all_files.isdir]).name};
    fprintf('  Files created in output folder:\n');
    for f = 1:min(20, length(all_filenames))  % Show first 20 files
        fprintf('    %s\n', all_filenames{f});
    end
    if length(all_filenames) > 20
        fprintf('    ... and %d more files\n', length(all_filenames) - 20);
    end
    
    % Parse the masked A file path to find potential bias field names
    masked_a_input_path = inputs{2, indx_job}{1};
    [masked_a_dir, masked_a_name_full, masked_a_ext] = fileparts(masked_a_input_path);
    
    % Remove ',1' suffix if present
    masked_a_name = masked_a_name_full;
    if endsWith(masked_a_name, ',1')
        masked_a_name = masked_a_name(1:end-2);
    end
    
    % SPM saves bias fields in the same directory as the input file
    % The naming pattern is typically: BiasField_<original_filename>.nii
    % Note: SPM uses the full filename (with extension) for the bias field name
    output_folder = folder_list_out{indx_job};
    
    % Search for bias field file using wildcard pattern
    % SPM saves bias fields with pattern: BiasField_*.nii
    bias_field_pattern = fullfile(output_folder, 'BiasField_*.nii');
    bias_field_search = dir(bias_field_pattern);
    
    bias_field_file = '';
    if ~isempty(bias_field_search)
        % Use the first match (should typically be only one)
        bias_field_file = fullfile(bias_field_search(1).folder, bias_field_search(1).name);
    end
    
    if isempty(bias_field_file)
        error('Bias field file not found after batch 1 execution in folder: %s\nSearched for patterns based on input: %s\nPlease check SPM output or job configuration.', ...
              output_folder, masked_a_name);
    end
    
    fprintf('  Found bias field: %s\n', bias_field_file);
    
    % Step 3c: Prepare inputs for batch 2 (imcalc to apply bias field)
    % Input 3 should contain both: original A file and bias field file
    % Both should be file paths only (no cfg_dep mixing) - SPM will add ',1' if needed
    original_a_path = inputs{3, indx_job}{1};
    bias_field_path = bias_field_file;
    
    % Input 3: column cell array with both file paths (matching user's format: {file1; file2})
    inputs{3, indx_job} = {original_a_path; bias_field_path};
    
    % Prepare all inputs for batch 2
    batch2_inputs = {inputs{3, indx_job}, inputs{4, indx_job}, inputs{5, indx_job}};
    
    % Create a temporary job structure with only batch 2
    batch2_job = {job_batch{2}};
    
    % Run batch 2
    fprintf('  Running batch 2 (bias field application) for job %d/%d...\n', indx_job, nrun);
    spm_jobman('run', batch2_job, batch2_inputs{:});
    
    % Fix batch 2 (imcalc) output NIfTI for orthonormal header (ANTs/ITK)
    bc_name = ['bc_' a_filenames{indx_job}];
    bc_path = fullfile(folder_list_out{indx_job}, bc_name);
    if exist(bc_path, 'file')
        fix_nifti_orthonormal(bc_path);
    end
end

for indx_job = 1:nrun
    [~, timepoint_folder] = fileparts(folder_list_out(indx_job));
    disp(['. Cleaning and finalizing outputs from folder ' timepoint_folder]);
    
    % Clean up decompressed .nii files from input folder (step 2 output)
    % These files were temporarily decompressed from .nii.gz for processing
    if ~isempty(decompressed_input_files{indx_job})
        fprintf('  Cleaning up decompressed .nii files from input folder (step 2)...\n');
        for file_idx = 1:length(decompressed_input_files{indx_job})
            file_path = decompressed_input_files{indx_job}{file_idx};
            if exist(file_path, 'file')
                % Only delete if corresponding .nii.gz exists (safety check)
                gz_version = [file_path '.gz'];
                if exist(gz_version, 'file')
                    try
                        delete(file_path);
                        fprintf('    Deleted: %s\n', file_path);
                    catch ME
                        warning('Failed to delete decompressed file %s: %s', file_path, ME.message);
                    end
                else
                    warning('Corresponding .nii.gz not found for %s, keeping .nii file', file_path);
                end
            end
        end
    end

    % Clean masked MTsat (keep largest connected component)
    masked_mtsat_file = fullfile(folder_list_out{indx_job}, ['masked_' mtsat_filenames{indx_job}]);
    if exist(masked_mtsat_file, 'file')
        mtsat_info = niftiinfo(masked_mtsat_file);
        mtsat_data = double(niftiread(mtsat_info));
        if isfield(mtsat_info, 'MultiplicativeScaling') && ~isempty(mtsat_info.MultiplicativeScaling)
            mtsat_data = mtsat_data * mtsat_info.MultiplicativeScaling;
        end
        if isfield(mtsat_info, 'AdditiveOffset') && ~isempty(mtsat_info.AdditiveOffset)
            mtsat_data = mtsat_data + mtsat_info.AdditiveOffset;
        end
        
        mtsat_binary = mtsat_data > 0;
        CC = bwconncomp(mtsat_binary, 6);
        if CC.NumObjects > 0
    numPixels = cellfun(@numel, CC.PixelIdxList);
            [~, idx] = max(numPixels);
            mtsat_mask = zeros(size(mtsat_binary));
            mtsat_mask(CC.PixelIdxList{idx}) = 1;
            mtsat_cleaned = mtsat_data .* double(mtsat_mask);

            cleaned_mtsat_filename = ['cleaned_masked_' mtsat_filenames{indx_job}];
            mtsat_info.Datatype = 'double';
            mtsat_info.BitsPerPixel = 64;
            masked_mtsat_file = fullfile(folder_list_out{indx_job}, ['masked_' mtsat_filenames{indx_job}]);
            % If source (masked MTsat) is already orthonormal, keep header; else fix for ANTs/ITK
            if check_nifti_orthonormal(masked_mtsat_file)
                mtsat_info_out = mtsat_info;
            else
                mtsat_info_out = orthonormalize_nifti_info(mtsat_info, masked_mtsat_file);
            end
            cleaned_mtsat_path = fullfile(folder_list_out{indx_job}, cleaned_mtsat_filename);
            niftiwrite(mtsat_cleaned, cleaned_mtsat_path, mtsat_info_out);
            fix_nifti_orthonormal(cleaned_mtsat_path);  % Ensure orthonormal for ANTs/ITK (idempotent if already ok)
        end
    end
    
    % Delete masked A (only needed for bias correction, not saved)
    masked_a_file = fullfile(folder_list_out{indx_job}, ['masked_' a_filenames{indx_job}]);
    if exist(masked_a_file, 'file')
        delete(masked_a_file);
    end
    
    % Compress .nii files (keep .nii.gz files compressed)
    nii_files = dir(fullfile(folder_list_out{indx_job}, '*.nii'));
    % Exclude .nii.gz files
    nii_files = nii_files(~endsWith({nii_files.name}, '.gz'));
    for gzip_indx = 1:numel(nii_files)
        if ~endsWith(nii_files(gzip_indx).name, '.gz')
            gzip(fullfile(nii_files(gzip_indx).folder, nii_files(gzip_indx).name));
            delete(fullfile(nii_files(gzip_indx).folder, nii_files(gzip_indx).name));
        end
    end
end

end

function file_info = find_file_and_decompress(folder_path, pattern)
%FIND_FILE_AND_DECOMPRESS Find file matching pattern and decompress if needed
%   Pattern should be like 'tr_Lcpca*_R1*.nii' or 'Lcpca*_R1*.nii'
%   Searches for both .nii and .nii.gz versions, prefers .nii, decompresses if needed
    
    % Verify folder exists
    if ~exist(folder_path, 'dir')
        file_info = [];
        return;
    end
    
    % Search for .nii files first (preferred)
    pattern_nii = pattern;  % Pattern already ends with '*.nii'
    files_nii = dir(fullfile(folder_path, pattern_nii));
    files_nii = files_nii(~[files_nii.isdir]);  % Exclude directories
    % Filter out .nii.gz files (dir returns both .nii and .nii.gz when searching for *.nii)
    if ~isempty(files_nii)
        files_nii = files_nii(~endsWith({files_nii.name}, '.gz'));
    end
    
    % If .nii found, return it
    if ~isempty(files_nii)
        file_info = files_nii(1);
        return;
    end
    
    % Search for .nii.gz files
    pattern_gz = [pattern '.gz'];
    files_gz = dir(fullfile(folder_path, pattern_gz));
    files_gz = files_gz(~[files_gz.isdir]);  % Exclude directories
    
    % If .nii.gz found, decompress it
    if ~isempty(files_gz)
        gz_file_path = fullfile(files_gz(1).folder, files_gz(1).name);
        gunzip(gz_file_path);
        % Find the decompressed file
        [~, name_only, ~] = fileparts(files_gz(1).name);  % Removes .gz, leaves .nii
        decompressed_file = dir(fullfile(files_gz(1).folder, name_only));
        if ~isempty(decompressed_file)
            file_info = decompressed_file(1);
        else
            file_info = [];
        end
    else
        file_info = [];
    end
end
