function [TablePreferredModels,PreferredModel_sorted] = ...
    get_figure_temporal_shrinkage_onlyprefmodel(ReducedTable_Shrinkage, ...
    TableMediumComparison_Endpoints, TablePBS_All, TableFittingResults, FittedModels, table_min, params)
    % Fixative scatter + preferred-model fit use ReducedTable_Shrinkage (0-150 days).
    % Last PFA (tail) and all hydration PBS points are qualitative endpoints after an x-axis break.

    tissue_name = params.tissue_name;
    mpm_contrast = params.MPM_name(1);
    brain_list = unique(ReducedTable_Shrinkage.Brain_Name);
    colour_list = brewermap(numel(brain_list), 'Dark2');

    xLastPFA = 165;
    xHydration = 180;
    xBreakCenter = 157.5;

    TableLastPFA = TableMediumComparison_Endpoints(...
        ismember(TableMediumComparison_Endpoints.("MPM-Contrast"), mpm_contrast) & ...
        ismember(TableMediumComparison_Endpoints.Fixative, 'PFA'), :);
    TablePBS = TablePBS_All(ismember(TablePBS_All.("MPM-Contrast"), mpm_contrast), :);

    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    plot_pos = [100 100 1200 700];
    set(gcf, 'Position', plot_pos);
    t = tiledlayout(1, 3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    for tissue_indx = 1:3
        ax(tissue_indx) = nexttile(t);
        ReducedTable = ReducedTable_Shrinkage(ismember(ReducedTable_Shrinkage.("ROI"), tissue_name(tissue_indx)), :);

        for data_indx = 1:numel(brain_list)
            brain_name = brain_list(data_indx);
            brain_mask = ismember(ReducedTable.Brain_Name, brain_name);
            XData = ReducedTable.Time(brain_mask);
            shrink_toPlot = ReducedTable.rV_SPM(brain_mask);

            valid = shrink_toPlot ~= 0 & ~isnan(shrink_toPlot);
            xdata_toPlot = XData(valid);
            data_toPlot = shrink_toPlot(valid);

            lastPFA_rV = get_last_pfa_rV_values(TableLastPFA, brain_name, tissue_name(tissue_indx));
            hydration_rV = get_all_pbs_rV_values(TablePBS, brain_name, tissue_name(tissue_indx));

            if ~isempty(lastPFA_rV)
                data_toPlot = [data_toPlot; lastPFA_rV];
                xdata_toPlot = [xdata_toPlot; xLastPFA]; 
            end

            if ~isempty(hydration_rV)
                xHydr = xHydration + linspace(-2, 2, numel(hydration_rV));
                data_toPlot = [data_toPlot; hydration_rV];
                xdata_toPlot = [xdata_toPlot; xHydr']; 
            end

            scatter(ax(tissue_indx), xdata_toPlot, data_toPlot, 50, 'o', 'filled', ...
                'Color', colour_list(data_indx, :), 'MarkerFaceAlpha', 0.8, ...
                'DisplayName', brain_name);
            hold(ax(tissue_indx), 'on');           
        end

        xlim(ax(tissue_indx), [-0.5, 190]);
        xticks(ax(tissue_indx), [0:25:150, xLastPFA, xHydration]);
        xticklabels(ax(tissue_indx), ...
            {'0', '25', '50', '75', '100', '125', '150', 'Last PFA', 'Hydration'});
        xtickangle(ax(tissue_indx), 45);
    end

    TablePreferredModels = table;

    for plot_indx = 1:3
        p_indx = 4 - plot_indx;

        SummaryTable = TableFittingResults(ismember(TableFittingResults.("MPM-Contrast"), table_min.("MPM-Contrast")(p_indx)) & ...
            ismember(TableFittingResults.("ROI"), table_min.("ROI")(p_indx)) & ...
            ismember(TableFittingResults.Model, table_min.Model(p_indx)), :);

        indx_row = 1;
        indx_col = 1 * strcmp(table_min.("ROI")(p_indx), "dGM") + 2 * strcmp(table_min.("ROI")(p_indx), "cGM") ...
            + 3 * strcmp(table_min.("ROI")(p_indx), "WM");

        PrefModelIndex = SummaryTable.RowIndex_FittedModel;
        PlotIndex = SummaryTable.ColumnIndex_FittedModel;

        TablePreferredModels = [TablePreferredModels; SummaryTable];
        preferred_model{plot_indx} = SummaryTable.Model;

        PreferredModel_sorted{indx_row, indx_col} = FittedModels{PrefModelIndex, PlotIndex};

        fplot(ax(plot_indx), FittedModels{PrefModelIndex, PlotIndex}, [0, 150], 'k', 'LineWidth', 2, 'DisplayName', 'Shrinkage model');
        hold(ax(plot_indx), 'on');
    end

    linkaxes([ax(1), ax(2), ax(3)], 'y');
    YtextMax = 1.045;
    YMax = 1.05;

    for ax_indx = 1:3
        ax_plot = ax(ax_indx);
        ax_plot_ylim = ylim(ax_plot);
        ylim(ax_plot, [ax_plot_ylim(1), YMax]);
        plot_x_axis_break(ax_plot, xBreakCenter, ylim(ax_plot));

        if strcmp(preferred_model{ax_indx}, "NULL_M1_model")
            model_str = 'Null model';
        elseif strcmp(preferred_model{ax_indx}, "DIFF_M2_model")
            model_str = 'Diffusion-based model';
        else
            model_str = 'Heuristic model';
        end

        text(ax_plot, 75, YtextMax, model_str, 'FontSize', 18, 'FontWeight', 'bold', ...
            'HorizontalAlignment', 'center');
        grid(ax_plot, "minor");
        box(ax_plot, "off");
    end

    ylabel(ax(1), 'Relative volume change (rV)', 'FontSize', 20, 'FontWeight', 'bold');
    title(ax(1), 'Deep Gray Matter (dGM)', 'FontSize', 20, 'FontWeight', 'bold');
    title(ax(2), 'Cortex (cGM)', 'FontSize', 20, 'FontWeight', 'bold');
    title(ax(3), 'White Matter (WM)', 'FontSize', 20, 'FontWeight', 'bold');
    xlabel(ax(2), 'Time [days] / endpoint', 'FontSize', 20, 'FontWeight', 'bold');
    leg = legend(ax(3));
    leg.Orientation = 'horizontal';
    leg.Layout.Tile = 'south';
    set(findobj(gcf, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf, 'Position', plot_pos));
    print(gcf, fullfile(params.output_results, [datestr(today, 'yymmdd') '_ShrinkageModelling.svg']), '-dsvg');
end

function lastPFA_rV = get_last_pfa_rV_values(TableLastPFA, brain_name, tissue_roi)

    tissue_filter = ismember(TableLastPFA.("ROI"), tissue_roi) & ...
        ismember(TableLastPFA.Brain_Name, brain_name);
    lastPFA_rV = TableLastPFA.rV_SPM(tissue_filter);
    lastPFA_rV(lastPFA_rV == 0 | isnan(lastPFA_rV)) = [];
end

function hydration_rV = get_all_pbs_rV_values(TablePBS, brain_name, tissue_roi)

    tissue_filter = ismember(TablePBS.("ROI"), tissue_roi) & ...
        ismember(TablePBS.Brain_Name, brain_name);
    hydration_rV = TablePBS.rV_SPM(tissue_filter);
    hydration_rV(hydration_rV == 0 | isnan(hydration_rV)) = [];
end

function plot_x_axis_break(ax_plot, xBreak, ylims)
    yBot = ylims(1);
    yTop = ylims(2);
    half_gap = 7.5;
    xLeft = xBreak - half_gap;
    xRight = xBreak + half_gap;

    patch(ax_plot, ...
        [xLeft xRight xRight xLeft], ...
        [yBot yBot yTop yTop], ...
        [0.85 0.85 0.85], ...
        'EdgeColor', 'none', ...
        'FaceAlpha', 0.8, ...
        'Clipping', 'on',...
        'HandleVisibility','off');
    plot(ax_plot, [xLeft xLeft], [yBot yTop], 'k-', 'LineWidth', 1.2, 'HandleVisibility','off');
    plot(ax_plot, [xRight xRight], [yBot yTop], 'k-', 'LineWidth', 1.2, 'HandleVisibility','off');
end
