function [params_struct_pipeline, params_struct_video] = retrieve_params_pipeline(step_number,pthout,path_names,MPMoutname,secondary_path_names)
% step_number = number of the step being executed.
% This code will retrieve the parameters needed to execute the specific
% step of the longitudinal coregistration of the ex vivo brains
% (params_struct_pipeline) and the parameters needed to create the
% corresponding video (params_struct_video)
%
% Uses paths_config() to get all paths dynamically

% Get all paths from configuration
paths = paths_config();

spm_path = paths.spm_path;
params_struct_pipeline = [];
params_struct_video = [];

path_code_jobfile = paths.job_folder;

% Some setups for video creation
clim_for_videos = {[0,4];[0,5];[0,40];[0,20000];[0,20]};
% filenames per time-point
P_name = cellstr(MPMoutname);
all_timepoints = dir(fullfile(fileparts(pthout),'Nii_MPM'));
all_timepoints(ismember({all_timepoints.name}','.') | ismember({all_timepoints.name}','..')) = [];

% MPM parameter name
P_MPM = {'_MTsat';  % magnetisaiton transfer saturation map in % 
         '_R1';  % longitudinal relaxation rate in 1/s
         '_R2s_OLS'; % apparent transverse relaxation rate in 1/s
         '_A';  % uncalibrated uncorrected proton density map in a.u.
         'ReEstimated_R2s_errorESTATICS'}; % error map for R2* maps

