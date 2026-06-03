function FittedParams = get_last_analyses_and_figures_TS(folder_paths,params)

%DummyVariables:
TableMediumComparison_Pipeline = [];
TableMediumComparison_Plot = [];
TableMediumComparison_CSF = [];
TablePBS_All = [];
TableFixative = [];

for brain_data = 1:numel(folder_paths)
    % Thing used for legend:
    [~,f{brain_data},~] = fileparts(fileparts(folder_paths{brain_data}));
    % Find the table
    TableBrain_mat = dir(fullfile(folder_paths{brain_data},'*_TableSummaryMPMs_UPDATED_wTS.mat'));

    if isempty(TableBrain_mat)
        TableBrain_mat = dir(fullfile(folder_paths{brain_data},'*_TableSummaryMPMs_wTS.mat'));
        disp('Using not updated table...'); 
    else
        disp('Using updated table...'); 
    end

    if numel(TableBrain_mat) > 1
        disp(['More than one table made for this brain. The last date analysis will be taken: ' TableBrain_mat(end).name]);
        load(fullfile(TableBrain_mat(end).folder,TableBrain_mat(end).name));
    else
        load(fullfile(TableBrain_mat.folder,TableBrain_mat.name));
    end

    switch params.stats
        case 'Mean'
            TableRedVars = ["MPM-Contrast","ROI","Time","FolderName","Fixative",...
                            "Mean_Region","Sd_mean_Region","SEM_mean_Region","rV_SPM"];%,"rV_ANTs"];
        case 'Median'
            TableRedVars = ["MPM-Contrast","ROI","Time","FolderName","Fixative",...
                            "Median_Region","Sd_median_Region","SEM_median_Region","rV_SPM"];%,"rV_ANTs"];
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

    TableMediumComparison_CSF = [TableMediumComparison_CSF;...
                                 tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PFA'),:),'Time'),Parameter_for_table);...
                                 tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PBS'),:),'Time'),Parameter_for_table)];
    
    TableMediumComparison_Pipeline = [TableMediumComparison_Pipeline;...
                                      TableBrainRed(ismember(TableBrainRed.Fixative,'In-Situ'),:);...
                                      tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PFA'),:),'Time'),Parameter_for_table);...
                                      tail(sortrows(TableBrainRed(ismember(TableBrainRed.Fixative,'PBS'),:),'Time'),Parameter_for_table)];

    TablePBS_All = [TablePBS_All; ...
                    TableBrainRed(ismember(TableBrainRed.Fixative, 'PBS'), :)];

    TableFixative = [TableFixative;...
                    TableBrainRed(~ismember(TableBrainRed.Fixative,'PBS'),:)];
end

%Definitions from input data:
params.tissue_name = string(unique(TableFixative.ROI));
params.MPM_name = string(unique(TableFixative.("MPM-Contrast")));

if numel(params.MPM_name) == 4
    params.MPM_name = params.MPM_name([3,4,2,1]);
end

get_figure_CSF_mediumComparison(TableMediumComparison_CSF,params);

if numel(params.tissue_name) == 4
    params.tissue_name = params.tissue_name([4,3,2,1]);
    params.tissue_name(strcmp(params.tissue_name,"CSF")) = [];
end

%-FJv22(15.11): The in vivo data is "forcefully" loaded and plotted here.
%Does not make sense to make it functional
load(fullfile(params.invivo_path{1},"Mean_Sd_CohortInVivo_Table.mat"));
load(fullfile(params.invivo_path{1},"InVivoVolumes_loaded.mat"));

%Figure 3 and 4 of manuscript
% Figure 3: Change of the mean MPM parameters for each tissue stage.
% Figure 4: Difference (in bloxplot) for consecutive tissue stages (in
% replacement of a table).
[FittedParams.Means_TissueComparison, FittedParams.Sd_TissueComparison] = ...
    get_figure_tissue_stage_comparison_6points_curve_without_Na_PBS( ...
        CohortInVivo_Table, TableMediumComparison_Plot, TablePBS_All, TableFixative, params);
get_figure_zoom_in_lastPFA_PBS_comparison(TableMediumComparison_Plot, TablePBS_All, TableFixative, params);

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
for mpm_indx = 1:numel(params.MPM_name)
    InSituTable = TableMediumComparison_Pipeline(...
                  ismember(TableMediumComparison_Pipeline.("MPM-Contrast"),params.MPM_name(mpm_indx)) & ...
                  TableMediumComparison_Pipeline.Time == 0, ...
                  {'Brain_Name','Median_Region','ROI'});

    ReducedTable = TableFixative(...
                   ismember(TableFixative.("MPM-Contrast"),params.MPM_name(mpm_indx)), ...
                   {'Brain_Name','Median_Region','ROI','Time','rV_SPM'});%,'rV_ANTs'});

    if mpm_indx == 1
        ReducedTable_Shrinkage = ReducedTable;
        get_timescales_and_gradient_figure1(ReducedTable,params);
    end

    if mpm_indx == 4
        InSituTable = InSituTable(~ismember(InSituTable.Brain_Name,'Brain2'),:);
        ReducedTable = ReducedTable(~ismember(ReducedTable.Brain_Name,'Brain2'),:);
        
        InSituCSF = InSituTable.Median_Region(ismember(InSituTable.("ROI"),'CSF'));
        ReducedTableCSF = ReducedTable.Median_Region(ismember(ReducedTable.("ROI"),'CSF'));

        if any(ReducedTableCSF == 0)
            zeros_CSF = numel(ReducedTableCSF(ReducedTableCSF == 0));
            disp(['Number of 0 CSF values: ' num2str(zeros_CSF) '. Changing to NaN']);
            ReducedTableCSF(ReducedTableCSF < 1) = NaN;
        end
    else
        InSituCSF = 1;
        ReducedTableCSF = 1;
    end

    dgm_filter = ismember(ReducedTable.("ROI"),'dGM'); 
    FullTime{mpm_indx,1} = ReducedTable.Time(dgm_filter);
    Brain_name_LLOC{mpm_indx,1} = ReducedTable.Brain_Name(dgm_filter);
    
    % Extract MPM data for all ROIs (for model fitting)
    ydata_to_fit{mpm_indx,1} = NaN(sum(dgm_filter), numel(params.tissue_name));
    rVol_ANTs_data{mpm_indx,1} = NaN(sum(dgm_filter), numel(params.tissue_name));
    rVol_SPM_data{mpm_indx,1} = NaN(sum(dgm_filter), numel(params.tissue_name));
    
    for roi_idx = 1:numel(params.tissue_name)
        roi_mask = ismember(ReducedTable.ROI, params.tissue_name(roi_idx));
        ydata_to_fit{mpm_indx,1}(:, roi_idx) = ...
            ReducedTable.Median_Region(roi_mask) ./ ReducedTableCSF;
