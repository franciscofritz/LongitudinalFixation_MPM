function [step_options, video_options] = build_preprocessing_step_options(step_number,pthout,step_folder_names,MPMoutname,secondary_path_names)
% step_number = number of the step being executed.
% This code will retrieve the parameters needed to execute the specific
% step of the longitudinal coregistration of the ex vivo brains
% (step_options) and the parameters needed to create the
% corresponding video (video_options)
%
% Uses paths_config() to get all paths dynamically

% Get all paths from configuration
paths = paths_config();

spm_path = paths.spm_path;
step_options = [];
video_options = [];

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
        step_options.jobpath = {fullfile(path_code_jobfile,'apply_denoising_in_niiFiles_job.m')};

    case 1 % MPM parameter maps estimation
        step_options.jobpath = {fullfile(path_code_jobfile,'create_MPM_job.m')};
        step_options.copydata = 1;
        step_options.ReEstimateR2sError = 1; %Given the new hMRI toolbox version, this parameter must be recalculated from scratch.
        step_options.copydata_destination = fullfile(pthout,step_folder_names{3},MPMoutname);
        step_options.originalNiiFolder = fullfile(fileparts(pthout),'Nii_MPM',MPMoutname);
        % Store paths for job files
        step_options.paths = paths;

        video_options.mode = 1;
        video_options.loop = 1:5;
        video_options.name_loop = P_MPM;
        video_options.file_name = P_name;
        video_options.step_file_name = 'ResultStep1_MPMcalc';
        video_options.clim = clim_for_videos;
        video_options.prefix_vol = repmat({'^s.*'},numel(P_name),1);
        video_options.is_segment = 0; % This bool is created to rename the videofile accordingly
    
    case 2 % Apply rigid transformations to all MPM maps
        % Use brain config for transformation matrices (config file MUST exist)
        brain_path = fileparts(pthout);
        brain_config = load_brain_config(brain_path);
        if brain_config.has_transformations
            step_options.Matrix_Transformation = brain_config.transformation_matrices;
        else
            % Fallback to file path if no transformations in config
            step_options.Matrix_Transformation = fullfile(brain_path,'manual_transformation.mat');
        end
        step_options.jobpath = {fullfile(path_code_jobfile,'apply_transform_job.m')};
        step_options.force_identity = false;  % Can be overridden if needed
    
    case 3 % Threshold MPMs and bias field removal for A
        step_options.jobpath = {fullfile(path_code_jobfile,'get_AmapBiasCorrected_and_BrainMasked_job.m')};
        step_options.MPM_names = P_MPM;
        step_options.file_name = {all_timepoints.name}';
        
        % Note: Transformations are now applied in step 2, so no transformation logic needed here
        
        % Synthseg options for brain masking (with sensible defaults)
        step_options.synthseg_options = struct();
        step_options.synthseg_options.synthseg_cmd = 'mri_synthseg';  % Default, can be overridden
        step_options.synthseg_options.exclude_csf = true;
        step_options.synthseg_options.num_threads = 8;
        step_options.synthseg_options.use_robust = true;
        step_options.synthseg_options.use_ct_mode = false;
        step_options.synthseg_options.verbose = false;  % Set to true for detailed output
        step_options.synthseg_options.additional_flags = '';
        
        % Auto-detect ex vivo from brain_config (will be done in run_synthseg_for_brain_mask)
        % Gap filling options for ex vivo data
        step_options.synthseg_options.fill_cerebellum_gaps = true;
        step_options.synthseg_options.dilation_radius = 4;
        step_options.synthseg_options.intensity_range_expansion = 0.2;
                      
        video_options.mode = 1;
        video_options.loop = 1:5;
        video_options.name_loop = P_MPM;
        video_options.file_name = P_name;
        video_options.step_file_name = 'ResultStep3_ThresholdMPMs';
        video_options.clim = clim_for_videos;
        video_options.prefix_vol = repmat({'^th'},numel(P_name),1);
        video_options.is_segment = 0; % This bool is created to rename the videofile accordingly

    case 4 % ANTs template creation and registration (Step 4; Manual registration merged and removed)
        % Input: ThresholdMPM (step_folder_names{4}). Output: TissueReg (step_folder_names{9}).
        % prepare_or_apply_ants_template_registration; modelbuild/dbm from CoBrALab run externally.
        step_options.synthseg_tissue_basename = false;  % true: use cleaned MTsat filename as basename for c1-c5
        step_options.force_insitu_registration = false;  % true: re-run mri_synthseg + antsRegistrationSyN even if output exists
        step_options.jobpath_segmentation = {fullfile(path_code_jobfile,'get_segmentation_from_anLRTemplate_job.m')};
        step_options.output_folder = step_folder_names{9};

        video_options.mode = 1;
        video_options.loop = 1:4;
        video_options.name_loop = P_MPM;
        video_options.file_name = P_name;
        video_options.step_file_name = 'ResultStep4_ANTsTemplate';
        video_options.clim = clim_for_videos;
        video_options.prefix_vol = repmat({'^trth.*'},numel(P_name),1);
        video_options.is_segment = 0;

    case 5 % Segmentation and longitudinal coregistration (SPM) 
        step_options.autoalign_job = {fullfile(path_code_jobfile,'batch_autoaligne_job.m')};
        step_options.segmentation_job = {fullfile(path_code_jobfile,'batch_seg_job.m')};
        step_options.resampling_job = {fullfile(path_code_jobfile,'batch_resample_job.m')};
        step_options.timepoint_name = P_name;    

        step_options.batch_serial_longreg_job = {fullfile(path_code_jobfile,'batch_serial_longreg_frank_job.m')};
        step_options.inverse_deformation_job = {fullfile(path_code_jobfile,'batch_invdef_job.m')};
        step_options.write_deformation_job = {fullfile(path_code_jobfile,'batch_write_def_job.m')};
        step_options.composite_deformation_job = {fullfile(path_code_jobfile,'apply_composite_deformation_spm_job.m')};
        step_options.combine_deformations_job = {fullfile(path_code_jobfile,'batch_comb_exvivo2insitu_def_job.m')};

        step_options.jobpath = {fullfile(path_code_jobfile,'get_TPM_after_nLR_job.m')};
