function run_longitudinal_preprocessing_pipeline(brain_path, pipeline_options)
   
    disp('===============================================================');
    disp(['The next hMRI configuration file will be applied for the MPM calculations:' newline...
        'hmri_local_exvivo_defaults.m' newline ...
        'If it is not correct, please stop the process now']);
    disp('===============================================================');
       
    [~, params.Brain_Name] = fileparts(brain_path);
    brain_output_dir = brain_path;
    preprocessing_work_dir = fullfile(brain_path,'tmp_preprocessing_folder');
   
    % Folder names for each step - a date is added in case this code is run
    % more than once per brain:
    if isempty(pipeline_options.analysis_date)
        date_run = [datestr(today,'yymmdd') '_'];
    else
        date_run = [pipeline_options.analysis_date '_'];
    end

    step_folder_names = {[date_run 'DenoisedNii'];...
                  [date_run 'OriginalMPM'];...
                  [date_run 'TransformedMPM'];...
                  [date_run 'ThresholdMPM'];...
                  [date_run 'ManualRegistration'];...
                  [date_run 'LongReg'];...
                  [date_run 'AutoAlign'];...
                  [date_run 'TissueShrinkage'];...
                  [date_run 'TissueReg'];...
                  [date_run 'Analysis']};
    
    auxiliary_folder_names = {[date_run 'VideosResults'];...
                       [date_run 'optimizedAntsTemplate'];...
                       [date_run 'BubbleMasking']};
    
    %18.01.2021: VideoSetup here
    if ~exist(fullfile(brain_output_dir,auxiliary_folder_names{1}),'dir')
        mkdir(fullfile(brain_output_dir,auxiliary_folder_names{1}));
    end
    
    % Load brain configuration (MUST exist - required file)
    % The config file contains all metadata needed for preprocessing and analysis
    brain_config = load_brain_config(brain_path);
    days_hh = brain_config.days_hh;

    step_context.steps_to_run = pipeline_options.steps_to_execute;
    step_context.step_folder_names = step_folder_names;
    step_context.preprocessing_work_dir = preprocessing_work_dir;
    step_context.brain_output_dir = brain_output_dir;
    [timepoint_names, raw_timepoint_paths, ~] = resolve_pipeline_timepoints( ...
        brain_path, brain_config, pipeline_options, step_context);

    if isempty(timepoint_names)
        error(['No timepoints available for the requested pipeline steps. ' ...
            'Check brain_config.folder_names, Nii_MPM, or step input folders.']);
    end

    fprintf('Resolved %d timepoint(s) for pipeline execution.\n', numel(timepoint_names));
    
    %-FJv23(08.03): This checking is "special", since in-situ and ex-vivo was acquired the same day.
    % This ocurrs for HH3 and HH6.
    if numel(days_hh) > 1
        if days_hh(2) == days_hh(1)
            days_hh(2) = days_hh(2) + 0.5; %Half a day added.
        end
    end
    
    disp(['Please check the following job files and change path accordingly if required:' newline...
        'threshold_2ch_segment_job.m' newline 'TissueProbability_afterRegistration.m' newline ...
        'create_MPM_job.m' newline 'These are located in: ' fullfile(pwd,'Code','JobFolder')]);
    
    if is_batch_pipeline_run()
        str = 'Y';
    else
        str = input('If jobfiles are ok or changed acordingly? (Y/N) [Y]:','s');
        if isempty(str)
            str = 'Y';
        end
    end
    
    if strcmp(str,'N')
        disp('Code has been stopped');
        quit;
    end
    
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Verify SPM and hMRI installation ONCE at start (verbose)
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    disp('===============================================================');
    disp('Verifying SPM and hMRI toolbox installation...');
    disp('===============================================================');
    check_spm_hmri_installation(true);  % Verbose mode - print verification messages
    disp('===============================================================');
    
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % VALIDATION: Check prerequisites for all requested steps BEFORE execution
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    disp('===============================================================');
    disp('Validating prerequisites for requested steps...');
    disp('===============================================================');
    
    steps_to_run = pipeline_options.steps_to_execute;
    validation_errors = {};
    
    % Check prerequisites for each step
    if any(steps_to_run == 0)
        % Step 0: Denoising - needs raw Nii_MPM folders
        if isempty(raw_timepoint_paths)
            validation_errors{end+1} = 'Step 0 (Denoising): No timepoint folders found in Nii_MPM.';
        end
    end
    
    if any(steps_to_run == 1)
        % Step 1: MPM creation - needs denoised data OR raw data
        % Only validate if step 0 is not running (step 0 will create the prerequisites)
        if ~any(steps_to_run == 0)
            % If not running step 0, check if step 0 output exists or raw data exists
            if ~exist(fullfile(brain_output_dir, step_folder_names{1}), 'dir') && isempty(raw_timepoint_paths)
                validation_errors{end+1} = 'Step 1 (MPM creation): No input data found. Either run step 0 first or ensure Nii_MPM folders exist.';
            end
        end
        % If step 0 is running, it will create the prerequisites for step 1
    end
    
    if any(steps_to_run == 2)
        % Step 2: Transformations - needs step 1 output (OriginalMPM)
        % Only validate if step 1 is not running (step 1 will create the prerequisites)
        if ~any(steps_to_run == 1)
            if ~exist(fullfile(brain_output_dir, step_folder_names{2}), 'dir')
                validation_errors{end+1} = sprintf('Step 2 (Transformations): OriginalMPM folder (%s) does not exist. Please run step 1 first.', step_folder_names{2});
            else
                % Check that Results folders or Results.zip exist for each timepoint
                for idx = 1:numel(timepoint_names)
                    tp_folder = fullfile(brain_output_dir, step_folder_names{2}, timepoint_names{idx});
                    if ~exist(tp_folder, 'dir')
                        validation_errors{end+1} = sprintf('Step 2 (Transformations): Timepoint folder %s does not exist.', timepoint_names{idx});
                    else
                        results_folder = fullfile(tp_folder, 'Results');
                        results_zip = fullfile(tp_folder, 'Results.zip');
                        if ~exist(results_folder, 'dir') && ~exist(results_zip, 'file')
                            validation_errors{end+1} = sprintf('Step 2 (Transformations): No Results folder or Results.zip found for %s. Please run step 1 first.', timepoint_names{idx});
                        end
                    end
                end
            end
        end
        % If step 1 is running, it will create the prerequisites for step 2
    end
    
    if any(steps_to_run == 3)
        % Step 3: Thresholding - needs step 2 output (TransformedMPM) OR step 1 output (OriginalMPM) if step 2 skipped
        % If step 2 is also in the execution list, it will create the prerequisites, so don't validate
        if ~any(steps_to_run == 2)
            % Step 2 is not running, so we need to check prerequisites
            has_transformed = exist(fullfile(preprocessing_work_dir, step_folder_names{3}), 'dir');
            has_original = exist(fullfile(brain_output_dir, step_folder_names{2}), 'dir');
            
            if ~has_transformed && ~has_original
                validation_errors{end+1} = sprintf('Step 3 (Thresholding): Neither TransformedMPM (%s) nor OriginalMPM (%s) folders exist. Please run step 1 (and optionally step 2) first.', step_folder_names{3}, step_folder_names{2});
            elseif has_transformed
                % Check that transformed files exist for each timepoint
                for idx = 1:numel(timepoint_names)
                    tp_folder = fullfile(preprocessing_work_dir, step_folder_names{3}, timepoint_names{idx});
                    if ~exist(tp_folder, 'dir')
                        validation_errors{end+1} = sprintf('Step 3 (Thresholding): TransformedMPM timepoint folder %s does not exist. Please run step 2 first.', timepoint_names{idx});
                    else
                        tr_files = dir(fullfile(tp_folder, 'tr_*.nii*'));
                        if isempty(tr_files)
                            validation_errors{end+1} = sprintf('Step 3 (Thresholding): No transformed files (tr_*.nii) found in %s. Please run step 2 first.', timepoint_names{idx});
                        end
                    end
                end
            elseif has_original
                % If no TransformedMPM but OriginalMPM exists, check OriginalMPM
                for idx = 1:numel(timepoint_names)
                    tp_folder = fullfile(brain_output_dir, step_folder_names{2}, timepoint_names{idx});
                    results_folder = fullfile(tp_folder, 'Results');
                    results_zip = fullfile(tp_folder, 'Results.zip');
                    if ~exist(results_folder, 'dir') && ~exist(results_zip, 'file')
                        validation_errors{end+1} = sprintf('Step 3 (Thresholding): No Results folder or Results.zip found for %s. Please run step 1 first.', timepoint_names{idx});
                    end
                end
            end
        end
        % If step 2 IS running, it will create the TransformedMPM folder and files, so validation passes
        
        % Check if brain_config has transformation info (for synthseg ex vivo detection)
        if ~isfield(brain_config, 'fixative')
            warning('brain_config.mat does not have fixative information. Ex vivo detection for synthseg may not work correctly.');
        end
    end
    
    if any(steps_to_run == 4)
        % Step 4: ANTs template - needs step 3 output (ThresholdMPM, step_folder_names{4})
        if ~any(steps_to_run == 3)
            if ~exist(fullfile(preprocessing_work_dir, step_folder_names{4}), 'dir')
                validation_errors{end+1} = sprintf('Step 4 (ANTs template): Input folder (%s) does not exist. Please run step 3 first.', step_folder_names{4});
            end
        end
    end

    if any(steps_to_run == 5)
        % Step 5: SPM longitudinal registration - needs step 3 output (ThresholdMPM)
        if ~any(steps_to_run == 3)
            if ~exist(fullfile(preprocessing_work_dir, step_folder_names{4}), 'dir')
                validation_errors{end+1} = sprintf('Step 5 (SPM longitudinal registration): Input folder (%s) does not exist. Please run step 3 first.', step_folder_names{4});
            else
                for idx = 1:numel(timepoint_names)
                    tp_folder = fullfile(preprocessing_work_dir, step_folder_names{4}, timepoint_names{idx});
                    if ~exist(tp_folder, 'dir')
                        validation_errors{end+1} = sprintf('Step 5 (SPM longitudinal registration): ThresholdMPM timepoint folder %s does not exist. Please run step 3 first.', timepoint_names{idx});
                    else
                        th_files = dir(fullfile(tp_folder, '*MTsat*.nii*'));
                        if isempty(th_files)
                            validation_errors{end+1} = sprintf('Step 5 (SPM longitudinal registration): No MTsat files found in %s. Please run step 3 first.', timepoint_names{idx});
                        end
                    end
                end
            end
        end
    end

    if any(steps_to_run == 6)
        % Step 6: Analysis - reads from latest YYMMDD_TissueReg (e.g. 260108, 250515)
        [tissue_reg_folder, ~] = get_latest_tissue_reg_folder(brain_output_dir);
        if isempty(tissue_reg_folder)
            validation_errors{end+1} = 'Step 6 (Analysis): No *_TissueReg folder found. Please run step 4 first.';
        elseif ~exist(fullfile(brain_output_dir, tissue_reg_folder), 'dir')
            validation_errors{end+1} = sprintf('Step 6 (Analysis): TissueReg folder (%s) does not exist.', tissue_reg_folder);
        else
            tissue_reg_path = fullfile(brain_output_dir, tissue_reg_folder);
            ref_tp = resolve_tissue_reg_reference_timepoint(brain_config);
            ref_tp_dir = fullfile(tissue_reg_path, ref_tp);
            if ~exist(ref_tp_dir, 'dir')
                validation_errors{end+1} = sprintf( ...
                    'Step 6 (Analysis): Reference TissueReg folder %s not found under %s.', ...
                    ref_tp, tissue_reg_folder);
            end
        end
    end

    if any(is_tissue_shrinkage_step(steps_to_run))
        analysis_date = '';
        if isfield(pipeline_options, 'analysis_date') && ~isempty(pipeline_options.analysis_date)
            analysis_date = pipeline_options.analysis_date;
        end
        [tissue_reg_folder, ~] = get_latest_tissue_reg_folder(brain_output_dir);
        step4_in_run = any(steps_to_run == 4);
        if step4_in_run && (isempty(tissue_reg_folder) || ~exist(fullfile(brain_output_dir, tissue_reg_folder), 'dir'))
            validation_errors{end+1} = sprintf( ...
                'Step 5.5 (Tissue shrinkage): No *_TissueReg folder under %s. Run step 4-N first.', ...
                brain_output_dir);
        end

        [spm_shrinkage_root, spm_shrinkage_name, shrinkage_yyymmdd] = ...
            resolve_spm_tissue_shrinkage_folder(brain_output_dir, analysis_date);
        shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
        analysis_date_prefix = '';
        if ~isempty(shrinkage_yyymmdd)
            analysis_date_prefix = [shrinkage_yyymmdd '_'];
        elseif ~isempty(analysis_date)
            analysis_date_prefix = [analysis_date '_'];
        end
        shrinkage_paths = get_shrinkage_work_paths(preprocessing_work_dir, analysis_date_prefix);
        step5_in_run = any(steps_to_run == 5);
        has_spm = false;
        has_ants = false;
        for tp_idx = 1:numel(shrinkage_ctx.timepoint_folders)
            tp_name = shrinkage_ctx.timepoint_folders{tp_idx};
            if ~isempty(spm_shrinkage_root) && exist(spm_shrinkage_root, 'dir')
                tp_spm_dir = fullfile(spm_shrinkage_root, tp_name);
                if exist(tp_spm_dir, 'dir')
                    jac = find_spm_shrinkage_jacobian_files(tp_spm_dir);
                    has_spm = has_spm || ~isempty(jac);
                end
            end
            if exist(fullfile(shrinkage_paths.ants_composite, tp_name), 'dir')
                jac = dir(fullfile(shrinkage_paths.ants_composite, tp_name, 'JacDet_CompositeToFirstPFA*.nii*'));
                has_ants = has_ants || ~isempty(jac);
            end
        end
        if step4_in_run && ~has_ants
            validation_errors{end+1} = sprintf( ...
                'Step 5.5 (Tissue shrinkage): No ANTs composite Jacobians under %s. Run step 4-N first.', ...
                shrinkage_paths.ants_composite);
        elseif ~step4_in_run && ~has_ants
            fprintf('Step 5.5: Step 4 not in this run; ANTs rV will be all zeros unless Jacobians exist from a 5.5-only rerun.\n');
        end
        if step5_in_run && ~has_spm
            fprintf('Step 5.5: No SPM TissueShrinkage Jacobians found; SPM rV will be all zeros.\n');
        elseif ~step5_in_run && ~has_spm
            fprintf('Step 5.5: Step 5 not in this run; SPM rV will be all zeros unless Jacobians exist from a 5.5-only rerun.\n');
        end
        if ~isempty(spm_shrinkage_root) && exist(spm_shrinkage_root, 'dir')
            fprintf('Step 5.5: Using SPM TissueShrinkage folder %s\n', spm_shrinkage_name);
        end
    end
    
    % Report validation results
    if ~isempty(validation_errors)
        disp('===============================================================');
        disp('VALIDATION FAILED - The following issues were found:');
        disp('===============================================================');
        for i = 1:numel(validation_errors)
            disp(sprintf('  %d. %s', i, validation_errors{i}));
        end
        disp('===============================================================');
        error('Pipeline validation failed. Please fix the issues above before proceeding.');
    else
        disp('All prerequisites validated successfully.');
        disp('===============================================================');
    end
    
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 0: Denoising
    if any(pipeline_options.steps_to_execute == 0)
        [step_options, ~] = build_preprocessing_step_options(0,preprocessing_work_dir,step_folder_names,timepoint_names,[]);
        denoise_raw_mpm_nii_series(raw_timepoint_paths,...
                                    fullfile(brain_output_dir,step_folder_names{1},timepoint_names),...
                                    step_options);
    else
        disp("=== Denoising on the nii files pre-MPM calculation step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 1: create MPM maps
    if any(pipeline_options.steps_to_execute == 1)
        [step_options, ~] = build_preprocessing_step_options(1,preprocessing_work_dir,step_folder_names,timepoint_names,[]);
        estimate_mpm_parameter_maps(fullfile(brain_output_dir,step_folder_names{1},timepoint_names),...
                   fullfile(brain_output_dir,step_folder_names{2},timepoint_names),...
                   step_options);
        
%         Make_Video(fullfile(preprocessing_work_dir,step_folder_names{1},timepoint_names),...
%                    fullfile(brain_output_dir,auxiliary_folder_names{1}),video_options);
    else
        disp("=== Estimate MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 2: Apply rigid transformations to ALL MPM maps
    if any(pipeline_options.steps_to_execute == 2)
        % Validation already done at start - proceed with transformation
        % Step 2: Transform files from OriginalMPM and save to TransformedMPM (in tmp_preprocessing_folder)
        % This preserves the original MPM files and creates transformed copies
        [step_options, ~] = build_preprocessing_step_options(2,preprocessing_work_dir,step_folder_names,timepoint_names,[]);
        step_options.brain_name = params.Brain_Name;
        
        % Create output folder for transformed files
        if ~exist(fullfile(preprocessing_work_dir,step_folder_names{3}),'dir')
            mkdir(fullfile(preprocessing_work_dir,step_folder_names{3}));
        end
        
        apply_rigid_transforms_to_mpm_maps(fullfile(brain_output_dir,step_folder_names{2},timepoint_names),...
                                   fullfile(preprocessing_work_dir,step_folder_names{3},timepoint_names),...
                                   step_options);
    else
        disp("=== Apply rigid transformations to MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 3: Threshold the MPM maps
    if any(pipeline_options.steps_to_execute == 3)
        
        % Step 3 input: TransformedMPM folder (from step 2) or OriginalMPM (if step 2 skipped)
        % Output: ThresholdMPM folder with th_tr_* files (thresholded transformed) or th_* files (if not transformed)
        transformed_path = fullfile(preprocessing_work_dir,step_folder_names{3});
        original_path = fullfile(brain_output_dir,step_folder_names{2});
        
        if exist(transformed_path, 'dir')
            % Use transformed files from step 2
            input_folders = fullfile(preprocessing_work_dir,step_folder_names{3},timepoint_names);
            disp('Using transformed MPM files from step 2 for thresholding');
        elseif exist(original_path, 'dir')
            % Fallback: copy from OriginalMPM (if step 2 was skipped)
            disp('Step 2 skipped - copying from OriginalMPM for thresholding...');
            if ~exist(transformed_path, 'dir')
                mkdir(transformed_path);
            end
            input_folders = fullfile(preprocessing_work_dir,step_folder_names{3},timepoint_names);
            for indx_folder = 1:numel(timepoint_names)
                mkdir(input_folders{indx_folder});
                % Unzip Results.zip if needed
                results_zip = fullfile(brain_output_dir,step_folder_names{2},timepoint_names{indx_folder},'Results.zip');
                results_folder = fullfile(brain_output_dir,step_folder_names{2},timepoint_names{indx_folder},'Results');
                if exist(results_zip, 'file') && ~exist(results_folder, 'dir')
                    unzip(results_zip, fullfile(brain_output_dir,step_folder_names{2},timepoint_names{indx_folder}));
                end
                
                % Copy MPM files (regular, not transformed since step 2 was skipped)
                if exist(results_folder, 'dir')
                    reg_files = dir(fullfile(results_folder,'Lcpca*.nii'));
                    reg_files_gz = dir(fullfile(results_folder,'Lcpca*.nii.gz'));
                    all_reg_files = [reg_files; reg_files_gz];
                    for file_idx = 1:numel(all_reg_files)
                        copyfile(fullfile(all_reg_files(file_idx).folder, all_reg_files(file_idx).name),...
                                input_folders{indx_folder});
                    end
                    % Clean up unzipped Results folder
                    if exist(results_zip, 'file')
                        rmdir(results_folder,'s');
                    end
                end
            end
        else
            error('Neither TransformedMPM nor OriginalMPM folders found. Validation should have caught this.');
        end
    
        [step_options, ~] = build_preprocessing_step_options(3,preprocessing_work_dir,step_folder_names,timepoint_names,[]); 
        step_options.brain_name = params.Brain_Name;
        step_options.brain_path = brain_path;  % Pass brain_path for loading config
        threshold_mask_and_bias_correct_mpm_maps(input_folders,...
                                        fullfile(preprocessing_work_dir,step_folder_names{4},timepoint_names),...
                                                step_options);
        
    %    Make_Video(fullfile(preprocessing_work_dir,auxiliary_folder_names{4},timepoint_names),...
    %               fullfile(brain_output_dir,auxiliary_folder_names{1}),video_options);
    else
        disp("=== Threshold and bias-corrected (th_bf) MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 4: ANTs template (optimized_antsMultivariateTemplateConstruction)
    % Input: ThresholdMPM (step_folder_names{4}). Copy cleaned*MTsat (excl. InSitu) to
    % optimizedAntsTemplate; run modelbuild.sh externally; then apply
    % transforms to all MPM from ThresholdMPM -> TissueReg (step_folder_names{9}).
    if any(pipeline_options.steps_to_execute == 4)
        disp('Running ANTs template creation (Step 4)...');
        [step_options, ~] = build_preprocessing_step_options(4,preprocessing_work_dir,step_folder_names,timepoint_names,[]);
        step_options.brain_name = params.Brain_Name;
        step_options.brain_path = brain_path;
        step_options.output_folder = fullfile(brain_output_dir, step_folder_names{9});
        step_options.preprocessing_work_dir = preprocessing_work_dir;
        if isfield(pipeline_options, 'analysis_date')
            step_options.analysis_date = pipeline_options.analysis_date;
        end
        step4_input = fullfile(preprocessing_work_dir, step_folder_names{4}, timepoint_names);
        prepare_or_apply_ants_template_registration(step4_input, ...
                               fullfile(preprocessing_work_dir, auxiliary_folder_names{2}), ...
                               step_options);
    else
        disp('Step 4 (ANTs template) skipped.');
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 5: Segmentation and longitudinal coregistration (SPM)
    % Output: TissueShrinkage (step_folder_names{8}) – jacobians, composite defs, etc.
    if any(pipeline_options.steps_to_execute == 5)
        disp('Running SPM longitudinal registration...');
        [step_options, ~] = build_preprocessing_step_options(5,preprocessing_work_dir,step_folder_names,timepoint_names,[]);
        step_options.brain_name = params.Brain_Name;
        step_options.brain_path = brain_path;

        disp('Running auto-alignment and resampling (pre-longitudinal registration)...');
        input_folders_threshold = cellfun(@(tp) fullfile(preprocessing_work_dir, step_folder_names{4}, tp), timepoint_names, 'UniformOutput', false);
        output_folders_longreg = cellfun(@(tp) fullfile(preprocessing_work_dir, step_folder_names{6}, tp), timepoint_names, 'UniformOutput', false);
        autoalign_maps_before_spm_longitudinal_registration(input_folders_threshold, output_folders_longreg, step_options);

        disp('Running longitudinal registration and jacobian calculation...');
        compute_spm_longitudinal_shrinkage_to_first_fixation(fullfile(preprocessing_work_dir, step_folder_names{6}), ...
                              fullfile(brain_output_dir, step_folder_names{8}), ...
                              step_options);
    else
        disp('Step 5 (SPM longitudinal registration) skipped.');
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 5.5: Tissue shrinkage tables (SPM + ANTs) and method correlation
    if any(is_tissue_shrinkage_step(pipeline_options.steps_to_execute))
        disp('Running tissue shrinkage analysis (Step 5.5)...');
        [step_options, ~] = build_preprocessing_step_options(5.5, preprocessing_work_dir, step_folder_names, timepoint_names, []);
        step_options.brain_name = params.Brain_Name;
        step_options.brain_path = brain_path;
        if isfield(pipeline_options, 'analysis_date')
            step_options.analysis_date = pipeline_options.analysis_date;
        end
        step_options.steps_to_execute = pipeline_options.steps_to_execute;
        compute_tissue_shrinkage_step(brain_path, preprocessing_work_dir, step_folder_names, timepoint_names, step_options);
    else
        disp('Step 5.5 (Tissue shrinkage tables) skipped.');
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 6: Bubble artefacts selection and data summary for analysis
    if any(pipeline_options.steps_to_execute == 6)
        disp('Folder with tissue classes exists. Bubble masking and analysis are starting now');
        [step_options, ~] = build_preprocessing_step_options(6,preprocessing_work_dir,step_folder_names,timepoint_names,auxiliary_folder_names);

        tissue_reg_path = step_options.tissue_reg_path;
        config_folder_names = cellstr(step_options.brain_config.folder_names(:));
        [analysis_timepoint_names, indx_time, ignored_names] = resolve_tissue_reg_timepoints_for_analysis( ...
            tissue_reg_path, config_folder_names);
        if isempty(analysis_timepoint_names)
            error(['Step 6: No TissueReg timepoints matched brain_config.folder_names. ' ...
                'Check folder naming in %s.'], tissue_reg_path);
        end
        step_options.time_tissue_indx = indx_time;
        step_options.folder_names = analysis_timepoint_names;

        threshold_mpm_root = fullfile(preprocessing_work_dir, step_folder_names{4});
        step_options.reference_tissue_classes_folder = ensure_step6_reference_tissue_classes( ...
            tissue_reg_path, brain_path, threshold_mpm_root);

        % Use defaults if MainCode does not provide these (e.g. MainCode_PreProcessing_Analysis_and_Figures)
        if isfield(pipeline_options,'tissue_class_analysis_only')
            step_options.tissue_class_analysis_only = pipeline_options.tissue_class_analysis_only;
        else
            step_options.tissue_class_analysis_only = 1;  % default: tissue-class-only mode
        end
        if isfield(pipeline_options,'sub_space_analysis')
            step_options.sub_space_analysis = pipeline_options.sub_space_analysis;
        else
            step_options.sub_space_analysis = 0;  % default: not used by summarize_tissuewise_mpm_metrics_in_template_space
        end
        step_options.steps_to_execute = pipeline_options.steps_to_execute;
        disp('FAST MODE ACTIVATED!');

        % Load MPMs from TissueReg, but write analysis outputs outside it.
        summarize_tissuewise_mpm_metrics_in_template_space(fullfile(tissue_reg_path, analysis_timepoint_names),...
                                           step_options.analysis_folder,...
                                           step_options);

%         Fast_DataAnalysis_perBrain({fullfile(brain_output_dir,step_folder_names{4},timepoint_names(1:end-2));...
%                                     fullfile(brain_output_dir,step_folder_names{5},timepoint_names(1:end-2));...
%                                     fullfile(brain_output_dir,step_folder_names{6},timepoint_names(1:end-2))},...
%                                     fullfile(brain_output_dir,step_folder_names{7}),...
%                                     step_options);
        return;
        AllVolumesInArray_OldData = dir(fullfile(pthout,auxiliary_folder_names{3},'*_allVolumesSavedInArray.mat')).name;
    
        if numel(AllVolumesInArray_OldData) > 1
            AllVolumesInArray_OldData = AllVolumesInArray_OldData(end);
        end
    
        video_options.mask_data_mode4 = load(fullfile(preprocessing_work_dir,auxiliary_folder_names{3},AllVolumesInArray_OldData),...
                                                  'BrainMask_lBubbleRemoved');
        Make_Video(fullfile(preprocessing_work_dir,auxiliary_folder_names{3}),fullfile(brain_output_dir,auxiliary_folder_names{1}),...
                            video_options);

        if clean_tmp_dir
            rm(preprocessing_work_dir);
        end
    
    end
end

function tf = is_batch_pipeline_run()
    tf = ispc && ~usejava('desktop') ...
        || strcmpi(getenv('SKIP_PIPELINE_PROMPTS'), '1') ...
        || strcmpi(getenv('SKIP_PIPELINE_PROMPTS'), 'true');
end