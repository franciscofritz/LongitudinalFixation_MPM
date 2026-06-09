function test_mri_synthseg_brainmask(brain_path, options)
%TEST_MRI_SYNTHSEG_BRAINMASK Test mri_synthseg for brain masking on MTsat images
%
%   test_mri_synthseg_brainmask(BRAIN_PATH, OPTIONS)
%
%   Tests mri_synthseg on MTsat images from each timepoint folder to evaluate
%   whether it can produce good brain masks for the preprocessing pipeline.
%
%   This is a test script to evaluate if mri_synthseg can replace the current
%   segmentation-based masking approach used for bias correction of A maps.
%
%   Inputs:
%       brain_path - Path to BrainX folder (e.g., 'Brain1')
%       options - Optional structure with fields:
%           .input_folder - Folder containing MTsat images
%                           '250515_ThresholdMPM' (default) - thresholded MPM folder
%           .output_folder - Folder to save results (default: 'test_synthseg_masks')
%           .prefix_pattern - Pattern to find MTsat files (default: 'Lcpca*MTsat*.nii')
%           .clean_existing - If true, removes existing output folder (default: false)
%           .verbose - If true, prints detailed info (default: true)
%           .synthseg_cmd - Command to run mri_synthseg (default: 'mri_synthseg')
%                           Example: 'netapp freesurfer --version=7.4.1 mri_synthseg'
%           .exclude_csf - If true, excludes CSF/ventricles from mask (default: true)
%           .is_exvivo - If true, applies hybrid gap-filling for ex vivo data (default: auto-detect)
%           .fill_cerebellum_gaps - If true, fills cerebellum gaps using intensity constraints (default: true)
%           .num_threads - Number of threads for processing (default: 8)
%           .use_robust - Use --robust flag for better ex vivo data handling (default: true)
%           .use_ct_mode - Use --ct flag for CT-like contrast (default: false)
%           .additional_flags - Additional flags for mri_synthseg (default: '')
%
%   Outputs:
%       Results are saved in: brain_path/test_synthseg_masks/
%       For each timepoint:
%           - synthseg_mask_<timepoint>.nii - Brain mask from synthseg
%           - synthseg_seg_<timepoint>.nii - Segmentation from synthseg
%           - synthseg_summary_<timepoint>.txt - Summary statistics
%
%   Example:
%       % Test on original MPM images
%       test_mri_synthseg_brainmask('Brain1');
%
%       % Test on thresholded images
%       test_mri_synthseg_brainmask('Brain1', struct('input_folder', '250515_ThresholdMPM'));
%
%   Requirements:
%       - FreeSurfer must be installed and mri_synthseg available in PATH
%       - MTsat images must exist in timepoint folders

    % Default options
    if nargin < 2
        options = struct();
    end
    if ~isfield(options, 'input_folder')
        % Default: ThresholdMPM folder (after MPM creation, step 1.5)
        % This is where MTsat images are located after MPM estimation
        options.input_folder = '250515_ThresholdMPM';
    end
    if ~isfield(options, 'output_folder')
        options.output_folder = 'test_synthseg_masks';
    end
    if ~isfield(options, 'prefix_pattern')
        % Default pattern for MTsat files after MPM creation (Lcpca prefix)
        options.prefix_pattern = 'Lcpca*MTsat*.nii';
    end
    if ~isfield(options, 'clean_existing')
        options.clean_existing = false;
    end
    if ~isfield(options, 'verbose')
        options.verbose = true;
    end
    if ~isfield(options, 'synthseg_cmd')
        options.synthseg_cmd = 'mri_synthseg';  % Default command
    end
    if ~isfield(options, 'exclude_csf')
        options.exclude_csf = true;  % Default: exclude CSF from mask
    end
    if ~isfield(options, 'num_threads')
        options.num_threads = 8;  % Default: 8 threads for faster processing
    end
    if ~isfield(options, 'use_robust')
        options.use_robust = true;  % Default: use robust mode for ex vivo data
    end
    if ~isfield(options, 'use_ct_mode')
        options.use_ct_mode = false;  % Default: normal mode (not CT)
    end
    if ~isfield(options, 'additional_flags')
        options.additional_flags = '';  % Additional flags for advanced options
    end
    % Detect if ex vivo data (for applying hybrid approach)
    % Use brain_config.mat to determine based on FixativeName
    if ~isfield(options, 'is_exvivo')
        options.is_exvivo = detect_exvivo_from_config(brain_path);
    end
    if ~isfield(options, 'fill_cerebellum_gaps')
        options.fill_cerebellum_gaps = true;  % Default: fill gaps for ex vivo
    end
    if ~isfield(options, 'dilation_radius')
        options.dilation_radius = 4;  % Default: 4 voxel radius for cerebellum/brainstem
    end
    if ~isfield(options, 'intensity_range_expansion')
        options.intensity_range_expansion = 0.2;  % Expand range by 20% for brainstem inclusion
    end
    
    % Get absolute path
    brain_path = get_absolute_path(brain_path);
    [~, brain_name] = fileparts(brain_path);
    
    if options.verbose
        fprintf('========================================\n');
        fprintf('Testing mri_synthseg for Brain Masking\n');
        fprintf('========================================\n');
        fprintf('Brain: %s\n', brain_name);
        fprintf('Input folder: %s\n', options.input_folder);
        fprintf('Output folder: %s\n', options.output_folder);
        if options.is_exvivo
            fprintf('Data type: ex vivo\n');
        else
            fprintf('Data type: in situ\n');
        end
        fprintf('Threads: %d\n', options.num_threads);
        fprintf('Robust mode: %s\n', mat2str(options.use_robust));
        fprintf('CT mode: %s\n', mat2str(options.use_ct_mode));
        if options.is_exvivo
            fprintf('Cerebellum gap filling: %s\n', mat2str(options.fill_cerebellum_gaps));
            if options.fill_cerebellum_gaps
                fprintf('Dilation radius: %d voxels\n', options.dilation_radius);
                fprintf('Intensity range expansion: %.1f%%\n', 100 * options.intensity_range_expansion);
            end
        end
        if ~isempty(options.additional_flags)
            fprintf('Additional flags: %s\n', options.additional_flags);
        end
        fprintf('\n');
    end
    
    % Check if FreeSurfer/synthseg is available
    if ~check_synthseg_available(options.synthseg_cmd)
        error('mri_synthseg is not available. Command used: %s\nPlease ensure FreeSurfer is installed and accessible.', options.synthseg_cmd);
    end
    
    % Determine input path
    % MPM images are typically in tmp_preprocessing_folder after creation
    input_base = fullfile(brain_path, 'tmp_preprocessing_folder', options.input_folder);
    if ~exist(input_base, 'dir')
        % Try directly in brain_path (if user specified full path or different location)
        input_base = fullfile(brain_path, options.input_folder);
        if ~exist(input_base, 'dir')
            % Try OriginalMPM folder (step 1 output - may need unzipping)
            if contains(options.input_folder, 'ThresholdMPM')
                % Check if OriginalMPM exists (might need to extract from zip)
                alt_folder = strrep(options.input_folder, 'ThresholdMPM', 'OriginalMPM');
                alt_base = fullfile(brain_path, 'tmp_preprocessing_folder', alt_folder);
                if ~exist(alt_base, 'dir')
                    alt_base = fullfile(brain_path, alt_folder);
                end
                if exist(alt_base, 'dir')
                    warning('ThresholdMPM folder not found. Using OriginalMPM folder. Note: files may be zipped.');
                    input_base = alt_base;
                else
                    error('Input folder not found: %s\nAlso checked: %s\nPlease ensure MPM estimation (step 1) has been run.', ...
                          fullfile(brain_path, 'tmp_preprocessing_folder', options.input_folder), alt_base);
                end
            else
                error('Input folder not found: %s\nPlease ensure MPM estimation (step 1) has been run.', ...
                      fullfile(brain_path, 'tmp_preprocessing_folder', options.input_folder));
            end
        end
    end
    
    if ~exist(input_base, 'dir')
        error('Input folder not found: %s', input_base);
    end
    
    % Get timepoint folders
    timepoint_dirs = dir(input_base);
    timepoint_dirs = timepoint_dirs([timepoint_dirs.isdir] & ...
                                    ~ismember({timepoint_dirs.name}, {'.', '..'}));
    timepoint_names = {timepoint_dirs.name};
    
    if isempty(timepoint_names)
        error('No timepoint folders found in %s', input_base);
    end
    
    if options.verbose
        fprintf('Found %d timepoint folder(s)\n', length(timepoint_names));
    end
    
    % Create output folder
    output_base = fullfile(brain_path, options.output_folder);
    if options.clean_existing && exist(output_base, 'dir')
        rmdir(output_base, 's');
    end
    if ~exist(output_base, 'dir')
        mkdir(output_base);
    end
    
    % Process each timepoint
    results = struct();
    results.brain_name = brain_name;
    results.input_folder = input_base;
    results.output_folder = output_base;
    results.timepoints = {};
    results.success = [];
    results.errors = {};
    results.mask_volumes = [];  % Initialize mask volumes array
    
    for i = 1:length(timepoint_names)
        timepoint_name = timepoint_names{i};
        timepoint_path = fullfile(input_base, timepoint_name);
        
        if options.verbose
            fprintf('\n[%d/%d] Processing: %s\n', i, length(timepoint_names), timepoint_name);
        end
        
        % Find MTsat image
        mtsat_files = dir(fullfile(timepoint_path, options.prefix_pattern));
        
        % Also check for .nii.gz files
        if isempty(mtsat_files)
            mtsat_files = dir(fullfile(timepoint_path, [options.prefix_pattern '.gz']));
        end
        
        % If still not found, check in Results subfolder (if using OriginalMPM)
        if isempty(mtsat_files)
            results_folder = fullfile(timepoint_path, 'Results');
            if exist(results_folder, 'dir')
                mtsat_files = dir(fullfile(results_folder, options.prefix_pattern));
                if isempty(mtsat_files)
                    mtsat_files = dir(fullfile(results_folder, [options.prefix_pattern '.gz']));
                end
            end
        end
        
        if isempty(mtsat_files)
            warning('No MTsat image found in %s with pattern %s', timepoint_path, options.prefix_pattern);
            results.timepoints{end+1} = timepoint_name;
            results.success(end+1) = false;
            results.errors{end+1} = sprintf('No MTsat image found');
            continue;
        end
        
        % Use first matching file
        mtsat_file = mtsat_files(1);
        mtsat_fullpath = fullfile(mtsat_file.folder, mtsat_file.name);
        
        if options.verbose
            fprintf('  MTsat file: %s\n', mtsat_file.name);
        end
        
        % Prepare output filenames
        [~, base_name, ~] = fileparts(mtsat_file.name);
        if endsWith(base_name, '.nii')
            base_name = erase(base_name, '.nii');
        end
        
        output_mask = fullfile(output_base, sprintf('synthseg_mask_%s_%s.nii', timepoint_name, base_name));
        output_seg = fullfile(output_base, sprintf('synthseg_seg_%s_%s.nii', timepoint_name, base_name));
        % Note: --vol flag requires text file, so we skip volume summary file for now
        % Volume stats can be computed from segmentation if needed
        
        % Check if file is compressed - synthseg may need uncompressed
        need_decompress = false;
        temp_file = '';
        if endsWith(mtsat_fullpath, '.gz')
            if options.verbose
                fprintf('  Decompressing .nii.gz file for synthseg...\n');
            end
            % Decompress temporarily
            [temp_dir, ~, ~] = fileparts(mtsat_fullpath);
            temp_file = fullfile(temp_dir, ['temp_' base_name '.nii']);
            gunzip(mtsat_fullpath, temp_dir);
            [~, temp_name, ~] = fileparts(temp_file);
            temp_file = fullfile(temp_dir, [temp_name '.nii']);
            mtsat_fullpath = temp_file;
            need_decompress = true;
        end
        
        try
            % Save original image info for resampling back to original resolution
            original_img_info = niftiinfo(mtsat_fullpath);
            original_resolution = original_img_info.PixelDimensions(1:3);
            original_dimensions = original_img_info.ImageSize;
            
            if options.verbose
                fprintf('  Original image resolution: %.2f x %.2f x %.2f mm\n', original_resolution);
                fprintf('  Original image dimensions: %d x %d x %d\n', original_dimensions);
            end
            
            % Run mri_synthseg (will output at 1mm resolution)
            % Build command with appropriate flags for ex vivo data
            cmd_parts = {options.synthseg_cmd, '--i', mtsat_fullpath, '--o', output_seg};
            
            % Add fast flag (faster processing)
            cmd_parts{end+1} = '--fast';
            
            % Add robust flag if requested (better for ex vivo data)
            if options.use_robust
                cmd_parts{end+1} = '--robust';
            end
            
            % Add CT mode if requested (for CT-like contrast)
            if options.use_ct_mode
                cmd_parts{end+1} = '--ct';
            end
            
            % Add threads
            if options.num_threads > 1
                cmd_parts{end+1} = '--threads';
                cmd_parts{end+1} = num2str(options.num_threads);
            end
            
            % Add parcellation flag
            cmd_parts{end+1} = '--parc';
            
            % Add any additional flags
            if ~isempty(options.additional_flags)
                additional_parts = strsplit(options.additional_flags);
                cmd_parts = [cmd_parts, additional_parts];
            end
            
            % Build final command string
            cmd = strjoin(cmd_parts, ' ');
            
            if options.verbose
                fprintf('  Running: %s\n', options.synthseg_cmd);
            end
            
            [status, cmdout] = system(cmd);
            
            if status ~= 0
                error('mri_synthseg failed: %s', cmdout);
            end
            
            % Verify segmentation was created
            if ~exist(output_seg, 'file')
                error('Segmentation file was not created: %s', output_seg);
            end
            
            % Load segmentation (at 1mm resolution)
            seg_info = niftiinfo(output_seg);
            seg_data = niftiread(output_seg);
            
            if options.verbose
                synthseg_resolution = seg_info.PixelDimensions(1:3);
                fprintf('  Synthseg output resolution: %.2f x %.2f x %.2f mm\n', synthseg_resolution);
            end
            
            % Create brain mask from segmentation
            if options.verbose
                if options.exclude_csf
                    fprintf('  Creating brain mask (excluding CSF/ventricles)...\n');
                else
                    fprintf('  Creating brain mask (including all tissue)...\n');
                end
            end
            
            if options.exclude_csf
                % Exclude CSF and ventricles from mask
                % FreeSurfer labels to exclude (CSF spaces):
                % 4, 43: Lateral ventricles
                % 14: 3rd ventricle
                % 15: 4th ventricle  
                % 24: CSF
                % 31: Choroid plexus (often treated as CSF)
                % 5, 44: Cerebellum (optional - user may want to include)
                csf_labels = [4, 43, 14, 15, 24, 31];  % CSF and ventricle labels
                mask_data = double(~ismember(seg_data, csf_labels) & seg_data > 0);
            else
                % Include all brain tissue (all non-zero voxels)
                mask_data = double(seg_data > 0);
            end
            
            % Apply hybrid approach for ex vivo data: fill cerebellum gaps
            if options.is_exvivo && options.fill_cerebellum_gaps
                if options.verbose
                    fprintf('  Applying hybrid approach (filling cerebellum gaps for ex vivo)...\n');
                end
                
                % Load original MTsat at synthseg resolution for intensity constraints
                % We'll need to resample MTsat to synthseg space temporarily
                mtsat_at_seg_res = resample_to_reference_space(mtsat_fullpath, seg_info);
                
                % Apply hybrid closing: morphological operations constrained by intensity
                mask_data = fill_gaps_with_intensity_constraint(mask_data, mtsat_at_seg_res, options);
            end
            
            % Resample mask back to original resolution if needed
            if any(abs(seg_info.PixelDimensions(1:3) - original_resolution) > 0.01)
                if options.verbose
                    fprintf('  Resampling mask back to original resolution...\n');
                end
                
                % Use SPM to resample mask to original image space
                mask_data_resampled = resample_mask_to_reference(mask_data, seg_info, original_img_info);
                mask_data = mask_data_resampled;
                
                % Verify dimensions match
                if ~isequal(size(mask_data), original_img_info.ImageSize)
                    error('Resampled mask dimensions (%s) do not match original image (%s)', ...
                        mat2str(size(mask_data)), mat2str(original_img_info.ImageSize));
                end
            else
                if options.verbose
                    fprintf('  No resampling needed (resolution matches)\n');
                end
            end
            
            % Prepare mask data - ensure it's uint8 and matches expected dimensions
            mask_data_final = uint8(mask_data > 0);
            
            % Create mask info from original image, but adjust for mask
            mask_info = original_img_info;
            mask_info.Description = 'Brain mask from mri_synthseg';
            mask_info.Datatype = 'uint8';
            mask_info.BitsPerPixel = 8;
            mask_info.AdditiveOffset = 0;
            mask_info.MultiplicativeScaling = 1;
            
            % Ensure dimensions match
            if ~isequal(size(mask_data_final), mask_info.ImageSize)
                error('Mask dimensions (%s) do not match header ImageSize (%s)', ...
                    mat2str(size(mask_data_final)), mat2str(mask_info.ImageSize));
            end
            
            % Save mask
            niftiwrite(mask_data_final, output_mask, mask_info);
            
            % Load and analyze mask (now at original resolution)
            mask_info = niftiinfo(output_mask);
            mask_data_final = niftiread(output_mask);
            voxel_vol_mm3 = prod(mask_info.PixelDimensions(1:3));  % Volume per voxel in mm³
            mask_vol_mm3 = sum(mask_data_final(:) > 0) * voxel_vol_mm3 / 1000;  % Volume in ml
            
            if options.verbose
                fprintf('  ✓ Success!\n');
                fprintf('    Mask volume: %.2f ml\n', mask_vol_mm3);
                fprintf('    Mask saved: %s\n', output_mask);
                fprintf('    Segmentation saved: %s\n', output_seg);
            end
            
            results.timepoints{end+1} = timepoint_name;
            results.success(end+1) = true;
            results.errors{end+1} = '';
            results.mask_volumes(end+1) = mask_vol_mm3;
            
        catch ME
            warning('Failed to process %s: %s', timepoint_name, ME.message);
            results.timepoints{end+1} = timepoint_name;
            results.success(end+1) = false;
            results.errors{end+1} = ME.message;
            if ~isfield(results, 'mask_volumes')
                results.mask_volumes = [];
            end
        end
        
        % Clean up temporary file if created
        if need_decompress && exist(temp_file, 'file')
            delete(temp_file);
        end
    end
    
    % Save results summary
    results_file = fullfile(output_base, 'synthseg_test_results.mat');
    save(results_file, 'results', '-v7.3');
    
    % Print summary
    if options.verbose
        fprintf('\n========================================\n');
        fprintf('Summary\n');
        fprintf('========================================\n');
        num_success = sum(results.success);
        num_failed = sum(~results.success);
        fprintf('Successful: %d/%d\n', num_success, length(results.success));
        
        if num_success > 0 && isfield(results, 'mask_volumes') && ~isempty(results.mask_volumes)
            fprintf('Average mask volume: %.2f ml\n', mean([results.mask_volumes]));
            fprintf('Mask volume range: %.2f - %.2f ml\n', ...
                    min([results.mask_volumes]), max([results.mask_volumes]));
        end
        
        if num_failed > 0
            fprintf('\nFailed timepoints:\n');
            failed_idx = find(~results.success);
            for i = 1:length(failed_idx)
                idx = failed_idx(i);
                fprintf('  - %s: %s\n', results.timepoints{idx}, results.errors{idx});
            end
        end
        
        fprintf('\nResults saved to: %s\n', output_base);
        fprintf('Results summary saved to: %s\n', results_file);
        fprintf('\nNext steps:\n');
        fprintf('1. Visually inspect masks in: %s\n', output_base);
        fprintf('2. Compare with existing masks from current pipeline\n');
        fprintf('3. If masks are good, request integration into pipeline\n');
    end
    
