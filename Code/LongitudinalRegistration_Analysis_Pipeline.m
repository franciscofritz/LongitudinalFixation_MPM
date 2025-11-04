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
                  [date_run 'ThresholdMPM'];...
                  [date_run 'ManualRegistration'];...
                  [date_run 'LongReg'];...
                  [date_run 'AutoAlign'];...
                  [date_run 'TissueShrinkage'];...
                  [date_run 'TissueReg'];...
                  [date_run 'FiberReg'];...
                  [date_run 'GMsegReg'];...
                  [date_run 'Analysis']};
    
    secondary_paths = {[date_run 'VideosResults'];...
                       [date_run 'Copy_ICBM_Wmpm'];...
                       [date_run 'Copy_MASSP2021_Atlas'];...
                       [date_run 'optimizedAntsTemplate'];...
                       [date_run 'BubbleMasking']};
    
    %18.01.2021: VideoSetup here
    if ~exist(fullfile(path_output,secondary_paths{1}),'dir')
        mkdir(fullfile(path_output,secondary_paths{1}));
    end
    
    % read the transformation matrices for manual registration step and
    % time-points
    
    if ~exist(fullfile(brain_path,'timepoints_brain.mat'),"file")
        days_hh = datenum(time_folder_names,'yymmdd') - datenum(time_folder_names(1),'yymmdd');
    else
        load(fullfile(brain_path,'timepoints_brain.mat'));
    end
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
    % Step 1: Denoising
    if any(params_from_main_code.steps_to_execute == 0)
        [params_struct_pipeline, ~] = retrieve_params_pipeline(0,tmp_path_output,path_names,time_folder_names,[]);
        apply_denoising_in_niiFiles(path_time_folders,...
                                    fullfile(path_output,path_names{1},time_folder_names),...
                                    params_struct_pipeline);
    else
        disp("=== Denoising on the nii files pre-MPM calculation step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 1: create MPM maps
    if any(params_from_main_code.steps_to_execute == 1)
        [params_struct_pipeline, ~] = retrieve_params_pipeline(1,tmp_path_output,path_names,time_folder_names,[]);
        create_MPM(fullfile(path_output,path_names{1},time_folder_names),...
                   fullfile(path_output,path_names{2},time_folder_names),...
                   params_struct_pipeline);
        
%         Make_Video(fullfile(tmp_path_output,path_names{1},time_folder_names),...
%                    fullfile(path_output,secondary_paths{1}),params_struct_video);
    else
        disp("=== Estimate MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 1.5: Threshold the MPM maps
    if any(params_from_main_code.steps_to_execute == 1.5)
        if exist(fullfile(tmp_path_output,path_names{3}),'dir')
            disp('Folder with MPM data exists. Threshold to MPM maps and bias-field correction to A maps are being applied');
        elseif exist(fullfile(path_output,path_names{2}),'dir')
            disp('Temporal threshold folder does not exist but does the original MPMs...');
            mkdir(fullfile(tmp_path_output,path_names{2}));
            disp('Copying MPMs: unzipping/copying/removing uncompressed folders...');
            for indx_folder = 1:numel(time_folder_names)
                unzip(fullfile(path_output,path_names{2},time_folder_names{indx_folder},'Results.zip'),...
                        fullfile(path_output,path_names{2},time_folder_names{indx_folder}));
                copyfile (char(fullfile(path_output,path_names{2},time_folder_names{indx_folder},'Results','Lcpca*')),...
                          char(fullfile(tmp_path_output,path_names{3},time_folder_names{indx_folder})));
                rmdir(fullfile(path_output,path_names{2},time_folder_names{indx_folder},'Results'),'s');
            end
        else
            error('Folder with MPM data does not exist. Please run (MPM estimation - step 1) section below');
        end
    
        [params_struct_pipeline, ~] = retrieve_params_pipeline(1.5,tmp_path_output,path_names,time_folder_names,[]); 
        params_struct_pipeline.brain_name = params.Brain_Name;
        get_segments_and_AbiasCorrected(fullfile(tmp_path_output,path_names{3},time_folder_names),...
                                        fullfile(tmp_path_output,path_names{4},time_folder_names),...
                                                params_struct_pipeline);
        
    %    Make_Video(fullfile(tmp_path_output,secondary_paths{4},time_folder_names),...
    %               fullfile(path_output,secondary_paths{1}),params_struct_video);
    else
        disp("=== Threshold and bias-corrected (th_bf) MPM maps step skipped ===")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 2: depending on the final approach, either non-linear registration
    % in a 3-stage approach using antsRegistrationSyN or manual alignment
    % is performed - remove code that is commented at the end:   

    if any(params_from_main_code.steps_to_execute == 2)
        if exist(fullfile(tmp_path_output,path_names{4}),'dir')
            disp('Folder with thresholded and masked MPM data exists. Manual registration will be applied');
        elseif exist(fullfile(path_output,path_names{1}),'dir')
            disp('Non linear registration folder does not exist but does the temporal threshold folders...');
            mkdir(fullfile(tmp_path_output,path_names{4}));
            disp('Copying data...');
            for indx_folder = 1:numel(time_folder_names)
                copyfile (char(fullfile(path_output,path_names{1},time_folder_names{indx_folder},'*')),...
                          char(fullfile(tmp_path_output,path_names{4},time_folder_names{indx_folder})));
            end
        else
            error('Folder with MPM data does not exist. Please run (threshold estimation - step 1.5) section below');
        end

        % This data is used later for estimating tissue shrinkage using
        % Siawoosh's approach (v25(23.09))
        [params_struct_pipeline, ~] = retrieve_params_pipeline(2,tmp_path_output,path_names,time_folder_names,[]); 
        apply_transform(fullfile(tmp_path_output,path_names{4},time_folder_names),...
                        fullfile(tmp_path_output,path_names{5},time_folder_names),...
                        params_struct_pipeline);
    else
        disp("Non-linear ANTS registration (anLR) MPM maps step skipped.")
    end

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 3: transformation using optimized ANTS template
    if any(params_from_main_code.steps_to_execute == 2.5)
        if exist(fullfile(tmp_path_output,path_names{4}),'dir')
            disp('Folder with manual aligned data exist. Now running autoalign/autoreorient');
        else
            error('Folder with MPM data does not exist. Please run (manual registration - step 2) section below');
        end

        [params_struct_pipeline, ~] = retrieve_params_pipeline(2.5,tmp_path_output,path_names,time_folder_names,[]); 
        params_struct_pipeline.brain_name = params.Brain_Name;
        apply_transform_optAnts(fullfile(tmp_path_output,path_names{4},time_folder_names),...
                                fullfile(tmp_path_output,secondary_paths{4}),...
                                params_struct_pipeline);
    else
        disp("Segmentation of the anLR MPM maps step skipped.")
    end  

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 3: tissue shrinkage estimation
    if any(params_from_main_code.steps_to_execute == 3)
        if exist(fullfile(tmp_path_output,path_names{5}),'dir')
            disp('Folder with manual aligned data exist. Now running autoalign/autoreorient');
        else
            error('Folder with MPM data does not exist. Please run (manual registration - step 2) section below');
        end

        [params_struct_pipeline, ~] = retrieve_params_pipeline(3,tmp_path_output,path_names,time_folder_names,[]); 
        params_struct_pipeline.brain_name = params.Brain_Name;
%         set_autoalignment_prelongreg(fullfile(tmp_path_output,path_names{5},time_folder_names),...
%                                      fullfile(tmp_path_output,path_names{6},time_folder_names),...
%                                      params_struct_pipeline);
        set_longreg_nonInSitu(fullfile(tmp_path_output,path_names{6}),...
                              fullfile(path_output,path_names{7}),...
                              params_struct_pipeline);
    else
        disp("Segmentation of the anLR MPM maps step skipped.")
    end  
    
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 4: Registration of the fibres and GM segments to the 
    % longitudinal-registered brain. 
    
    if any(params_from_main_code.steps_to_execute == 4)
        if exist(fullfile(path_output,path_names{8}),'dir')
            disp('Folder with longitudinal-registered data exists. Fibre coregistration is applied now');
        else
            error('Folder with longitudinal-registered data does not exist. Please run step 3');
        end
        
        [params_struct_pipeline, ~] = retrieve_params_pipeline(4,tmp_path_output,path_names,time_folder_names,secondary_paths);    

        get_anLR_regions(fullfile(tmp_path_output,secondary_paths(2:3)),...
                         fullfile(path_output,path_names{8},time_folder_names{1},'tissue_classes'),params_struct_pipeline);

        %This parameter needs to be defined AFTER running the function.      
%         params_struct_video{1,1}.RefVol = spm_vol(cfg_getfile('FPList',fullfile(fileparts(tmp_path_output),path_names{6}),'^LongReg_meanMT.nii$'));
%         params_struct_video{1,2}.RefVol = spm_vol(cfg_getfile('FPList',fullfile(fileparts(tmp_path_output),path_names{6}),'^LongReg_meanMT.nii$'));
%                 
%         Make_Video(fullfile(path_output,path_names{7}),fullfile(path_output,secondary_paths{1}),...
%                    params_struct_video{1,1});
% 
%         Make_Video(fullfile(path_output,path_names{8}),fullfile(path_output,secondary_paths{1}),...
%                    params_struct_video{1,2});
    else
        disp("anLR for WM fibres and dGM regions step skipped.")
    end
    
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Step 5: Bubble artefacts selection and data summary for analysis

    if any(params_from_main_code.steps_to_execute == 5)
        if exist(fullfile(path_output,path_names{8}),'dir')
           disp('Folder with tissue classes exists. Bubble masking and analysis are starting now');
           analysis_timefolders = dir(fullfile(path_output,path_names{8}));
           analysis_timefolders(ismember({analysis_timefolders.name}','.') | ismember({analysis_timefolders.name}','..')) = [];
           [~, indx_time] = ismember({analysis_timefolders.name}',time_folder_names);
           time_folder_names = {analysis_timefolders.name}';
        else
           error('Any of the LongReg folders are missing. Please run from step 4 onwards');
        end
        disp('FAST MODE ACTIVATED!');

        [params_struct_pipeline, ~] = retrieve_params_pipeline(5,tmp_path_output,path_names,time_folder_names,secondary_paths);    
        
        params_struct_pipeline.tissue_class_analysis_only = params_from_main_code.tissue_class_analysis_only;
        params_struct_pipeline.rois_analysis_only = params_from_main_code.rois_analysis_only;
        params_struct_pipeline.sub_space_analysis = params_from_main_code.sub_space_analysis;
        params_struct_pipeline.time_tissue_indx = indx_time;
        
        set_brain_analysis_with_optAntsnLR(fullfile(path_output,path_names{8},time_folder_names),...
                                           fullfile(path_output,path_names{11}),...
                                           params_struct_pipeline);

%         Fast_DataAnalysis_perBrain({fullfile(path_output,path_names{4},time_folder_names(1:end-2));...
%                                     fullfile(path_output,path_names{5},time_folder_names(1:end-2));...
%                                     fullfile(path_output,path_names{6},time_folder_names(1:end-2))},...
%                                     fullfile(path_output,path_names{7}),...
%                                     params_struct_pipeline);
        return;
        AllVolumesInArray_OldData = dir(fullfile(pthout,secondary_paths{5},'*_allVolumesSavedInArray.mat')).name;
    
        if numel(AllVolumesInArray_OldData) > 1
            AllVolumesInArray_OldData = AllVolumesInArray_OldData(end);
        end
    
        params_struct_video.mask_data_mode4 = load(fullfile(tmp_path_output,secondary_paths{5},AllVolumesInArray_OldData),...
                                                  'BrainMask_lBubbleRemoved');
        Make_Video(fullfile(tmp_path_output,secondary_paths{5}),fullfile(path_output,secondary_paths{1}),...
                            params_struct_video);

        if clean_tmp_dir
            rm(tmp_path_output);
        end
    
    end
end