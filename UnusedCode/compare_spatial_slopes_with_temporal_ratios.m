function compare_spatial_slopes_with_temporal_ratios(brain_folders, correlation_results, results_folder, invivo_path, output_dir)
%COMPARE_SPATIAL_SLOPES_WITH_TEMPORAL_RATIOS
%   Compare tissue-class-specific spatial correlation slopes with temporal mean ratios
%   from Figure 1 (TableSummaryMPMs) and Figure 2 (Fitted_Params).
%
%   INPUT:
%       brain_folders: cell array of brain folder paths
%       correlation_results: struct with correlation results from voxel-wise functions
%                           Should contain fields for each comparison:
%                           - invivo_vs_insitu
%                           - insitu_vs_firstPFA
%                           - firstPFA_vs_day30
%                           - firstPFA_vs_day90
%                           - lastPFA_vs_PBS
%                           Each should have tissue-class-specific slopes: R1, R2s, MTsat
%                           with subfields: dGM, cGM, WM (each containing .slope)
%       results_folder: path to Results folder (same hierarchy as brain folders)
%       invivo_path: path to in vivo data folder (contains Mean_Sd_CohortInVivo_Table.mat)
%       output_dir: directory to save figures
%
%   OUTPUT:
%       comparison_results: struct with all extracted and computed values

    fprintf('===============================================================\n');
    fprintf('Comparing Spatial Slopes with Temporal Mean Ratios\n');
    fprintf('===============================================================\n');

    % Define tissue classes and contrasts
    tissue_classes = {'dGM', 'cGM', 'WM'};
    contrasts = {'R1', 'R2s', 'MTsat'};
    contrast_table_names = {'R_1', 'R_2*', 'MTsat'};
    
    % Define comparisons (transitions)
    comparisons = {
        'invivo_vs_insitu', 'In vivo vs In situ', 'invivo', 'insitu';
        'insitu_vs_firstPFA', 'In situ vs First PFA', 'insitu', 'firstPFA';
        'firstPFA_vs_day30', 'First PFA vs Day 30', 'firstPFA', 'day30';
        'firstPFA_vs_day90', 'First PFA vs Day 90', 'firstPFA', 'day90';
        'lastPFA_vs_PBS', 'Last PFA vs PBS', 'lastPFA', 'PBS'
    };
    
    num_comparisons = size(comparisons, 1);
    num_tissues = numel(tissue_classes);
    num_contrasts = numel(contrasts);
    
    % Initialize storage
    spatial_slopes = struct();
    mean_ratios_table = struct();  % From TableSummaryMPMs
    mean_ratios_model = struct();   % From Fitted_Params
    differences_table = struct();
    differences_model = struct();
    
    % ====================================================================
    % STEP 1: Extract spatial correlation slopes (tissue-class-specific)
    % ====================================================================
    fprintf('\n[1/5] Extracting spatial correlation slopes...\n');
    
    for c = 1:num_comparisons
        comp_name = comparisons{c, 1};
        fprintf('  Processing: %s\n', comparisons{c, 2});
        
        if ~isfield(correlation_results, comp_name)
            warning('Correlation results not found for: %s. Skipping.', comp_name);
            continue;
        end
        
        corr_data = correlation_results.(comp_name);
        
        for cont = 1:num_contrasts
            contrast_name = contrasts{cont};
            
            if ~isfield(corr_data, contrast_name)
                continue;
            end
            
            for t = 1:num_tissues
                tissue_name = tissue_classes{t};
                
                % Extract tissue-class-specific slope
                if isfield(corr_data.(contrast_name), tissue_name) && ...
                   isfield(corr_data.(contrast_name).(tissue_name), 'slope')
                    spatial_slopes.(comp_name).(contrast_name).(tissue_name) = ...
                        corr_data.(contrast_name).(tissue_name).slope;
                else
                    spatial_slopes.(comp_name).(contrast_name).(tissue_name) = NaN;
                end
            end
        end
    end
    
    % ====================================================================
    % STEP 2: Extract mean values from TableSummaryMPMs_UPDATED_wTS.mat
    % ====================================================================
    fprintf('\n[2/5] Extracting mean values from TableSummaryMPMs...\n');
    
    % Load in vivo reference means
    invivo_table_file = fullfile(invivo_path, 'Mean_Sd_CohortInVivo_Table.mat');
    if ~exist(invivo_table_file, 'file')
        error('In vivo table not found: %s', invivo_table_file);
    end
    load(invivo_table_file, 'CohortInVivo_Table');
    
    % Extract in vivo means per tissue class and contrast
    threshold_tissue = 0.8;  % Default threshold, adjust if needed
    invivo_means = struct();
    for cont = 1:num_contrasts
        contrast_name = contrasts{cont};
        contrast_table = contrast_table_names{cont};
        for t = 1:num_tissues
            tissue_name = tissue_classes{t};
            
            % Filter table
            rows = CohortInVivo_Table.Threshold == threshold_tissue & ...
                   strcmp(string(CohortInVivo_Table.("MPM-Contrast")), contrast_table) & ...
                   strcmp(string(CohortInVivo_Table.("Tissue Class")), tissue_name);
            
            if any(rows)
                invivo_means.(contrast_name).(tissue_name) = ...
                    mean(CohortInVivo_Table.Mean_mean_region(rows));
            else
                invivo_means.(contrast_name).(tissue_name) = NaN;
            end
        end
    end
    
    % Process each brain's TableSummaryMPMs
    fprintf('  Processing %d brain(s)...\n', numel(brain_folders));
    
    all_means_table = struct();
    for b = 1:numel(brain_folders)
        brain_folder = brain_folders{b};
        [~, brain_name] = fileparts(brain_folder);
        
        fprintf('    %s...\n', brain_name);
        
        % Find latest TableSummaryMPMs_UPDATED_wTS.mat
        analysis_folder = fullfile(brain_folder, '250515_Analysis');
        if ~exist(analysis_folder, 'dir')
            warning('Analysis folder not found for %s. Skipping.', brain_name);
            continue;
        end
        
        table_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat'));
        if isempty(table_files)
            warning('TableSummaryMPMs_UPDATED_wTS.mat not found for %s. Skipping.', brain_name);
            continue;
        end
        
        % Load latest table
        [~, idx_latest] = max([table_files.datenum]);
        table_file = fullfile(table_files(idx_latest).folder, table_files(idx_latest).name);
        load(table_file, 'TableTissue');
        
        % Extract means for each comparison
        for c = 1:num_comparisons
            comp_name = comparisons{c, 1};
            cond1_name = comparisons{c, 3};
            cond2_name = comparisons{c, 4};
            
            % Select appropriate timepoints based on comparison
            [time1, time2, fixative1, fixative2] = ...
                select_timepoints_for_comparison(cond1_name, cond2_name, TableTissue);
            
            if isempty(time1) || isempty(time2)
                continue;
            end
            
            % Extract means for each contrast and tissue
            for cont = 1:num_contrasts
                contrast_name = contrasts{cont};
                contrast_table = contrast_table_names{cont};
                
                for t = 1:num_tissues
                    tissue_name = tissue_classes{t};
                    
                    % Filter for condition 1
                    rows1 = TableTissue.Threshold == threshold_tissue & ...
                            strcmp(string(TableTissue.("MPM-Contrast")), contrast_table) & ...
                            strcmp(string(TableTissue.ROI), tissue_name) & ...
                            TableTissue.Time == time1 & ...
                            strcmp(string(TableTissue.Fixative), fixative1);
                    
                    % Filter for condition 2
                    rows2 = TableTissue.Threshold == threshold_tissue & ...
                            strcmp(string(TableTissue.("MPM-Contrast")), contrast_table) & ...
                            strcmp(string(TableTissue.ROI), tissue_name) & ...
                            TableTissue.Time == time2 & ...
                            strcmp(string(TableTissue.Fixative), fixative2);
                    
                    if any(rows1) && any(rows2)
                        mean1 = TableTissue.Mean_Region(rows1);
                        mean2 = TableTissue.Mean_Region(rows2);
                        
                        if ~isempty(mean1) && ~isempty(mean2)
                            if ~isfield(all_means_table, comp_name)
                                all_means_table.(comp_name).(contrast_name).(tissue_name) = [];
                            end
                            all_means_table.(comp_name).(contrast_name).(tissue_name) = ...
                                [all_means_table.(comp_name).(contrast_name).(tissue_name); ...
                                 mean1(1), mean2(1)];  % Take first match
                        end
                    end
                end
            end
        end
    end
    
    % Compute mean ratios across brains
    fprintf('  Computing mean ratios...\n');
    for c = 1:num_comparisons
        comp_name = comparisons{c, 1};
        
        for cont = 1:num_contrasts
            contrast_name = contrasts{cont};
            
            for t = 1:num_tissues
                tissue_name = tissue_classes{t};
                
                if isfield(all_means_table, comp_name) && ...
                   isfield(all_means_table.(comp_name), contrast_name) && ...
                   isfield(all_means_table.(comp_name).(contrast_name), tissue_name)
                    
                    means = all_means_table.(comp_name).(contrast_name).(tissue_name);
                    if ~isempty(means) && size(means, 2) == 2
                        % Compute ratio: mean2 / mean1
                        ratios = means(:, 2) ./ means(:, 1);
                        mean_ratios_table.(comp_name).(contrast_name).(tissue_name) = mean(ratios);
                    else
                        mean_ratios_table.(comp_name).(contrast_name).(tissue_name) = NaN;
                    end
                else
                    mean_ratios_table.(comp_name).(contrast_name).(tissue_name) = NaN;
                end
            end
        end
    end
    
    % Handle in vivo vs in situ separately (use in vivo reference)
    if isfield(mean_ratios_table, 'invivo_vs_insitu')
        for cont = 1:num_contrasts
            contrast_name = contrasts{cont};
            for t = 1:num_tissues
                tissue_name = tissue_classes{t};
                
                % Get in situ means from table
                if isfield(all_means_table, 'invivo_vs_insitu') && ...
                   isfield(all_means_table.invivo_vs_insitu, contrast_name) && ...
                   isfield(all_means_table.invivo_vs_insitu.(contrast_name), tissue_name)
                    
                    means = all_means_table.invivo_vs_insitu.(contrast_name).(tissue_name);
                    if ~isempty(means) && size(means, 2) == 2
                        insitu_mean = means(1, 2);  % in situ is condition 2
                        if isfield(invivo_means, contrast_name) && ...
                           isfield(invivo_means.(contrast_name), tissue_name)
                            invivo_mean = invivo_means.(contrast_name).(tissue_name);
                            
                            if ~isnan(insitu_mean) && ~isnan(invivo_mean) && invivo_mean ~= 0
                                mean_ratios_table.invivo_vs_insitu.(contrast_name).(tissue_name) = ...
                                    insitu_mean / invivo_mean;
                            end
                        end
                    end
                end
            end
        end
    end
    
    % ====================================================================
    % STEP 3: Extract predicted values from Fitted_Params.mat
    % ====================================================================
    fprintf('\n[3/5] Extracting predicted values from Fitted_Params...\n');
    
    % Find Fitted_Params.mat in Results folder
    results_files = dir(fullfile(results_folder, '*_Fitted_Params.mat'));
    if isempty(results_files)
        warning('Fitted_Params.mat not found in %s. Skipping model-based comparison.', results_folder);
    else
        [~, idx_latest] = max([results_files.datenum]);
        fitted_params_file = fullfile(results_files(idx_latest).folder, results_files(idx_latest).name);
        load(fitted_params_file, 'Fitted_Params');
        
        % FittedModels_Functions_Sorted is 4x3 cell array
        % Row order: R1, R2s, MTsat, A (we skip A)
        % Column order: dGM, cGM, WM
        % Each cell contains a function handle
        
        % Extract predictions for days 0, 30, 90
        model_days = [0, 30, 90];
        
        for cont = 1:3  % R1, R2s, MTsat only (skip A)
            contrast_name = contrasts{cont};
            
            for t = 1:num_tissues
                tissue_name = tissue_classes{t};
                
                % Get function handle
                func_handle = Fitted_Params.FittedModels_Functions_Sorted{cont, t};
                
                if isa(func_handle, 'function_handle')
                    % Evaluate at model days
                    pred_values = arrayfun(@(d) func_handle(d), model_days);
                    
                    % Compute ratios for relevant comparisons
                    % firstPFA vs day30: pred(30) / pred(0)
                    % firstPFA vs day90: pred(90) / pred(0)
                    if ~isfield(mean_ratios_model, 'firstPFA_vs_day30')
                        mean_ratios_model.firstPFA_vs_day30 = struct();
                    end
                    if ~isfield(mean_ratios_model, 'firstPFA_vs_day90')
                        mean_ratios_model.firstPFA_vs_day90 = struct();
                    end
                    
                    mean_ratios_model.firstPFA_vs_day30.(contrast_name).(tissue_name) = ...
                        pred_values(2) / pred_values(1);  % day30 / day0
                    mean_ratios_model.firstPFA_vs_day90.(contrast_name).(tissue_name) = ...
                        pred_values(3) / pred_values(1);  % day90 / day0
                else
                    mean_ratios_model.firstPFA_vs_day30.(contrast_name).(tissue_name) = NaN;
                    mean_ratios_model.firstPFA_vs_day90.(contrast_name).(tissue_name) = NaN;
                end
            end
        end
    end
    
    % ====================================================================
    % STEP 4: Compute differences (slope - mean_ratio)
    % ====================================================================
    fprintf('\n[4/5] Computing differences (slope - mean_ratio)...\n');
    
    % Differences using TableSummaryMPMs
    for c = 1:num_comparisons
        comp_name = comparisons{c, 1};
        
        for cont = 1:num_contrasts
            contrast_name = contrasts{cont};
            
            for t = 1:num_tissues
                tissue_name = tissue_classes{t};
                
                slope = spatial_slopes.(comp_name).(contrast_name).(tissue_name);
                mean_ratio = mean_ratios_table.(comp_name).(contrast_name).(tissue_name);
                
                if ~isnan(slope) && ~isnan(mean_ratio) && mean_ratio ~= 0
                    differences_table.(comp_name).(contrast_name).(tissue_name) = ...
                        (slope - mean_ratio) / mean_ratio * 100;  % Percentage difference
                else
                    differences_table.(comp_name).(contrast_name).(tissue_name) = NaN;
                end
            end
        end
    end
    
    % Differences using Fitted_Params (only for firstPFA vs day30 and day90)
    for c = [3, 4]  % firstPFA_vs_day30, firstPFA_vs_day90
        comp_name = comparisons{c, 1};
        
        for cont = 1:num_contrasts
            contrast_name = contrasts{cont};
            
            for t = 1:num_tissues
                tissue_name = tissue_classes{t};
                
                slope = spatial_slopes.(comp_name).(contrast_name).(tissue_name);
                
                if strcmp(comp_name, 'firstPFA_vs_day30')
                    mean_ratio = mean_ratios_model.firstPFA_vs_day30.(contrast_name).(tissue_name);
                elseif strcmp(comp_name, 'firstPFA_vs_day90')
                    mean_ratio = mean_ratios_model.firstPFA_vs_day90.(contrast_name).(tissue_name);
                else
                    mean_ratio = NaN;
                end
                
                if ~isnan(slope) && ~isnan(mean_ratio) && mean_ratio ~= 0
                    differences_model.(comp_name).(contrast_name).(tissue_name) = ...
                        (slope - mean_ratio) / mean_ratio * 100;  % Percentage difference
                else
                    differences_model.(comp_name).(contrast_name).(tissue_name) = NaN;
                end
            end
        end
    end
    
    % ====================================================================
    % STEP 5: Create figures
    % ====================================================================
    fprintf('\n[5/5] Creating figures...\n');
    
    % Figure 1: Differences using TableSummaryMPMs means
    create_figure_differences_table(differences_table, spatial_slopes, mean_ratios_table, ...
                                    comparisons, tissue_classes, contrasts, output_dir);
    
    % Figure 2: Differences using Fitted_Params model predictions
    create_figure_differences_model(differences_model, spatial_slopes, mean_ratios_model, ...
                                    comparisons([3, 4], :), tissue_classes, contrasts, output_dir);
    
    % Store all results
    comparison_results = struct();
    comparison_results.spatial_slopes = spatial_slopes;
    comparison_results.mean_ratios_table = mean_ratios_table;
    comparison_results.mean_ratios_model = mean_ratios_model;
    comparison_results.differences_table = differences_table;
    comparison_results.differences_model = differences_model;
    
    fprintf('\n===============================================================\n');
    fprintf('Analysis complete!\n');
    fprintf('===============================================================\n');