end

function is_exvivo = detect_exvivo_from_config(brain_path)
%DETECT_EXVIVO_FROM_CONFIG Determine if data is ex vivo based on brain_config.mat
%
%   Checks brain_config.mat for FixativeName. If it contains "PBS" or "PFA",
%   the data is ex vivo. Otherwise (e.g., "In-Situ"), it's in situ.
    try
        brain_config = load_brain_config(brain_path);
        
        if isfield(brain_config, 'fixative') && ~isempty(brain_config.fixative)
            % Get fixative names (can be cell array or single value)
            if iscell(brain_config.fixative)
                fixative_names = brain_config.fixative;
            else
                fixative_names = {brain_config.fixative};
            end
            
            % Convert to string for easier checking
            fixative_str = string(fixative_names);
            fixative_combined = strjoin(fixative_str, ' ');
            
            % Check if any fixative is PFA or PBS (ex vivo)
            % Also check for "in situ" or "In-Situ" explicitly
            is_exvivo = contains(fixative_combined, 'PFA', 'IgnoreCase', true) || ...
                       contains(fixative_combined, 'PBS', 'IgnoreCase', true);
            
            % If explicitly says "in situ", it's not ex vivo
            if contains(fixative_combined, 'in situ', 'IgnoreCase', true) || ...
               contains(fixative_combined, 'In-Situ', 'IgnoreCase', true)
                is_exvivo = false;
            end
        else
            % If fixative info not available, default to in situ
            warning('Fixative information not found in brain_config. Defaulting to in situ.');
            is_exvivo = false;  % Default to in situ if uncertain
        end
    catch ME
        % If config file doesn't exist or can't be loaded, warn and default
        warning('Could not load brain_config.mat to detect ex vivo: %s. Defaulting to in situ.', ME.message);
        is_exvivo = false;  % Default to in situ if uncertain
    end
