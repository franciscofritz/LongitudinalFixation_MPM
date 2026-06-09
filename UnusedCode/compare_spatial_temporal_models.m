function comparison_results = compare_spatial_temporal_models(brain_folders, correlation_results, results_folder, output_dir)
%COMPARE_SPATIAL_TEMPORAL_MODELS
%   Compare spatial correlation slopes with temporal median ratios and
%   temporal model predictions to assess agreement between analyses.
%
%   INPUT
%       brain_folders : cell array of full paths to brain folders
%       correlation_results : struct containing spatial correlation results
%                           from voxelwise_corr_*.m functions
%                           Should have fields for each comparison:
%                           - invivo_vs_insitu
%                           - insitu_vs_firstPFA
%                           - firstPFA_vs_day30 (if available)
%                           - firstPFA_vs_day90 (if available)
%                           - lastPFA_vs_PBS
%                           Each with per_brain and all fields for R1, R2s, MTsat
%       results_folder : path to Results folder containing Fitted_Params.mat
%       output_dir : (optional) directory to save figures
%
%   OUTPUT
%       comparison_results : struct with all comparison data
%
%   Example:
%       brain_list = {fullfile(pwd,'Brain1'), fullfile(pwd,'Brain3'), ...
%                     fullfile(pwd,'Brain5'), fullfile(pwd,'Brain6')};
%       corr_results = load('correlation_results.mat');
%       results = compare_spatial_temporal_models(brain_list, corr_results, ...
%                                                  fullfile(pwd,'Results'));

    if nargin < 4
        output_dir = fullfile(pwd, 'Results', 'SpatialTemporalComparison');
    end
    
    if ~exist(output_dir, 'dir')
        mkdir(output_dir);
    end
    
    fprintf('===============================================================\n');
    fprintf('Spatial-Temporal Model Comparison Analysis\n');
    fprintf('===============================================================\n');
    
    % Add BrewerMatlab to path
    brewer_path = fullfile(fileparts(mfilename('fullpath')), 'BrewerMatlab');
    if exist(brewer_path, 'dir')
        addpath(brewer_path);
    end
    
    % Convert single string to cell array
    if ischar(brain_folders) || isstring(brain_folders)
        brain_folders = {char(brain_folders)};
    end
    
    num_brains = numel(brain_folders);
    brain_names = cell(num_brains, 1);
    for b = 1:num_brains
        [~, brain_names{b}] = fileparts(brain_folders{b});
    end
    
    % Define tissue classes and contrasts
    tissue_classes = {'dGM', 'cGM', 'WM'};
    contrasts = {'R1', 'R2s', 'MTsat'};
    contrast_labels = {'R_1', 'R_2*', 'MT_{sat}'};
    
    % Define comparisons
    comparisons = {
        'invivo_vs_insitu', 'In vivo / In situ';
        'insitu_vs_firstPFA', 'In situ / First PFA';
        'firstPFA_vs_day30', 'First PFA / Day 30';
        'firstPFA_vs_day90', 'First PFA / Day 90';
        'lastPFA_vs_PBS', 'Last PFA / PBS'
    };
    
    % Initialize results structure
    comparison_results = struct();
    comparison_results.brain_names = brain_names;
    comparison_results.comparisons = comparisons;
    
    % ---------------------------------------------------------------------
    % Step 1: Extract spatial slopes and their errors (tissue-class-specific per brain)
    % ---------------------------------------------------------------------
    fprintf('\n[1/4] Extracting spatial slopes and errors from correlation results...\n');
    
    spatial_slopes = struct();
    spatial_slope_SEs = struct();  % Standard errors of slopes
    for c = 1:size(comparisons, 1)
        comp_name = comparisons{c, 1};
        if ~isfield(correlation_results, comp_name)
            fprintf('  Warning: Comparison %s not found in correlation_results. Skipping.\n', comp_name);
            continue;
        end
        
        comp_data = correlation_results.(comp_name);
        spatial_slopes.(comp_name) = struct();
        spatial_slope_SEs.(comp_name) = struct();  % Initialize SE structure for this comparison
        
        % For invivo_vs_insitu, also check top-level R1, R2s, MTsat (mean across all brains)
        if contains(comp_name, 'invivo')
            % For invivo_vs_insitu, extract tissue-specific slopes from .tissue_classes (mean across all brains)
            if isfield(comp_data, 'tissue_classes')
                % Store tissue-specific mean slopes (same for all brains)
                spatial_slopes.(comp_name).mean = struct();
                spatial_slope_SEs.(comp_name).mean = struct();
                for m = 1:numel(contrasts)
                    contrast = contrasts{m};
                    if isfield(comp_data.tissue_classes, contrast)
                        spatial_slopes.(comp_name).mean.(contrast) = struct();
                        spatial_slope_SEs.(comp_name).mean.(contrast) = struct();
                        for t = 1:numel(tissue_classes)
                            tissue = tissue_classes{t};
                            if isfield(comp_data.tissue_classes.(contrast), tissue) && ...
                               isfield(comp_data.tissue_classes.(contrast).(tissue), 'slope')
                                spatial_slopes.(comp_name).mean.(contrast).(tissue) = ...
                                    comp_data.tissue_classes.(contrast).(tissue).slope;
                                if isfield(comp_data.tissue_classes.(contrast).(tissue), 'slope_SE')
                                    spatial_slope_SEs.(comp_name).mean.(contrast).(tissue) = ...
                                        comp_data.tissue_classes.(contrast).(tissue).slope_SE;
                                else
                                    spatial_slope_SEs.(comp_name).mean.(contrast).(tissue) = NaN;
                                end
                            end
                        end
                    end
                end
            elseif isfield(comp_data, 'R1')
                % Fallback: store whole-brain mean slopes if tissue_classes not available
                spatial_slopes.(comp_name).mean = struct();
                spatial_slope_SEs.(comp_name).mean = struct();
                for m = 1:numel(contrasts)
                    contrast = contrasts{m};
                    if isfield(comp_data, contrast) && isfield(comp_data.(contrast), 'slope')
                        spatial_slopes.(comp_name).mean.(contrast) = comp_data.(contrast).slope;
                        if isfield(comp_data.(contrast), 'slope_SE')
                            spatial_slope_SEs.(comp_name).mean.(contrast) = comp_data.(contrast).slope_SE;
                        else
                            spatial_slope_SEs.(comp_name).mean.(contrast) = NaN;
                        end
                    end
                end
            end
        end
        
        % Extract per-brain slopes (tissue-class-specific if available, otherwise whole-brain)
        if isfield(comp_data, 'per_brain')
            % First, check if tissue-class-specific slopes are available
            has_tissue_specific = false;
            if numel(comp_data.per_brain) > 0 && isfield(comp_data.per_brain(1), 'R1')
                if isfield(comp_data.per_brain(1).R1, 'dGM') || ...
                   isfield(comp_data.per_brain(1).R1, 'cGM') || ...
                   isfield(comp_data.per_brain(1).R1, 'WM')
                    has_tissue_specific = true;
                end
            end
            
            % Extract slopes
            for b = 1:numel(comp_data.per_brain)
                brain_name = comp_data.per_brain(b).name;
                if ~isfield(spatial_slopes.(comp_name), brain_name)
                    spatial_slopes.(comp_name).(brain_name) = struct();
                end
                
                for m = 1:numel(contrasts)
                    contrast = contrasts{m};
                    if ~isfield(comp_data.per_brain(b), contrast)
                        continue;
                    end
                    
                    if has_tissue_specific
                        % Store tissue-class-specific slopes
                        if ~isfield(spatial_slopes.(comp_name).(brain_name), contrast)
                            spatial_slopes.(comp_name).(brain_name).(contrast) = struct();
                        end
                        
                        for t = 1:numel(tissue_classes)
                            tissue = tissue_classes{t};
                            if isfield(comp_data.per_brain(b).(contrast), tissue)
                                spatial_slopes.(comp_name).(brain_name).(contrast).(tissue) = ...
                                    comp_data.per_brain(b).(contrast).(tissue).slope;
                                % Also extract slope standard error if available
                                if ~isfield(spatial_slope_SEs.(comp_name), brain_name)
                                    spatial_slope_SEs.(comp_name).(brain_name) = struct();
                                end
                                if ~isfield(spatial_slope_SEs.(comp_name).(brain_name), contrast)
                                    spatial_slope_SEs.(comp_name).(brain_name).(contrast) = struct();
                                end
                                if isfield(comp_data.per_brain(b).(contrast).(tissue), 'slope_SE')
                                    spatial_slope_SEs.(comp_name).(brain_name).(contrast).(tissue) = ...
                                        comp_data.per_brain(b).(contrast).(tissue).slope_SE;
                                else
                                    spatial_slope_SEs.(comp_name).(brain_name).(contrast).(tissue) = NaN;
                                end
                            end
                        end
                    else
                        % Store whole-brain slope only (as scalar)
                        spatial_slopes.(comp_name).(brain_name).(contrast) = ...
                            comp_data.per_brain(b).(contrast).slope;
                        % Also extract slope standard error if available
                        if ~isfield(spatial_slope_SEs.(comp_name), brain_name)
                            spatial_slope_SEs.(comp_name).(brain_name) = struct();
                        end
                        if isfield(comp_data.per_brain(b).(contrast), 'slope_SE')
                            spatial_slope_SEs.(comp_name).(brain_name).(contrast) = ...
                                comp_data.per_brain(b).(contrast).slope_SE;
                        else
                            spatial_slope_SEs.(comp_name).(brain_name).(contrast) = NaN;
                        end
                    end
                end
            end
        end
    end
    
    % ---------------------------------------------------------------------
    % Step 2: Load in vivo reference values, extract in situ medians, and temporal median ratios
    % ---------------------------------------------------------------------
    fprintf('\n[2/4] Loading in vivo reference, extracting in situ medians, and temporal median ratios...\n');
    
    % Load in vivo table (for invivo_vs_insitu comparison)
    invivo_table = struct();
    invivo_path = fullfile(fileparts(mfilename('fullpath')), 'InVivo_3T');
    invivo_table_file = fullfile(invivo_path, 'Mean_Sd_CohortInVivo_Table.mat');
    if exist(invivo_table_file, 'file')
        try
            load(invivo_table_file, 'CohortInVivo_Table');
            invivo_table.table = CohortInVivo_Table;
            invivo_table.threshold = 0.9;  % Default threshold, could be made configurable
            fprintf('  Loaded in vivo reference table from: %s\n', invivo_table_file);
        catch ME
            warning('Error loading in vivo table from %s: %s', invivo_table_file, ME.message);
        end
    else
        warning('In vivo table not found at %s. In vivo vs in situ comparison will be skipped.', invivo_table_file);
    end
    
    % Extract in situ medians from correlation results (for invivo_vs_insitu comparison)
    insitu_medians = struct();
    if isfield(correlation_results, 'invivo_vs_insitu')
        fprintf('  Extracting in situ medians from correlation results...\n');
        insitu_medians = extract_insitu_medians_from_correlation(correlation_results.invivo_vs_insitu, ...
            brain_folders, invivo_path);
    end
    
    temporal_ratios = struct();
    for b = 1:num_brains
        brain_folder = brain_folders{b};
        brain_name = brain_names{b};
        
        % Find latest TableSummaryMPMs file
        analysis_folder = fullfile(brain_folder, '250515_Analysis');
        if ~exist(analysis_folder, 'dir')
            warning('Analysis folder not found for %s. Skipping.', brain_name);
            continue;
        end
        
        table_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat'));
        if isempty(table_files)
            table_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_wTS.mat'));
        end
        
        if isempty(table_files)
            warning('TableSummaryMPMs file not found for %s. Skipping.', brain_name);
            continue;
        end
        
        [~, idx_latest] = max([table_files.datenum]);
        table_file = fullfile(table_files(idx_latest).folder, table_files(idx_latest).name);
        fprintf('  Loading: %s\n', table_files(idx_latest).name);
        
        try
            load(table_file, 'TableTissue');
            
            % Extract median ratios for each comparison
            for c = 1:size(comparisons, 1)
                comp_name = comparisons{c, 1};
                % For invivo_vs_insitu, compute once for all brains (same ratio for all)
                if contains(comp_name, 'invivo')
                    % Store in a special 'all' field since it's the same for all brains
                    if ~isfield(temporal_ratios, comp_name)
                        temporal_ratios.(comp_name) = struct();
                    end
                    if ~isfield(temporal_ratios.(comp_name), 'all')
                        temporal_ratios.(comp_name).all = ...
                            extract_median_ratios(TableTissue, comp_name, 'all', invivo_table, insitu_medians);
                    end
                    % Copy to each brain for consistency
                    temporal_ratios.(comp_name).(brain_name) = temporal_ratios.(comp_name).all;
                else
                    temporal_ratios.(comp_name).(brain_name) = ...
                        extract_median_ratios(TableTissue, comp_name, brain_name, invivo_table, insitu_medians);
                end
            end
        catch ME
            warning('Error loading TableTissue from %s: %s', table_file, ME.message);
        end
    end
    
    % ---------------------------------------------------------------------
    % Step 3: Load temporal model functions from Fitted_Params
    % ---------------------------------------------------------------------
    fprintf('\n[3/4] Loading temporal model functions from Fitted_Params...\n');
    
    temporal_models = struct();
    fitted_params_file = dir(fullfile(results_folder, '*_Fitted_Params.mat'));
    if isempty(fitted_params_file)
        warning('Fitted_Params.mat not found in %s. Temporal model comparisons will be skipped.', results_folder);
    else
        [~, idx_latest] = max([fitted_params_file.datenum]);
        params_file = fullfile(fitted_params_file(idx_latest).folder, fitted_params_file(idx_latest).name);
        fprintf('  Loading: %s\n', fitted_params_file(idx_latest).name);
        
        try
            load(params_file, 'Fitted_Params');
            if isfield(Fitted_Params, 'FittedModels_Functions_Sorted')
                temporal_models.functions = Fitted_Params.FittedModels_Functions_Sorted;
                temporal_models.contrast_order = {'R1', 'R2s', 'MTsat', 'A'};
                temporal_models.tissue_order = {'dGM', 'cGM', 'WM'};
            elseif isfield(Fitted_Params, 'FittedModels_functions_Sorted')
                temporal_models.functions = Fitted_Params.FittedModels_functions_Sorted;
                temporal_models.contrast_order = {'R1', 'R2s', 'MTsat', 'A'};
                temporal_models.tissue_order = {'dGM', 'cGM', 'WM'};
            else
                warning('FittedModels_Functions_Sorted or FittedModels_functions_Sorted not found in Fitted_Params. Temporal model comparisons will be skipped.');
            end
        catch ME
            warning('Error loading Fitted_Params from %s: %s', params_file, ME.message);
        end
    end
    
    % ---------------------------------------------------------------------
    % Step 4: Compute differences per specimen and across all specimens
    % ---------------------------------------------------------------------
    fprintf('\n[4/4] Computing differences...\n');
    
    % Initialize difference matrices
    % Structure: differences.(comparison).(contrast).(tissue).(brain_name or 'all')
    differences = struct();
    
    for c = 1:size(comparisons, 1)
        comp_name = comparisons{c, 1};
        if ~isfield(spatial_slopes, comp_name)
            continue;
        end
        
        differences.(comp_name) = struct();
        
        for m = 1:numel(contrasts)
            contrast = contrasts{m};
            differences.(comp_name).(contrast) = struct();
            
            for t = 1:numel(tissue_classes)
                tissue = tissue_classes{t};
                differences.(comp_name).(contrast).(tissue) = struct();
                
                % Collect per-brain differences
                per_brain_diffs = [];
                per_brain_names = {};
                
                for b = 1:num_brains
                    brain_name = brain_names{b};
                    
                    % Get spatial slope
                    spatial_slope = NaN;
                    % For invivo_vs_insitu, use mean tissue-specific slope (same for all brains)
                    if contains(comp_name, 'invivo')
                        % For invivo_vs_insitu, use mean tissue-specific slopes
                        if isfield(spatial_slopes.(comp_name), 'mean') && ...
                           isfield(spatial_slopes.(comp_name).mean, contrast)
                            contrast_data = spatial_slopes.(comp_name).mean.(contrast);
                            % Check if it's a struct (tissue-specific) or scalar (whole-brain)
                            if isstruct(contrast_data) && isfield(contrast_data, tissue)
                                % Tissue-specific slope available
                                spatial_slope = contrast_data.(tissue);
                            elseif ~isstruct(contrast_data)
                                % Whole-brain slope (scalar) - use for all tissues
                                spatial_slope = contrast_data;
                            end
                        end
                    else
                        % For other comparisons, use per-brain slopes
                        if isfield(spatial_slopes.(comp_name), brain_name)
                            if isfield(spatial_slopes.(comp_name).(brain_name), contrast)
                                contrast_data = spatial_slopes.(comp_name).(brain_name).(contrast);
                                % Check if it's a struct (tissue-specific) or scalar (whole-brain)
                                if isstruct(contrast_data)
                                    % Tissue-class-specific slopes available
                                    if isfield(contrast_data, tissue)
                                        spatial_slope = contrast_data.(tissue);
                                    end
                                else
                                    % Whole-brain slope (scalar) - use for all tissues
                                    spatial_slope = contrast_data;
                                end
                            end
                        end
                    end
                    
                    % Get temporal ratio
                    temporal_ratio = NaN;
                    if isfield(temporal_ratios, comp_name)
                        % For invivo_vs_insitu, use 'all' field (same for all brains)
                        if contains(comp_name, 'invivo') && isfield(temporal_ratios.(comp_name), 'all')
                            if isfield(temporal_ratios.(comp_name).all, contrast)
                                if isfield(temporal_ratios.(comp_name).all.(contrast), tissue)
                                    temporal_ratio = temporal_ratios.(comp_name).all.(contrast).(tissue);
                                end
                            end
                        elseif isfield(temporal_ratios.(comp_name), brain_name)
                            if isfield(temporal_ratios.(comp_name).(brain_name), contrast)
                                if isfield(temporal_ratios.(comp_name).(brain_name).(contrast), tissue)
                                    temporal_ratio = temporal_ratios.(comp_name).(brain_name).(contrast).(tissue);
                                end
                            end
                        end
                    end
                    
                    % Compute difference if both values are available
                    if ~isnan(spatial_slope) && ~isnan(temporal_ratio) && temporal_ratio ~= 0
                        diff_pct = (spatial_slope - temporal_ratio) / temporal_ratio * 100;
                        per_brain_diffs = [per_brain_diffs; diff_pct];
                        per_brain_names{end+1} = brain_name;
                        differences.(comp_name).(contrast).(tissue).(brain_name) = diff_pct;
                    end
                end
                
                % Compute across-all-brains statistics
                if ~isempty(per_brain_diffs)
                    differences.(comp_name).(contrast).(tissue).all_mean = mean(per_brain_diffs);
                    differences.(comp_name).(contrast).(tissue).all_std = std(per_brain_diffs);
                    differences.(comp_name).(contrast).(tissue).all_values = per_brain_diffs;
                    fprintf('    %s %s %s: mean=%.2f%%, n=%d\n', comp_name, contrast, tissue, ...
                        mean(per_brain_diffs), numel(per_brain_diffs));
                else
                    fprintf('    %s %s %s: No data available', comp_name, contrast, tissue);
                    % Debug: check why no data for WM
                    if strcmp(tissue, 'WM')
                        fprintf(' (WM debug: ');
                        % Check if we have any spatial slopes for WM
                        has_any_spatial = false;
                        for b = 1:num_brains
                            brain_name = brain_names{b};
                            if isfield(spatial_slopes.(comp_name), brain_name) && ...
                               isfield(spatial_slopes.(comp_name).(brain_name), contrast)
                                contrast_data = spatial_slopes.(comp_name).(brain_name).(contrast);
                                if isstruct(contrast_data) && isfield(contrast_data, tissue)
                                    has_any_spatial = true;
                                    fprintf('spatial=%.3f, ', contrast_data.(tissue));
                                    break;
                                elseif ~isstruct(contrast_data)
                                    has_any_spatial = true;
                                    fprintf('spatial_wholebrain=%.3f, ', contrast_data);
                                    break;
                                end
                            end
                        end
                        if ~has_any_spatial && contains(comp_name, 'invivo') && ...
                           isfield(spatial_slopes.(comp_name), 'mean') && ...
                           isfield(spatial_slopes.(comp_name).mean, contrast)
                            contrast_data = spatial_slopes.(comp_name).mean.(contrast);
                            if isstruct(contrast_data) && isfield(contrast_data, tissue)
                                has_any_spatial = true;
                                fprintf('spatial_mean=%.3f, ', contrast_data.(tissue));
                            end
                        end
                        % Check temporal ratio
                        has_any_temporal = false;
                        if isfield(temporal_ratios, comp_name)
                            if contains(comp_name, 'invivo') && isfield(temporal_ratios.(comp_name), 'all')
                                if isfield(temporal_ratios.(comp_name).all, contrast) && ...
                                   isfield(temporal_ratios.(comp_name).all.(contrast), tissue)
                                    has_any_temporal = true;
                                    fprintf('temporal=%.3f', temporal_ratios.(comp_name).all.(contrast).(tissue));
                                end
                            elseif num_brains > 0 && isfield(temporal_ratios.(comp_name), brain_names{1})
                                if isfield(temporal_ratios.(comp_name).(brain_names{1}), contrast) && ...
                                   isfield(temporal_ratios.(comp_name).(brain_names{1}).(contrast), tissue)
                                    has_any_temporal = true;
                                    fprintf('temporal=%.3f', temporal_ratios.(comp_name).(brain_names{1}).(contrast).(tissue));
                                end
                            end
                        end
                        if ~has_any_spatial
                            fprintf('NO_SPATIAL');
                        end
                        if ~has_any_temporal
                            fprintf('NO_TEMPORAL');
                        end
                        fprintf(')');
                    end
                    fprintf('\n');
                end
                
                % For fixation comparisons (day 30, day 90), also compute with temporal model
                if contains(comp_name, 'day30') || contains(comp_name, 'day90')
                    if isfield(temporal_models, 'functions')
                        % Extract day from comparison name
                        if contains(comp_name, 'day30')
                            target_day = 30;
                            ref_day = 0;
                        else
                            target_day = 90;
                            ref_day = 0;
                        end
                        
                        % Get model predictions
                        contrast_idx = find(strcmp(temporal_models.contrast_order, contrast));
                        tissue_idx = find(strcmp(temporal_models.tissue_order, tissue));
                        
                        if ~isempty(contrast_idx) && ~isempty(tissue_idx) && ...
                           contrast_idx <= size(temporal_models.functions, 1) && ...
                           tissue_idx <= size(temporal_models.functions, 2)
                            
                            model_func = temporal_models.functions{contrast_idx, tissue_idx};
                            if isa(model_func, 'function_handle')
                                try
                                    pred_ref = model_func(ref_day);
                                    pred_target = model_func(target_day);
                                    model_ratio = pred_target / pred_ref;
                                    
                                    % Compute difference between spatial slope and model ratio
                                    if ~isnan(spatial_slope) && ~isnan(model_ratio) && model_ratio ~= 0
                                        model_diff_pct = (spatial_slope - model_ratio) / model_ratio * 100;
                                        
                                        % Collect per-brain model differences
                                        per_brain_model_diffs = [];
                                        for b = 1:num_brains
                                            brain_name = brain_names{b};
                                            if isfield(differences.(comp_name).(contrast).(tissue), brain_name)
                                                % Use the same spatial slope we used for median ratio comparison
                                                if isfield(spatial_slopes.(comp_name), brain_name) && ...
                                                   isfield(spatial_slopes.(comp_name).(brain_name), contrast)
                                                    contrast_data = spatial_slopes.(comp_name).(brain_name).(contrast);
                                                    if isstruct(contrast_data) && isfield(contrast_data, tissue)
                                                        spatial_slope_b = contrast_data.(tissue);
                                                    elseif ~isstruct(contrast_data)
                                                        spatial_slope_b = contrast_data;
                                                    else
                                                        continue;
                                                    end
                                                    
                                                    if ~isnan(spatial_slope_b) && ~isnan(model_ratio) && model_ratio ~= 0
                                                        model_diff_pct_b = (spatial_slope_b - model_ratio) / model_ratio * 100;
                                                        per_brain_model_diffs = [per_brain_model_diffs; model_diff_pct_b];
                                                    end
                                                end
                                            end
                                        end
                                        
                                        if ~isempty(per_brain_model_diffs)
                                            differences.(comp_name).(contrast).(tissue).all_model_mean = mean(per_brain_model_diffs);
                                            differences.(comp_name).(contrast).(tissue).all_model_std = std(per_brain_model_diffs);
                                            differences.(comp_name).(contrast).(tissue).all_model_values = per_brain_model_diffs;
                                        end
                                    end
                                catch ME
                                    % Model evaluation failed, skip
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    
    % Store results
    comparison_results.spatial_slopes = spatial_slopes;
    comparison_results.temporal_ratios = temporal_ratios;
    comparison_results.differences = differences;
    
    % ---------------------------------------------------------------------
    % Step 5: Create figures
    % ---------------------------------------------------------------------
    fprintf('\n[5/5] Creating figures...\n');
    
    create_figure_1_all_brains(differences, comparisons, tissue_classes, contrasts, contrast_labels, spatial_slope_SEs, output_dir);
    create_figure_2_per_brain(differences, comparisons, tissue_classes, contrasts, contrast_labels, brain_names, output_dir);
    create_figure_3_insitu_reference(brain_folders, brain_names, contrasts, contrast_labels, output_dir);
    
    fprintf('\n===============================================================\n');
    fprintf('Analysis complete!\n');
    fprintf('===============================================================\n');
