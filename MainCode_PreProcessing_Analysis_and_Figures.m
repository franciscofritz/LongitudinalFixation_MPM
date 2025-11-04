% Main Code LongitudinalCoregistration and Analysis of the ex vivo human
% brains.
clc; clear; close all;
addpath(genpath(fullfile(pwd,'Code')));

params.GetSubfolder_List = 1;
params.FolderName = '250515_Analysis'; % This folder is mandatory to be in all loaded brain folders
params.onlyfolder = 0;
[~, FolderList_AnalysedData] = get_FileandFoldersList(params);

str_prepoc = input('Is it preprocessing required? [y]: ','s');

if strcmp(str_prepoc,'y') || isempty(str_prepoc)
    disp('Preprocessing starting...');
    params_from_main_code.clean_tmp_dir = 1;
    for brain_path = 1:numel(FolderList_AnalysedData)
        params_from_main_code.steps_to_execute = 5;
        params_from_main_code.analysis_date = '250515';
        params_from_main_code.analyse_only = [];
        params_from_main_code.tissue_class_analysis_only = 1;
        params_from_main_code.rois_analysis_only = 1;
        params_from_main_code.sub_space_analysis = 0;
        disp(['Starting preprocessing for ' fileparts(FolderList_AnalysedData{brain_path})]);
        LongitudinalRegistration_Analysis_Pipeline(fileparts(FolderList_AnalysedData{brain_path}),...
                                                   params_from_main_code);
        close all;
    end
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
                                        fullfile(pwd,'Code/InVivo_7T')};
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

    get_microstructure_from_pipeline(Fitted_Params,params_from_main_code);
end



