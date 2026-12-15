function analysis_results = run_tissue_stage_analysis_and_figures(analysis_folder_paths,params)

%DummyVariables:
endpoint_modeling_table = [];
stage_comparison_plot_table = [];
csf_medium_comparison_table = [];
hydration_table = [];
fixation_table = [];

region_value_column = get_region_value_column(params);
params.region_value_column = region_value_column;

for brain_data = 1:numel(analysis_folder_paths)
    % Thing used for legend:
    [~,f{brain_data},~] = fileparts(fileparts(analysis_folder_paths{brain_data}));
    % Load tissue summary (wTS with UPDATED fallback; legacy rV columns -> NaN)
    [TableTissue, table_path] = load_tissue_summary_table_for_analysis(analysis_folder_paths{brain_data});
    if isempty(table_path)
        error('No TableSummaryMPMs_wTS.mat found in %s.', analysis_folder_paths{brain_data});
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
    brain_tissue_table = TableTissue(TableTissue.Threshold == params.threshold_tissue, ...
                                TableRedVars);

    %The name has to be appended for plotting purposes.
    brain_name_column = table(repmat(string(f{brain_data}),size(brain_tissue_table,1),1),'VariableNames',"Brain_Name");
    
    if strcmp(string(f{brain_data}),'Brain3') || strcmp(string(f{brain_data}),'Brain5')
        brain_tissue_table.Time(brain_tissue_table.Time == 0.5) = 0.25;
    elseif strcmp(string(f{brain_data}),'Brain6')
        brain_tissue_table.Time(brain_tissue_table.Time == 0.5) = 0.33;
    end
    
    brain_tissue_table = [brain_name_column brain_tissue_table];

    if ~isempty(params.data_to_remove{brain_data})
        brain_tissue_table = brain_tissue_table(~ismember(brain_tissue_table.FolderName,params.data_to_remove{brain_data}),:);
    end
   
    % For the pipeline, IT IS needed the last PFA point - to last PBS
    % point, even if time point is selected
    rows_per_stage = numel(unique(brain_tissue_table.ROI))*numel(unique(brain_tissue_table.("MPM-Contrast")));

    stage_comparison_plot_table = [stage_comparison_plot_table;...
                                  brain_tissue_table(ismember(brain_tissue_table.Fixative,'In-Situ'),:);...
                                  brain_tissue_table(ismember(brain_tissue_table.Fixative,'PFA') & brain_tissue_table.Time >= 7 & brain_tissue_table.Time <= 13,:);...
                                  brain_tissue_table(ismember(brain_tissue_table.Fixative,'PFA') & brain_tissue_table.Time >= 35 & brain_tissue_table.Time <= 46,:);...
                                  brain_tissue_table(ismember(brain_tissue_table.Fixative,'PFA') & brain_tissue_table.Time >= 90 & brain_tissue_table.Time <= params.MaxTimeAnalysis,:);...
                                  %tail(sortrows(brain_tissue_table(ismember(brain_tissue_table.Fixative,'PFA'),:),'Time'),rows_per_stage);...
                                  tail(sortrows(brain_tissue_table(ismember(brain_tissue_table.Fixative,'PBS'),:),'Time'),rows_per_stage)];

    csf_medium_comparison_table = [csf_medium_comparison_table;...
                                 tail(sortrows(brain_tissue_table(ismember(brain_tissue_table.Fixative,'PFA'),:),'Time'),rows_per_stage);...
                                 tail(sortrows(brain_tissue_table(ismember(brain_tissue_table.Fixative,'PBS'),:),'Time'),rows_per_stage)];
    
    endpoint_modeling_table = [endpoint_modeling_table;...
                                      brain_tissue_table(ismember(brain_tissue_table.Fixative,'In-Situ'),:);...
                                      tail(sortrows(brain_tissue_table(ismember(brain_tissue_table.Fixative,'PFA'),:),'Time'),rows_per_stage);...
                                      tail(sortrows(brain_tissue_table(ismember(brain_tissue_table.Fixative,'PBS'),:),'Time'),rows_per_stage)];

    hydration_table = [hydration_table; ...
                    brain_tissue_table(ismember(brain_tissue_table.Fixative, 'PBS'), :)];

    fixation_table = [fixation_table;...
                    brain_tissue_table(~ismember(brain_tissue_table.Fixative,'PBS'),:)];
end

fixation_modeling_table = get_fixation_modeling_table(fixation_table, params);

%Definitions from input data:
params.tissue_name = string(unique(fixation_table.ROI));
params.MPM_name = string(unique(fixation_table.("MPM-Contrast")));

if numel(params.MPM_name) == 4
    params.MPM_name = params.MPM_name([3,4,2,1]);
end

get_figure_CSF_mediumComparison(csf_medium_comparison_table,params);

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
[analysis_results.Means_TissueComparison, analysis_results.Sd_TissueComparison] = ...
    get_figure_tissue_stage_comparison_6points_curve_without_Na_PBS( ...
        CohortInVivo_Table, stage_comparison_plot_table, hydration_table, fixation_table, params);
