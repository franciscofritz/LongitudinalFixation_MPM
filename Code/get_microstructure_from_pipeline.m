function get_microstructure_from_pipeline(DataStruct,params)
%Input:
% DataStruct: It is the output of the function
% Figures_for_Paper_TissueClasses.
%Output:
% Not defined yet, but expected a table with mean/sd values, maps and
% figures for paper.

Matrix_Coefficients_Dry = [1.066 0.000223; 38.6 0.0526]; 
Matrix_Coefficients_Wet = [1.8 0.001115; 38.6 0.2612]; 
Offset_Coefficients = [1.132; 45.9];

WeightR2s = [0.041, -0.038, 0.177;... %First row is for in vivo to in situ change
             -0.158, -0.239, -0.129]; %Second row is for PFA to PBS change
WeightR1 = [-0.023, -0.059, 0.052;...
            0.209, 0.256, 0.111];

%RMSE range to be used as bias factor for all tissue classes
params.RMSE_Bias = median(DataStruct.RMSE_FittedModels(1:2,:,:),3); %median bias

% Loading functions and variables to be considered in this calculation
invivo_path = params.invivo_path{1};
load(fullfile(invivo_path,"InVivoVolumes_loaded.mat"));
load(fullfile(invivo_path,"Mean_Sd_CohortInVivo_Table.mat"));
        
%-FJv23(21.12): Due to some segmentation problems, we are swapping
%the brainstem from cGM to WM mask maps. For that, we are using a
%small mask for this job.
MaskCorrection = niftiread(fullfile(invivo_path,'Segmentation/MaskCorrection_SpinalCord_WM.nii'));
BrainStem = cGM_InVivo .* double(MaskCorrection);
cGM_InVivo = cGM_InVivo - BrainStem;
WM_InVivo = WM_InVivo + BrainStem;

% Thresholding TPMs here already
cGM_InVivo_Thr = (cGM_InVivo > params.threshold_tissue);
WM_InVivo_Thr = (WM_InVivo > params.threshold_tissue);
dGM_InVivo_Thr = (dGM_InVivo > params.threshold_tissue);
Brain_Mask = (cGM_InVivo + WM_InVivo + dGM_InVivo) > params.threshold_tissue;

if isfield(params,'dGM_list')
    if ~exist(fullfile(invivo_path,"dGM_Segments_resliced","dGMSegments_VolumesLoaded.mat"),'file')
        for vol_indx = 1:numel(params.dGM_list)
            VolDir = dir(fullfile(invivo_path,"dGM_Segments_resliced",['r*' params.dGM_list{vol_indx} '*merged.nii']));
            dGM_Segments_Volumes(:,:,:,vol_indx) = niftiread(fullfile(VolDir.folder,VolDir.name));
        end
        save(fullfile(invivo_path,"dGM_Segments_resliced","dGMSegments_VolumesLoaded.mat"),'dGM_Segments_Volumes','-v7.3');
    else
        load(fullfile(invivo_path,"dGM_Segments_resliced","dGMSegments_VolumesLoaded.mat"));
    end

    %Masking already here:
    dGM_Segments_Volumes = (dGM_Segments_Volumes > params.threshold_tissue) .* dGM_InVivo_Thr;
end

if isfield(params,'fibres_list')
    if ~exist(fullfile(invivo_path,"WM_Fibres_resliced","WMFibres_VolumesLoaded.mat"),'file')
        for vol_indx = 1:numel(params.fibres_list)
            VolDir = dir(fullfile(invivo_path,"WM_Fibres_resliced",['rJHU*' params.fibres_list{vol_indx} '.nii']));
            WM_Fibres_Volumes(:,:,:,vol_indx) = niftiread(fullfile(VolDir.folder,VolDir.name));
        end
        save(fullfile(invivo_path,"WM_Fibres_resliced","WMFibres_VolumesLoaded.mat"),'WM_Fibres_Volumes','-v7.3');
    else
        load(fullfile(invivo_path,"WM_Fibres_resliced","WMFibres_VolumesLoaded.mat"));
    end

    WM_Fibres_Volumes = logical(WM_Fibres_Volumes) .* WM_InVivo_Thr; 
