function get_figure_zoom_in_lastPFA_PBS_comparison(TableMediumComparison, TablePBS_All, TableFixative, params)

    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    region_value_column = get_region_value_column(params);
    region_sd_column = get_region_sd_column(params);
    value_time_cols = [string(region_value_column), string(region_sd_column), "Time"];

    TableLastPFAMeasured = [];
    TableFixativeRed = TableFixative(TableFixative.Time <= 150, :);
    all_brains = unique(TableFixativeRed.Brain_Name, 'stable');
    Parameter_for_table = numel(unique(TableFixative.ROI)) * ...
        numel(unique(TableFixative.("MPM-Contrast")));

    for brain_indx = 1:numel(all_brains)
        TableLastPFAMeasured = [TableLastPFAMeasured; ...
            tail(sortrows(TableFixative(ismember(TableFixative.Fixative, 'PFA') & ...
            ismember(TableFixative.Brain_Name, all_brains(brain_indx)), :), 'Time'), ...
            Parameter_for_table)];
    end

    available_brains = intersect( ...
        unique(TableLastPFAMeasured.Brain_Name, 'stable'), ...
        unique(TablePBS_All.Brain_Name, 'stable'), ...
        'stable');
    brain_list = get_canonical_brain_list(available_brains);

    fontSize = 24;
    titleFontSize = 26;
    plot_pos = [100 100 1850 1850];
    colour_list = get_brain_plot_colours(brain_list);
    layout = struct( ...
        'xLastPFA', 1, ...
        'xDivider', 1.35, ...
        'pbsStart', 1.7, ...
        'pbsStep', 0.18, ...
        'lineWidthTrace', 1.5, ...
        'maxPbsSlots', 5);

    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    set(gcf, 'Position', plot_pos);
    t = tiledlayout(3, 3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";
    legend_handles = gobjects(numel(brain_list), 1);

    for tissue_indx = 1:3
        for MPM_indx = 1:3
            ax_idx = 3 * (MPM_indx - 1) + tissue_indx;
            ax(ax_idx) = nexttile(t);
            ax_plot = ax(ax_idx);
            max_pbs_scans = min(layout.maxPbsSlots, count_max_pbs_scans(brain_list, ...
                tissue_name(tissue_indx), MPM_name(MPM_indx), TablePBS_All));

            for brain_indx = 1:numel(brain_list)
                brain_name = brain_list(brain_indx);
                row_mask = ismember(TableLastPFAMeasured.("ROI"), tissue_name(tissue_indx)) & ...
                    ismember(TableLastPFAMeasured.("MPM-Contrast"), MPM_name(MPM_indx)) & ...
                    ismember(TableLastPFAMeasured.Brain_Name, brain_name);

                brain_lastPFA = TableLastPFAMeasured(row_mask, value_time_cols);

                brain_pbsSubTable = TablePBS_All( ...
                    ismember(TablePBS_All.("ROI"), tissue_name(tissue_indx)) & ...
                    ismember(TablePBS_All.("MPM-Contrast"), MPM_name(MPM_indx)) & ...
                    ismember(TablePBS_All.Brain_Name, brain_name), ...
                    value_time_cols);

                if isempty(brain_lastPFA) || isempty(brain_pbsSubTable)
                    continue;
                end

                brain_pbsSubTable = sortrows(brain_pbsSubTable, 'Time');
                [y_pfa, y_pfa_sd] = region_value_and_sd(brain_lastPFA, region_value_column, region_sd_column);
                [y_pbs, y_pbs_sd] = region_value_and_sd(brain_pbsSubTable, region_value_column, region_sd_column);

                if isempty(y_pfa) || isempty(y_pbs)
                    continue;
                end

                x_values = hydration_ordinal_x(numel(y_pbs), layout);
                y_values = [y_pfa; y_pbs(:)];
                y_sd = [y_pfa_sd; y_pbs_sd(:)];
                trace_color = colour_list(brain_indx, :);
                trace_handle = errorbar(ax_plot, x_values, y_values, y_sd, '-o', ...
                    'LineWidth', layout.lineWidthTrace, ...
                    'MarkerSize', 8, ...
                    'DisplayName', brain_name);
                trace_handle.Color = trace_color;
                trace_handle.MarkerFaceColor = trace_color;
                trace_handle.MarkerEdgeColor = trace_color;
                if ax_idx == 1 && ~isgraphics(legend_handles(brain_indx))
                    legend_handles(brain_indx) = trace_handle;
                end
                hold(ax_plot, 'on');
            end

            x_positions = hydration_ordinal_x(max_pbs_scans, layout);
            x_right = layout.pbsStart + (max_pbs_scans - 1) * layout.pbsStep + 0.35;
            xlim(ax_plot, [0.5, x_right]);
            xticks(ax_plot, x_positions);

            if MPM_indx == 3
                tick_labels = cell(1, numel(x_positions));
                tick_labels{1} = 'Last PFA';
                for scan_indx = 2:numel(x_positions)
                    tick_labels{scan_indx} = sprintf('#%d', scan_indx - 1);
                end
                xticklabels(ax_plot, tick_labels);
                xtickangle(ax_plot, 45);
            else
                xticklabels(ax_plot, {[]});
            end

            xline(ax_plot, layout.xDivider, 'Color', [0.3, 0.3, 0.3], 'LineWidth', 1.5, ...
                'Label', 'Last fixation to hydration', ...
                'LabelVerticalAlignment', 'bottom', ...
                'FontSize', round(fontSize * 0.7), 'FontWeight', 'bold');

            grid(ax_plot, 'minor');
            box(ax_plot, 'off');
        end
    end

    for fig_indx = 1:3
        linkaxes([ax(1 + 3 * (fig_indx - 1)) ax(2 + 3 * (fig_indx - 1)) ax(3 * fig_indx)], 'y');
    end

    stage_label_offset = 0.12;

    for tissue_indx = 1:3
        ax_plot = ax(6 + tissue_indx);
        max_pbs = min(layout.maxPbsSlots, count_max_pbs_scans(brain_list, ...
            tissue_name(tissue_indx), MPM_name(3), TablePBS_All));
        pbs_center_x = (layout.pbsStart + layout.pbsStart + (max_pbs - 1) * layout.pbsStep) / 2;
        yl = ylim(ax_plot);
        y_range = yl(2) - yl(1);
        ylim(ax_plot, [yl(1) - stage_label_offset * y_range, yl(2)]);
        yl = ylim(ax_plot);
        text(ax_plot, pbs_center_x, yl(1) + 0.02 * y_range, 'PBS ex situ scans', ...
            'FontSize', fontSize, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
    end

    ylabel(ax(1), 'R_1 [1/s]', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    ylabel(ax(4), 'R_2* [1/s]', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    ylabel(ax(7), 'MTsat [p.u.]', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(1), 'Deep Gray Matter (dGM)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(2), 'Cortex (cGM)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(3), 'White Matter (WM)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    valid_legend_handles = legend_handles(isgraphics(legend_handles));
    leg = legend(valid_legend_handles, string(brain_list(isgraphics(legend_handles))));
    leg.NumColumns = min(4, numel(brain_list));
    leg.Orientation = 'vertical';
    leg.Layout.Tile = 'south';
    leg.FontSize = fontSize;
    set(findobj(gcf, 'type', 'axes'), 'FontSize', fontSize, 'FontWeight', 'bold');
    set(findobj(gcf, 'Position', plot_pos));
    print(gcf, fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_LastPFA_Hydration_Comparison_perSpecimen.svg']), '-dsvg');
end

function x_values = hydration_ordinal_x(n_pbs_scans, layout)

    x_pbs = layout.pbsStart + (0:n_pbs_scans - 1) * layout.pbsStep;
    x_values = [layout.xLastPFA, x_pbs];
end

function max_pbs_scans = count_max_pbs_scans(brain_list, tissue_roi, mpm_contrast, TablePBS_All)

    max_pbs_scans = 1;

    for brain_indx = 1:numel(brain_list)
        brain_pbsSubTable = TablePBS_All( ...
            ismember(TablePBS_All.("ROI"), tissue_roi) & ...
            ismember(TablePBS_All.("MPM-Contrast"), mpm_contrast) & ...
            ismember(TablePBS_All.Brain_Name, brain_list(brain_indx)), :);
        max_pbs_scans = max(max_pbs_scans, height(brain_pbsSubTable));
    end
end

function [y_vals, y_sd] = region_value_and_sd(table_subset, value_col, sd_col)

    y_vals = table_subset.(value_col);
    y_sd = table_subset.(sd_col);
    valid = ~isnan(y_vals);
    y_vals = y_vals(valid);
    y_sd = y_sd(valid);
    y_sd(isnan(y_sd)) = 0;
end