get_figure_zoom_in_lastPFA_PBS_comparison(stage_comparison_plot_table, hydration_table, fixation_table, params);

if isfield(params,'MaxTimeAnalysis')
    model_fit_options.time_threshold = params.MaxTimeAnalysis;
end

%-FJv22(17.11): Remove this loop and "execute" the fitting inside
% Just for simplicity, the cerebellum GM and WM data are removed from
% analysis.
mpm_values_by_contrast = [];
insitu_reference_mean = [];
insitu_reference_sd = [];

% For A contrast, Brain2 dataset is removed from the fitting.
for mpm_indx = 1:numel(params.MPM_name)
    use_insitu_reference = ~(isfield(params, 'only_pfa_modeling') && params.only_pfa_modeling);
    if use_insitu_reference
        InSituTable = endpoint_modeling_table(...
                      ismember(endpoint_modeling_table.("MPM-Contrast"),params.MPM_name(mpm_indx)) & ...
                      endpoint_modeling_table.Time == 0, ...
                      {'Brain_Name',region_value_column,'ROI'});
    end

    ReducedTable = fixation_modeling_table(...
                   ismember(fixation_modeling_table.("MPM-Contrast"),params.MPM_name(mpm_indx)), ...
                   {'Brain_Name',region_value_column,'ROI','Time','rV_SPM'});%,'rV_ANTs'});

    if mpm_indx == 1
        shrinkage_source_table = fixation_table(...
            ismember(fixation_table.("MPM-Contrast"),params.MPM_name(mpm_indx)), ...
            {'Brain_Name',region_value_column,'ROI','Time','rV_SPM'});
        get_timescales_and_gradient_figure1(shrinkage_source_table, params);
    end

    if mpm_indx == 4
        if use_insitu_reference
            InSituTable = InSituTable(~ismember(InSituTable.Brain_Name,'Brain2'),:);
        end
        ReducedTable = ReducedTable(~ismember(ReducedTable.Brain_Name,'Brain2'),:);
        
        if use_insitu_reference
            InSituCSF = InSituTable.(region_value_column)(ismember(InSituTable.("ROI"),'CSF'));
        else
            InSituCSF = 1;
        end
        ReducedTableCSF = ReducedTable.(region_value_column)(ismember(ReducedTable.("ROI"),'CSF'));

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
    fit_times_by_contrast{mpm_indx,1} = ReducedTable.Time(dgm_filter);
    fit_brain_names_by_contrast{mpm_indx,1} = ReducedTable.Brain_Name(dgm_filter);
    
    % Extract MPM data for all ROIs (for model fitting)
    mpm_values_by_contrast{mpm_indx,1} = NaN(sum(dgm_filter), numel(params.tissue_name));
    ants_relative_volume_by_contrast{mpm_indx,1} = NaN(sum(dgm_filter), numel(params.tissue_name));
    spm_relative_volume_by_contrast{mpm_indx,1} = NaN(sum(dgm_filter), numel(params.tissue_name));
    
    for roi_idx = 1:numel(params.tissue_name)
        roi_mask = ismember(ReducedTable.ROI, params.tissue_name(roi_idx));
        mpm_values_by_contrast{mpm_indx,1}(:, roi_idx) = ...
            ReducedTable.(region_value_column)(roi_mask) ./ ReducedTableCSF;
%         ants_relative_volume_by_contrast{mpm_indx,1}(:, roi_idx) = ...
%             ReducedTable.rV_ANTs(roi_mask);
        spm_relative_volume_by_contrast{mpm_indx,1}(:, roi_idx) = ...
            ReducedTable.rV_SPM(roi_mask);
    end
    
    % In situ statistics (used for model offset comparison; skipped when only_pfa_modeling)
    insitu_reference_mean{mpm_indx,1} = NaN(1, numel(params.tissue_name));
    insitu_reference_sd{mpm_indx,1} = NaN(1, numel(params.tissue_name));
    
    if use_insitu_reference
        for roi_idx = 1:numel(params.tissue_name)
            roi_mask = ismember(InSituTable.ROI, params.tissue_name(roi_idx));
            insitu_reference_mean{mpm_indx,1}(roi_idx) = ...
                mean(InSituTable.(region_value_column)(roi_mask) ./ InSituCSF);
            insitu_reference_sd{mpm_indx,1}(roi_idx) = ...
                std(InSituTable.(region_value_column)(roi_mask) ./ InSituCSF);
        end
    end
end

%params.rVol_metric = 'ANTs';
%correlation_shrinkage_MPM(mpm_values_by_contrast,ants_relative_volume_by_contrast,fit_brain_names_by_contrast,fit_times_by_contrast,params);
params.rVol_metric = 'SPM';
params.plot_MPM_vs_rV_inverse_fit = true;
correlation_shrinkage_MPM(mpm_values_by_contrast,spm_relative_volume_by_contrast,fit_brain_names_by_contrast,fit_times_by_contrast,params);