end

function available = check_synthseg_available(synthseg_cmd)
%CHECK_SYNTHSEG_AVAILABLE Check if mri_synthseg is available
    if nargin < 1
        synthseg_cmd = 'mri_synthseg';
    end
    
    % Extract just the command name (last part, should be 'mri_synthseg')
    cmd_parts = strsplit(synthseg_cmd);
    base_cmd = cmd_parts{end};
    
    % Try help flag (mri_synthseg supports --help or -h)
    % This is safer than --version which doesn't exist
    [status1, ~] = system([synthseg_cmd ' --help']);
    
    % Also try -h in case --help doesn't work
    if status1 ~= 0
        [status2, ~] = system([synthseg_cmd ' -h']);
        available = (status2 == 0);
    else
        available = true;
    end
    
    % If help doesn't work, try basic command execution test
    % (This is less reliable but might catch some cases)
    if ~available
        % Try to see if the command itself exists
        % On Unix/Linux, use 'which', on Windows use 'where'
        if ispc
            [status3, ~] = system(['where ' base_cmd ' 2>nul']);
        else
            [status3, ~] = system(['which ' base_cmd ' 2>/dev/null']);
        end
        available = (status3 == 0);
    end
end

function mask_resampled = resample_mask_to_reference(mask_data, source_info, target_info)
%RESAMPLE_MASK_TO_REFERENCE Resample mask from synthseg space (1mm) to original image space
%
%   Uses SPM to resample the mask back to the original image resolution
%   and dimensions. The mask is resliced to match the reference image space.
    
    % Initialize SPM
    spm('defaults', 'FMRI');
    
    % Create temporary files for SPM reslicing
    temp_dir = tempdir;
    temp_source = fullfile(temp_dir, sprintf('temp_mask_source_%d.nii', randi(10000)));
    temp_target = fullfile(temp_dir, sprintf('temp_mask_target_%d.nii', randi(10000)));
    
    try
        % Save mask as temporary file
        mask_info_copy = source_info;
        mask_info_copy.Datatype = 'uint8';
        mask_info_copy.BitsPerPixel = 8;
        niftiwrite(uint8(mask_data), temp_source, mask_info_copy);
        
        % Load and save original image as reference (needed for reslicing)
        original_data = niftiread(target_info);
        niftiwrite(original_data, temp_target, target_info);
        
        % Use SPM's reslice function to resample mask to match reference
        % spm_reslice resamples images to match the first image in the list
        P = {temp_target; temp_source};  % Reference first, then source to reslice
        
        flags = struct();
        flags.mean = 0;        % Don't create mean image
        flags.interp = 0;      % Nearest neighbor interpolation for masks
        flags.which = 1;       % Reslice only source images (not reference)
        flags.wrap = [0 0 0];  % No wrapping
        flags.prefix = 'r';    % SPM prefix for resliced files
        
        % Run SPM reslicing
        spm_reslice(P, flags);
        
        % Load resliced mask (SPM adds 'r' prefix)
        [source_dir, source_name, source_ext] = fileparts(temp_source);
        resliced_file = fullfile(source_dir, ['r' source_name source_ext]);
        
        if exist(resliced_file, 'file')
            resliced_info = niftiinfo(resliced_file);
            resliced_data = niftiread(resliced_file);
            mask_resampled = double(resliced_data > 0);
            
            % Verify dimensions match target
            target_size = target_info.ImageSize;
            resliced_size = size(mask_resampled);
            
            if ~isequal(resliced_size, target_size)
                warning('Resliced mask dimensions (%s) do not match target (%s). Using fallback.', ...
                    mat2str(resliced_size), mat2str(target_size));
                % Fallback to simple resizing
                mask_resampled = imresize3(mask_data, target_size, 'nearest');
                mask_resampled = double(mask_resampled > 0.5);
                
                % Verify final dimensions
                if ~isequal(size(mask_resampled), target_size)
                    error('Failed to resample mask to target dimensions');
                end
            end
        else
            error('SPM reslicing did not create expected output file: %s', resliced_file);
        end
        
        % Clean up SPM-generated files
        if exist(resliced_file, 'file'), delete(resliced_file); end
        
    catch ME
        % Fallback: use simpler resampling if SPM fails
        warning('SPM reslicing failed, using imresize3 interpolation: %s', ME.message);
        
        % Simple 3D interpolation (may not be as accurate as SPM, but should work)
        target_size = target_info.ImageSize;
        mask_resampled = imresize3(mask_data, target_size, 'nearest');
        mask_resampled = double(mask_resampled > 0.5);
    end
    
    % Clean up temporary files
    if exist(temp_source, 'file'), delete(temp_source); end
    if exist(temp_target, 'file'), delete(temp_target); end
