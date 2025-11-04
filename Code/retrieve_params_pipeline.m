function [params_struct_pipeline, params_struct_video] = retrieve_params_pipeline(step_number,pthout,path_names,MPMoutname,secondary_path_names)
% step_number = number of the step being executed.
% This code will retrieve the parameters needed to execute the specific
% step of the longitudinal coregistration of the ex vivo brains
% (params_struct_pipeline) and the parameters needed to create the
% corresponding video (params_struct_video)
spm_path = fullfile('/home/lagos/Documents/MATLAB/spm12/');
params_struct_pipeline = [];
params_struct_video = [];

path_code_jobfile = fullfile(pwd,'Code','JobFolder');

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

        params_struct_video.mode = 1;
        params_struct_video.loop = 1:5;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep1_MPMcalc';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^s.*'},numel(P_name),1);
        params_struct_video.is_segment = 0; % This bool is created to rename the videofile accordingly
    
    case 1.5 % Threshold MPMs and bias field removal for A
        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'get_AmapBiasCorrected_and_BrainMasked_job.m')};
        params_struct_pipeline.MPM_names = P_MPM;
        params_struct_pipeline.file_name = {all_timepoints.name}';

        params_struct_pipeline.Matrix_Transformation = fullfile(fileparts(pthout),'manual_transformation.mat');
        params_struct_pipeline.jobpath_transform = {fullfile(path_code_jobfile,'apply_transform_job.m')};
                      
        params_struct_video.mode = 1;
        params_struct_video.loop = 1:5;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep1p5_ThresholdMPMs';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^th'},numel(P_name),1);
        params_struct_video.is_segment = 0; % This bool is created to rename the videofile accordingly

    case 2 % ants registration of the MPM maps
        params_struct_pipeline.force_identity = 0;
        params_struct_pipeline.Matrix_Transformation = fullfile(fileparts(pthout),'manual_transformation.mat');
        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'apply_transform_job.m')};
        params_struct_pipeline.copydata = 0;
        params_struct_pipeline.copydata_destination = fullfile(pthout,path_names{5},MPMoutname);
        params_struct_pipeline.MPM_names = P_MPM;
        params_struct_pipeline.file_name = P_name;
        params_struct_pipeline.folder_ants_template = fullfile(pthout,'250515_antsTemplate');
        params_struct_pipeline.folder_masking_preAnts = fullfile(pthout,'250515_MaskingForANTsTemplate');
        %Manual registration is the only step in which data will not be
        %removed. This is because from this point on the header will be
        %modified in the following steps and it is necessary to have a
        %back-up in case things go wrong.

        %18.01.2021: VideoSetup here
        params_struct_video.mode = 1;
        params_struct_video.loop = 1:4;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep2_ManualReg';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^trth.*'},numel(P_name),1);
        params_struct_video.is_segment = 0; % This bool is created to rename the videofile accordingly

    case 2.5 % ants registration of the MPM maps
        params_struct_pipeline.jobpath_segmentation = {fullfile(path_code_jobfile,'get_segmentation_from_anLRTemplate_job.m')};
        params_struct_pipeline.output_folder = path_names{8};

        %18.01.2021: VideoSetup here
        params_struct_video.mode = 1;
        params_struct_video.loop = 1:4;
        params_struct_video.name_loop = P_MPM;
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = 'ResultStep2_ManualReg';
        params_struct_video.clim = clim_for_videos;
        params_struct_video.prefix_vol = repmat({'^trth.*'},numel(P_name),1);
        params_struct_video.is_segment = 0; % This bool is created to rename the videofile accordingly

    case 3 % Segmentation and after longitudinal coregistration 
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
    
    case 4 % Coregistration of the WM fibres and dGM regions into the longitudinal-coregistered brains
        % Templeates from Atlases must be copied.
        disp('*****Copying WM fibre atlas from Code/Atlases into Brain folder*****');
        if ~exist(fullfile(pthout,secondary_path_names{2}),'dir')
            mkdir(fullfile(pthout,secondary_path_names{2}));
        else
            disp('*****Copy of the WM fibre atlas already exists, therefore it is being cleaned up*****');
            rmdir(fullfile(pthout,secondary_path_names{2}),'s');
            mkdir(fullfile(pthout,secondary_path_names{2}));
        end
        copyfile(fullfile(fileparts(path_code_jobfile),'Atlases','ICBM_Wmpm','JHU1mm','JHU-*.nii'),...
                 fullfile(pthout,secondary_path_names{2}));
        copyfile(fullfile(fileparts(path_code_jobfile),'Atlases','ICBM_Wmpm','ALL_JHU_DTI_based_white_matter_atlases','JHU-ICBM-T2-1mm.nii'),...
                 fullfile(pthout,secondary_path_names{2}));

        disp('*****Copying dGM atlas from Code/Atlases into Brain folder*****');
        if ~exist(fullfile(pthout,secondary_path_names{3}),'dir')
            mkdir(fullfile(pthout,secondary_path_names{3}));
        else
            disp('*****Copy of the dGM atlas already exists, therefore it is being cleaned up*****');
            rmdir(fullfile(pthout,secondary_path_names{3}),'s');
            mkdir(fullfile(pthout,secondary_path_names{3}));
        end
    
        copyfile(fullfile(fileparts(path_code_jobfile),'Atlases','MASSP2021_Atlas','massp2021*.nii'),...
                 fullfile(pthout,secondary_path_names{3}));
        copyfile(fullfile(spm_path,'canonical','avg305T1.nii'),...
                 fullfile(pthout,secondary_path_names{3}));

        params_struct_pipeline.jobpath = {fullfile(path_code_jobfile,'get_anLR_regions_job.m')};
        params_struct_pipeline.deformation_folder = fullfile(fileparts(pthout),path_names{4});
        params_struct_pipeline.file_name = P_name;
        
        params_struct_video{1,1}.mode = 3;
        params_struct_video{1,1}.loop = 1:6;
        params_struct_video{1,1}.name_loop = '_fibre';
        params_struct_video{1,1}.file_name = {'cc';'cing';'slf';'sfof';'ptr';'uf'};
        params_struct_video{1,1}.step_file_name = 'ResultStep6_LongMaskFibres';
        params_struct_video{1,1}.clim = clim_for_videos;
        params_struct_video{1,1}.prefix_vol = '^normLongReg_.*';
        params_struct_video{1,1}.isfibres = 1;
        params_struct_video{1,1}.is_segment = 1; % This bool is created to rename the videofile accordingly

        params_struct_video{1,2}.mode = 3;
        params_struct_video{1,2}.name_loop = '_GMsegments';
        params_struct_video{1,2}.file_name = {'avg-gpe_merged',...
                                              'avg-gpi_merged',...
                                              'avg-rn_merged',...
                                              'avg-sn_merged',...
                                              'avg-stn_merged',...
                                              'avg-amg_merged',...
                                              'avg-cl_merged',...
                                              'avg-ic_merged',...
                                              'avg-pag_merged',...
                                              'avg-ppn_merged'};
        params_struct_video{1,2}.loop = 1:numel(params_struct_video{1,2}.file_name);
        params_struct_video{1,2}.step_file_name = 'ResultStep6_LongMaskGMSegments';
        params_struct_video{1,2}.clim = clim_for_videos;
        params_struct_video{1,2}.prefix_vol = '^normLongReg_massp2021.*'; 
        params_struct_video{1,2}.isfibres = 1;
        params_struct_video{1,2}.is_segment = 1; 

    case 5
        Previous_table = dir(fullfile(fileparts(pthout),path_names{10},'*_TableSummary*.mat'));
        params_struct_pipeline.isTSavailable = 0;
        params_struct_pipeline.isWMavailable = 0;
        params_struct_pipeline.isdGMavailable = 0;

        if contains({Previous_table.name},'wTS')
            disp('Table summary for tissue class exists. It will be loaded');
            TStable_file = dir(fullfile(fileparts(pthout),path_names{10},'*_TableSummaryMPMs_wTS*.mat'));
            params_struct_pipeline.TStable = fullfile(TStable_file(end).folder,TStable_file(end).name);
            params_struct_pipeline.isTSavailable = 1;
        end

        if contains({Previous_table.name},'wWMfibres')
            disp('Table summary for white fibres exists. It will be loaded');
            WMtable_file = dir(fullfile(fileparts(pthout),path_names{10},'*_TableSummaryMPMs_wWMfibres*.mat'));
            params_struct_pipeline.WMtable = fullfile(WMtable_file(end).folder,WMtable_file(end).name);
            params_struct_pipeline.isWMavailable = 1;
        end

        if contains({Previous_table.name},'wdGMregions')
            disp('Table summary for deep grey matter regions exists. It will be loaded');
            dGMtable_file = dir(fullfile(fileparts(pthout),path_names{10},'*_TableSummaryMPMs_wdGMregions*.mat'));
            params_struct_pipeline.dGMtable = fullfile(dGMtable_file(end).folder,dGMtable_file(end).name);
            params_struct_pipeline.isdGMavailable = 1;
        end

        params_struct_pipeline.folder_names = P_name';
        params_struct_pipeline.days = load(fullfile(fileparts(pthout),'timepoints_brain.mat'),"days_hh");
        params_struct_pipeline.tmp_path_bubbles = fullfile(pthout,secondary_path_names{5});
        [~, f] = fileparts(fileparts(pthout)); % Retrieve brain name for table's filename.
        params_struct_pipeline.brain_name = f;
        params_struct_pipeline.FixativeName = load(fullfile(fileparts(pthout),"TissueFixativeNames.mat"),"TissueFixative");
        params_struct_pipeline.MPM_names = P_MPM;
        params_struct_pipeline.segments_for_shrinkage_estimation = fullfile(pthout,path_names{6},P_name','AutoReorient');
        %params_struct_pipeline.wrap_folder = fullfile(fileparts(pthout),path_names{3},P_name');
        %params_struct_pipeline.subject_space_folder = fullfile(pthout,secondary_path_names{4},P_name');
        %params_struct_pipeline.custom_brain_mask = fullfile(fileparts(pthout),['Dilated_' f '_HH_Mask.nii']);

        params_struct_video.mode = 4;
        params_struct_video.loop = 1;
        params_struct_video.name_loop = {'_R2s_OLS'};
        params_struct_video.file_name = P_name;
        params_struct_video.step_file_name = [datestr(today,'yymmdd') '_ResultStep7_BubbledMasked_data'];
        params_struct_video.clim = {[0,100],[0,100]};
        params_struct_video.prefix_vol = {'^rtrth.*'; repmat({'^aLR.*'},numel(P_name)-1,1)};
end
end