end

function insitu_medians = extract_insitu_medians_from_correlation(corr_data, brain_folders, invivo_path)
% Extract in situ medians per tissue class from correlation results
%   Uses registered in situ volumes and in vivo TPMs to extract medians
    
    insitu_medians = struct();
    tissue_classes = {'dGM', 'cGM', 'WM'};
    contrasts = {'R1', 'R2s', 'MTsat'};
    
    try
        % Load registered in situ volumes from Results/InSitu2MNI/
        results_folder = fullfile(fileparts(mfilename('fullpath')), '..', 'Results', 'InSitu2MNI');
        if ~exist(results_folder, 'dir')
            warning('InSitu2MNI folder not found. Cannot extract in situ medians.');
            return;
        end
        
        % Load TPMs from InVivo_3T/Segmentation/
        tpm_dir = fullfile(invivo_path, 'Segmentation');
        c1_files = dir(fullfile(tpm_dir, 'c1*_brain_masked.nii'));  % cGM
        c2_files = dir(fullfile(tpm_dir, 'c2*_brain_masked.nii'));  % WM
        c3_files = dir(fullfile(tpm_dir, 'c3*_brain_masked.nii'));  % dGM
        
        if isempty(c1_files) || isempty(c2_files) || isempty(c3_files)
            warning('TPM files not found in %s. Cannot extract in situ medians.', tpm_dir);
            return;
        end
        
        fprintf('  Loading TPMs: %s, %s, %s\n', c1_files(1).name, c2_files(1).name, c3_files(1).name);
        
        % Load TPMs
        c1_info = niftiinfo(fullfile(c1_files(1).folder, c1_files(1).name));
        c1_tpm = double(niftiread(c1_info));
        c2_info = niftiinfo(fullfile(c2_files(1).folder, c2_files(1).name));
        c2_tpm = double(niftiread(c2_info));
        c3_info = niftiinfo(fullfile(c3_files(1).folder, c3_files(1).name));
        c3_tpm = double(niftiread(c3_info));
        
        % Create binary masks (threshold = 0.8)
        tpm_threshold = 0.8;
        mask_cGM = c1_tpm > tpm_threshold;
        mask_WM = c2_tpm > tpm_threshold;
        mask_dGM = c3_tpm > tpm_threshold;
        
        % Load registered in situ volumes for each contrast
        all_medians = struct();
        for m = 1:numel(contrasts)
            contrast = contrasts{m};
            all_medians.(contrast) = struct('dGM', [], 'cGM', [], 'WM', []);
            
            % Find registered in situ files
            if strcmp(contrast, 'R1')
                pattern = '*_R1_insitu2MNI.nii';
            elseif strcmp(contrast, 'R2s')
                pattern = '*_R2s_insitu2MNI.nii';
            elseif strcmp(contrast, 'MTsat')
                pattern = '*_MTsat_insitu2MNI.nii';
            else
                continue;
            end
            
            insitu_files = dir(fullfile(results_folder, pattern));
            if isempty(insitu_files)
                continue;
            end
            
            % Load and extract medians from all brains
            for f = 1:numel(insitu_files)
                insitu_file = fullfile(insitu_files(f).folder, insitu_files(f).name);
                insitu_info = niftiinfo(insitu_file);
                insitu_vol = double(niftiread(insitu_info));
                
                % Resize masks if needed
                if ~isequal(size(insitu_vol), size(mask_dGM))
                    mask_dGM_resized = imresize3(double(mask_dGM), size(insitu_vol), 'nearest') > 0.5;
                    mask_cGM_resized = imresize3(double(mask_cGM), size(insitu_vol), 'nearest') > 0.5;
                    mask_WM_resized = imresize3(double(mask_WM), size(insitu_vol), 'nearest') > 0.5;
                else
                    mask_dGM_resized = mask_dGM;
                    mask_cGM_resized = mask_cGM;
                    mask_WM_resized = mask_WM;
                end
                
                % Extract medians per tissue class
                insitu_dGM = insitu_vol(mask_dGM_resized);
                insitu_cGM = insitu_vol(mask_cGM_resized);
                insitu_WM = insitu_vol(mask_WM_resized);
                
                % Remove zeros and NaNs
                insitu_dGM = insitu_dGM(insitu_dGM ~= 0 & isfinite(insitu_dGM));
                insitu_cGM = insitu_cGM(insitu_cGM ~= 0 & isfinite(insitu_cGM));
                insitu_WM = insitu_WM(insitu_WM ~= 0 & isfinite(insitu_WM));
                
                if ~isempty(insitu_dGM)
                    all_medians.(contrast).dGM = [all_medians.(contrast).dGM; insitu_dGM];
                end
                if ~isempty(insitu_cGM)
                    all_medians.(contrast).cGM = [all_medians.(contrast).cGM; insitu_cGM];
                end
                if ~isempty(insitu_WM)
                    all_medians.(contrast).WM = [all_medians.(contrast).WM; insitu_WM];
                end
            end
        end
        
        % Compute median across all brains per tissue class
        for m = 1:numel(contrasts)
            contrast = contrasts{m};
            insitu_medians.(contrast) = struct();
            for t = 1:numel(tissue_classes)
                tissue = tissue_classes{t};
                if ~isempty(all_medians.(contrast).(tissue))
                    insitu_medians.(contrast).(tissue) = median(all_medians.(contrast).(tissue));
                else
                    insitu_medians.(contrast).(tissue) = NaN;
                end
            end
        end
        
        fprintf('  Extracted in situ medians: R1 (dGM=%.3f, cGM=%.3f, WM=%.3f), R2s (dGM=%.3f, cGM=%.3f, WM=%.3f), MTsat (dGM=%.3f, cGM=%.3f, WM=%.3f)\n', ...
            insitu_medians.R1.dGM, insitu_medians.R1.cGM, insitu_medians.R1.WM, ...
            insitu_medians.R2s.dGM, insitu_medians.R2s.cGM, insitu_medians.R2s.WM, ...
            insitu_medians.MTsat.dGM, insitu_medians.MTsat.cGM, insitu_medians.MTsat.WM);
    catch ME
        warning('Error extracting in situ medians: %s', ME.message);
    end