end

function mtsat_resampled = resample_to_reference_space(mtsat_file, target_info)
%RESAMPLE_TO_REFERENCE_SPACE Resample MTsat to match synthseg resolution for intensity analysis
    spm('defaults', 'FMRI');
    
    mtsat_info = niftiinfo(mtsat_file);
    mtsat_data = niftiread(mtsat_file);
    
    % Apply scaling if present
    if isfield(mtsat_info, 'MultiplicativeScaling') && mtsat_info.MultiplicativeScaling ~= 1
        mtsat_data = double(mtsat_data) * mtsat_info.MultiplicativeScaling;
    end
    if isfield(mtsat_info, 'AdditiveOffset') && mtsat_info.AdditiveOffset ~= 0
        mtsat_data = double(mtsat_data) + mtsat_info.AdditiveOffset;
    end
    
    % If already at same resolution, return as-is
    if isequal(mtsat_info.ImageSize, target_info.ImageSize) && ...
       all(abs(mtsat_info.PixelDimensions(1:3) - target_info.PixelDimensions(1:3)) < 0.01)
        mtsat_resampled = mtsat_data;
        return;
    end
    
    % Use SPM to resample
    temp_dir = tempdir;
    temp_mtsat = fullfile(temp_dir, sprintf('temp_mtsat_%d.nii', randi(10000)));
    temp_target = fullfile(temp_dir, sprintf('temp_target_%d.nii', randi(10000)));
    
    try
        % Save with proper info
        mtsat_info_copy = mtsat_info;
        mtsat_info_copy.Datatype = 'double';
        mtsat_info_copy.BitsPerPixel = 64;
        niftiwrite(double(mtsat_data), temp_mtsat, mtsat_info_copy);
        
        % Create reference file with target space
        target_data = niftiread(target_info);
        niftiwrite(target_data, temp_target, target_info);
        
        P = {temp_target; temp_mtsat};
        flags = struct();
        flags.mean = 0;
        flags.interp = 1;  % Linear interpolation for intensity images
        flags.which = 1;
        flags.wrap = [0 0 0];
        flags.prefix = 'r';
        
        spm_reslice(P, flags);
        
        [~, name, ext] = fileparts(temp_mtsat);
        resliced_file = fullfile(temp_dir, ['r' name ext]);
        
        if exist(resliced_file, 'file')
            mtsat_resampled = niftiread(resliced_file);
            delete(resliced_file);
        else
            error('SPM reslicing failed');
        end
        
        % Cleanup
        if exist(temp_mtsat, 'file'), delete(temp_mtsat); end
        if exist(temp_target, 'file'), delete(temp_target); end
        
    catch ME
        warning('Failed to resample MTsat to synthseg space: %s. Using original.', ME.message);
        mtsat_resampled = double(mtsat_data);  % Fallback
        if exist(temp_mtsat, 'file'), delete(temp_mtsat); end
        if exist(temp_target, 'file'), delete(temp_target); end
    end