switch step_number
    case 0 % Nii denoising
        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'apply_denoising_in_niiFiles_job.m')};

    case 1 % MPM parameter maps estimation
        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'create_MPM_job.m')};
        params_struct_pipeline.copydata = 1;
        params_struct_pipeline.ReEstimateR2sError = 1; %Given the new hMRI toolbox version, this parameter must be recalculated from scratch.
        params_struct_pipeline.copydata_destination = fullfile(pthout,path_names{3},MPMoutname);
        params_struct_pipeline.originalNiiFolder = fullfile(fileparts(pthout),'Nii_MPM',MPMoutname);
        % Store paths for job files
        params_struct_pipeline.paths = paths;

        params_struct_video.mode = 1;
        params_struct_video.loop = 1:5;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep1_MPMcalc';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^s.*'},numel(P_name),1);
        params_struct_video.is_segment = 0; % This bool is created to rename the videofile accordingly
    
    case 2 % Apply rigid transformations to all MPM maps
        % Use brain config for transformation matrices (config file MUST exist)
        brain_path = fileparts(pthout);
        brain_config = load_brain_config(brain_path);
        if brain_config.has_transformations
            params_struct_pipeline.Matrix_Transformation = brain_config.transformation_matrices;
        else
            % Fallback to file path if no transformations in config
            params_struct_pipeline.Matrix_Transformation = fullfile(brain_path,'manual_transformation.mat');
        end
        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'apply_transform_job.m')};
        params_struct_pipeline.force_identity = false;  % Can be overridden if needed
    
    case 3 % Threshold MPMs and bias field removal for A
        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'get_AmapBiasCorrected_and_BrainMasked_job.m')};
        params_struct_pipeline.MPM_names = P_MPM;
        params_struct_pipeline.file_name = {all_timepoints.name}';
        
        % Note: Transformations are now applied in step 2, so no transformation logic needed here
        
        % Synthseg options for brain masking (with sensible defaults)
        params_struct_pipeline.synthseg_options = struct();
        params_struct_pipeline.synthseg_options.synthseg_cmd = 'mri_synthseg';  % Default, can be overridden
        params_struct_pipeline.synthseg_options.exclude_csf = true;
        params_struct_pipeline.synthseg_options.num_threads = 8;
        params_struct_pipeline.synthseg_options.use_robust = true;
        params_struct_pipeline.synthseg_options.use_ct_mode = false;
        params_struct_pipeline.synthseg_options.verbose = false;  % Set to true for detailed output
        params_struct_pipeline.synthseg_options.additional_flags = '';
        
        % Auto-detect ex vivo from brain_config (will be done in run_synthseg_for_brain_mask)
        % Gap filling options for ex vivo data
        params_struct_pipeline.synthseg_options.fill_cerebellum_gaps = true;
        params_struct_pipeline.synthseg_options.dilation_radius = 4;
        params_struct_pipeline.synthseg_options.intensity_range_expansion = 0.2;
                      
        params_struct_video.mode = 1;
        params_struct_video.loop = 1:5;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep3_ThresholdMPMs';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^th'},numel(P_name),1);
        params_struct_video.is_segment = 0; % This bool is created to rename the videofile accordingly

    case 4 % ANTs template creation and registration (Step 4; Manual registration merged and removed)
        % Input: ThresholdMPM (path_names{4}). Output: TissueReg (path_names{9}).
        % apply_transform_optAnts; modelbuild/dbm from CoBrALab run externally.
        params_struct_pipeline.synthseg_tissue_basename = false;  % true: use cleaned MTsat filename as basename for c1-c5
        params_struct_pipeline.force_insitu_registration = false;  % true: re-run mri_synthseg + antsRegistrationSyN even if output exists
        params_struct_pipeline.jobpath_segmentation = {fullfile(path_code_jobfile,'get_segmentation_from_anLRTemplate_job.m')};
        params_struct_pipeline.output_folder = path_names{9};

        params_struct_video.mode = 1;
        params_struct_video.loop = 1:4;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep4_ANTsTemplate';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^trth.*'},numel(P_name),1);
        params_struct_video.is_segment = 0;

    case 5 % Segmentation and longitudinal coregistration (SPM) 
        params_struct_pipeline.autoalign_job = {fullfile(path_code_jobfile,'batch_autoaligne_job.m')};
        params_struct_pipeline.segmentation_job = {fullfile(path_code_jobfile,'batch_seg_job.m')};
        params_struct_pipeline.resampling_job = {fullfile(path_code_jobfile,'batch_resample_job.m')};
        params_struct_pipeline.timepoint_name = P_name;    

        params_struct_pipeline.batch_serial_longreg_job = {fullfile(path_code_jobfile,'batch_serial_longreg_frank_job.m')};
        params_struct_pipeline.inverse_deformation_job = {fullfile(path_code_jobfile,'batch_invdef_job.m')};
        params_struct_pipeline.write_deformation_job = {fullfile(path_code_jobfile,'batch_write_def_job.m')};
        params_struct_pipeline.composite_deformation_job = {fullfile(path_code_jobfile,'apply_composite_deformation_spm_job.m')};
        params_struct_pipeline.combine_deformations_job = {fullfile(path_code_jobfile,'batch_comb_exvivo2insitu_def_job.m')};

        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'get_TPM_after_nLR_job.m')};