end

mR1_3T = CohortInVivo_Table.Mean_Region(CohortInVivo_Table.Threshold == params.threshold_tissue & CohortInVivo_Table.("MPM-Contrast") == "R_1" & CohortInVivo_Table.("Tissue Class") ~= "CSF");
mR2s_3T = CohortInVivo_Table.Mean_Region(CohortInVivo_Table.Threshold == params.threshold_tissue & CohortInVivo_Table.("MPM-Contrast") == "R_2*" & CohortInVivo_Table.("Tissue Class") ~= "CSF");

sdR1_3T = CohortInVivo_Table.Sd_mean_region(CohortInVivo_Table.Threshold == params.threshold_tissue & CohortInVivo_Table.("MPM-Contrast") == "R_1" & CohortInVivo_Table.("Tissue Class") ~= "CSF");
sdR2s_3T = CohortInVivo_Table.Sd_mean_region(CohortInVivo_Table.Threshold == params.threshold_tissue & CohortInVivo_Table.("MPM-Contrast") == "R_2*" & CohortInVivo_Table.("Tissue Class") ~= "CSF");

load(fullfile(params.invivo_path{2},"Table_InVivo7T_Reference.mat"));

mR1_3T_cal = mR1_3T;
mR2s_3T_cal = mR2s_3T;
mR1_7T_cal = InVivo_7T_Table.Mean_Region(InVivo_7T_Table.Threshold == params.threshold_tissue & InVivo_7T_Table.("MPM-Contrast") == "R_1");
mR2s_7T_cal = InVivo_7T_Table.Mean_Region(InVivo_7T_Table.Threshold == params.threshold_tissue & InVivo_7T_Table.("MPM-Contrast") == "R_2*");

sdR1_7T = InVivo_7T_Table.Std_Region(InVivo_7T_Table.Threshold == params.threshold_tissue & InVivo_7T_Table.("MPM-Contrast") == "R_1");
sdR2s_7T = InVivo_7T_Table.Std_Region(InVivo_7T_Table.Threshold == params.threshold_tissue & InVivo_7T_Table.("MPM-Contrast") == "R_2*");

% Index function: 1 for dGM, 2 for cGM and 3 for WM in the 3T values and 1
% is cGM, 2 is WM and 3 is dGM for 7T values. Therefore, the latter are
% reordered in [3,1,2] indexes. So, tissue == 1 is dGM, tissue == 2 is cGM
% and tissue == 3 is WM.
R1_interfield_ratios = mR1_7T_cal([3,1,2])./mR1_3T_cal;
R1_interfield_ratios_sd = R1_interfield_ratios.*sqrt((sdR1_7T([3,1,2])./mR1_7T_cal([3,1,2])).^2 + (sdR1_3T./mR1_3T_cal).^2);

R2s_interfield_ratios = mR2s_7T_cal([3,1,2])./mR2s_3T_cal;
R2s_interfield_ratios_sd = R2s_interfield_ratios.*sqrt((sdR2s_7T([3,1,2])./mR2s_7T_cal([3,1,2])).^2 + (sdR2s_3T./mR2s_3T_cal).^2);

Convertion_R1_3Tto7T = @(R1_3T,tissue) R1_3T*(logical([1 2 3] == tissue)*R1_interfield_ratios);
Convertion_R2s_3Tto7T  = @(R2s_3T,tissue) R2s_3T*(logical([1 2 3] == tissue)*R2s_interfield_ratios);

% First step: from in-vivo to in-situ; mean-normalise the data
% Brain mask the data based on the TPM + threshold
R1_InVivo_Masked =  mR1_InVivo .* Brain_Mask;
R2s_InVivo_Masked = mR2s_InVivo .* Brain_Mask;

% Option 1: Mean-normalise the data:
Mean_Norm_Brain = mR1_3T(1)*dGM_InVivo_Thr + mR1_3T(2)*cGM_InVivo_Thr + mR1_3T(3)*WM_InVivo_Thr;
R1_InVivo_MeanNorm = R1_InVivo_Masked - Mean_Norm_Brain;

