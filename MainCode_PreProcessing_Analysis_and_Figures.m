% Main Code LongitudinalCoregistration and Analysis of the ex vivo human
% brains.
clc; clear; close all;
addpath(genpath(fullfile(pwd,'Code')));

params.GetSubfolder_List = 1;
params.FolderName = '250515_TissueReg'; % This folder is mandatory to be in all loaded brain folders (contains analysis tables)
params.onlyfolder = 0;
[~, FolderList_AnalysedData] = get_FileandFoldersList(params);

str_prepoc = input('Is it preprocessing required? [y]: ','s');

if strcmp(str_prepoc,'y') || isempty(str_prepoc)
    disp('Preprocessing starting...');
    params_from_main_code.clean_tmp_dir = 1;
    for brain_path = 1:numel(FolderList_AnalysedData)
        params_from_main_code.steps_to_execute = [3];
        params_from_main_code.analysis_date = '250515';
        params_from_main_code.analyse_only = [];
        params_from_main_code.tissue_class_analysis_only = 1;
        params_from_main_code.sub_space_analysis = 0;
        disp(['Starting preprocessing for ' fileparts(FolderList_AnalysedData{brain_path})]);
        LongitudinalRegistration_Analysis_Pipeline(fileparts(FolderList_AnalysedData{brain_path}),...
                                                   params_from_main_code);
        close all;
    end
end

%corr_Brain1 = voxelwise_corr_PFA_first_vs_day90(fullfile(pwd,'Brain1'));

%brain_list = {fullfile(pwd,'Brain1'), fullfile(pwd,'Brain3'), ...
%               fullfile(pwd,'Brain5'), fullfile(pwd,'Brain6')};
%corr_all_90 = voxelwise_corr_PFA_first_vs_day90(brain_list);

for brain_path = 1:numel(FolderList_AnalysedData)
    table_brain = dir(fullfile(FolderList_AnalysedData{brain_path},'*_TableSummaryMPMs_wTS.mat'));
    load(fullfile(table_brain.folder,table_brain.name),'TableTissue');
    FullTable = TableTissue;
    mpm_contrasts = unique(FullTable.("MPM-Contrast"));
    table_rV_SPM = dir(fullfile(fileparts(FolderList_AnalysedData{brain_path}),'*rVSPM*.mat'));
    if isempty(table_rV_SPM)
        continue;
    end
    disp(['rV SPM data found for ' fileparts(FolderList_AnalysedData{brain_path}) '. Updating...']);
    load(fullfile(table_rV_SPM.folder,table_rV_SPM.name),'TableTissue');
    SPMTable = TableTissue;

    for mpm_indx = 1:numel(mpm_contrasts)
        indx_mpm = ismember(FullTable.("MPM-Contrast"),mpm_contrasts{mpm_indx});
        ReducedTable = FullTable(indx_mpm,:);
        
        [tf,loc] = ismember( ...
            string(ReducedTable.FolderName) + "_" + string(ReducedTable.ROI), ...
            string(SPMTable.FolderName)  + "_" + string(SPMTable.ROI) );

        % Update only matches
        ReducedTable.rV_SPM(tf) = SPMTable.rV_SPM(loc(tf));
        FullTable.rV_SPM(indx_mpm) = ReducedTable.rV_SPM;
    end

    TableTissue = FullTable;

    save(fullfile(FolderList_AnalysedData{brain_path},[datestr(today,'yymmdd') '_TableSummaryMPMs_UPDATED_wTS.mat']),'TableTissue');
end

str_results = input('Run the figures/rest of analysis? [y]: ','s');

if strcmp(str_results,'y') || isempty(str_results)
    disp(['It is assumed that the folder Analysis, together with all the' ...
        ' tables are available for this step']);
    
    if ~exist(fullfile(pwd,'Results'),'dir')
        mkdir(fullfile(pwd,'Results'));
    end

    params_from_main_code.output_results = fullfile(pwd,'Results');
    params_from_main_code.invivo_path = {fullfile(pwd,'Code/InVivo_3T');...
                                        fullfile(pwd,'Code/ExVivo_3T_7T')};
    params_from_main_code.stats = 'Median';
    params_from_main_code.MaxTimeAnalysis = 150;
    params_from_main_code.threshold_tissue = 0.9;
    [~, brain_list] = fileparts(fileparts(FolderList_AnalysedData)); 
    params_from_main_code.data_to_remove = get_dates_to_remove(string(brain_list));
    
    if ~exist(fullfile(params_from_main_code.output_results,[datestr(today,'yymmdd') '_Fitted_Params.mat']),"file")
       Fitted_Params = get_last_analyses_and_figures_TS(FolderList_AnalysedData,params_from_main_code);
       save(fullfile(params_from_main_code.output_results,[datestr(today,'yymmdd') '_Fitted_Params.mat']),"Fitted_Params");
    else
       load(fullfile(params_from_main_code.output_results,[datestr(today,'yymmdd') '_Fitted_Params.mat']));
    end

    % Note: get_microstructure_from_pipeline_reduced was removed for journal submission
    % as it required WM fibre and dGM region analysis which has been removed from the pipeline
    % disp('Microstructure analysis skipped - requires WM/dGM data which has been removed for journal submission');
end