%         params_struct_pipeline.copydata = 1;
%         params_struct_pipeline.copydata_destination = fullfile(fileparts(pthout),path_names{4});
%         params_struct_pipeline.MPM_names = P_MPM;
%         params_struct_pipeline.folder_wMask = fullfile(pthout,secondary_path_names{4},MPMoutname{1});
%         
%         params_struct_video.mode = 3;
%         params_struct_video.loop = [1:4,7];
%         params_struct_video.name_loop = ' c';
%         params_struct_video.step_file_name = 'ResultStep6_LongMaskMTSegments';
%         params_struct_video.clim = clim_for_videos;
%         params_struct_video.prefix_vol = '^c.*';
%         params_struct_video.is_segment = 1; % This bool is created to rename the videofile accordingly
%         params_struct_video.isfibres = 0;
    
    case 6 % Analysis and data summary (Step 6; was Step 7 before merging Step 4 into Step 5)
        % Use brain_config.mat for all metadata. Find latest YYMMDD_TissueReg
        % (e.g. 260108, then 250515) and load analysis files from there.
        brain_path = fileparts(pthout);
        brain_config = load_brain_config(brain_path);

        % Pick latest TissueReg folder by YYMMDD
        [tissue_reg_folder, tissue_reg_yyymmdd] = get_latest_tissue_reg_folder(brain_path);
        if isempty(tissue_reg_folder)
            error('Step 6: No *_TissueReg folder found in %s. Run step 4 first.', brain_path);
        end
        tissue_reg_path = fullfile(brain_path, tissue_reg_folder);
        fprintf('Step 6: Using TissueReg folder %s\n', tissue_reg_folder);

        % Create YYMMDD_Analysis folder with same date as TissueReg
        analysis_folder_name = [tissue_reg_yyymmdd '_Analysis'];
        analysis_folder_path = fullfile(brain_path, analysis_folder_name);
        if ~exist(analysis_folder_path, 'dir')
            mkdir(analysis_folder_path);
            fprintf('Step 6: Created Analysis folder %s\n', analysis_folder_name);
        end
        params_struct_pipeline.analysis_folder = analysis_folder_path;
        params_struct_pipeline.tissue_reg_path = tissue_reg_path;
        params_struct_pipeline.tissue_reg_folder = tissue_reg_folder;

        Previous_table = dir(fullfile(tissue_reg_path,'*_TableSummary*.mat'));
        params_struct_pipeline.isTSavailable = 0;

        if ~isempty(Previous_table) && any(contains({Previous_table.name},'wTS'))
            disp('Table summary for tissue class exists. It will be loaded');
            TStable_file = dir(fullfile(tissue_reg_path,'*_TableSummaryMPMs_wTS*.mat'));
            if ~isempty(TStable_file)
                params_struct_pipeline.TStable = fullfile(TStable_file(end).folder,TStable_file(end).name);
                params_struct_pipeline.isTSavailable = 1;
            end
        end

        params_struct_pipeline.folder_names = P_name';

        % Extend brain config with analysis folder info (uses latest TissueReg)
        brain_config = extend_brain_config_for_analysis(brain_path, tissue_reg_folder);
        
        % Create compatible structure for days
        params_struct_pipeline.days = struct('days_hh', brain_config.days_hh);
        
        % Create compatible structure for fixative
        if iscell(brain_config.fixative)
            params_struct_pipeline.FixativeName = struct('TissueFixative', {brain_config.fixative});
        else
            params_struct_pipeline.FixativeName = struct('TissueFixative', brain_config.fixative);
        end
        
        % Pass brain_config to analysis function for table creation
        params_struct_pipeline.brain_config = brain_config;
        
        params_struct_pipeline.tmp_path_bubbles = fullfile(pthout,secondary_path_names{3});
        [~, f] = fileparts(fileparts(pthout)); % Retrieve brain name for table's filename.
        params_struct_pipeline.brain_name = f;
        params_struct_pipeline.MPM_names = P_MPM;
        params_struct_pipeline.segments_for_shrinkage_estimation = fullfile(pthout,path_names{6},P_name','AutoReorient');
        %params_struct_pipeline.wrap_folder = fullfile(fileparts(pthout),path_names{3},P_name');
        %params_struct_pipeline.subject_space_folder = fullfile(pthout,secondary_path_names{4},P_name');
        %params_struct_pipeline.custom_brain_mask = fullfile(fileparts(pthout),['Dilated_' f '_HH_Mask.nii']);

        params_struct_video.mode = 4;
        params_struct_video.loop = 1;
        params_struct_video.name_loop = {'_R2s_OLS'};
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = [datestr(today,'yymmdd') '_ResultStep6_BubbledMasked_data'];
        params_struct_video.clim = {[0,100],[0,100]};
        params_struct_video.prefix_vol = {'^rtrth.*'; repmat({'^aLR.*'},numel(P_name)-1,1)};
end
end