end

function ratios = extract_median_ratios(TableTissue, comp_name, brain_name, invivo_table, insitu_medians)
% Extract median ratios from TableTissue for a specific comparison
%   For invivo_vs_insitu, uses invivo_table.table (CohortInVivo_Table) and insitu_medians
    
    ratios = struct();
    tissue_classes = {'dGM', 'cGM', 'WM'};
    contrasts = {'R1', 'R2s', 'MTsat'};
    contrast_table_names = {'R_1', 'R_2*', 'MTsat'};
    
    % Timepoint extraction will be handled directly in the switch statement below
    
    % Filter table for this brain (or use all rows if brain_name is 'all')
    if strcmp(brain_name, 'all')
        % For invivo_vs_insitu, use all rows (we'll compute median across all brains)
        brain_table = TableTissue;
    else
        % Check if Brain_Name column exists, otherwise use all rows (table is per-brain)
        if ismember('Brain_Name', TableTissue.Properties.VariableNames)
            brain_table = TableTissue(strcmpi(string(TableTissue.Brain_Name), brain_name), :);
        elseif ismember('FolderName', TableTissue.Properties.VariableNames)
            % Try to match using FolderName (extract brain name from folder paths)
            % This is a fallback - ideally the table should have Brain_Name
            brain_table = TableTissue;  % Use all rows since table is per-brain folder
        else
            % No brain identifier column - assume table is already filtered for this brain
            brain_table = TableTissue;
        end
    end
    
    if isempty(brain_table)
        return;
    end
    
    for m = 1:numel(contrasts)
        contrast = contrasts{m};
        contrast_table = contrast_table_names{m};
        ratios.(contrast) = struct();
        
        contrast_table_data = brain_table(strcmpi(string(brain_table.("MPM-Contrast")), contrast_table), :);
        if isempty(contrast_table_data)
            continue;
        end
        
        for t = 1:numel(tissue_classes)
            tissue = tissue_classes{t};
            tissue_table_data = contrast_table_data(strcmpi(string(contrast_table_data.ROI), tissue), :);
            if isempty(tissue_table_data)
                continue;
            end
            
            % Get timepoints based on comparison
            if contains(comp_name, 'invivo')
                % In vivo vs In situ: use in vivo reference table and in situ medians from correlation
                if isfield(invivo_table, 'table') && ~isempty(invivo_table.table) && ...
                   isfield(insitu_medians, contrast) && isfield(insitu_medians.(contrast), tissue)
                    % Get in vivo mean value
                    threshold_val = invivo_table.threshold;
                    contrast_table = contrast_table_names{m};
                    tissue_name_table = tissue;  % dGM, cGM, WM
                    
                    % Filter in vivo table
                    % Check column names (may be "Tissue Class" or "ROI")
                    tissue_col_name = 'Tissue Class';
                    if ~ismember(tissue_col_name, invivo_table.table.Properties.VariableNames)
                        tissue_col_name = 'ROI';
                    end
                    
                    invivo_rows = invivo_table.table.Threshold == threshold_val & ...
                                  strcmpi(string(invivo_table.table.("MPM-Contrast")), contrast_table) & ...
                                  strcmpi(string(invivo_table.table.(tissue_col_name)), tissue_name_table);
                    
                    if any(invivo_rows)
                        % Check if column is Mean_Region or Mean_mean_region
                        if ismember('Mean_Region', invivo_table.table.Properties.VariableNames)
                            invivo_mean = mean(invivo_table.table.Mean_Region(invivo_rows));
                        elseif ismember('Mean_mean_region', invivo_table.table.Properties.VariableNames)
                            invivo_mean = mean(invivo_table.table.Mean_mean_region(invivo_rows));
                        else
                            invivo_mean = NaN;
                        end
                    else
                        invivo_mean = NaN;
                    end
                    
                    % Get in situ median from correlation results (median across all brains)
                    insitu_median = insitu_medians.(contrast).(tissue);
                    
                    if ~isnan(insitu_median) && ~isnan(invivo_mean) && invivo_mean ~= 0 && insitu_median ~= 0
                        ratios.(contrast).(tissue) = insitu_median / invivo_mean;
                    end
                end
                continue;  % Skip to next tissue/contrast
            elseif contains(comp_name, 'insitu_vs_firstPFA')
                % In situ: Fixative is 'In-Situ' or 'in situ'
                time1_mask = strcmpi(string(tissue_table_data.Fixative), 'In-Situ') | ...
                            strcmpi(string(tissue_table_data.Fixative), 'in situ');
                time1_data = tissue_table_data(time1_mask, :);
                % First PFA: Fixative is 'PFA' and Time is close to 0
                time2_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                            abs(tissue_table_data.Time) < 1;
                time2_data = tissue_table_data(time2_mask, :);
            elseif contains(comp_name, 'day30')
                % First PFA: Fixative is 'PFA' and Time is close to 0
                time1_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                            abs(tissue_table_data.Time) < 1;
                time1_data = tissue_table_data(time1_mask, :);
                % Day 30: Fixative is 'PFA' and Time is close to 30
                time2_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                            abs(tissue_table_data.Time - 30) < 5;
                time2_data = tissue_table_data(time2_mask, :);
            elseif contains(comp_name, 'day90')
                % First PFA: Fixative is 'PFA' and Time is close to 0
                time1_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                            abs(tissue_table_data.Time) < 1;
                time1_data = tissue_table_data(time1_mask, :);
                % Day 90: Fixative is 'PFA' and Time is close to 90
                time2_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                            abs(tissue_table_data.Time - 90) < 5;
                time2_data = tissue_table_data(time2_mask, :);
            else % lastPFA_vs_PBS
                % Last PFA: Fixative is 'PFA', get the one with maximum Time
                pfa_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA');
                if any(pfa_mask)
                    pfa_data = tissue_table_data(pfa_mask, :);
                    [~, max_idx] = max(pfa_data.Time);
                    time1_data = pfa_data(max_idx, :);
                else
                    time1_data = [];
                end
                % PBS: Fixative is 'PBS'
                time2_mask = strcmpi(string(tissue_table_data.Fixative), 'PBS');
                time2_data = tissue_table_data(time2_mask, :);
            end
            
            if ~isempty(time1_data) && ~isempty(time2_data)
                % Get median values
                median1 = median(time1_data.Median_Region);
                median2 = median(time2_data.Median_Region);
                
                if median1 ~= 0 && ~isnan(median1) && ~isnan(median2)
                    ratios.(contrast).(tissue) = median2 / median1;
                end
            end
        end
    end
end

function create_figure_1_all_brains(differences, comparisons, tissue_classes, contrasts, contrast_labels, spatial_slope_SEs, output_dir)
% Figure 1: Separate figure for each tissue class showing % differences across ALL brains
%   FILLED markers = difference between spatial slope and temporal median ratio
%   HOLLOW markers = difference between spatial slope and temporal model prediction (only for day30/day90)
    
    % Use Brewer colors for contrasts (sequential scheme, 3 colors) - DARKER version
    % Using BuGn scheme from ColorBrewer but make it darker
    try
        contrast_colors_raw = brewermap(3, 'BuGn');  % R1, R2s, MTsat
        % Darken colors by reducing brightness
        contrast_colors = contrast_colors_raw * 0.7;  % Make 30% darker
    catch
        % Fallback if brewermap not available - use darker colors
        contrast_colors = [0.15 0.45 0.6; 0.2 0.55 0.45; 0.25 0.65 0.3];  % Darker blue-green gradient
    end
    
    % Check if model comparisons exist
    has_model = false;
    for c = 1:size(comparisons, 1)
        comp_name = comparisons{c, 1};
        if (contains(comp_name, 'day30') || contains(comp_name, 'day90'))
            has_model = true;
            break;
        end
    end
    
    % Create separate figure for each tissue class
    for t_idx = 1:numel(tissue_classes)
        tissue = tissue_classes{t_idx};
        
        fig = figure;
        set(fig, get_default_figure_settings());
        set(fig, 'Position', [100 100 1200 600]);  % Single plot with legend
        clf(fig);  % Clear any existing axes
        ax = axes('Parent', fig);
        axes(ax);  % Make it the current axes
        ax.Position = [0.1 0.15 0.85 0.75];  % Leave space for legend at bottom
        hold(ax, 'on');
        
        fprintf('  Creating figure for %s...\n', tissue);
        
        x_pos = 1;
        x_labels = {};
        x_ticks = [];
        
        for c = 1:size(comparisons, 1)
            comp_name = comparisons{c, 1};
            comp_label = comparisons{c, 2};
            
            if ~isfield(differences, comp_name)
                continue;
            end
            
            % Collect values for all contrasts
            for m = 1:numel(contrasts)
                contrast = contrasts{m};
                
                % Plot FILLED marker: difference between spatial slope and temporal median ratio
                if isfield(differences.(comp_name), contrast) && ...
                   isfield(differences.(comp_name).(contrast), tissue) && ...
                   isfield(differences.(comp_name).(contrast).(tissue), 'all_mean')
                    
                    mean_val = differences.(comp_name).(contrast).(tissue).all_mean;
                    
                    % Plot filled marker (median ratio comparison)
                    x_offset = (m - 2) * 0.15;  % Spread points around x_pos
                    h = plot(ax, x_pos + x_offset, mean_val, 'o', ...
                        'Color', contrast_colors(m, :), 'MarkerSize', 14, 'LineWidth', 2.5, ...
                        'MarkerFaceColor', contrast_colors(m, :), 'MarkerEdgeColor', contrast_colors(m, :));
                    fprintf('    Plotted %s %s: x=%.2f, y=%.2f\n', comp_name, contrast, x_pos + x_offset, mean_val);
                end
                % Removed debug output - was causing text condensation in figure
                
                % For fixation comparisons, also plot HOLLOW marker: difference between spatial slope and temporal model
                if (contains(comp_name, 'day30') || contains(comp_name, 'day90')) && ...
                   isfield(differences.(comp_name), contrast) && ...
                   isfield(differences.(comp_name).(contrast), tissue) && ...
                   isfield(differences.(comp_name).(contrast).(tissue), 'all_model_mean')
                    
                    mean_model = differences.(comp_name).(contrast).(tissue).all_model_mean;
                    
                    % Plot hollow marker (model comparison) - offset to the right
                    x_offset = (m - 2) * 0.15;
                    plot(ax, x_pos + x_offset + 0.3, mean_model, 's', ...
                        'Color', contrast_colors(m, :), 'MarkerSize', 12, 'LineWidth', 2.5, ...
                        'MarkerFaceColor', 'none', 'MarkerEdgeColor', contrast_colors(m, :));
                end
            end
            
            x_labels{end+1} = comp_label;
            x_ticks(end+1) = x_pos;
            x_pos = x_pos + 1;
        end
        
        % Set axis limits - ensure valid range even if no data
        if x_pos > 1
            xlim(ax, [0.5, x_pos - 0.5]);
            xticks(ax, x_ticks);
            xticklabels(ax, x_labels);
        else
            % No data - set default range
            xlim(ax, [0.5, 1.5]);
            xticks(ax, 1);
            xticklabels(ax, {'No data'});
        end
        xtickangle(ax, 45);
        
        % Set y-axis limits based on plotted data
        if x_pos > 1
            % Get all plotted y-values to set appropriate y-limits
            % Don't use drawnow here as it might cause refresh issues
            all_children = ax.Children;
            y_vals = [];
            for i = 1:numel(all_children)
                if isa(all_children(i), 'matlab.graphics.chart.primitive.Line')
                    y_data = all_children(i).YData;
                    if ~isempty(y_data) && any(isfinite(y_data))
                        y_vals = [y_vals, y_data(isfinite(y_data))];
                    end
                end
            end
            if ~isempty(y_vals) && numel(y_vals) > 0
                y_margin = max(abs(y_vals)) * 0.15;
                if y_margin == 0
                    y_margin = 10;  % Default margin if all values are the same
                end
                ylim(ax, [min(y_vals) - y_margin, max(y_vals) + y_margin]);
            else
                % If no data was plotted, set a reasonable default range
                ylim(ax, [-50, 100]);
            end
        else
            ylim(ax, [-50, 100]);  % Default range
        end
        
        ylabel(ax, 'Difference (%)', 'FontSize', 20, 'FontWeight', 'bold');
        xlabel(ax, 'Comparison', 'FontSize', 20, 'FontWeight', 'bold');
        title(ax, tissue, 'FontSize', 20, 'FontWeight', 'bold');
        grid(ax, 'on');
        grid(ax, 'minor');
        box(ax, 'off');
        
        % Set tick label font sizes
        ax.FontSize = 20;
        ax.FontWeight = 'bold';
        
        % Zero line
        yline(ax, 0, 'k--', 'LineWidth', 1);
        
        % Add reference lines at ±10% and ±30% if data range allows
        y_lims = ylim(ax);
        if y_lims(2) >= 10 || y_lims(1) <= -10
            yline(ax, 10, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
            yline(ax, -10, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
        end
        if y_lims(2) >= 30 || y_lims(1) <= -30
            yline(ax, 30, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
            yline(ax, -30, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
        end
        
        hold(ax, 'off');
        
        % Create legend AFTER releasing hold and setting all properties
        warning('off', 'MATLAB:legend:IgnoringExtraEntries');
        try
            % Get existing plot handles from the axes
            all_children = ax.Children;
            plot_handles = [];
            for i = 1:numel(all_children)
                if isa(all_children(i), 'matlab.graphics.chart.primitive.Line')
                    % Skip yline objects (reference lines)
                    if ~isempty(all_children(i).Marker) && ~strcmp(all_children(i).Marker, 'none')
                        plot_handles(end+1) = all_children(i);
                    end
                end
            end
            
            % Create legend entries
            legend_entries = {};
            legend_handles = [];
            
            % Use first plot handles for contrasts (filled circles)
            if numel(plot_handles) >= numel(contrasts)
                for m = 1:numel(contrasts)
                    legend_handles(end+1) = plot_handles(m);
                    legend_entries{end+1} = [contrast_labels{m} ' (vs median)'];
                end
            else
                % Create dummy handles if we don't have enough
                for m = 1:numel(contrasts)
                    h1 = plot(ax, NaN, NaN, 'o', 'Color', contrast_colors(m, :), 'MarkerSize', 10, ...
                        'LineWidth', 2, 'MarkerFaceColor', contrast_colors(m, :), ...
                        'MarkerEdgeColor', contrast_colors(m, :), 'Visible', 'off');
                    legend_handles(end+1) = h1;
                    legend_entries{end+1} = [contrast_labels{m} ' (vs median)'];
                end
            end
            
            % Hollow square for model (if any model comparisons exist)
            if has_model
                % Look for square markers in plot handles
                found_square = false;
                for i = 1:numel(plot_handles)
                    if strcmp(plot_handles(i).Marker, 's')
                        legend_handles(end+1) = plot_handles(i);
                        legend_entries{end+1} = 'Model prediction';
                        found_square = true;
                        break;
                    end
                end
                if ~found_square
                    h2 = plot(ax, NaN, NaN, 's', 'Color', [0.5 0.5 0.5], 'MarkerSize', 10, ...
                        'LineWidth', 2, 'MarkerFaceColor', 'none', 'MarkerEdgeColor', [0.5 0.5 0.5], 'Visible', 'off');
                    legend_handles(end+1) = h2;
                    legend_entries{end+1} = 'Model prediction';
                end
            end
            
            % Create legend at bottom - use 'south' instead of 'southoutside' to avoid axes refresh
            if ~isempty(legend_handles)
                leg = legend(ax, legend_handles, legend_entries, 'Orientation', 'horizontal', 'Location', 'south');
                leg.FontSize = 12;
                leg.FontWeight = 'normal';
                leg.Visible = 'on';
            end
        catch ME
            warning('Legend creation failed for %s: %s', tissue, ME.message);
        end
        warning('on', 'MATLAB:legend:IgnoringExtraEntries');
        
        % Save figure
        if ~isempty(output_dir)
            fig_name = fullfile(output_dir, [datestr(now, 'yymmdd') '_SpatialTemporalComparison_AllBrains_' tissue '.svg']);
            print(fig, fig_name, '-dsvg');
            fprintf('  Saved: %s\n', fig_name);
        end
    end
end

function create_figure_2_per_brain(differences, comparisons, tissue_classes, contrasts, contrast_labels, brain_names, output_dir)
% Figure 2: 3x3 plot (rows: contrasts, columns: tissue classes) showing % differences per brain
%   Uses same brain color mapping as shrinkage correlation figures
    
    fig = figure;
    set(fig, get_default_figure_settings());
    set(fig, 'Position', [100 100 1800 1500]);  % Standard height (no legend space)
    t = tiledlayout(3, 3);  % 3 rows for plots (no legend row)
    t.TileSpacing = 'loose';
    t.Padding = 'tight';
    t.TileIndexing = 'rowmajor';  % Ensure proper tile indexing
    
    % Use Dark2 scheme for brains (same as shrinkage correlation figure)
    % Get all possible brain names in sorted order to ensure consistent color mapping
    all_possible_brains = {'Brain1', 'Brain2', 'Brain3', 'Brain5', 'Brain6'};
    [~, brain_indices] = ismember(brain_names, all_possible_brains);
    
    try
        brain_colors_all = brewermap(5, 'Dark2');  % Get 5 colors (for Brain1,2,3,5,6)
        % Map each brain to its color based on its position in all_possible_brains
        brain_colors = zeros(numel(brain_names), 3);
        for b = 1:numel(brain_names)
            if brain_indices(b) > 0
                brain_colors(b, :) = brain_colors_all(brain_indices(b), :);
            else
                % Fallback if brain name not in standard list
                brain_colors(b, :) = brain_colors_all(mod(b-1, 5)+1, :);
            end
        end
    catch
        % Fallback if brewermap not available
        brain_colors_all = lines(5);
        brain_colors = zeros(numel(brain_names), 3);
        for b = 1:numel(brain_names)
            if brain_indices(b) > 0
                brain_colors(b, :) = brain_colors_all(brain_indices(b), :);
            else
                brain_colors(b, :) = brain_colors_all(mod(b-1, 5)+1, :);
            end
        end
    end
    
    % Marker shapes for different comparisons
    marker_shapes = {'o', 's', '^', 'd', 'v'};
    
    for m = 1:numel(contrasts)
        contrast = contrasts{m};
        
        for t_idx = 1:numel(tissue_classes)
            tissue = tissue_classes{t_idx};
            % Calculate tile number: row = m, column = t_idx
            tile_num = (m - 1) * numel(tissue_classes) + t_idx;
            ax = nexttile(t, tile_num);  % Explicitly specify tile number
            ax.Visible = 'on';  % Ensure axis is visible
            hold(ax, 'on');
            
            x_pos = 1;
            x_labels = {};
            x_ticks = [];
            
            for c = 1:size(comparisons, 1)
                comp_name = comparisons{c, 1};
                comp_label = comparisons{c, 2};
                
                if ~isfield(differences, comp_name) || ...
                   ~isfield(differences.(comp_name), contrast) || ...
                   ~isfield(differences.(comp_name).(contrast), tissue)
                    continue;
                end
                
                % Plot per-brain differences
                brain_x_positions = [];
                for b = 1:numel(brain_names)
                    brain_name = brain_names{b};
                    
                    if isfield(differences.(comp_name).(contrast).(tissue), brain_name)
                        diff_val = differences.(comp_name).(contrast).(tissue).(brain_name);
                        
                        if ~isnan(diff_val)
                            x_offset = (b - (numel(brain_names)+1)/2) * 0.12;
                            brain_x = x_pos + x_offset;
                            brain_x_positions(end+1) = brain_x;
                            
                            % Use darker, more visible markers
                            plot(ax, brain_x, diff_val, 'o', ...
                                'Color', brain_colors(b, :), 'MarkerSize', 12, 'LineWidth', 2.5, ...
                                'MarkerFaceColor', brain_colors(b, :), 'MarkerEdgeColor', brain_colors(b, :));
                        end
                    end
                end
                
                x_labels{end+1} = comp_label;
                x_ticks(end+1) = x_pos;
                x_pos = x_pos + 1;
            end
            
            % Set axis limits - ensure valid range even if no data
            if x_pos > 1
                xlim(ax, [0.5, x_pos - 0.5]);
                xticks(ax, x_ticks);
                xticklabels(ax, x_labels);
            else
                % No data - set default range
                xlim(ax, [0.5, 1.5]);
                xticks(ax, 1);
                xticklabels(ax, {'No data'});
            end
            xtickangle(ax, 45);
            
            if t_idx == 1
                ylabel(ax, contrast_labels{m}, 'FontSize', 20, 'FontWeight', 'bold');
            end
            if m == 1
                title(ax, tissue, 'FontSize', 20, 'FontWeight', 'bold');
            end
            if m == numel(contrasts)
                xlabel(ax, 'Comparison', 'FontSize', 20, 'FontWeight', 'bold');
            end
            
            % Set tick label font sizes
            ax.FontSize = 20;
            ax.FontWeight = 'bold';
            
            grid(ax, 'on');
            grid(ax, 'minor');
            box(ax, 'off');
            
            % Zero line
            yline(ax, 0, 'k--', 'LineWidth', 1);
            
            % Add reference lines at ±10% and ±30% if data range allows
            y_lims = ylim(ax);
            if y_lims(2) >= 10 || y_lims(1) <= -10
                yline(ax, 10, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
                yline(ax, -10, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
            end
            if y_lims(2) >= 30 || y_lims(1) <= -30
                yline(ax, 30, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
                yline(ax, -30, 'k:', 'LineWidth', 0.8, 'Alpha', 0.5);
            end
            
            hold(ax, 'off');
        end
    end
    
    % Ensure all tiles are created by explicitly checking
    all_tiles = findobj(fig, 'Type', 'axes');
    fprintf('  Created %d subplots for Figure 2 (expected 9)\n', numel(all_tiles));
    
    % Save figure (legend removed as requested)
    if ~isempty(output_dir)
        fig_name = fullfile(output_dir, [datestr(now, 'yymmdd') '_SpatialTemporalComparison_PerBrain.svg']);
        print(fig, fig_name, '-dsvg');
        fprintf('  Saved: %s\n', fig_name);
    end
end

function create_figure_3_insitu_reference(brain_folders, brain_names, contrasts, contrast_labels, output_dir)
% Figure 3: 3x4 plot (rows: contrasts, columns: comparisons) showing ratios with in situ as reference
%   Comparisons: In situ vs First PFA, In situ vs Day 30, In situ vs Day 90, In situ vs PBS
%   Pools data across all brains
    
    fprintf('  Creating Figure 3: In situ as reference...\n');
    
    % Define comparisons (all with in situ as reference)
    comparisons = {
        'insitu_vs_firstPFA', 'In situ / First PFA';
        'insitu_vs_day30', 'In situ / Day 30';
        'insitu_vs_day90', 'In situ / Day 90';
        'insitu_vs_PBS', 'In situ / PBS'
    };
    
    % Load data for each brain
    num_brains = numel(brain_folders);
    all_ratios = struct();
    
    for c = 1:size(comparisons, 1)
        comp_name = comparisons{c, 1};
        all_ratios.(comp_name) = struct();
        for m = 1:numel(contrasts)
            contrast = contrasts{m};
            all_ratios.(comp_name).(contrast) = struct('dGM', [], 'cGM', [], 'WM', []);
        end
    end
    
    % Load TableSummaryMPMs for each brain and extract ratios
    for b = 1:num_brains
        brain_folder = brain_folders{b};
        brain_name = brain_names{b};
        
        % Find latest TableSummaryMPMs file
        analysis_folder = fullfile(brain_folder, '250515_Analysis');
        if ~exist(analysis_folder, 'dir')
            warning('Analysis folder not found for %s. Skipping.', brain_name);
            continue;
        end
        
        table_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat'));
        if isempty(table_files)
            table_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_wTS.mat'));
        end
        
        if isempty(table_files)
            warning('TableSummaryMPMs file not found for %s. Skipping.', brain_name);
            continue;
        end
        
        [~, idx_latest] = max([table_files.datenum]);
        table_file = fullfile(table_files(idx_latest).folder, table_files(idx_latest).name);
        
        try
            load(table_file, 'TableTissue');
            
            % Filter table for this brain
            if ismember('Brain_Name', TableTissue.Properties.VariableNames)
                brain_table = TableTissue(strcmpi(string(TableTissue.Brain_Name), brain_name), :);
            else
                brain_table = TableTissue;  % Assume table is per-brain
            end
            
            if isempty(brain_table)
                continue;
            end
            
            % Extract ratios for each comparison
            for c = 1:size(comparisons, 1)
                comp_name = comparisons{c, 1};
                ratios = extract_insitu_reference_ratios(brain_table, comp_name);
                
                % Store ratios for pooling
                for m = 1:numel(contrasts)
                    contrast = contrasts{m};
                    tissue_classes = {'dGM', 'cGM', 'WM'};
                    for t = 1:numel(tissue_classes)
                        tissue = tissue_classes{t};
                        if isfield(ratios, contrast) && isfield(ratios.(contrast), tissue)
                            ratio_val = ratios.(contrast).(tissue);
                            if ~isnan(ratio_val) && ratio_val > 0
                                all_ratios.(comp_name).(contrast).(tissue) = ...
                                    [all_ratios.(comp_name).(contrast).(tissue); ratio_val];
                            end
                        end
                    end
                end
            end
        catch ME
            warning('Error loading TableTissue from %s: %s', table_file, ME.message);
        end
    end
    
    % Create figure
    fig = figure;
    set(fig, get_default_figure_settings());
    set(fig, 'Position', [100 100 2000 1500]);
    t = tiledlayout(3, 4);  % 3 rows (contrasts), 4 columns (comparisons)
    t.TileSpacing = 'loose';
    t.Padding = 'tight';
    t.TileIndexing = 'rowmajor';
    
    % Use Brewer colors for contrasts (sequential scheme, 3 colors)
    try
        contrast_colors_raw = brewermap(3, 'BuGn');  % R1, R2s, MTsat
        contrast_colors = contrast_colors_raw * 0.7;  % Make 30% darker
    catch
        contrast_colors = [0.15 0.45 0.6; 0.2 0.55 0.45; 0.25 0.65 0.3];  % Darker blue-green gradient
    end
    
    tissue_classes = {'dGM', 'cGM', 'WM'};
    
    for m = 1:numel(contrasts)
        contrast = contrasts{m};
        
        for c = 1:size(comparisons, 1)
            comp_name = comparisons{c, 1};
            comp_label = comparisons{c, 2};
            
            % Calculate tile number: row = m, column = c
            tile_num = (m - 1) * size(comparisons, 1) + c;
            ax = nexttile(t, tile_num);
            hold(ax, 'on');
            
            x_pos = 1;
            x_labels = {};
            x_ticks = [];
            
            % Plot data for each tissue class
            for t = 1:numel(tissue_classes)
                tissue = tissue_classes{t};
                
                if isfield(all_ratios, comp_name) && ...
                   isfield(all_ratios.(comp_name), contrast) && ...
                   isfield(all_ratios.(comp_name).(contrast), tissue) && ...
                   ~isempty(all_ratios.(comp_name).(contrast).(tissue))
                    
                    ratio_values = all_ratios.(comp_name).(contrast).(tissue);
                    mean_ratio = mean(ratio_values);
                    
                    % Plot mean ratio as filled circle
                    x_offset = (t - 2) * 0.2;  % Spread tissue classes
                    plot(ax, x_pos + x_offset, mean_ratio, 'o', ...
                        'Color', contrast_colors(m, :), 'MarkerSize', 14, 'LineWidth', 2.5, ...
                        'MarkerFaceColor', contrast_colors(m, :), 'MarkerEdgeColor', contrast_colors(m, :));
                end
            end
            
            x_labels{end+1} = comp_label;
            x_ticks(end+1) = x_pos;
            
            % Set axis properties
            if ~isempty(x_ticks)
                xlim(ax, [0.5, 1.5]);
                xticks(ax, x_ticks);
                xticklabels(ax, x_labels);
            else
                xlim(ax, [0.5, 1.5]);
                xticks(ax, 1);
                xticklabels(ax, {'No data'});
            end
            xtickangle(ax, 45);
            
            % Set y-axis limits based on data
            all_children = ax.Children;
            y_vals = [];
            for i = 1:numel(all_children)
                if isa(all_children(i), 'matlab.graphics.chart.primitive.Line')
                    y_data = all_children(i).YData;
                    if ~isempty(y_data) && any(isfinite(y_data))
                        y_vals = [y_vals, y_data(isfinite(y_data))];
                    end
                end
            end
            if ~isempty(y_vals) && numel(y_vals) > 0
                y_margin = max(abs(y_vals)) * 0.1;
                if y_margin == 0
                    y_margin = 0.1;
                end
                ylim(ax, [min(y_vals) - y_margin, max(y_vals) + y_margin]);
            else
                ylim(ax, [0.5, 1.5]);  % Default range for ratios
            end
            
            % Labels
            if c == 1
                ylabel(ax, contrast_labels{m}, 'FontSize', 20, 'FontWeight', 'bold');
            end
            if m == 1
                title(ax, comp_label, 'FontSize', 20, 'FontWeight', 'bold');
            end
            if m == numel(contrasts)
                xlabel(ax, 'Tissue Class', 'FontSize', 20, 'FontWeight', 'bold');
            end
            
            % Set tick label font sizes
            ax.FontSize = 20;
            ax.FontWeight = 'bold';
            
            grid(ax, 'on');
            grid(ax, 'minor');
            box(ax, 'off');
            
            % Reference line at 1.0 (no change)
            yline(ax, 1.0, 'k--', 'LineWidth', 1);
            
            hold(ax, 'off');
        end
    end
    
    % Save figure
    if ~isempty(output_dir)
        fig_name = fullfile(output_dir, [datestr(now, 'yymmdd') '_SpatialTemporalComparison_InsituReference.svg']);
        print(fig, fig_name, '-dsvg');
        fprintf('  Saved: %s\n', fig_name);
    end
end

function ratios = extract_insitu_reference_ratios(brain_table, comp_name)
% Extract median ratios with in situ as reference from TableTissue
%   Returns ratios.(contrast).(tissue) = median_target / median_insitu
    
    ratios = struct();
    tissue_classes = {'dGM', 'cGM', 'WM'};
    contrasts = {'R1', 'R2s', 'MTsat'};
    contrast_table_names = {'R_1', 'R_2*', 'MTsat'};
    
    for m = 1:numel(contrasts)
        contrast = contrasts{m};
        contrast_table = contrast_table_names{m};
        ratios.(contrast) = struct();
        
        contrast_table_data = brain_table(strcmpi(string(brain_table.("MPM-Contrast")), contrast_table), :);
        if isempty(contrast_table_data)
            continue;
        end
        
        for t = 1:numel(tissue_classes)
            tissue = tissue_classes{t};
            tissue_table_data = contrast_table_data(strcmpi(string(contrast_table_data.ROI), tissue), :);
            if isempty(tissue_table_data)
                continue;
            end
            
            % Get in situ median (reference)
            insitu_mask = strcmpi(string(tissue_table_data.Fixative), 'In-Situ') | ...
                         strcmpi(string(tissue_table_data.Fixative), 'in situ');
            insitu_data = tissue_table_data(insitu_mask, :);
            
            if isempty(insitu_data)
                continue;
            end
            
            insitu_median = median(insitu_data.Median_Region);
            
            if isnan(insitu_median) || insitu_median == 0
                continue;
            end
            
            % Get target timepoint median based on comparison
            if contains(comp_name, 'firstPFA')
                % First PFA: Fixative is 'PFA' and Time is close to 0
                target_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                             abs(tissue_table_data.Time) < 1;
                target_data = tissue_table_data(target_mask, :);
            elseif contains(comp_name, 'day30')
                % Day 30: Fixative is 'PFA' and Time is close to 30
                target_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                             abs(tissue_table_data.Time - 30) < 5;
                target_data = tissue_table_data(target_mask, :);
            elseif contains(comp_name, 'day90')
                % Day 90: Fixative is 'PFA' and Time is close to 90
                target_mask = strcmpi(string(tissue_table_data.Fixative), 'PFA') & ...
                             abs(tissue_table_data.Time - 90) < 5;
                target_data = tissue_table_data(target_mask, :);
            elseif contains(comp_name, 'PBS')
                % PBS: Fixative is 'PBS'
                target_mask = strcmpi(string(tissue_table_data.Fixative), 'PBS');
                target_data = tissue_table_data(target_mask, :);
            else
                target_data = [];
            end
            
            if ~isempty(target_data)
                target_median = median(target_data.Median_Region);
                if ~isnan(target_median) && target_median ~= 0
                    ratios.(contrast).(tissue) = target_median / insitu_median;
                end
            end
        end
    end
end