end

function [time1, time2, fixative1, fixative2] = select_timepoints_for_comparison(cond1_name, cond2_name, TableTissue)
%SELECT_TIMEPOINTS_FOR_COMPARISON
%   Select appropriate timepoints from TableTissue based on comparison type

    time1 = [];
    time2 = [];
    fixative1 = '';
    fixative2 = '';
    
    switch cond1_name
        case 'invivo'
            % In vivo is not in TableTissue, handled separately
            return;
        case 'insitu'
            time1 = 0;
            fixative1 = 'In-Situ';
        case 'firstPFA'
            % Find minimum PFA timepoint
            pfa_rows = strcmp(string(TableTissue.Fixative), 'PFA');
            if any(pfa_rows)
                pfa_times = TableTissue.Time(pfa_rows);
                time1 = min(pfa_times);
                fixative1 = 'PFA';
            end
        case 'lastPFA'
            % Find maximum PFA timepoint
            pfa_rows = strcmp(string(TableTissue.Fixative), 'PFA');
            if any(pfa_rows)
                pfa_times = TableTissue.Time(pfa_rows);
                time1 = max(pfa_times);
                fixative1 = 'PFA';
            end
    end
    
    switch cond2_name
        case 'insitu'
            time2 = 0;
            fixative2 = 'In-Situ';
        case 'firstPFA'
            % Find minimum PFA timepoint
            pfa_rows = strcmp(string(TableTissue.Fixative), 'PFA');
            if any(pfa_rows)
                pfa_times = TableTissue.Time(pfa_rows);
                time2 = min(pfa_times);
                fixative2 = 'PFA';
            end
        case 'day30'
            time2 = 30;
            fixative2 = 'PFA';
        case 'day90'
            time2 = 90;
            fixative2 = 'PFA';
        case 'PBS'
            % Find PBS timepoint
            pbs_rows = strcmp(string(TableTissue.Fixative), 'PBS');
            if any(pbs_rows)
                pbs_times = TableTissue.Time(pbs_rows);
                time2 = max(pbs_times);  % Use last PBS if multiple
                fixative2 = 'PBS';
            end
    end