model_fit_options.insitu_reference_mean = insitu_reference_mean;
model_fit_options.insitu_reference_sd = insitu_reference_sd;
model_fit_options.tissue_classes = params.tissue_name';
if isfield(params, 'only_pfa_modeling') && params.only_pfa_modeling
    model_fit_options.use_insitu_reference = false;
else
    model_fit_options.use_insitu_reference = true;
end

%-FJv22(17.11): Just for code simplicity, the table "result" WILL be filled
%in the following order: R1 dGM, cGM and WM; R2* dGM, cGM and WM; MTsat
%dGM, cGM and WM.
model_fit_options.mpm_names = params.MPM_name;
model_fit_options.brain_names_by_contrast = fit_brain_names_by_contrast;

[all_mpm_fit_results, all_mpm_fitted_models] = ...
    fit_longitudinal_relaxometry_models_loocv(fit_times_by_contrast,mpm_values_by_contrast,model_fit_options);

mpm_fit_results = all_mpm_fit_results(ismember(all_mpm_fit_results.BrainRemovedInFitting,"None"),:);
mpm_fitted_models = all_mpm_fitted_models(:,:,end);

%Small table that reports the minimum deltaBIC from the fitting.
[preferred_mpm_model_table] = ...
      get_figure_AICc_BIC_comparison_onlyFittedModel(mpm_fit_results,params);
% Table_for_ranking = all_mpm_fit_results(~ismember(all_mpm_fit_results.BrainRemovedInFitting,"None"),:);
% get_figure_ranking_wLOOCV(Table_for_ranking,params);

[preferred_mpm_models, preferred_mpm_model_functions] = get_figure_temporal_fixation_onlyprefmodel(fixation_modeling_table,...
                       mpm_fit_results,mpm_fitted_models,preferred_mpm_model_table,params);

%Small code that calculates metrics and make absolute difference plot.
[params.RMSE_per_brain,params.RMSE_quartiles,...
            params.corr_val, params.corr_quartiles] = ...
    get_tau_nRMSE_LOOCV_per_brain_afterModelSelection(fixation_modeling_table,all_mpm_fit_results,all_mpm_fitted_models,preferred_mpm_model_table,params);

% Tissue shrinkage study: model fitting, LOOCV and ranking:
[all_shrinkage_fit_results, all_shrinkage_fitted_models] = ...
    fit_tissue_shrinkage_models_loocv(fit_times_by_contrast,spm_relative_volume_by_contrast,model_fit_options);

shrinkage_fit_results = all_shrinkage_fit_results(ismember(all_shrinkage_fit_results.BrainRemovedInFitting,"None"),:);
shrinkage_fitted_models = all_shrinkage_fitted_models(:,:,end);

%Small table that reports the minimum deltaBIC from the fitting.
params.hide_diffusion_model = 1;
[preferred_shrinkage_model_table] = ...
      get_figure_AICc_BIC_comparison_onlyFittedModel(shrinkage_fit_results,params);

[preferred_shrinkage_models, preferred_shrinkage_model_functions] = ...
    get_figure_temporal_shrinkage_onlyprefmodel(shrinkage_source_table, ...
        endpoint_modeling_table, hydration_table, shrinkage_fit_results, ...
        shrinkage_fitted_models, preferred_shrinkage_model_table, params);

[analysis_results.Means_VolumeComparison, analysis_results.Sd_VolumeComparison] = ...
    get_figure_tissue_stage_comparison_6points_volume_change(...
        stage_comparison_plot_table, hydration_table, fixation_table, params);

[params.RMSE_per_brain_shrink, params.corr_val_shrink] = ...
    get_tau_nRMSE_LOOCV_per_brain_afterShrinkModelSelection(shrinkage_source_table,all_shrinkage_fit_results,all_shrinkage_fitted_models,preferred_shrinkage_model_table,params);

% All the parameters and info that must be pulled out for the 4-step
% pipeline and results.
analysis_results.FittedModels_Table = mpm_fit_results;
analysis_results.FittedPreferModels_Table = preferred_mpm_models;
analysis_results.FittedModels_Functions = mpm_fitted_models;
analysis_results.FittedModels_Functions_Sorted = preferred_mpm_model_functions;
analysis_results.RMSE_FittedModels = params.RMSE_per_brain;
analysis_results.Correlation_FittedModels = params.corr_val;

end

function fixation_modeling_table = get_fixation_modeling_table(fixation_table, params)

    if isfield(params, 'only_pfa_modeling') && params.only_pfa_modeling
        fixation_modeling_table = fixation_table(ismember(fixation_table.Fixative, 'PFA'), :);
    else
        fixation_modeling_table = fixation_table;
    end
end