end

function mask_filled = fill_gaps_with_intensity_constraint(mask_data, mtsat_data, options)
%FILL_GAPS_WITH_INTENSITY_CONSTRAINT Fill gaps in mask using morphological ops + intensity constraints
%
%   For ex vivo data: fills cerebellum gaps while staying within brain tissue intensity ranges
    
    % Get intensity statistics from existing mask (brain tissue regions)
    mask_binary = mask_data > 0;
    brain_intensities = mtsat_data(mask_binary);
    if isempty(brain_intensities)
        warning('No brain intensities found, skipping gap filling');
        mask_filled = mask_data;
        return;
    end
    
    % Define intensity range (brain tissue)
    % Use more permissive percentiles to include brainstem (can have WM-like high values)
    intensity_min = prctile(brain_intensities, 0.5);   % Lower bound (0.5th percentile)
    intensity_max = prctile(brain_intensities, 99.5);  % Upper bound (99.5th percentile)
    
    % Expand range to ensure brainstem is included (brainstem can have WM-like intensities)
    % Expansion is especially important if initial mask didn't include brainstem
    intensity_range = intensity_max - intensity_min;
    intensity_min_expanded = max(0, intensity_min - options.intensity_range_expansion * intensity_range);
    intensity_max_expanded = intensity_max + options.intensity_range_expansion * intensity_range;
    
    % Also ensure we include any high-intensity WM-like values that might be brainstem
    % Check if there are voxels near the mask that have WM-like intensities (top 25% of range)
    wm_like_threshold = prctile(brain_intensities, 75);
    if intensity_max_expanded < wm_like_threshold * 1.2  % Allow 20% above WM threshold
        intensity_max_expanded = wm_like_threshold * 1.2;
    end
    
    if options.verbose
        fprintf('    Intensity range (original): [%.3f, %.3f]\n', intensity_min, intensity_max);
        fprintf('    Intensity range (expanded): [%.3f, %.3f]\n', intensity_min_expanded, intensity_max_expanded);
        fprintf('    WM-like threshold: %.3f\n', wm_like_threshold);
    end
    
    % Larger dilation to capture cerebellum and brainstem
    % Use configurable radius (default 4 voxels for better cerebellum coverage)
    se_dilate = strel('sphere', options.dilation_radius);
    mask_dilated = imdilate(mask_binary, se_dilate);
    
    % Constrain by intensity: only keep voxels with brain-like intensities
    % Use expanded range to ensure brainstem (WM-like values) is included
    intensity_mask = mtsat_data >= intensity_min_expanded & mtsat_data <= intensity_max_expanded;
    intensity_mask = intensity_mask & (mtsat_data > 0);  % Also exclude background
    
    % Combine: dilated mask constrained by intensity
    mask_constrained = mask_dilated & intensity_mask;
    
    % Fill holes (3D hole filling - slice by slice for efficiency)
    for z = 1:size(mask_constrained, 3)
        mask_constrained(:, :, z) = imfill(mask_constrained(:, :, z), 'holes');
    end
    
    % Small morphological closing to smooth boundaries
    se_close = strel('sphere', 1);
    mask_filled = imclose(mask_constrained, se_close);
    
    % Convert back to double
    mask_filled = double(mask_filled);
    
    if options.verbose
        original_voxels = sum(mask_binary(:));
        filled_voxels = sum(mask_filled(:) > 0);
        added_voxels = filled_voxels - original_voxels;
        if original_voxels > 0
            fprintf('    Gap filling: added %d voxels (%.1f%% increase)\n', ...
                    added_voxels, 100 * added_voxels / original_voxels);
        end
    end
end