Mean_Norm_Brain = mR2s_3T(1)*dGM_InVivo_Thr + mR2s_3T(2)*cGM_InVivo_Thr + mR2s_3T(3)*WM_InVivo_Thr;
R2s_InVivo_MeanNorm = R2s_InVivo_Masked -  Mean_Norm_Brain;

% Option 2: Scaling based on the mean difference between stages
mNorm_Factor_Brain = sum([dGM_InVivo_Thr(:),cGM_InVivo_Thr(:),WM_InVivo_Thr(:)].*WeightR1(1,:).*mR1_3T',2);
R1_InSitu_3T = R1_InVivo_Masked + reshape(mNorm_Factor_Brain,size(dGM_InVivo_Thr));

mNorm_Factor_Brain = sum([dGM_InVivo_Thr(:),cGM_InVivo_Thr(:),WM_InVivo_Thr(:)].*WeightR2s(1,:).*mR2s_3T',2);
R2s_InSitu_3T = R2s_InVivo_Masked + reshape(mNorm_Factor_Brain,size(dGM_InVivo_Thr));

% Second step: from in-situ to ex-vivo.
% From this table (FittedPreferModels_Table) it is obtained the indexes to find the function handle in
% the other table (FittedModels_Functions).
PreferModels_Table = DataStruct.FittedPreferModels_Table(~(DataStruct.FittedPreferModels_Table.("MPM-Contrast") == "MTsat"),:);
% fixation step is done in an internal function. It is just for aesthetics
% to get the "InSituBrain" for pipeline figure.
[InSituBrain, FixedHydratedBrain] = get_invivo_data_fixated(R1_InVivo_MeanNorm,R2s_InVivo_MeanNorm,...
                                                            DataStruct,PreferModels_Table,WeightR1,WeightR2s,...
                                                            dGM_InVivo_Thr,cGM_InVivo_Thr,WM_InVivo_Thr,params);

[MeanFixedBrain_25to35, SdFixedBrain_25to35] = get_variation_fixation_modeling(R1_InVivo_MeanNorm,R2s_InVivo_MeanNorm,...
                                                                               DataStruct,PreferModels_Table,WeightR1,WeightR2s,...
                                                                               dGM_InVivo_Thr,cGM_InVivo_Thr,WM_InVivo_Thr,params);

R1_ExVivo_3T = FixedHydratedBrain(:,:,:,[1,3,5]); %without and with median bias
R2s_ExVivo_3T = FixedHydratedBrain(:,:,:,[2,4,6]); %without and with median bias

% Third step: Convertion from 3T to 7T ex vivo.
% From Option 1
R1_ExVivo_7T = Convertion_R1_3Tto7T(R1_ExVivo_3T .* dGM_InVivo_Thr,1) +... %scaling in dGM only
               Convertion_R1_3Tto7T(R1_ExVivo_3T .* cGM_InVivo_Thr,2) +... %scaling in cGM only
               Convertion_R1_3Tto7T(R1_ExVivo_3T .* WM_InVivo_Thr,3); % scaling in WM only
R2s_ExVivo_7T = Convertion_R2s_3Tto7T(R2s_ExVivo_3T .* dGM_InVivo_Thr,1) +...
                Convertion_R2s_3Tto7T(R2s_ExVivo_3T .* cGM_InVivo_Thr,2) +...
                Convertion_R2s_3Tto7T(R2s_ExVivo_3T .* WM_InVivo_Thr,3);

% For testing subject variability and time variability
tR1_ExVivo_7T_25to35 = Convertion_R1_3Tto7T(squeeze(MeanFixedBrain_25to35(:,:,:,1,:)) .* dGM_InVivo_Thr,1) +... %scaling in dGM only
                       Convertion_R1_3Tto7T(squeeze(MeanFixedBrain_25to35(:,:,:,1,:)) .* cGM_InVivo_Thr,2) +... %scaling in cGM only
                       Convertion_R1_3Tto7T(squeeze(MeanFixedBrain_25to35(:,:,:,1,:)) .* WM_InVivo_Thr,3); % scaling in WM only
tR2s_ExVivo_7T_25to35 = Convertion_R2s_3Tto7T(squeeze(MeanFixedBrain_25to35(:,:,:,2,:)) .* dGM_InVivo_Thr,1) +...
                        Convertion_R2s_3Tto7T(squeeze(MeanFixedBrain_25to35(:,:,:,2,:)) .* cGM_InVivo_Thr,2) +...
                        Convertion_R2s_3Tto7T(squeeze(MeanFixedBrain_25to35(:,:,:,2,:)) .* WM_InVivo_Thr,3);

sd_tR1_ExVivo_7T_25to35 = Convertion_R1_3Tto7T(squeeze(SdFixedBrain_25to35(:,:,:,1,:)) .* dGM_InVivo_Thr,1) +... %scaling in dGM only
                          Convertion_R1_3Tto7T(squeeze(SdFixedBrain_25to35(:,:,:,1,:)) .* cGM_InVivo_Thr,2) +... %scaling in cGM only
                          Convertion_R1_3Tto7T(squeeze(SdFixedBrain_25to35(:,:,:,1,:)) .* WM_InVivo_Thr,3); % scaling in WM only
sd_tR2s_ExVivo_7T_25to35 = Convertion_R2s_3Tto7T(squeeze(SdFixedBrain_25to35(:,:,:,2,:)) .* dGM_InVivo_Thr,1) +...
                           Convertion_R2s_3Tto7T(squeeze(SdFixedBrain_25to35(:,:,:,2,:)) .* cGM_InVivo_Thr,2) +...
                           Convertion_R2s_3Tto7T(squeeze(SdFixedBrain_25to35(:,:,:,2,:)) .* WM_InVivo_Thr,3);

% Fourth step: From 7T ex vivo to microstructure.
% No pipeline
Mye_Fe_Maps_NoPipeline = (Matrix_Coefficients_Dry\([R1_InVivo_Masked(:)'; R2s_InVivo_Masked(:)'] - Offset_Coefficients));
Myelin_map_wopipeline = reshape(Mye_Fe_Maps_NoPipeline(1,:),size(squeeze(R2s_ExVivo_7T(:,:,:,1)))) .* Brain_Mask;
Iron_map_wopipeline = reshape(Mye_Fe_Maps_NoPipeline(2,:),size(squeeze(R2s_ExVivo_7T(:,:,:,1)))) .* Brain_Mask;

Mye_Fe_Maps_TimeDependent = (Matrix_Coefficients_Dry\([tR1_ExVivo_7T_25to35(:)'; tR2s_ExVivo_7T_25to35(:)'] - Offset_Coefficients));
Mye_Fe_Maps_sdTimeDependent = sqrt(inv(Matrix_Coefficients_Dry).^2*([sd_tR1_ExVivo_7T_25to35(:)'; sd_tR2s_ExVivo_7T_25to35(:)'].^2));

Myelin_map_TimeDependent = reshape(Mye_Fe_Maps_TimeDependent(1,:),size(tR1_ExVivo_7T_25to35)) .* Brain_Mask;
Myelin_map_sdTimeDependent = reshape(Mye_Fe_Maps_sdTimeDependent(1,:),size(sd_tR1_ExVivo_7T_25to35)) .* Brain_Mask;

Iron_map_TimeDependent = reshape(Mye_Fe_Maps_TimeDependent(2,:),size(tR1_ExVivo_7T_25to35)) .* Brain_Mask;
Iron_map_sdTimeDependent = reshape(Mye_Fe_Maps_sdTimeDependent(2,:),size(sd_tR1_ExVivo_7T_25to35)) .* Brain_Mask;

% Complete pipeline
Mye_Fe_Maps_Pipeline = (Matrix_Coefficients_Dry\([R1_ExVivo_7T(:)'; R2s_ExVivo_7T(:)'] - Offset_Coefficients));
Myelin_map_pipeline = reshape(Mye_Fe_Maps_Pipeline(1,:),size(R2s_ExVivo_7T)) .* Brain_Mask;
Iron_map_pipeline = reshape(Mye_Fe_Maps_Pipeline(2,:),size(R2s_ExVivo_7T)) .* Brain_Mask;
%Myelin_map_pipeline = squeeze(Myelin_map_TimeDependent(:,:,:,6));%reshape(Mye_Fe_Maps_Pipeline(1,:),size(R2s_ExVivo_7T)) .* Brain_Mask;
%Iron_map_pipeline = squeeze(Iron_map_TimeDependent(:,:,:,6)); %reshape(Mye_Fe_Maps_Pipeline(2,:),size(R2s_ExVivo_7T)) .* Brain_Mask;

% Wet modeling
Mye_Fe_Maps_NoPipeline_wet = (Matrix_Coefficients_Wet\([R1_InVivo_Masked(:)'; R2s_InVivo_Masked(:)'] - Offset_Coefficients));
Myelin_map_wopipeline_wet = reshape(Mye_Fe_Maps_NoPipeline_wet(1,:),size(squeeze(R2s_ExVivo_7T(:,:,:,1)))) .* Brain_Mask;
Iron_map_wopipeline_wet = reshape(Mye_Fe_Maps_NoPipeline_wet(2,:),size(squeeze(R2s_ExVivo_7T(:,:,:,1)))) .* Brain_Mask;

Mye_Fe_Maps_TimeDependent_Wet = (Matrix_Coefficients_Wet\([tR1_ExVivo_7T_25to35(:)'; tR2s_ExVivo_7T_25to35(:)'] - Offset_Coefficients));
Myelin_map_TimeDependent_Wet = reshape(Mye_Fe_Maps_TimeDependent_Wet(1,:),size(tR1_ExVivo_7T_25to35)) .* Brain_Mask;
Iron_map_TimeDependent_Wet = reshape(Mye_Fe_Maps_TimeDependent_Wet(2,:),size(tR1_ExVivo_7T_25to35)) .* Brain_Mask;

Myelin_map_pipeline_wet = squeeze(Myelin_map_TimeDependent_Wet(:,:,:,6));%reshape(Mye_Fe_Maps_Pipeline(1,:),size(R2s_ExVivo_7T)) .* Brain_Mask;
Iron_map_pipeline_wet = squeeze(Iron_map_TimeDependent_Wet(:,:,:,6)); %reshape(Mye_Fe_Maps_Pipeline(2,:),size(R2s_ExVivo_7T)) .* Brain_Mask;

%% Figures and nifti saving section

% Niftis
params.InSituR1_map = InSituBrain(:,:,:,1);
params.InSituR2s_map = InSituBrain(:,:,:,2);
params.FixExVivoR1_map = R1_ExVivo_3T;
params.FixExVivoR2s_map = R2s_ExVivo_3T;
params.FixExVivoR1_7T_map = R1_ExVivo_7T;
params.FixExVivoR2s_7T_map = R2s_ExVivo_7T;

% saveNii_from_analysis(Myelin_map_wopipeline, [], Myelin_map_pipeline,...
%                       Iron_map_wopipeline, [], Iron_map_pipeline,...
%                       WM_InVivo_Thr,params);

get_figure_WM_pipeline_full(Myelin_map_wopipeline, Myelin_map_pipeline(:,:,:,1),....
                            Iron_map_wopipeline, Iron_map_pipeline(:,:,:,1), ...
                            WM_InVivo_Thr,params);
% 
% get_figure_WM_pipeline_full(Myelin_map_wopipeline_wet, Myelin_map_pipeline_wet,....
%                             Iron_map_wopipeline_wet, Iron_map_pipeline_wet, ...
%                             WM_InVivo_Thr,params);
%
%  get_figure_WM_pipeline_full_3maps(Myelin_map_wopipeline,Myelin_map_pipeline(:,:,:,2:3),Myelin_map_pipeline(:,:,:,1),....
%                                    Iron_map_wopipeline,Iron_map_pipeline(:,:,:,2:3),Iron_map_pipeline(:,:,:,1),...
%                                    WM_InVivo_Thr,params);

if isfield(params,'fibres_list') || isfield(params,'dGM_list')
    get_figure_ROIs(Myelin_map_woPipeline,Myelin_map_woOffset,Myelin_map,...
                Iron_map_woPipeline,Iron_map_woOffset,Iron_map,...
                dGM_Segments_Volumes,WM_Fibres_Volumes,params);
end


end