%% Code for making figures 
% -FJv21(20.04): Run this piece of code IF the brains are analysed and
% ready to go. It requires a new loading of the datasets.

clear; close all; clc;
% FJ: Assuming that SPM is NOT loaded, it is necessary to include it here!
%addpath(genpath(fullfile(pwd,'spm12_sia-online')));
addpath(genpath(fullfile(pwd,'Skripte')));
% global pathes and names

params.GetSubfolder_List = 1;
params.FolderName = 'Analysis'; % This folder is mandatory to be in all loaded brain folders
params.onlyfolder = 0;
[~, FolderList_AnalysedData] = GetFile_and_FoldersList(params);

% Each folder contains the required data. Therefore, we just need to load
% the correct .mat files (with the corresponding threshold) for each of
% them, and the code internally will do the plots, anisotropic binning and
% all of that.
params_fig = [];
%params_fig.thresholds = [21.3618, 31.6562, 29.6039, 25.027, 24.9263];
%params_fig.thresholds = [20.6934, 39.2537, 35.5883, 28.7307, 30.6164];
% -FJv21(06.05): this new variable must indicate if datapoints are removed
% from analysis or not. Of course, the indexes listed must be in the same
% folder list order.
%-FJv21(11.06): time-points to remove 
% HH1: the last data point because it is with PBS
% HH2: None
% HH3: 35, 54, 66, 67 and 68
% HH5: 27 
% HH6: 26,27,49,50
%params_fig.data_to_remove = {[];[];[];[];[]};
%params_fig.data_to_remove = {16;[];[35,54,66:68];27;[26,27,49,50]};
%params_fig.data_to_remove = {16;[];[35,54,66:68];[10,15,20,27,44,55:57];[26,27,49,50,53:55]};
%params_fig.FixativeComparison = {[1,15,16];[];[1,65,68];[1,51,55]};
%params_fig.data_to_remove = {16;[];[35,54,65:68];[27,55:59];[30,31,33,50,53:55]};
%params_fig.data_to_remove = {[];[];[35,54];[4,27];[31,33,50]};
params_fig.data_to_remove = {[];[];["181208","190122"];["190513","190627"];...
                             ["200402","200404","201028"]};
%Last PFA measurement.
%params_fig.FixativeComparison = {[1,15,16];[];[1,64,65];[1,54,59];[1,52,55]};
%-FJv22(11.15): For similar timing in PFA; between 93 and 95 (only for HH3)
%days in fixative, the PFA timepoints are changed. If you want to take the
%last PFA measurement, use the values above. For PBS, on the other hand, is
%more variable. To make the "more or less same time" in PBS, I took a range
%between 1 to 2 weeks (9 days in HH1, 14 days in HH3, HH5 and HH6). 
%params_fig.FixativeComparison = {[1,15,16];[];[1,57,65];[1,40,59];[1,47,55]};

% -FJv21(06.05): this new variable contains the name of the .mat file
% containing the timepoint values.
%params_fig.timepoints_name = 'timepoints_brain.mat';
params_fig.stats = 'Median';
params_fig.bubble = 'Single';
%params_fig.CompareR1Plot = 0;
%params_fig.includeFittingRaman = 0;
%params_fig.includeFittingR1 = 0;
%params_fig.TissueToCompare = {'Splenium'}; % This goes together with RahmanR1Plot: only WM and Splenium are available
%params_fig.TissueToCompare = {'cGM'};
%Figure_Background(FolderList_AnalysedData,params_fig);  
params_fig.MaxTimeAnalysis = 150;
params_fig.threshold_tissue = 0.9;
date_str = [];%'240223';%'231215';%'231128';
params_fig.datestr_Amaps = '230731';

%% To execute main tissue classes, run this code.
%if data exist, load it so it is not needed to do everything from scratch
if exist([datestr(today,'yymmdd') '_FittedParams_Tissue.mat'],'file')
    load([datestr(today,'yymmdd') '_FittedParams_Tissue.mat']);
elseif ~isempty(date_str) && exist([date_str '_FittedParams_Tissue.mat'],'file')
    load([date_str '_FittedParams_Tissue.mat']);
else
    FittedParams_Tissue = Figures_for_Paper_TissueClasses(FolderList_AnalysedData,params_fig);
    save([datestr(today,'yymmdd') '_FittedParams_Tissue.mat'],"FittedParams_Tissue");
end

% params_fig.fibres_list = {'_cingulum','_superior_fof','_corpus_callosum',...
%                           '_thalamic_radiation','_uf','_slf'}; 
% params_fig.dGM_list = {'avg-gpe','avg-gpi','avg-rn',...
%                        'avg-sn','avg-stn',... %High iron content
%                        'avg-amg','avg-cl','avg-ic',...
%                        'avg-pag','avg-ppn'}; %Low iron content.
params_fig.DataToConvert = 'InVivo'; %if it is InVivo, then it is assumed the data located in invivo folder
                                     %if it is HH4, then it is assumed that
                                     %the data is located somewhere else.
