function FittedParams = get_last_analyses_and_figures_TS(folder_paths,params)

%DummyVariables:
TableMediumComparison_Pipeline = [];
TableMediumComparison_Plot = [];
TableFixative = [];

%Definitions:
params.tissue_name = ["dGM";"cGM";"WM"];
params.MPM_name = ["R_1";"R_2*";"MTsat";"A"];

for brain_data = 1:numel(folder_paths)
    % Thing used for legend:
    [~,f{brain_data},~] = fileparts(fileparts(folder_paths{brain_data}));
    % Find the table
    TableBrain_mat = dir(fullfile(folder_paths{brain_data},'*_TableSummaryMPMs_wTS.mat'));

    if numel(TableBrain_mat) > 1
        disp(['More than one table made for this brain. The last date analysis will be taken: ' TableBrain_mat(end).name]);
        load(fullfile(TableBrain_mat(end).folder,TableBrain_mat(end).name));
    else
        load(fullfile(TableBrain_mat.folder,TableBrain_mat.name));
    end

    switch params.stats
        case 'Mean'
            TableRedVars = ["MPM-Contrast","ROI","Time","FolderName","Fixative",...
                            "Mean_Region","Sd_mean_Region","SEM_mean_Region"];
        case 'Median'
            TableRedVars = ["MPM-Contrast","ROI","Time","FolderName","Fixative",...
                            "Median_Region","Sd_median_Region","SEM_median_Region"];
    end

    % All the filters on the table will be made here: thresholding, selection of the
    % points for "solution comparison" and time-points removal.
    TableBrainRed = TableTissue(TableTissue.Threshold == params.threshold_tissue, ...
                                TableRedVars);

    %The name has to be appended for plotting purposes.
    BrainName = table(repmat(string(f{brain_data}),size(TableBrainRed,1),1),'VariableNames',"Brain_Name");
    
    if strcmp(string(f{brain_data}),'Brain3') || strcmp(string(f{brain_data}),'Brain5')
        TableBrainRed.Time(TableBrainRed.Time == 0.5) = 0.25;
    elseif strcmp(string(f{brain_data}),'Brain6')
        TableBrainRed.Time(TableBrainRed.Time == 0.5) = 0.33;
    end
    
    TableBrainRed = [BrainName TableBrainRed];

    if ~isempty(params.data_to_remove{brain_data})
        TableBrainRed = TableBrainRed(~ismember(TableBrainRed.FolderName,params.data_to_remove{brain_data}),:);
    end
   
    % For the pipeline, IT IS needed the last PFA point - to last PBS
    % point, even if time point is selected
    Parameter_for_table = numel(unique(TableBrainRed.ROI))*numel(unique(TableBrainRed.("MPM-Contrast")));

    TableMediumComparison_Plot = [TableMediumComparison_Plot;...
                                  TableBrainRed(ismember(TableBrainRed.Fixative,'In-Situ'),:);...
                                  TableBrainRed(ismember(TableBrainRed.Fixative,'PFA') & TableBrainRed.Time >= 7 & TableBrainRed.Time <= 13,:);...
                                  TableBrainRed(ismember(TableBrainRed.Fixative,'PFA') & TableBrainRed.Time >= 35 & TableBrainRed.Time <= 46,:);...
                                  TableBrainRed(ismember(TableBrainRed.Fixative,'PFA') & TableBrainRed.Time >= 90 & TableBrainRed.Time <= params.MaxTimeAnalysis,:);...
                                  %tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PFA'),:),'Time'),Parameter_for_table);...
                                  tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PBS'),:),'Time'),Parameter_for_table)];

    TableMediumComparison_Pipeline = [TableMediumComparison_Pipeline;...
                                      TableBrainRed(ismember(TableBrainRed.Fixative,'In-Situ'),:);...
                                      tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PFA'),:),'Time'),Parameter_for_table);...
                                      tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PBS'),:),'Time'),Parameter_for_table)];

    TableFixative = [TableFixative;...
                    TableBrainRed(~ismember(TableBrainRed.Fixative,'PBS'),:)];
end

%-FJv22(15.11): The in vivo data is "forcefully" loaded and plotted here.
%Does not make sense to make it functional
load(fullfile(params.invivo_path{1},"Mean_Sd_CohortInVivo_Table.mat"));
load(fullfile(params.invivo_path{1},"InVivoVolumes_loaded.mat"));

%Figure 3 and 4 of manuscript
% Figure 3: Change of the mean MPM parameters for each tissue stage.
% Figure 4: Difference (in bloxplot) for consecutive tissue stages (in
% replacement of a table).
get_figure_tissue_stage_comparison_5points_curve_PBS(CohortInVivo_Table,TableMediumComparison_Plot,TableFixative,params);
get_figure_zoom_in_lastPFA_PBS_comparison(TableMediumComparison_Plot,TableFixative,params);

if isfield(params,'MaxTimeAnalysis')
    params_fit.time_threshold = params.MaxTimeAnalysis;
end

%-FJv22(17.11): Remove this loop and "execute" the fitting inside
% Just for simplicity, the cerebellum GM and WM data are removed from
% analysis.
ydata_to_fit = [];
IScomparison_mean = [];
IScomparison_sd = [];

% For A contrast, Brain2 dataset is removed from the fitting.
for mpm_indx = 1:4
    InSituTable = TableMediumComparison_Pipeline(ismember(TableMediumComparison_Pipeline.("MPM-Contrast"),params.MPM_name(mpm_indx)) & TableMediumComparison_Pipeline.Time == 0, ...
                                                {'Brain_Name','Median_Region','ROI'});
    ReducedTable = TableFixative(ismember(TableFixative.("MPM-Contrast"),params.MPM_name(mpm_indx)), ...
                                         {'Brain_Name','Median_Region','ROI','Time'});
    if mpm_indx == 4
        InSituTable = InSituTable(~ismember(InSituTable.Brain_Name,'Brain2'),{'Brain_Name','Median_Region','ROI'});
        ReducedTable = ReducedTable(~ismember(ReducedTable.Brain_Name,'Brain2'),{'Brain_Name','Median_Region','ROI','Time'});
        
        InSituCSF = InSituTable.Median_Region(ismember(InSituTable.("ROI"),'CSF'));
        ReducedTableCSF = ReducedTable.Median_Region(ismember(ReducedTable.("ROI"),'CSF'));
    else
        InSituCSF = 1;
        ReducedTableCSF = 1;
    end
    
    FullTime{mpm_indx,1} = ReducedTable.Time(ismember(ReducedTable.("ROI"),'dGM'));
    Brain_name_LLOC{mpm_indx,1} = ReducedTable.Brain_Name(ismember(ReducedTable.("ROI"),'dGM'));

    ydata_to_fit{mpm_indx,1} = [ReducedTable.Median_Region(ismember(ReducedTable.("ROI"),'dGM'))./ReducedTableCSF,...
                                ReducedTable.Median_Region(ismember(ReducedTable.("ROI"),'cGM'))./ReducedTableCSF,...
                                ReducedTable.Median_Region(ismember(ReducedTable.("ROI"),'WM'))./ReducedTableCSF];

    IScomparison_mean{mpm_indx,1} = [mean(InSituTable.Median_Region(ismember(InSituTable.("ROI"),'dGM'))./InSituCSF),...
                                     mean(InSituTable.Median_Region(ismember(InSituTable.("ROI"),'cGM'))./InSituCSF),...
                                     mean(InSituTable.Median_Region(ismember(InSituTable.("ROI"),'WM'))./InSituCSF)];
    IScomparison_sd{mpm_indx,1} = [std(InSituTable.Median_Region(ismember(InSituTable.("ROI"),'dGM'))./InSituCSF),...
                                   std(InSituTable.Median_Region(ismember(InSituTable.("ROI"),'cGM'))./InSituCSF),...
                                   std(InSituTable.Median_Region(ismember(InSituTable.("ROI"),'WM'))./InSituCSF)];
end

params_fit.IScomparison_mean = IScomparison_mean;
params_fit.IScomparison_sd = IScomparison_sd;
params_fit.Tissue_Classes = params.tissue_name';

%-FJv22(17.11): Just for code simplicity, the table "result" WILL be filled
%in the following order: R1 dGM, cGM and WM; R2* dGM, cGM and WM; MTsat
%dGM, cGM and WM.
params_fit.MPM_names = params.MPM_name;
params_fit.Brain_names_LLOC = Brain_name_LLOC;

[TableAllFittingResults, AllFittedModels] = ...
    FittingModels_LongRelaxometry_LOOCV_cleaned(FullTime,ydata_to_fit,params_fit);

TableFittingResults = TableAllFittingResults(ismember(TableAllFittingResults.BrainRemovedInFitting,"None"),:);
FittedModels = AllFittedModels(:,:,end);

%Small table that reports the minimum deltaBIC from the fitting.
[table_min] = ...
      get_figure_AICc_BIC_comparison_onlyFittedModel(TableFittingResults,params);
% Table_for_ranking = TableAllFittingResults(~ismember(TableAllFittingResults.BrainRemovedInFitting,"None"),:);
% get_figure_ranking_wLOOCV(Table_for_ranking,params);

%Small code that calculates metrics and make absolute difference plot.
[params.RMSE_per_brain, params.corr_val] = ...
    get_tau_nRMSE_LOOCV_per_brain_afterModelSelection(TableFixative,TableAllFittingResults,AllFittedModels,table_min,params);

[TablePreferredModels, PreferredModelsSorted] = get_figure_temporal_fixation_onlyprefmodel(TableFixative,...
                       TableFittingResults,FittedModels,table_min,params);

% All the parameters and info that must be pulled out for the 4-step
% pipeline and results.
FittedParams.FittedModels_Table = TableFittingResults;
FittedParams.FittedPreferModels_Table = TablePreferredModels;
FittedParams.FittedModels_Functions = FittedModels;
FittedParams.FittedModels_Functions_Sorted = PreferredModelsSorted;
FittedParams.RMSE_FittedModels = params.RMSE_per_brain;
FittedParams.Correlation_FittedModels = params.corr_val;

end