%         step_options.copydata = 1;
%         step_options.copydata_destination = fullfile(fileparts(pthout),step_folder_names{4});
%         step_options.MPM_names = P_MPM;
%         step_options.folder_wMask = fullfile(pthout,secondary_path_names{4},MPMoutname{1});
%         
%         video_options.mode = 3;
%         video_options.loop = [1:4,7];
%         video_options.name_loop = ' c';
%         video_options.step_file_name = 'ResultStep6_LongMaskMTSegments';
%         video_options.clim = clim_for_videos;
%         video_options.prefix_vol = '^c.*';
%         video_options.is_segment = 1; % This bool is created to rename the videofile accordingly
%         video_options.isfibres = 0;
    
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
        step_options.analysis_folder = analysis_folder_path;
        step_options.tissue_reg_path = tissue_reg_path;
        step_options.tissue_reg_folder = tissue_reg_folder;

        Previous_table = dir(fullfile(tissue_reg_path,'*_TableSummary*.mat'));
        step_options.isTSavailable = 0;

        if ~isempty(Previous_table) && any(contains({Previous_table.name},'wTS'))
            disp('Table summary for tissue class exists. It will be loaded');
            TStable_file = dir(fullfile(tissue_reg_path,'*_TableSummaryMPMs_wTS*.mat'));
            if ~isempty(TStable_file)
                step_options.TStable = fullfile(TStable_file(end).folder,TStable_file(end).name);
                step_options.isTSavailable = 1;
            end
        end

        step_options.folder_names = P_name';

        % Extend brain config with analysis folder info (uses latest TissueReg)
        brain_config = extend_brain_config_for_analysis(brain_path, tissue_reg_folder);
        
        % Create compatible structure for days
        step_options.days = struct('days_hh', brain_config.days_hh);
        
        % Create compatible structure for fixative
        if iscell(brain_config.fixative)
            step_options.FixativeName = struct('TissueFixative', {brain_config.fixative});
        else
            step_options.FixativeName = struct('TissueFixative', brain_config.fixative);
        end
        
        % Pass brain_config to analysis function for table creation
        step_options.brain_config = brain_config;
        
        step_options.tmp_path_bubbles = fullfile(pthout,secondary_path_names{3});
        [~, f] = fileparts(fileparts(pthout)); % Retrieve brain name for table's filename.
        step_options.brain_name = f;
        step_options.MPM_names = P_MPM;
        step_options.segments_for_shrinkage_estimation = fullfile(pthout,step_folder_names{6},P_name','AutoReorient');
        %step_options.wrap_folder = fullfile(fileparts(pthout),step_folder_names{3},P_name');
        %step_options.subject_space_folder = fullfile(pthout,secondary_path_names{4},P_name');
        %step_options.custom_brain_mask = fullfile(fileparts(pthout),['Dilated_' f '_HH_Mask.nii']);

        video_options.mode = 4;
        video_options.loop = 1;
        video_options.name_loop = {'_R2s_OLS'};
        video_options.file_name = P_name;
        video_options.step_file_name = [datestr(today,'yymmdd') '_ResultStep6_BubbledMasked_data'];
        video_options.clim = {[0,100],[0,100]};
        video_options.prefix_vol = {'^rtrth.*'; repmat({'^aLR.*'},numel(P_name)-1,1)};
end
end