params_fig.calibrations_reference = "Ex vivo"; %options: "In vivo" and "Ex vivo"
%load('231128 FittedParams_Tissue.mat');
%params_fig.equations = "Stueber-Evgeniya"; %options: "Only-Stueber" and "Stueber-Evgeniya".
params_fig.SaveNii = 1;
params_fig.SavePaperFigures = 1;
IronMyelinMappingCalculation_OS(FittedParams_Tissue,params_fig);                                  


%% To execute the analysis onto the white matter fibres and deep grey matter segments
% run this code. HOWEVER, the analysis on the main tissue classes must
% have been performed before.

%-FJv23(20.07): Each fibre and each dGM region will be fitted individually
%without irregular binning.
clc;
params_fig.MaxTimeAnalysis = 150;
params_fig.threshold_tissue = 0.9;
load('230822 FittedParams_Tissue.mat');

params_fig.fibre_model_id = FittedParams_Tissue.FittedPreferModels_Table(FittedParams_Tissue.FittedPreferModels_Table.("Tissue Class") == "WM" ,'Model');
params_fig.fibres_list = {'_cingulum','_superior_fof','_corpus_callosum',...
                          '_thalamic_radiation','_uf','_slf'}; 
params_fig.dGM_model_id = FittedParams_Tissue.FittedPreferModels_Table(FittedParams_Tissue.FittedPreferModels_Table.("Tissue Class") == "dGM" ,'Model');
params_fig.dGM_list = {'avg-gpe_merged','avg-gpi_merged','avg-rn_merged',...
                       'avg-sn_merged','avg-stn_merged',... %High iron content
                       'avg-amg_merged','avg-cl_merged','avg-ic_merged',...
                       'avg-pag_merged','avg-ppn_merged'}; %Low iron content.

FittedParams_ROIs = Figures_for_Paper_Fibres_dGM(FolderList_AnalysedData,params_fig);

params_fig.equations = "Stueber-Evgeniya"; %options: "Only-Stueber" and "Stueber-Evgeniya".
params_fig.calibrations_reference = "Ex vivo"; %options: "In vivo" and "Ex vivo"
params_fig.DataToConvert = 'InVivo'; 
IronMyelinMappingCalculation_ROIs(FittedParams_ROIs,params_fig);

%%
% -FJv23(20.07): Run this for HH4 five CC regions...
clc;
% Since I am not doing the calculation from scratch, I will use the data
% that is already estimated.
MyeMap_Stueber = niftiread('Code_R2s_R1_to_myelin_iron_v2/230802_HH4_Stueber_Interfield_Ex_vivo_MyelinMap_wPipeline.nii');
MyeMap_EvgStue = niftiread('Code_R2s_R1_to_myelin_iron_v2/230802_HH4_Evgeniya_Interfield_Ex_vivo_MyelinMap_wPipeline.nii');
IronMap_Stueber = niftiread('Code_R2s_R1_to_myelin_iron_v2/230802_HH4_Stueber_Interfield_Ex_vivo_IronMap_wPipeline.nii');
IronMap_EvgStue = niftiread('Code_R2s_R1_to_myelin_iron_v2/230802_HH4_Evgeniya_Interfield_Ex_vivo_IronMap_wPipeline.nii');

TPM_HH4_WM = niftiread('HH4/Pipeline/c2ws2019-05-06_10-35-114237-00001-00001-1_MTsat.nii');

figure;

for indx = 1:5
    CC_ROI = double(niftiread(['Code_R2s_R1_to_myelin_iron_v2/Ex_vivo/HH4_Segments/CC_MNI_LongitudinallyDeformed/wrspace-MNI152NLin6Sym_corpus_callosum_0' num2str(indx) '_mask.nii']));
    CC_ROI = (CC_ROI > 0 .* (TPM_HH4_WM > 0.9));
    subplot(2,5,indx), histogram(MyeMap_Stueber(CC_ROI == 1 & MyeMap_Stueber ~= 0)); hold on;
    subplot(2,5,indx), histogram(MyeMap_EvgStue(CC_ROI == 1 & MyeMap_EvgStue ~= 0)); hold on;
    subplot(2,5,indx+5), histogram(IronMap_Stueber(CC_ROI == 1 & IronMap_Stueber ~= 0)); hold on;
    subplot(2,5,indx+5), histogram(IronMap_EvgStue(CC_ROI == 1 & IronMap_EvgStue ~= 0)); hold on;
end



