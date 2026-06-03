function LongitudinalRegistration_Analysis_Pipeline(brain_path, params_from_main_code)
   
    disp('===============================================================');
    disp(['The next hMRI configuration file will be applied for the MPM calculations:' newline...
        'hmri_local_exvivo_defaults.m' newline ...
        'If it is not correct, please stop the process now']);
    disp('===============================================================');
       
    params.GetSubfolder_List = 1;
    params.FolderName = 'Nii_MPM';
    params.onlyfolder = 1;
    params.BrainFolderPath = brain_path;
    [~, params.Brain_Name] = fileparts(brain_path);
    [~, path_time_folders] = get_FileandFoldersList(params);
    time_folder_names = cell(numel(path_time_folders),1);

    if strcmp(version('-release'),'2020b')
        [~,time_folder_names,~] = fileparts(path_time_folders);
    else
        for nii_indx = 1:length(path_time_folders)
            [~,time_folder_names{nii_indx},~] = fileparts(path_time_folders{nii_indx});
        end
    end

    path_output = brain_path;
    tmp_path_output = fullfile(brain_path,'tmp_preprocessing_folder');
    
    % In case that only a sub-selection of folders will be analysed
    if ~isempty(params_from_main_code.analyse_only)
        path_time_folders(~contains(time_folder_names(:),params_from_main_code.analyse_only)) = [];
        time_folder_names(~contains(time_folder_names(:),params_from_main_code.analyse_only)) = [];
    end
   
    % Folder names for each step - a date is added in case this code is run
    % more than once per brain:
    if isempty(params_from_main_code.analysis_date)
        date_run = [datestr(today,'yymmdd') '_'];
    else
        date_run = [params_from_main_code.analysis_date '_'];
    end

    path_names = {[date_run 'DenoisedNii'];...
                  [date_run 'OriginalMPM'];...
                  [date_run 'TransformedMPM'];...
                  [date_run 'ThresholdMPM'];...
                  [date_run 'ManualRegistration'];...
                  [date_run 'LongReg'];...
                  [date_run 'AutoAlign'];...
                  [date_run 'TissueShrinkage'];...
                  [date_run 'TissueReg'];...
                  [date_run 'Analysis']};
    
    secondary_paths = {[date_run 'VideosResults'];...
                       [date_run 'optimizedAntsTemplate'];...
                       [date_run 'BubbleMasking']};
    
    %18.01.2021: VideoSetup here
    if ~exist(fullfile(path_output,secondary_paths{1}),'dir')
        mkdir(fullfile(path_output,secondary_paths{1}));
    end
    
    % Load brain configuration (MUST exist - required file)
    % The config file contains all metadata needed for preprocessing and analysis
    brain_config = load_brain_config(brain_path);
    days_hh = brain_config.days_hh;
    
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
    
    str = input('If jobfiles are ok or changed acordingly? (Y/N) [Y]:','s');
    if isempty(str)
        str = 'Y';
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
    
    steps_to_run = params_from_main_code.steps_to_execute;
    validation_errors = {};
    
    % Check prerequisites for each step
    if any(steps_to_run == 0)
        % Step 0: Denoising - needs raw Nii_MPM folders
        if isempty(path_time_folders)
            validation_errors{end+1} = 'Step 0 (Denoising): No timepoint folders found in Nii_MPM.';
        end
    end
    
    if any(steps_to_run == 1)
        % Step 1: MPM creation - needs denoised data OR raw data
        % Only validate if step 0 is not running (step 0 will create the prerequisites)
        if ~any(steps_to_run == 0)
            % If not running step 0, check if step 0 output exists or raw data exists
            if ~exist(fullfile(path_output, path_names{1}), 'dir') && isempty(path_time_folders)
                validation_errors{end+1} = 'Step 1 (MPM creation): No input data found. Either run step 0 first or ensure Nii_MPM folders exist.';
            end
        end
        % If step 0 is running, it will create the prerequisites for step 1
    end
    
    if any(steps_to_run == 2)
        % Step 2: Transformations - needs step 1 output (OriginalMPM)
        % Only validate if step 1 is not running (step 1 will create the prerequisites)
        if ~any(steps_to_run == 1)
            if ~exist(fullfile(path_output, path_names{2}), 'dir')
                validation_errors{end+1} = sprintf('Step 2 (Transformations): OriginalMPM folder (%s) does not exist. Please run step 1 first.', path_names{2});
            else
                % Check that Results folders or Results.zip exist for each timepoint
                for idx = 1:numel(time_folder_names)
                    tp_folder = fullfile(path_output, path_names{2}, time_folder_names{idx});
                    if ~exist(tp_folder, 'dir')
                        validation_errors{end+1} = sprintf('Step 2 (Transformations): Timepoint folder %s does not exist.', time_folder_names{idx});
                    else
                        results_folder = fullfile(tp_folder, 'Results');
                        results_zip = fullfile(tp_folder, 'Results.zip');
                        if ~exist(results_folder, 'dir') && ~exist(results_zip, 'file')
                            validation_errors{end+1} = sprintf('Step 2 (Transformations): No Results folder or Results.zip found for %s. Please run step 1 first.', time_folder_names{idx});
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
            has_transformed = exist(fullfile(tmp_path_output, path_names{3}), 'dir');
            has_original = exist(fullfile(path_output, path_names{2}), 'dir');
            
            if ~has_transformed && ~has_original
                validation_errors{end+1} = sprintf('Step 3 (Thresholding): Neither TransformedMPM (%s) nor OriginalMPM (%s) folders exist. Please run step 1 (and optionally step 2) first.', path_names{3}, path_names{2});
            elseif has_transformed
                % Check that transformed files exist for each timepoint
                for idx = 1:numel(time_folder_names)
                    tp_folder = fullfile(tmp_path_output, path_names{3}, time_folder_names{idx});
                    if ~exist(tp_folder, 'dir')
                        validation_errors{end+1} = sprintf('Step 3 (Thresholding): TransformedMPM timepoint folder %s does not exist. Please run step 2 first.', time_folder_names{idx});
                    else
                        tr_files = dir(fullfile(tp_folder, 'tr_*.nii*'));
                        if isempty(tr_files)
                            validation_errors{end+1} = sprintf('Step 3 (Thresholding): No transformed files (tr_*.nii) found in %s. Please run step 2 first.', time_folder_names{idx});
                        end
                    end
                end
            elseif has_original
                % If no TransformedMPM but OriginalMPM exists, check OriginalMPM
                for idx = 1:numel(time_folder_names)
                    tp_folder = fullfile(path_output, path_names{2}, time_folder_names{idx});
                    results_folder = fullfile(tp_folder, 'Results');
                    results_zip = fullfile(tp_folder, 'Results.zip');
                    if ~exist(results_folder, 'dir') && ~exist(results_zip, 'file')
                        validation_errors{end+1} = sprintf('Step 3 (Thresholding): No Results folder or Results.zip found for %s. Please run step 1 first.', time_folder_names{idx});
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
        % Step 4: ANTs template - needs step 3 output (ThresholdMPM, path_names{4})
        if ~any(steps_to_run == 3)
            if ~exist(fullfile(tmp_path_output, path_names{4}), 'dir')
                validation_errors{end+1} = sprintf('Step 4 (ANTs template): Input folder (%s) does not exist. Please run step 3 first.', path_names{4});
            end
        end
    end

    if any(steps_to_run == 5)
        % Step 5: SPM longitudinal registration - needs step 3 output (ThresholdMPM)
        if ~any(steps_to_run == 3)
            if ~exist(fullfile(tmp_path_output, path_names{4}), 'dir')
                validation_errors{end+1} = sprintf('Step 5 (SPM longitudinal registration): Input folder (%s) does not exist. Please run step 3 first.', path_names{4});
            else
                for idx = 1:numel(time_folder_names)
                    tp_folder = fullfile(tmp_path_output, path_names{4}, time_folder_names{idx});
                    if ~exist(tp_folder, 'dir')
                        validation_errors{end+1} = sprintf('Step 5 (SPM longitudinal registration): ThresholdMPM timepoint folder %s does not exist. Please run step 3 first.', time_folder_names{idx});
                    else
                        th_files = dir(fullfile(tp_folder, '*MTsat*.nii*'));
                        if isempty(th_files)
                            validation_errors{end+1} = sprintf('Step 5 (SPM longitudinal registration): No MTsat files found in %s. Please run step 3 first.', time_folder_names{idx});
                        end
                    end
                end
            end
        end
    end

    if any(steps_to_run == 6)
        % Step 6: Analysis - reads from latest YYMMDD_TissueReg (e.g. 260108, 250515)
        [tissue_reg_folder, ~] = get_latest_tissue_reg_folder(path_output);
        if isempty(tissue_reg_folder)
            validation_errors{end+1} = 'Step 6 (Analysis): No *_TissueReg folder found. Please run step 4 first.';
        elseif ~exist(fullfile(path_output, tissue_reg_folder), 'dir')
            validation_errors{end+1} = sprintf('Step 6 (Analysis): TissueReg folder (%s) does not exist.', tissue_reg_folder);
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
    if any(params_from_main_code.steps_to_execute == 0)
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:94', 'Step 0 entry', struct('num_folders', numel(path_time_folders), 'output_path', path_names{1}), 'A', 'run1');
        % #endregion
        [params_struct_pipeline, ~] = retrieve_params_pipeline(0,tmp_path_output,path_names,time_folder_names,[]);
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:97', 'Step 0 params retrieved', struct('has_jobpath', isfield(params_struct_pipeline, 'jobpath'), 'jobpath', params_struct_pipeline.jobpath), 'B', 'run1');
        % #endregion
        apply_denoising_in_niiFiles(path_time_folders,...
                                    fullfile(path_output,path_names{1},time_folder_names),...
                                    params_struct_pipeline);
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:99', 'Step 0 completed', struct(), 'A', 'run1');
        % #endregion
    else
        disp("=== Denoising on the nii files pre-MPM calculation step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 1: create MPM maps
    if any(params_from_main_code.steps_to_execute == 1)
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:105', 'Step 1 entry', struct('input_path', path_names{1}, 'output_path', path_names{2}), 'C', 'run1');
        % #endregion
        [params_struct_pipeline, ~] = retrieve_params_pipeline(1,tmp_path_output,path_names,time_folder_names,[]);
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:108', 'Step 1 params retrieved', struct('has_jobpath', isfield(params_struct_pipeline, 'jobpath'), 'copydata', params_struct_pipeline.copydata), 'C', 'run1');
        % #endregion
        create_MPM(fullfile(path_output,path_names{1},time_folder_names),...
                   fullfile(path_output,path_names{2},time_folder_names),...
                   params_struct_pipeline);
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:111', 'Step 1 completed', struct(), 'C', 'run1');
        % #endregion
        
%         Make_Video(fullfile(tmp_path_output,path_names{1},time_folder_names),...
%                    fullfile(path_output,secondary_paths{1}),params_struct_video);
    else
        disp("=== Estimate MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 2: Apply rigid transformations to ALL MPM maps
    if any(params_from_main_code.steps_to_execute == 2)
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:136', 'Step 2 entry', struct('input_path', path_names{2}), 'D', 'run1');
        % #endregion
        % Validation already done at start - proceed with transformation
        % Step 2: Transform files from OriginalMPM and save to TransformedMPM (in tmp_preprocessing_folder)
        % This preserves the original MPM files and creates transformed copies
        [params_struct_pipeline, ~] = retrieve_params_pipeline(2,tmp_path_output,path_names,time_folder_names,[]);
        params_struct_pipeline.brain_name = params.Brain_Name;
        
        % Create output folder for transformed files
        if ~exist(fullfile(tmp_path_output,path_names{3}),'dir')
            mkdir(fullfile(tmp_path_output,path_names{3}));
        end
        
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:141', 'Step 2 params retrieved', struct('has_transformations', isfield(params_struct_pipeline, 'Matrix_Transformation')), 'D', 'run1');
        % #endregion
        apply_transform_to_MPM_maps(fullfile(path_output,path_names{2},time_folder_names),...
                                   fullfile(tmp_path_output,path_names{3},time_folder_names),...
                                   params_struct_pipeline);
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:145', 'Step 2 completed', struct(), 'D', 'run1');
        % #endregion
    else
        disp("=== Apply rigid transformations to MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 3: Threshold the MPM maps
    if any(params_from_main_code.steps_to_execute == 3)
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:119', 'Step 3 entry', struct('threshold_path', path_names{3}, 'output_path', path_names{4}), 'D', 'run1');
        % #endregion
        
        % Step 3 input: TransformedMPM folder (from step 2) or OriginalMPM (if step 2 skipped)
        % Output: ThresholdMPM folder with th_tr_* files (thresholded transformed) or th_* files (if not transformed)
        transformed_path = fullfile(tmp_path_output,path_names{3});
        original_path = fullfile(path_output,path_names{2});
        
        if exist(transformed_path, 'dir')
            % Use transformed files from step 2
            input_folders = fullfile(tmp_path_output,path_names{3},time_folder_names);
            disp('Using transformed MPM files from step 2 for thresholding');
        elseif exist(original_path, 'dir')
            % Fallback: copy from OriginalMPM (if step 2 was skipped)
            disp('Step 2 skipped - copying from OriginalMPM for thresholding...');
            if ~exist(transformed_path, 'dir')
                mkdir(transformed_path);
            end
            input_folders = fullfile(tmp_path_output,path_names{3},time_folder_names);
            for indx_folder = 1:numel(time_folder_names)
                mkdir(input_folders{indx_folder});
                % Unzip Results.zip if needed
                results_zip = fullfile(path_output,path_names{2},time_folder_names{indx_folder},'Results.zip');
                results_folder = fullfile(path_output,path_names{2},time_folder_names{indx_folder},'Results');
                if exist(results_zip, 'file') && ~exist(results_folder, 'dir')
                    unzip(results_zip, fullfile(path_output,path_names{2},time_folder_names{indx_folder}));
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
    
        [params_struct_pipeline, ~] = retrieve_params_pipeline(3,tmp_path_output,path_names,time_folder_names,[]); 
        params_struct_pipeline.brain_name = params.Brain_Name;
        params_struct_pipeline.brain_path = brain_path;  % Pass brain_path for loading config
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:140', 'Step 3 calling get_segments', struct('has_synthseg_options', isfield(params_struct_pipeline, 'synthseg_options')), 'E', 'run1');
        % #endregion
        get_segments_and_AbiasCorrected(input_folders,...
                                        fullfile(tmp_path_output,path_names{4},time_folder_names),...
                                                params_struct_pipeline);
        % #region agent log
        debug_log('LongitudinalRegistration_Analysis_Pipeline.m:143', 'Step 3 completed', struct(), 'D', 'run1');
        % #endregion
        
    %    Make_Video(fullfile(tmp_path_output,secondary_paths{4},time_folder_names),...
    %               fullfile(path_output,secondary_paths{1}),params_struct_video);
    else
        disp("=== Threshold and bias-corrected (th_bf) MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 4: ANTs template (optimized_antsMultivariateTemplateConstruction)
    % Input: ThresholdMPM (path_names{4}). Copy cleaned*MTsat (excl. InSitu) to
    % optimizedAntsTemplate; run modelbuild.sh, dbm.sh externally; then apply
    % transforms to all MPM from ThresholdMPM -> TissueReg (path_names{9}).
    if any(params_from_main_code.steps_to_execute == 4)
        disp('Running ANTs template creation (Step 4)...');
        [params_struct_pipeline, ~] = retrieve_params_pipeline(4,tmp_path_output,path_names,time_folder_names,[]);
        params_struct_pipeline.brain_name = params.Brain_Name;
        params_struct_pipeline.brain_path = brain_path;
        params_struct_pipeline.output_folder = fullfile(path_output, path_names{9});
        step4_input = fullfile(tmp_path_output, path_names{4}, time_folder_names);
        apply_transform_optAnts(step4_input, ...
                               fullfile(tmp_path_output, secondary_paths{2}), ...
                               params_struct_pipeline);
    else
        disp('Step 4 (ANTs template) skipped.');
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 5: Segmentation and longitudinal coregistration (SPM)
    % Output: TissueShrinkage (path_names{8}) – jacobians, composite defs, etc.
    if any(params_from_main_code.steps_to_execute == 5)
        disp('Running SPM longitudinal registration...');
        [params_struct_pipeline, ~] = retrieve_params_pipeline(5,tmp_path_output,path_names,time_folder_names,[]);
        params_struct_pipeline.brain_name = params.Brain_Name;
        params_struct_pipeline.brain_path = brain_path;

        disp('Running auto-alignment and resampling (pre-longitudinal registration)...');
        input_folders_threshold = cellfun(@(tp) fullfile(tmp_path_output, path_names{4}, tp), time_folder_names, 'UniformOutput', false);
        output_folders_longreg = cellfun(@(tp) fullfile(tmp_path_output, path_names{6}, tp), time_folder_names, 'UniformOutput', false);
        set_autoalignment_prelongreg(input_folders_threshold, output_folders_longreg, params_struct_pipeline);

        disp('Running longitudinal registration and jacobian calculation...');
        set_longreg_nonInSitu(fullfile(tmp_path_output, path_names{6}), ...
                              fullfile(path_output, path_names{8}), ...
                              params_struct_pipeline);
    else
        disp('Step 5 (SPM longitudinal registration) skipped.');
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 6: Bubble artefacts selection and data summary for analysis
    if any(params_from_main_code.steps_to_execute == 6)
        disp('Folder with tissue classes exists. Bubble masking and analysis are starting now');
        [params_struct_pipeline, ~] = retrieve_params_pipeline(6,tmp_path_output,path_names,time_folder_names,secondary_paths);

        tissue_reg_path = params_struct_pipeline.tissue_reg_path;
        analysis_timefolders = dir(tissue_reg_path);
        keep = [analysis_timefolders.isdir] & ~ismember({analysis_timefolders.name}, {'.', '..'});
        analysis_timefolders = analysis_timefolders(keep);
        time_folder_names_analysis = {analysis_timefolders.name}';
        [~, indx_time] = ismember(time_folder_names_analysis, time_folder_names);
        params_struct_pipeline.time_tissue_indx = indx_time;

        % Use defaults if MainCode does not provide these (e.g. MainCode_PreProcessing_Analysis_and_Figures)
        if isfield(params_from_main_code,'tissue_class_analysis_only')
            params_struct_pipeline.tissue_class_analysis_only = params_from_main_code.tissue_class_analysis_only;
        else
            params_struct_pipeline.tissue_class_analysis_only = 1;  % default: tissue-class-only mode
        end
        if isfield(params_from_main_code,'sub_space_analysis')
            params_struct_pipeline.sub_space_analysis = params_from_main_code.sub_space_analysis;
        else
            params_struct_pipeline.sub_space_analysis = 0;  % default: not used by set_brain_analysis_with_optAntsnLR
        end
        disp('FAST MODE ACTIVATED!');

        % Load from and save tables to latest YYMMDD_TissueReg folder
        set_brain_analysis_with_optAntsnLR(fullfile(tissue_reg_path, time_folder_names_analysis),...
                                           tissue_reg_path,...
                                           params_struct_pipeline);

%         Fast_DataAnalysis_perBrain({fullfile(path_output,path_names{4},time_folder_names(1:end-2));...
%                                     fullfile(path_output,path_names{5},time_folder_names(1:end-2));...
%                                     fullfile(path_output,path_names{6},time_folder_names(1:end-2))},...
%                                     fullfile(path_output,path_names{7}),...
%                                     params_struct_pipeline);
        return;
        AllVolumesInArray_OldData = dir(fullfile(pthout,secondary_paths{3},'*_allVolumesSavedInArray.mat')).name;
    
        if numel(AllVolumesInArray_OldData) > 1
            AllVolumesInArray_OldData = AllVolumesInArray_OldData(end);
        end
    
        params_struct_video.mask_data_mode4 = load(fullfile(tmp_path_output,secondary_paths{3},AllVolumesInArray_OldData),...
                                                  'BrainMask_lBubbleRemoved');
        Make_Video(fullfile(tmp_path_output,secondary_paths{3}),fullfile(path_output,secondary_paths{1}),...
                            params_struct_video);

        if clean_tmp_dir
            rm(tmp_path_output);
        end
    
    end
end