end

function create_figure_differences_table(differences_table, spatial_slopes, mean_ratios_table, ...
                                         comparisons, tissue_classes, contrasts, output_dir)
%CREATE_FIGURE_DIFFERENCES_TABLE
%   Create figure showing differences between slopes and mean ratios (from TableSummaryMPMs)

    num_tissues = numel(tissue_classes);
    num_comparisons = size(comparisons, 1);
    num_contrasts = numel(contrasts);
    
    % Create figure: 1 row × 3 columns (one per tissue class)
    fig = figure('Position', [100, 100, 1800, 600], 'Name', 'Spatial-Temporal Comparison: TableSummaryMPMs');
    tiledlayout(1, num_tissues, 'TileSpacing', 'compact', 'Padding', 'compact');
    
    % Colors for each contrast
    contrast_colors = {[1, 0, 0], [0, 0.5, 1], [0, 0.8, 0]};  % Red, Blue, Green
    
    for t = 1:num_tissues
        tissue_name = tissue_classes{t};
        ax = nexttile;
        
        % Prepare data for bar plot
        x_positions = [];
        bar_heights = [];
        bar_colors = [];
        x_labels = {};
        
        x_offset = 0;
        for c = 1:num_comparisons
            comp_name = comparisons{c, 1};
            comp_label = comparisons{c, 2};
            
            for cont = 1:num_contrasts
                contrast_name = contrasts{cont};
                
                if isfield(differences_table, comp_name) && ...
                   isfield(differences_table.(comp_name), contrast_name) && ...
                   isfield(differences_table.(comp_name).(contrast_name), tissue_name)
                    
                    diff_value = differences_table.(comp_name).(contrast_name).(tissue_name);
                    
                    if ~isnan(diff_value)
                        x_positions = [x_positions, x_offset];
                        bar_heights = [bar_heights, diff_value];
                        bar_colors = [bar_colors; contrast_colors{cont}];
                        x_offset = x_offset + 1;
                    end
                end
            end
            
            if x_offset > 0 && (c == num_comparisons || ...
                ~strcmp(comparisons{c+1, 2}(1:min(5, length(comparisons{c+1, 2}))), comp_label(1:min(5, length(comp_label)))))
                x_labels{end+1} = comp_label;
            end
        end
        
        % Create grouped bar plot
        if ~isempty(bar_heights)
            % Group bars by comparison
            % Count how many comparisons have data
            valid_comparisons = [];
            for c = 1:num_comparisons
                comp_name = comparisons{c, 1};
                has_data = false;
                for cont = 1:num_contrasts
                    contrast_name = contrasts{cont};
                    if isfield(differences_table, comp_name) && ...
                       isfield(differences_table.(comp_name), contrast_name) && ...
                       isfield(differences_table.(comp_name).(contrast_name), tissue_name)
                        diff_val = differences_table.(comp_name).(contrast_name).(tissue_name);
                        if ~isnan(diff_val)
                            has_data = true;
                            break;
                        end
                    end
                end
                if has_data
                    valid_comparisons = [valid_comparisons, c];
                end
            end
            
            if ~isempty(valid_comparisons)
                num_groups = numel(valid_comparisons);
                num_bars_per_group = num_contrasts;
                
                % Prepare data matrix
                bar_data = NaN(num_groups, num_bars_per_group);
                group_labels = cell(num_groups, 1);
                
                for g = 1:num_groups
                    c = valid_comparisons(g);
                    comp_name = comparisons{c, 1};
                    group_labels{g} = comparisons{c, 2};
                    
                    for cont = 1:num_contrasts
                        contrast_name = contrasts{cont};
                        if isfield(differences_table, comp_name) && ...
                           isfield(differences_table.(comp_name), contrast_name) && ...
                           isfield(differences_table.(comp_name).(contrast_name), tissue_name)
                            diff_val = differences_table.(comp_name).(contrast_name).(tissue_name);
                            if ~isnan(diff_val)
                                bar_data(g, cont) = diff_val;
                            end
                        end
                    end
                end
                
                % Plot grouped bars
                x_grouped = 1:num_groups;
                width = 0.8;
                bar_handles = [];
                for cont = 1:num_contrasts
                    bar_heights_group = bar_data(:, cont);
                    x_pos = x_grouped + (cont - 2) * width / num_bars_per_group;
                    h = bar(x_pos, bar_heights_group, width/num_bars_per_group, ...
                        'FaceColor', contrast_colors{cont}, 'EdgeColor', 'k', 'LineWidth', 1);
                    bar_handles = [bar_handles, h];
                    hold on;
                end
                
                % Set x-axis
                set(ax, 'XTick', x_grouped, 'XTickLabel', group_labels);
                xlabel(ax, 'Comparison', 'FontSize', 14, 'FontWeight', 'bold');
                ylabel(ax, 'Difference (%)', 'FontSize', 14, 'FontWeight', 'bold');
                title(ax, sprintf('%s', tissue_name), 'FontSize', 16, 'FontWeight', 'bold');
                
                % Add zero line
                yline(0, 'k--', 'LineWidth', 1);
                
                % Add legend
                if t == 1
                    legend(ax, bar_handles, contrasts, 'Location', 'best', 'FontSize', 12);
                end
                
                grid(ax, 'on', 'minor');
                hold off;
            else
                text(ax, 0.5, 0.5, 'No data available', 'HorizontalAlignment', 'center');
                axis(ax, 'off');
            end
        else
            text(ax, 0.5, 0.5, 'No data available', 'HorizontalAlignment', 'center');
            axis(ax, 'off');
        end
    end
    
    % Save figure
    if ~isempty(output_dir) && exist(output_dir, 'dir')
        fig_file = fullfile(output_dir, sprintf('%s_SpatialTemporalComparison_TableSummaryMPMs.svg', ...
            datestr(now, 'yymmdd')));
        print(fig, fig_file, '-dsvg');
        fprintf('  Figure saved: %s\n', fig_file);
    end
