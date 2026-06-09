function create_template_and_correlate_across_brains(brain_folders, output_results)
%CREATE_TEMPLATE_AND_CORRELATE_ACROSS_BRAINS
%   Creates a brain template from first PFA timepoint MTsat images across
%   multiple brains, applies transformations to all contrasts and timepoints,
%   and creates correlation plots across brains.
%
%   INPUT
%       brain_folders : cell array of full paths to brain folders
%                       Should include Brain1, Brain3, Brain5, Brain6
%                       Each folder should contain:
%                       - timepoints_brain.mat  (variable days_hh)
%                       - TissueFixativeNames.mat (variable TissueFixative)
%                       - 250512_TissueReg\<date>\ with registered MPMs
%                       OR 250515_TissueReg\<date>\ with registered MPMs
%       output_results: (optional) directory to save results. If empty, uses 'Results'.
%
%   OUTPUT
%       Saves transformed images in Results/TemplateSpace_TransformedImages/
%       Saves correlation figures in output_results directory
%
%   Example:
%       brain_list = {fullfile(pwd,'Brain1'), fullfile(pwd,'Brain3'), ...
%                     fullfile(pwd,'Brain5'), fullfile(pwd,'Brain6')};
%       create_template_and_correlate_across_brains(brain_list, fullfile(pwd,'Results'));

    if nargin < 2
        output_results = fullfile(pwd, 'Results');
    end
    
    if ~exist(output_results, 'dir')
        mkdir(output_results);
    end

    fprintf('===============================================================\n');
    fprintf('Template Construction and Cross-Brain Correlation Analysis\n');
    fprintf('===============================================================\n');

    % Convert single string to cell array
    if ischar(brain_folders) || isstring(brain_folders)
        brain_folders = {char(brain_folders)};
    end

    num_brains = numel(brain_folders);
    if num_brains == 0
        error('No brain folders provided.');
    end

    % Filter to only Brain1, Brain3, Brain5, Brain6
    brain_names = cell(num_brains, 1);
    brain_indices_to_keep = [];
    for b = 1:num_brains
        [~, brain_names{b}] = fileparts(brain_folders{b});
        if contains(brain_names{b}, 'Brain1', 'IgnoreCase', true) || ...
           contains(brain_names{b}, 'Brain3', 'IgnoreCase', true) || ...
           contains(brain_names{b}, 'Brain5', 'IgnoreCase', true) || ...
           contains(brain_names{b}, 'Brain6', 'IgnoreCase', true)
            brain_indices_to_keep = [brain_indices_to_keep, b];
        end
    end
    
    if isempty(brain_indices_to_keep)
        error('None of Brain1, Brain3, Brain5, Brain6 found in provided folders.');
    end
    
    brain_folders = brain_folders(brain_indices_to_keep);
    brain_names = brain_names(brain_indices_to_keep);
    num_brains = numel(brain_folders);
    
    fprintf('Processing %d brain(s): %s\n', num_brains, strjoin(brain_names, ', '));

    % ---------------------------------------------------------------------
    % Step 1: Find first PFA timepoint and collect MTsat images for template
    % ---------------------------------------------------------------------
    fprintf('\n===============================================================\n');
    fprintf('Step 1: Collecting first PFA timepoint MTsat images\n');
    fprintf('===============================================================\n');
    
    template_input_dir = fullfile(output_results, 'TemplateInput_FirstPFA');
    if ~exist(template_input_dir, 'dir')
        mkdir(template_input_dir);
    end
    
    firstPFA_folders = cell(num_brains, 1);
    firstPFA_days = zeros(num_brains, 1);
    mtsat_files_for_template = cell(num_brains, 1);
    
    for b = 1:num_brains
        brain_folder = brain_folders{b};
        fprintf('  [%d/%d] Processing %s...\n', b, num_brains, brain_names{b});
        
        % Load timepoints and fixative information
        tp_file = fullfile(brain_folder, 'timepoints_brain.mat');
        if ~exist(tp_file, "file")
            warning('timepoints_brain.mat not found in %s. Skipping.', brain_folder);
            continue;
        end
        S_tp = load(tp_file, 'days_hh');
        days_hh = S_tp.days_hh(:);
        
        fix_file = fullfile(brain_folder, 'TissueFixativeNames.mat');
        if ~exist(fix_file, "file")
            warning('TissueFixativeNames.mat not found in %s. Skipping.', brain_folder);
            continue;
        end
        S_fix = load(fix_file, 'TissueFixative');
        TissueFixative = S_fix.TissueFixative(:);
        
        if numel(TissueFixative) ~= numel(days_hh)
            n = min(numel(TissueFixative), numel(days_hh));
            TissueFixative = TissueFixative(1:n);
            days_hh = days_hh(1:n);
        end
        
        % Identify first PFA timepoint
        isPFA = strcmpi(string(TissueFixative), 'PFA');
        if ~any(isPFA)
            warning('No PFA timepoints found for brain %s. Skipping.', brain_folder);
            continue;
        end
        
        pfa_days = days_hh(isPFA);
        pfa_idx = find(isPFA);
        [~, i0_local] = min(abs(pfa_days - 0));
        idx_firstPFA = pfa_idx(i0_local);
        firstPFA_days(b) = pfa_days(i0_local);
        
        % Find TissueReg folder
        tissueReg_root = fullfile(brain_folder, '250515_TissueReg');
        if ~exist(tissueReg_root, 'dir')
            warning('TissueReg folder not found in %s. Skipping.', brain_folder);
            continue;
        end
        
        % Map timepoints to date folders
        d = dir(tissueReg_root);
        d = d([d.isdir]);
        d = d(~ismember({d.name}, {'.', '..'}));
        if isempty(d)
            warning('No date folders found in %s. Skipping.', brain_folder);
            continue;
        end
        
        date_names = sort({d.name}')';
        n_map = min(numel(date_names), numel(days_hh));
        date_names = date_names(1:n_map);
        days_hh = days_hh(1:n_map);
        isPFA = isPFA(1:n_map);
        
        % Recompute first PFA index
        pfa_idx = find(isPFA);
        pfa_days = days_hh(isPFA);
        [~, i0_local] = min(abs(pfa_days - 0));
        idx_firstPFA = pfa_idx(i0_local);
        
        date_firstPFA = date_names{idx_firstPFA};
        folder_firstPFA = fullfile(tissueReg_root, date_firstPFA);
        firstPFA_folders{b} = folder_firstPFA;
        
        if ~exist(folder_firstPFA, 'dir')
            warning('First PFA folder not found: %s. Skipping.', folder_firstPFA);
            continue;
        end
        
        % Find deformed MTsat image (with respect to first timepoint)
        % Look for optAntsLR MTsat files
        mtsat_file = dir(fullfile(folder_firstPFA, 'optAntsLR_*MTsat.nii.gz'));
        if isempty(mtsat_file)
            mtsat_file = dir(fullfile(folder_firstPFA, 'optAntsLR_*MTsat.nii'));
        end
        if isempty(mtsat_file)
            warning('MTsat file not found in %s. Skipping.', folder_firstPFA);
            continue;
        end
        
        % Copy to template input directory
        % Properly handle file extensions to avoid .nii.nii.gz issues
        [~, mtsat_name_base, mtsat_ext] = fileparts(mtsat_file(1).name);
        
        % If extension is .gz, get the base name without .nii.gz
        if strcmp(mtsat_ext, '.gz')
            [~, mtsat_name_base, ~] = fileparts(mtsat_name_base);  % Remove .nii from name.nii.gz
        end
        
        % Create output filename: BrainName_originalname.nii.gz
        output_mtsat_name = sprintf('%s_%s.nii.gz', brain_names{b}, mtsat_name_base);
        output_mtsat_path = fullfile(template_input_dir, output_mtsat_name);
        
        % Copy file
        source_file = fullfile(mtsat_file(1).folder, mtsat_file(1).name);
        if contains(mtsat_file(1).name, '.gz')
            % File is already gzipped, copy directly
            copyfile(source_file, output_mtsat_path);
        else
            % File is not gzipped, copy and then gzip
            temp_nii_path = fullfile(template_input_dir, sprintf('%s_%s.nii', brain_names{b}, mtsat_name_base));
            copyfile(source_file, temp_nii_path);
            system(sprintf('gzip -f %s', temp_nii_path));
            % Verify the gzipped file exists
            if ~exist(output_mtsat_path, 'file')
                error('Failed to create gzipped file: %s', output_mtsat_path);
            end
        end
        
        mtsat_files_for_template{b} = output_mtsat_path;
        fprintf('    Found first PFA at day %.1f, MTsat: %s\n', firstPFA_days(b), output_mtsat_name);
    end
    
    % Remove empty entries
    valid_brains = ~cellfun(@isempty, mtsat_files_for_template);
    if ~any(valid_brains)
        error('No valid MTsat files found for template construction.');
    end
    
    brain_folders = brain_folders(valid_brains);
    brain_names = brain_names(valid_brains);
    firstPFA_folders = firstPFA_folders(valid_brains);
    mtsat_files_for_template = mtsat_files_for_template(valid_brains);
    firstPFA_days = firstPFA_days(valid_brains);
    num_brains = sum(valid_brains);
    
    % ---------------------------------------------------------------------
    % Step 2: Create template using antsMultivariateTemplateConstruction2.sh
    % ---------------------------------------------------------------------
    fprintf('\n===============================================================\n');
    fprintf('Step 2: Creating template using ANTs\n');
    fprintf('===============================================================\n');
    
    template_output_dir = fullfile(output_results, 'TemplateOutput');
    if ~exist(template_output_dir, 'dir')
        mkdir(template_output_dir);
    end
    
    % Create input file list for ANTs
    input_list_file = fullfile(template_input_dir, 'input_list.txt');
    fid = fopen(input_list_file, 'w');
    for b = 1:num_brains
        fprintf(fid, '%s\n', mtsat_files_for_template{b});
    end
    fclose(fid);
    
    % Check if ANTs script exists
    ants_script = 'antsMultivariateTemplateConstruction2.sh';
    if ~exist(ants_script, 'file')
        % Try to find it in common locations
        possible_paths = {fullfile(pwd, 'Code', ants_script), ...
                         fullfile(pwd, ants_script), ...
                         fullfile('/usr/local/ants/bin', ants_script), ...
                         fullfile('/opt/ants/bin', ants_script), ...
                         fullfile(getenv('ANTSPATH'), 'bin', ants_script)};
        found = false;
        for p = 1:numel(possible_paths)
            if ~isempty(possible_paths{p}) && exist(possible_paths{p}, 'file')
                ants_script = possible_paths{p};
                found = true;
                break;
            end
        end
        if ~found
            warning('antsMultivariateTemplateConstruction2.sh not found. Please run manually.');
            fprintf('Command to run:\n');
            fprintf('  antsMultivariateTemplateConstruction2.sh -d 3 -o %s/template_ %s\n', ...
                    template_output_dir, input_list_file);
            fprintf('Press Enter after running the template construction...\n');
            pause;
            % After manual run, try to find the template file
            ants_script = 'antsMultivariateTemplateConstruction2.sh'; % Reset for later
        end
    end
    
    % Check script version/help to understand supported parameters
    fprintf('Checking script version and supported parameters...\n');
    [help_status, help_output] = system(sprintf('%s -h 2>&1', ants_script));
    if help_status == 0
        fprintf('Script help output:\n%s\n', help_output);
    end
    
    % Run template construction with optimized hyperparameters for 0.8mm isotropic resolution
    template_prefix = fullfile(template_output_dir, 'template_');
    
    % Hyperparameters optimized for 0.8mm isotropic resolution with emphasis on
    % thin, curved grey matter structures (cortical folding):
    % 
    % Key parameters for improved grey matter deformation:
    % - -g: Smaller gradient step (0.1-0.15) allows more cautious, finer adjustments
    % - -f: Finer shrink factors (3x2x1 or 2x1) work at higher resolution for thin structures
    % - -s: Less smoothing (1x0.5x0vox or 1x0vox) preserves fine cortical details
    % - -q: More iterations at fine resolution (increase last values: ...x50x30)
    % - -m: Smaller CC radius (2-3 voxels) focuses on local cortical structures
    % - -t: BSplineSyN can provide more local control than SyN for curved structures
    % - -i: More template iterations (5-6) for better convergence of fine structures
    %
    % Current optimized settings for grey matter:
    % - Gradient step: 0.15 (more cautious than 0.2, allows finer adjustments)
    % - Shrink factors: 3x2x1 (finer than 4x2x1, better for thin structures)
    % - Smoothing: 1x0.5x0vox (minimal smoothing to preserve cortical details)
    % - Max iterations: 100x100x70x50x30 (5 levels, more iterations at fine resolution)
    % - CC radius: 3 voxels = 2.4mm (smaller, better for local cortical structures)
    % - Transformation: SyN (can be changed to BSplineSyN for even more flexibility)
    % - Template iterations: 5 (more iterations for better convergence)
    
    num_cores = min(16, max(4, num_brains*2));  % Reasonable core count
    
    % Build command with hyperparameters optimized for grey matter structures
    template_cmd = sprintf('%s -d 3', ants_script);  % 3D images
    template_cmd = sprintf('%s -o %s', template_cmd, template_prefix);  % Output prefix
    template_cmd = sprintf('%s -i 5', template_cmd);  % 5 template iterations (more for fine structures)
    template_cmd = sprintf('%s -g 0.15', template_cmd);  % Gradient step 0.15 (more cautious for fine detail)
    template_cmd = sprintf('%s -c 2', template_cmd);  % Use PEXEC for local parallel processing
    template_cmd = sprintf('%s -j %d', template_cmd, num_cores);  % Number of CPU cores
    % Use 3 resolution levels optimized for grey matter (thin, curved structures)
    % Shrink factors must be integers (downsampling factors)
    template_cmd = sprintf('%s -f 3x2x1', template_cmd);  % Finer shrink factors (3 levels, better for thin structures)
    template_cmd = sprintf('%s -s 1x0.5x0vox', template_cmd);  % Minimal smoothing (3 levels, preserves details)
    template_cmd = sprintf('%s -q 100x100x70', template_cmd);  % More iterations at fine resolution (3 levels)
    
    % Alternative: 4 levels for more gradual refinement (uncomment to use instead):
    % template_cmd = sprintf('%s -f 4x2x1x1', template_cmd);  % 4 levels (more gradual)
    % template_cmd = sprintf('%s -s 1.5x1x0.5x0vox', template_cmd);  % Smoothing (4 levels)
    % template_cmd = sprintf('%s -q 100x100x70x50', template_cmd);  % Iterations (4 levels)
    template_cmd = sprintf('%s -m CC[3]', template_cmd);  % Smaller CC radius for local structures
    template_cmd = sprintf('%s -t SyN', template_cmd);  % SyN (can use BSplineSyN for more flexibility)
    template_cmd = sprintf('%s -r 1', template_cmd);  % Enable rigid-body registration first
    template_cmd = sprintf('%s -a 1', template_cmd);  % Mean of normalized intensities
    template_cmd = sprintf('%s -n 1', template_cmd);  % Enable N4BiasFieldCorrection
    template_cmd = sprintf('%s %s', template_cmd, input_list_file);  % Input file list
    
    fprintf('Running template construction with hyperparameters optimized for grey matter structures...\n');
    fprintf('Hyperparameters for thin, curved grey matter:\n');
    fprintf('  - Dimensions (-d): 3D\n');
    fprintf('  - Template iterations (-i): 5 (increased for better convergence of fine structures)\n');
    fprintf('  - Gradient step (-g): 0.15 (more cautious, allows finer adjustments)\n');
    fprintf('  - Parallel processing (-c): 2 (PEXEC localhost)\n');
    fprintf('  - CPU cores (-j): %d (parallel processing)\n', num_cores);
    fprintf('  - Shrink factors (-f): 3x2x1 (3 levels, finer for thin structures)\n');
    fprintf('  - Smoothing sigmas (-s): 1x0.5x0vox (3 levels, minimal smoothing, preserves details)\n');
    fprintf('  - Max iterations (-q): 100x100x70 (3 levels, more iterations at fine resolution)\n');
    fprintf('  - Similarity metric (-m): CC[3] (smaller radius 2.4mm for local cortical structures)\n');
    fprintf('  - Transformation (-t): SyN (consider BSplineSyN for even more flexibility)\n');
    fprintf('  - Rigid registration (-r): enabled (recommended for initial template)\n');
    fprintf('  - Image statistic (-a): 1 (mean of normalized intensities)\n');
    fprintf('  - Bias correction (-n): enabled\n');
    fprintf('\nNote: If grey matter alignment is still insufficient, consider:\n');
    fprintf('  - Using BSplineSyN instead of SyN: change -t SyN to -t BSplineSyN\n');
    fprintf('    (BSplineSyN provides more local control for curved structures)\n');
    fprintf('  - Further reducing gradient step: -g 0.1 (even more cautious)\n');
    fprintf('  - Even finer shrink factors: -f 3x2x1 or -f 2x1 (fewer levels, very fine)\n');
    fprintf('    (Must match number of levels in -s and -q)\n');
    fprintf('  - Smaller CC radius: -m CC[2] (1.6mm, very local for cortical structures)\n');
    fprintf('  - More template iterations: -i 6 (allows more refinement)\n');
    fprintf('\nCommand: %s\n', template_cmd);
    fprintf('\nNote: If this command fails, your version of antsMultivariateTemplateConstruction2.sh\n');
    fprintf('may use different parameter names. Try the basic command:\n');
    fprintf('  %s -d 3 -o %s %s\n', ants_script, template_prefix, input_list_file);
    fprintf('\n');
    [status, cmdout] = system(template_cmd);
    
    if status ~= 0
        warning('Template construction failed with optimized parameters. Trying with default parameters...\n%s', cmdout);
        
        % Try with default parameters (no custom shrink factors or smoothing)
        template_cmd_default = sprintf('%s -d 3 -o %s -c 2 -j %d -r 1 %s', ...
                                       ants_script, template_prefix, num_cores, input_list_file);
        fprintf('Trying command with default registration parameters: %s\n', template_cmd_default);
        [status, cmdout] = system(template_cmd_default);
        
        if status ~= 0
            % Try even more basic - just required parameters with serial processing
            template_cmd_basic = sprintf('%s -d 3 -o %s -c 0 -r 1 %s', ...
                                        ants_script, template_prefix, input_list_file);
            fprintf('Trying basic command (serial processing): %s\n', template_cmd_basic);
            [status, cmdout] = system(template_cmd_basic);
            
            if status ~= 0
                warning('Template construction failed with all attempts. Check output:\n%s', cmdout);
                fprintf('\nRecommended manual command for 0.8mm resolution:\n');
                fprintf('  %s -d 3 -o %s -i 4 -g 0.2 -c 2 -j %d -f 4x2x1 -s 2x1x0vox -m CC[4] -t SyN -r 1 -a 1 %s\n', ...
                        ants_script, template_prefix, num_cores, input_list_file);
                fprintf('\nOr try with default parameters:\n');
                fprintf('  %s -d 3 -o %s -c 2 -j %d -r 1 %s\n', ants_script, template_prefix, num_cores, input_list_file);
                fprintf('\nPress Enter to continue after running manually...\n');
                pause;
            else
                fprintf('Template construction completed with basic parameters (serial processing).\n');
            end
        else
            fprintf('Template construction completed with default registration parameters.\n');
        end
    else
        fprintf('Template construction completed successfully with optimized parameters.\n');
    end
    
    % Find the final template and transforms
    template_file = fullfile(template_output_dir, 'template_template0.nii.gz');
    if ~exist(template_file, 'file')
        % Try alternative naming (ANTS may use different naming)
        template_files = dir(fullfile(template_output_dir, 'template*template*.nii.gz'));
        if ~isempty(template_files)
            template_file = fullfile(template_files(1).folder, template_files(1).name);
        else
            % Try without the double "template" prefix
            template_files = dir(fullfile(template_output_dir, 'template0.nii.gz'));
            if ~isempty(template_files)
                template_file = fullfile(template_files(1).folder, template_files(1).name);
            else
                error('Template file not found. Please check template_output_dir: %s', template_output_dir);
            end
        end
    end
    
    fprintf('Template file: %s\n', template_file);
    
    % ---------------------------------------------------------------------
    % Step 3: Apply transformations to all contrasts and timepoints
    % ---------------------------------------------------------------------
    fprintf('\n===============================================================\n');
    fprintf('Step 3: Applying transformations to all contrasts and timepoints\n');
    fprintf('===============================================================\n');
    
    transformed_output_dir = fullfile(output_results, 'TemplateSpace_TransformedImages');
    if ~exist(transformed_output_dir, 'dir')
        mkdir(transformed_output_dir);
    end
    
    % Define timepoints to process (first PFA, ~day 30, ~day 90)
    target_days = [0, 30, 90];
    timepoint_labels = {'FirstPFA', 'Day30PFA', 'Day90PFA'};
    contrasts = {'R1', 'R2s_OLS', 'MTsat'};
    
    % Store transformed image paths for correlation analysis
    transformed_images = struct();
    for b = 1:num_brains
        transformed_images.(brain_names{b}) = struct();
        for t = 1:numel(timepoint_labels)
            transformed_images.(brain_names{b}).(timepoint_labels{t}) = struct();
            for c = 1:numel(contrasts)
                transformed_images.(brain_names{b}).(timepoint_labels{t}).(contrasts{c}) = '';
            end
        end
    end
    
    for b = 1:num_brains
        brain_folder = brain_folders{b};
        fprintf('  [%d/%d] Processing %s...\n', b, num_brains, brain_names{b});
        
        % Load timepoints and fixative information again
        tp_file = fullfile(brain_folder, 'timepoints_brain.mat');
        S_tp = load(tp_file, 'days_hh');
        days_hh = S_tp.days_hh(:);
        
        fix_file = fullfile(brain_folder, 'TissueFixativeNames.mat');
        S_fix = load(fix_file, 'TissueFixative');
        TissueFixative = S_fix.TissueFixative(:);
        
        if numel(TissueFixative) ~= numel(days_hh)
            n = min(numel(TissueFixative), numel(days_hh));
            TissueFixative = TissueFixative(1:n);
            days_hh = days_hh(1:n);
        end
        
        % Find TissueReg folder
        tissueReg_root = fullfile(brain_folder, '250515_TissueReg');
        
        % Map timepoints to date folders
        d = dir(tissueReg_root);
        d = d([d.isdir]);
        d = d(~ismember({d.name}, {'.', '..'}));
        date_names = sort({d.name}')';
        n_map = min(numel(date_names), numel(days_hh));
        date_names = date_names(1:n_map);
        days_hh = days_hh(1:n_map);
        
        isPFA = strcmpi(string(TissueFixative(1:n_map)), 'PFA');
        pfa_days = days_hh(isPFA);
        pfa_idx = find(isPFA);
        
        % Find transform files for this brain
        % ANTs template construction creates transforms named like:
        % template_*subject*_0GenericAffine.mat and template_*subject*_1Warp.nii.gz
        % The naming may vary, so we try multiple patterns
        
        % First try with brain name in pattern
        brain_transform_pattern = sprintf('*%s*', brain_names{b});
        affine_files = dir(fullfile(template_output_dir, [brain_transform_pattern '*0GenericAffine.mat']));
        warp_files = dir(fullfile(template_output_dir, [brain_transform_pattern '*1Warp.nii.gz']));
        
        % Try alternative location (transforms subdirectory)
        if isempty(affine_files) || isempty(warp_files)
            transforms_subdir = fullfile(template_output_dir, 'transforms');
            if exist(transforms_subdir, 'dir')
                affine_files = dir(fullfile(transforms_subdir, [brain_transform_pattern '*0GenericAffine.mat']));
                warp_files = dir(fullfile(transforms_subdir, [brain_transform_pattern '*1Warp.nii.gz']));
            end
        end
        
        % Try finding by index/order (assuming same order as input list)
        if isempty(affine_files) || isempty(warp_files)
            all_affine = dir(fullfile(template_output_dir, '*0GenericAffine.mat'));
            all_warp = dir(fullfile(template_output_dir, '*1Warp.nii.gz'));
            if isempty(all_affine) || isempty(all_warp)
                transforms_subdir = fullfile(template_output_dir, 'transforms');
                if exist(transforms_subdir, 'dir')
                    all_affine = dir(fullfile(transforms_subdir, '*0GenericAffine.mat'));
                    all_warp = dir(fullfile(transforms_subdir, '*1Warp.nii.gz'));
                end
            end
            if numel(all_affine) >= b && numel(all_warp) >= b
                % Sort by name to ensure consistent ordering
                [~, idx_affine] = sort({all_affine.name});
                [~, idx_warp] = sort({all_warp.name});
                affine_files = all_affine(idx_affine(b));
                warp_files = all_warp(idx_warp(b));
            else
                error('Could not find transform files for %s (brain index %d). Found %d affine and %d warp files.', ...
                      brain_names{b}, b, numel(all_affine), numel(all_warp));
            end
        end
        
        affine_file = fullfile(affine_files(1).folder, affine_files(1).name);
        warp_file = fullfile(warp_files(1).folder, warp_files(1).name);
        
        fprintf('    Using transforms: %s, %s\n', affine_files(1).name, warp_files(1).name);
        
        % Process each target timepoint
        for t = 1:numel(target_days)
            target_day = target_days(t);
            timepoint_label = timepoint_labels{t};
            
            % Find closest PFA timepoint
            [~, itarget_local] = min(abs(pfa_days - target_day));
            idx_target = pfa_idx(itarget_local);
            actual_day = pfa_days(itarget_local);
            
            date_target = date_names{idx_target};
            folder_target = fullfile(tissueReg_root, date_target);
            
            fprintf('    Processing %s (target: day %.0f, actual: day %.1f)...\n', ...
                    timepoint_label, target_day, actual_day);
            
            if ~exist(folder_target, 'dir')
                warning('Target folder not found: %s. Skipping.', folder_target);
                continue;
            end
            
            % Create output directory for this brain and timepoint
            brain_timepoint_dir = fullfile(transformed_output_dir, brain_names{b}, timepoint_label);
            if ~exist(brain_timepoint_dir, 'dir')
                mkdir(brain_timepoint_dir);
            end
            
            % Apply transforms to each contrast
            for c = 1:numel(contrasts)
                contrast_name = contrasts{c};
                
                % Find input file
                if strcmp(contrast_name, 'R2s_OLS')
                    pattern = 'optAntsLR_*R2s_OLS.nii.gz';
                else
                    pattern = sprintf('optAntsLR_*%s.nii.gz', contrast_name);
                end
                
                input_file = dir(fullfile(folder_target, pattern));
                if isempty(input_file)
                    % Try without .gz
                    pattern_no_gz = strrep(pattern, '.gz', '');
                    input_file = dir(fullfile(folder_target, pattern_no_gz));
                end
                
                if isempty(input_file)
                    warning('Input file not found for %s %s %s. Pattern: %s', ...
                            brain_names{b}, timepoint_label, contrast_name, pattern);
                    continue;
                end
                
                input_path = fullfile(input_file(1).folder, input_file(1).name);
                
                % Output filename
                [~, input_name, input_ext] = fileparts(input_path);
                if strcmp(input_ext, '.gz')
                    [~, input_name, ~] = fileparts(input_name);
                end
                output_name = sprintf('template_%s_%s_%s.nii.gz', brain_names{b}, timepoint_label, contrast_name);
                output_path = fullfile(brain_timepoint_dir, output_name);
                
                % Apply transformation using antsApplyTransforms
                cmd = sprintf('antsApplyTransforms -d 3 -r %s -n BSpline -t %s -t %s -i %s -o %s', ...
                              template_file, warp_file, affine_file, input_path, output_path);
                
                fprintf('      Transforming %s...\n', contrast_name);
                [status, cmdout] = system(cmd);
                
                if status ~= 0
                    warning('Transformation failed for %s %s %s:\n%s', ...
                            brain_names{b}, timepoint_label, contrast_name, cmdout);
                else
                    transformed_images.(brain_names{b}).(timepoint_label).(contrast_name) = output_path;
                    fprintf('        Saved: %s\n', output_name);
                end
            end
        end
    end
    
    % ---------------------------------------------------------------------
    % Step 4: Create correlation plots across brains
    % ---------------------------------------------------------------------
    fprintf('\n===============================================================\n');
    fprintf('Step 4: Creating correlation plots across brains\n');
    fprintf('===============================================================\n');
    
    % Load transformed images and create correlations
    % We'll create a 4x4 half-matrix (6 unique pairs) for each contrast and timepoint
    % Or combine timepoints in one subplot per brain pair
    
    % Option: Combine timepoints in one subplot (recommended to reduce figure count)
    combine_timepoints = true;
    
    if combine_timepoints
        % Create 3 figures (one per contrast), each with 6 subplots (brain pairs)
        % Each subplot shows 3 scatter plots (one per timepoint)
        num_brain_pairs = nchoosek(num_brains, 2);
        brain_pairs = nchoosek(1:num_brains, 2);
        
        for c = 1:numel(contrasts)
            contrast_name = contrasts{c};
            fprintf('  Creating correlation figure for %s...\n', contrast_name);
            
            % Create figure with subplots for each brain pair
            fig_name = sprintf('CrossBrain_Correlation_%s', contrast_name);
            [fig_handle, t, plot_pos] = setup_figure_with_tiledlayout(2, 3, [100 100 1800 1200], fig_name);
            
            for p = 1:num_brain_pairs
                b1_idx = brain_pairs(p, 1);
                b2_idx = brain_pairs(p, 2);
                brain1_name = brain_names{b1_idx};
                brain2_name = brain_names{b2_idx};
                
                ax = nexttile(t);
                hold(ax, 'on');
                
                % Plot correlations for each timepoint
                colors_timepoint = {[1 0 0], [0 1 0], [0 0 1]}; % Red, Green, Blue
                stats_all_timepoints = struct();
                
                for t = 1:numel(timepoint_labels)
                    timepoint_label = timepoint_labels{t};
                    
                    % Load images for both brains at this timepoint
                    img1_path = transformed_images.(brain1_name).(timepoint_label).(contrast_name);
                    img2_path = transformed_images.(brain2_name).(timepoint_label).(contrast_name);
                    
                    if isempty(img1_path) || isempty(img2_path) || ~exist(img1_path, 'file') || ~exist(img2_path, 'file')
                        continue;
                    end
                    
                    % Load images
                    img1_info = niftiinfo(img1_path);
                    img1 = double(niftiread(img1_info)) * img1_info.MultiplicativeScaling + img1_info.AdditiveOffset;
                    img1 = img1(:);
                    
                    img2_info = niftiinfo(img2_path);
                    img2 = double(niftiread(img2_info)) * img2_info.MultiplicativeScaling + img2_info.AdditiveOffset;
                    img2 = img2(:);
                    
                    % Create valid mask (non-zero, finite values)
                    valid_mask = (img1 ~= 0) & (img2 ~= 0) & isfinite(img1) & isfinite(img2) & ...
                                 ~isnan(img1) & ~isnan(img2);
                    
                    if sum(valid_mask) < 100
                        continue;
                    end
                    
                    img1_valid = img1(valid_mask);
                    img2_valid = img2(valid_mask);
                    
                    % Subsample for plotting if too many points
                    max_plot_points = 10000;
                    if numel(img1_valid) > max_plot_points
                        idx = randperm(numel(img1_valid), max_plot_points);
                        img1_plot = img1_valid(idx);
                        img2_plot = img2_valid(idx);
                    else
                        img1_plot = img1_valid;
                        img2_plot = img2_valid;
                    end
                    
                    % Compute statistics
                    stats = local_fit_and_stats(img1_valid, img2_valid);
                    stats_all_timepoints.(timepoint_label) = stats;
                    
                    % Plot scatter (use different marker for each timepoint)
                    scatter(ax, img1_plot, img2_plot, 20, colors_timepoint{t}, 'filled', ...
                            'MarkerFaceAlpha', 0.3, 'MarkerEdgeAlpha', 0.3, ...
                            'DisplayName', sprintf('%s (r=%.3f)', timepoint_label, stats.r));
                end
                
                % Add identity line
                if strcmp(contrast_name, 'R1')
                    lims = [0, 8];
                elseif strcmp(contrast_name, 'R2s_OLS')
                    lims = [0, 80];
                else % MTsat
                    lims = [0, 5];
                end
                
                plot(ax, lims, lims, 'k--', 'LineWidth', 1);
                xlim(ax, lims);
                ylim(ax, lims);
                
                % Add regression lines for each timepoint
                for t = 1:numel(timepoint_labels)
                    timepoint_label = timepoint_labels{t};
                    if isfield(stats_all_timepoints, timepoint_label)
                        stats = stats_all_timepoints.(timepoint_label);
                        if isfield(stats, 'slope') && isfield(stats, 'offset') && ...
                           all(isfinite([stats.slope, stats.offset]))
                            x_line = linspace(lims(1), lims(2), 100);
                            y_line = stats.slope * x_line + stats.offset;
                            plot(ax, x_line, y_line, '-', 'Color', colors_timepoint{t}, ...
                                 'LineWidth', 1.5, 'DisplayName', sprintf('%s fit', timepoint_label));
                        end
                    end
                end
                
                % Title and labels
                title_str = sprintf('%s vs %s', brain1_name, brain2_name);
                title(ax, title_str, 'FontSize', 16, 'FontWeight', 'bold');
                
                if strcmp(contrast_name, 'R1')
                    xlabel(ax, sprintf('R_1 %s', brain1_name), 'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'tex');
                    ylabel(ax, sprintf('R_1 %s', brain2_name), 'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'tex');
                elseif strcmp(contrast_name, 'R2s_OLS')
                    xlabel(ax, sprintf('R_2^* %s', brain1_name), 'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'tex');
                    ylabel(ax, sprintf('R_2^* %s', brain2_name), 'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'tex');
                else % MTsat
                    xlabel(ax, sprintf('MT_{sat} %s', brain1_name), 'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'tex');
                    ylabel(ax, sprintf('MT_{sat} %s', brain2_name), 'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'tex');
                end
                
                axis(ax, 'square');
                grid(ax, 'minor');
                box(ax, 'off');
                legend(ax, 'Location', 'best', 'FontSize', 10);
                hold(ax, 'off');
            end
            
            % Set font sizes
            set(findobj(fig_handle, 'type', 'axes'), 'FontSize', 14);
            set(fig_handle, 'Position', plot_pos);
            
            % Save figure
            if exist(output_results, 'dir')
                name_file = sprintf('_CrossBrain_Correlation_%s', contrast_name);
                date_str = datestr(now, 'yymmdd');
                fprintf('  Saving figure: %s\n', [date_str name_file '.svg']);
                print(fig_handle, fullfile(output_results, [date_str name_file '.svg']), '-dsvg');
            end
        end
    else
        % Alternative: Separate figure for each contrast and timepoint (9 figures total)
        for c = 1:numel(contrasts)
            for t = 1:numel(timepoint_labels)
                contrast_name = contrasts{c};
                timepoint_label = timepoint_labels{t};
                
                fprintf('  Creating correlation figure for %s %s...\n', contrast_name, timepoint_label);
                
                % Create 4x4 half-matrix figure
                fig_name = sprintf('CrossBrain_Correlation_%s_%s', contrast_name, timepoint_label);
                [fig_handle, t_layout, plot_pos] = setup_figure_with_tiledlayout(num_brains, num_brains, ...
                                                                                  [100 100 1600 1600], fig_name);
                
                brain_pairs = nchoosek(1:num_brains, 2);
                num_pairs = size(brain_pairs, 1);
                
                % Fill diagonal with brain names
                for b = 1:num_brains
                    ax = nexttile(t_layout, (b-1)*num_brains + b);
                    text(0.5, 0.5, brain_names{b}, 'HorizontalAlignment', 'center', ...
                         'FontSize', 16, 'FontWeight', 'bold');
                    axis(ax, 'off');
                end
                
                % Fill upper triangle with correlations
                for p = 1:num_pairs
                    b1_idx = brain_pairs(p, 1);
                    b2_idx = brain_pairs(p, 2);
                    brain1_name = brain_names{b1_idx};
                    brain2_name = brain_names{b2_idx};
                    
                    % Calculate position in matrix (upper triangle)
                    row = b1_idx;
                    col = b2_idx;
                    ax = nexttile(t_layout, (row-1)*num_brains + col);
                    
                    % Load and plot correlation
                    img1_path = transformed_images.(brain1_name).(timepoint_label).(contrast_name);
                    img2_path = transformed_images.(brain2_name).(timepoint_label).(contrast_name);
                    
                    if ~isempty(img1_path) && ~isempty(img2_path) && ...
                       exist(img1_path, 'file') && exist(img2_path, 'file')
                        local_plot_correlation(ax, img1_path, img2_path, brain1_name, brain2_name, ...
                                               contrast_name);
                    else
                        text(ax, 0.5, 0.5, 'Data not available', 'HorizontalAlignment', 'center');
                        axis(ax, 'off');
                    end
                end
                
                % Hide lower triangle
                for p = 1:num_pairs
                    b1_idx = brain_pairs(p, 1);
                    b2_idx = brain_pairs(p, 2);
                    row = b2_idx;
                    col = b1_idx;
                    ax = nexttile(t_layout, (row-1)*num_brains + col);
                    axis(ax, 'off');
                end
                
                set(findobj(fig_handle, 'type', 'axes'), 'FontSize', 12);
                set(fig_handle, 'Position', plot_pos);
                
                if exist(output_results, 'dir')
                    date_str = datestr(now, 'yymmdd');
                    name_file = sprintf('_CrossBrain_Correlation_%s_%s', contrast_name, timepoint_label);
                    print(fig_handle, fullfile(output_results, [date_str name_file '.svg']), '-dsvg');
                end
            end
        end
    end
    
    fprintf('\n===============================================================\n');
    fprintf('Analysis complete!\n');
    fprintf('Transformed images saved in: %s\n', transformed_output_dir);
    fprintf('Figures saved in: %s\n', output_results);
    fprintf('===============================================================\n');
end

function stats = local_fit_and_stats(x, y)
%LOCAL_FIT_AND_STATS  Orthogonal Distance Regression (ODR) + correlation.
    stats = struct('slope', NaN, 'offset', NaN, 'r', NaN, 'p', NaN, 'n', 0);
    
    if isempty(x) || isempty(y) || numel(x) ~= numel(y)
        return;
    end
    
    valid = ~isnan(x) & ~isnan(y) & isfinite(x) & isfinite(y) & (x ~= 0) & (y ~= 0);
    if ~any(valid)
        return;
    end
    
    x = x(valid);
    y = y(valid);
    n = numel(x);
    
    % Center data
    mx = mean(x);
    my = mean(y);
    X = [x-mx, y-my];
    
    % Total least squares via SVD
    [~, ~, V] = svd(X, 0);
    v = V(:, end);
    
    if abs(v(2)) < eps
        return;
    else
        a = -v(1)/v(2);
        b = my - a*mx;
    end
    
    % Pearson correlation
    C = corrcoef(x, y);
    r = C(1, 2);
    if n > 2 && ~isnan(r)
        t_stat = r*sqrt((n-2)/(1-r^2));
        p = 2 * (1 - tcdf(abs(t_stat), n-2));
    else
        p = NaN;
    end
    
    stats.slope = a;
    stats.offset = b;
    stats.r = r;
    stats.p = p;
    stats.n = n;
end

function local_plot_correlation(ax, img1_path, img2_path, brain1_name, brain2_name, contrast_name)
% Helper function to plot correlation in a subplot
    img1_info = niftiinfo(img1_path);
    img1 = double(niftiread(img1_info)) * img1_info.MultiplicativeScaling + img1_info.AdditiveOffset;
    img1 = img1(:);
    
    img2_info = niftiinfo(img2_path);
    img2 = double(niftiread(img2_info)) * img2_info.MultiplicativeScaling + img2_info.AdditiveOffset;
    img2 = img2(:);
    
    valid_mask = (img1 ~= 0) & (img2 ~= 0) & isfinite(img1) & isfinite(img2) & ...
                 ~isnan(img1) & ~isnan(img2);
    
    if sum(valid_mask) < 100
        text(ax, 0.5, 0.5, 'Insufficient data', 'HorizontalAlignment', 'center');
        axis(ax, 'off');
        return;
    end
    
    img1_valid = img1(valid_mask);
    img2_valid = img2(valid_mask);
    
    % Subsample for plotting
    max_plot_points = 5000;
    if numel(img1_valid) > max_plot_points
        idx = randperm(numel(img1_valid), max_plot_points);
        img1_plot = img1_valid(idx);
        img2_plot = img2_valid(idx);
    else
        img1_plot = img1_valid;
        img2_plot = img2_valid;
    end
    
    % Compute stats
    stats = local_fit_and_stats(img1_valid, img2_valid);
    
    % Plot
    scatter_kde(img1_plot, img2_plot, 'filled', 'MarkerSize', 15);
    hold(ax, 'on');
    
    % Set axis limits
    if strcmp(contrast_name, 'R1')
        lims = [0, 8];
    elseif strcmp(contrast_name, 'R2s_OLS')
        lims = [0, 80];
    else
        lims = [0, 5];
    end
    
    plot(ax, lims, lims, 'k--', 'LineWidth', 1);
    
    if isfield(stats, 'slope') && isfield(stats, 'offset') && all(isfinite([stats.slope, stats.offset]))
        x_line = linspace(lims(1), lims(2), 100);
        y_line = stats.slope * x_line + stats.offset;
        plot(ax, x_line, y_line, 'r-', 'LineWidth', 1.5);
    end
    
    xlim(ax, lims);
    ylim(ax, lims);
    
    title(ax, sprintf('r=%.3f, n=%d', stats.r, stats.n), 'FontSize', 12);
    axis(ax, 'square');
    grid(ax, 'minor');
    hold(ax, 'off');
end

