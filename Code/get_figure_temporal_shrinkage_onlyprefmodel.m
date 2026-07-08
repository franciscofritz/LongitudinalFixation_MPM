function [TablePreferredModels, PreferredModel_sorted] = ...
    get_figure_temporal_shrinkage_onlyprefmodel(ReducedTable_Shrinkage, ...
    varargin)
    % Fixative scatter (0-150 days) and preferred shrinkage model fit only.
    % Optional extra inputs (endpoint/PBS tables) are accepted for call-site
    % compatibility but not used.

    [TableFittingResults, FittedModels, table_min, params] = parse_shrinkage_figure_inputs(varargin{:});

    tissue_name = params.tissue_name;
    brain_list = unique(ReducedTable_Shrinkage.Brain_Name, 'stable');
    colour_list = get_brain_plot_colours(brain_list);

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
        ReducedTable = ReducedTable_Shrinkage( ...
            ismember(ReducedTable_Shrinkage.("ROI"), tissue_name(tissue_indx)), :);

        for data_indx = 1:numel(brain_list)
            brain_name = brain_list(data_indx);
            brain_mask = ismember(ReducedTable.Brain_Name, brain_name);
            XData = ReducedTable.Time(brain_mask);
            shrink_toPlot = ReducedTable.rV_SPM(brain_mask);

            valid = shrink_toPlot ~= 0 & ~isnan(shrink_toPlot) & XData <= 150;
            scatter(ax(tissue_indx), XData(valid), shrink_toPlot(valid), 50, 'o', 'filled', ...
                'Color', colour_list(data_indx, :), 'MarkerFaceAlpha', 0.8, ...
                'DisplayName', brain_name);
            hold(ax(tissue_indx), 'on');
        end

        xlim(ax(tissue_indx), [-0.5, 150.5]);
        xticks(ax(tissue_indx), 0:25:150);
        xtickangle(ax(tissue_indx), 45);
    end

    TablePreferredModels = table;

    for plot_indx = 1:3
        p_indx = 4 - plot_indx;

        SummaryTable = TableFittingResults( ...
            ismember(TableFittingResults.("MPM-Contrast"), table_min.("MPM-Contrast")(p_indx)) & ...
            ismember(TableFittingResults.("ROI"), table_min.("ROI")(p_indx)) & ...
            ismember(TableFittingResults.Model, table_min.Model(p_indx)), :);

        indx_row = 1;
        indx_col = 1 * strcmp(table_min.("ROI")(p_indx), "dGM") + ...
            2 * strcmp(table_min.("ROI")(p_indx), "cGM") + ...
            3 * strcmp(table_min.("ROI")(p_indx), "WM");

        PrefModelIndex = SummaryTable.RowIndex_FittedModel;
        PlotIndex = SummaryTable.ColumnIndex_FittedModel;

        TablePreferredModels = [TablePreferredModels; SummaryTable];
        preferred_model{plot_indx} = SummaryTable.Model;

        PreferredModel_sorted{indx_row, indx_col} = FittedModels{PrefModelIndex, PlotIndex};

        fplot(ax(plot_indx), FittedModels{PrefModelIndex, PlotIndex}, [0, 150], ...
            'k', 'LineWidth', 2, 'DisplayName', 'Shrinkage model');
        hold(ax(plot_indx), 'on');
    end

    linkaxes([ax(1), ax(2), ax(3)], 'y');
    YtextMax = 1.045;
    YMax = 1.05;

    for ax_indx = 1:3
        ax_plot = ax(ax_indx);
        ax_plot_ylim = ylim(ax_plot);
        ylim(ax_plot, [ax_plot_ylim(1), YMax]);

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
    xlabel(ax(2), 'Time [days]', 'FontSize', 20, 'FontWeight', 'bold');
    leg = legend(ax(3));
    leg.Orientation = 'horizontal';
    leg.Layout.Tile = 'south';
    set(findobj(gcf, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf, 'Position', plot_pos));
    print(gcf, fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_ShrinkageModelling.svg']), '-dsvg');
end

function [TableFittingResults, FittedModels, table_min, params] = parse_shrinkage_figure_inputs(varargin)

    if numel(varargin) == 4
        TableFittingResults = varargin{1};
        FittedModels = varargin{2};
        table_min = varargin{3};
        params = varargin{4};
        return;
    end

    if numel(varargin) == 6
        TableFittingResults = varargin{3};
        FittedModels = varargin{4};
        table_min = varargin{5};
        params = varargin{6};
        return;
    end

    error('get_figure_temporal_shrinkage_onlyprefmodel:InvalidInputs', ...
        'Expected 4 or 6 trailing arguments after ReducedTable_Shrinkage.');
end