%         rVol_ANTs_data{mpm_indx,1}(:, roi_idx) = ...
%             ReducedTable.rV_ANTs(roi_mask);
        rVol_SPM_data{mpm_indx,1}(:, roi_idx) = ...
            ReducedTable.rV_SPM(roi_mask);
    end
    
    % In situ statistics
    IScomparison_mean{mpm_indx,1} = NaN(1, numel(params.tissue_name));
    IScomparison_sd{mpm_indx,1} = NaN(1, numel(params.tissue_name));
    
    for roi_idx = 1:numel(params.tissue_name)
        roi_mask = ismember(InSituTable.ROI, params.tissue_name(roi_idx));
        IScomparison_mean{mpm_indx,1}(roi_idx) = ...
            mean(InSituTable.Median_Region(roi_mask) ./ InSituCSF);
        IScomparison_sd{mpm_indx,1}(roi_idx) = ...
            std(InSituTable.Median_Region(roi_mask) ./ InSituCSF);
    end
end

%params.rVol_metric = 'ANTs';
%correlation_shrinkage_MPM(ydata_to_fit,rVol_ANTs_data,Brain_name_LLOC,FullTime,params);
params.rVol_metric = 'SPM';
params.plot_MPM_x_rV_time_correlation = true;
correlation_shrinkage_MPM(ydata_to_fit,rVol_SPM_data,Brain_name_LLOC,FullTime,params);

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

[TablePreferredModels, PreferredModelsSorted] = get_figure_temporal_fixation_onlyprefmodel(TableFixative,...
                       TableFittingResults,FittedModels,table_min,params);

%Small code that calculates metrics and make absolute difference plot.
[params.RMSE_per_brain, params.corr_val] = ...
    get_tau_nRMSE_LOOCV_per_brain_afterModelSelection(TableFixative,TableAllFittingResults,AllFittedModels,table_min,params);

% Tissue shrinkage study: model fitting, LOOCV and ranking:
[TableAllShrinkFittingResults, AllShrinkFittedModels] = ...
    FittingModels_TissueShrinkage_LOOCV_cleaned(FullTime,rVol_SPM_data,params_fit);

TableShrinkFittingResults = TableAllShrinkFittingResults(ismember(TableAllShrinkFittingResults.BrainRemovedInFitting,"None"),:);
FittedShrinkModels = AllShrinkFittedModels(:,:,end);

%Small table that reports the minimum deltaBIC from the fitting.
params.hide_diffusion_model = 1;
[table_min_shrink] = ...
      get_figure_AICc_BIC_comparison_onlyFittedModel(TableShrinkFittingResults,params);

[TablePreferredShrinkModels, PreferredShrinkModelsSorted] = ...
    get_figure_temporal_shrinkage_onlyprefmodel(ReducedTable_Shrinkage, ...
        TableMediumComparison_Pipeline, TablePBS_All, TableShrinkFittingResults, ...
        FittedShrinkModels, table_min_shrink, params);

[FittedParams.Means_VolumeComparison, FittedParams.Sd_VolumeComparison] = ...
    get_figure_tissue_stage_comparison_6points_volume_change(...
        TableMediumComparison_Plot, TablePBS_All, TableFixative, params);

[params.RMSE_per_brain_shrink, params.corr_val_shrink] = ...
    get_tau_nRMSE_LOOCV_per_brain_afterShrinkModelSelection(ReducedTable_Shrinkage,TableAllShrinkFittingResults,AllShrinkFittedModels,table_min_shrink,params);

% All the parameters and info that must be pulled out for the 4-step
% pipeline and results.
FittedParams.FittedModels_Table = TableFittingResults;
FittedParams.FittedPreferModels_Table = TablePreferredModels;
FittedParams.FittedModels_Functions = FittedModels;
FittedParams.FittedModels_Functions_Sorted = PreferredModelsSorted;
FittedParams.RMSE_FittedModels = params.RMSE_per_brain;
FittedParams.Correlation_FittedModels = params.corr_val;

end