end

function create_figure_differences_model(differences_model, spatial_slopes, mean_ratios_model, ...
                                         comparisons, tissue_classes, contrasts, output_dir)
%CREATE_FIGURE_DIFFERENCES_MODEL
%   Create figure showing differences between slopes and model predictions (from Fitted_Params)

    num_tissues = numel(tissue_classes);
    num_comparisons = size(comparisons, 1);
    num_contrasts = numel(contrasts);
    
    % Create figure: 1 row × 3 columns (one per tissue class)
    fig = figure('Position', [100, 100, 1200, 600], 'Name', 'Spatial-Temporal Comparison: Fitted Models');
    tiledlayout(1, num_tissues, 'TileSpacing', 'compact', 'Padding', 'compact');
    
    % Colors for each contrast
    contrast_colors = {[1, 0, 0], [0, 0.5, 1], [0, 0.8, 0]};  % Red, Blue, Green
    
    for t = 1:num_tissues
        tissue_name = tissue_classes{t};
        ax = nexttile;
        
        % Prepare data for bar plot
        bar_heights = [];
        bar_colors = [];
        
        for c = 1:num_comparisons
            comp_name = comparisons{c, 1};
            comp_label = comparisons{c, 2};
            
            for cont = 1:num_contrasts
                contrast_name = contrasts{cont};
                
                if isfield(differences_model, comp_name) && ...
                   isfield(differences_model.(comp_name), contrast_name) && ...
                   isfield(differences_model.(comp_name).(contrast_name), tissue_name)
                    
                    diff_value = differences_model.(comp_name).(contrast_name).(tissue_name);
                    
                    if ~isnan(diff_value)
                        bar_heights = [bar_heights, diff_value];
                        bar_colors = [bar_colors; contrast_colors{cont}];
                    end
                end
            end
        end
        
        % Create grouped bar plot
        if ~isempty(bar_heights)
            % Count valid comparisons
            valid_comparisons = [];
            for c = 1:num_comparisons
                comp_name = comparisons{c, 1};
                has_data = false;
                for cont = 1:num_contrasts
                    contrast_name = contrasts{cont};
                    if isfield(differences_model, comp_name) && ...
                       isfield(differences_model.(comp_name), contrast_name) && ...
                       isfield(differences_model.(comp_name).(contrast_name), tissue_name)
                        diff_val = differences_model.(comp_name).(contrast_name).(tissue_name);
                        if ~isnan(diff_val)
                            has_data = true;
                            break;
                        end
                    end
                end
                if has_data
                    valid_comparisons = [valid_comparisons, c];
                end
            end
            
            if ~isempty(valid_comparisons)
                num_groups = numel(valid_comparisons);
                num_bars_per_group = num_contrasts;
                
                % Prepare data matrix
                bar_data = NaN(num_groups, num_bars_per_group);
                group_labels = cell(num_groups, 1);
                
                for g = 1:num_groups
                    c = valid_comparisons(g);
                    comp_name = comparisons{c, 1};
                    group_labels{g} = comparisons{c, 2};
                    
                    for cont = 1:num_contrasts
                        contrast_name = contrasts{cont};
                        if isfield(differences_model, comp_name) && ...
                           isfield(differences_model.(comp_name), contrast_name) && ...
                           isfield(differences_model.(comp_name).(contrast_name), tissue_name)
                            diff_val = differences_model.(comp_name).(contrast_name).(tissue_name);
                            if ~isnan(diff_val)
                                bar_data(g, cont) = diff_val;
                            end
                        end
                    end
                end
                
                % Plot grouped bars
                x_grouped = 1:num_groups;
                width = 0.8;
                bar_handles = [];
                for cont = 1:num_contrasts
                    bar_heights_group = bar_data(:, cont);
                    x_pos = x_grouped + (cont - 2) * width / num_bars_per_group;
                    h = bar(x_pos, bar_heights_group, width/num_bars_per_group, ...
                        'FaceColor', contrast_colors{cont}, 'EdgeColor', 'k', 'LineWidth', 1);
                    bar_handles = [bar_handles, h];
                    hold on;
                end
                
                % Set x-axis
                set(ax, 'XTick', x_grouped, 'XTickLabel', group_labels);
                xlabel(ax, 'Comparison', 'FontSize', 14, 'FontWeight', 'bold');
                ylabel(ax, 'Difference (%)', 'FontSize', 14, 'FontWeight', 'bold');
                title(ax, sprintf('%s', tissue_name), 'FontSize', 16, 'FontWeight', 'bold');
                
                % Add zero line
                yline(0, 'k--', 'LineWidth', 1);
                
                % Add legend
                if t == 1
                    legend(ax, bar_handles, contrasts, 'Location', 'best', 'FontSize', 12);
                end
                
                grid(ax, 'on', 'minor');
                hold off;
            else
                text(ax, 0.5, 0.5, 'No data available', 'HorizontalAlignment', 'center');
                axis(ax, 'off');
            end
        else
            text(ax, 0.5, 0.5, 'No data available', 'HorizontalAlignment', 'center');
            axis(ax, 'off');
        end
    end
    
    % Save figure
    if ~isempty(output_dir) && exist(output_dir, 'dir')
        fig_file = fullfile(output_dir, sprintf('%s_SpatialTemporalComparison_FittedModels.svg', ...
            datestr(now, 'yymmdd')));
        print(fig, fig_file, '-dsvg');
        fprintf('  Figure saved: %s\n', fig_file);
    end
end

