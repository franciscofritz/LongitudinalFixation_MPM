function correlation_shrinkage_MPM(mpm_data, shrinkage_data, brain_names, time_brains, params)

plot_time_product_figure = isfield(params, 'plot_MPM_x_rV_time_correlation') && ...
    params.plot_MPM_x_rV_time_correlation;

n_mpm = numel(mpm_data) - 1;

%% Figure 1: MPM vs rV_SPM
fig_handle = figure;
set(fig_handle, get_default_figure_settings());
plot_pos = [100 100 1500 1500];
set(gcf, 'Position', plot_pos);
t = tiledlayout(3, 3);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

for mpm_indx = 1:n_mpm
    brain_info = brain_names{mpm_indx, 1};
    list_brains = unique(brain_info);
    time_info = time_brains{mpm_indx, 1};
    time_threshold = time_info < params.MaxTimeAnalysis;
    colour_list = brewermap(numel(list_brains), 'Dark2');

    for roi_idx = 1:size(mpm_data{mpm_indx, 1}, 2)
        ax(3 * (mpm_indx - 1) + roi_idx) = nexttile(t);
        mpm_values = mpm_data{mpm_indx, 1}(:, roi_idx);
        vol_values = shrinkage_data{mpm_indx, 1}(:, roi_idx);
        valid_idx = ~isnan(mpm_values) & ~isnan(vol_values) & time_threshold & vol_values ~= 0;

        plot_correlation_panel(ax(3 * (mpm_indx - 1) + roi_idx), ...
            vol_values(valid_idx), mpm_values(valid_idx), brain_info(valid_idx), ...
            list_brains, colour_list);

        grid minor;
        box off;

        if roi_idx == 1
            switch mpm_indx
                case {1, 2}
                    ylabel([params.MPM_name(mpm_indx) ' [1/s]'], 'FontSize', 16, 'FontWeight', 'bold');
                case 3
                    ylabel([params.MPM_name(mpm_indx) ' [p.u.]'], 'FontSize', 16, 'FontWeight', 'bold');
            end
        end

        if mpm_indx == 3
            xlabel('Volume change', 'FontSize', 16, 'FontWeight', 'bold');
        end

        if mpm_indx == 1
            title(params.tissue_name(roi_idx), 'FontSize', 16, 'FontWeight', 'bold');
        end
    end

    linkaxes([ax(1 + 3 * (mpm_indx - 1)), ax(2 + 3 * (mpm_indx - 1)), ax(3 + 3 * (mpm_indx - 1))], 'xy');
end

leg = legend(list_brains', "Orientation", "horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf, 'Position', plot_pos));
set(findobj(gcf, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
export_correlation_figure(params, 'MPM_Volume');

%% Figure 2 (optional): time vs rV_SPM * MPM
if plot_time_product_figure
    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    set(gcf, 'Position', plot_pos);
    t = tiledlayout(3, 3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    for mpm_indx = 1:n_mpm
        brain_info = brain_names{mpm_indx, 1};
        list_brains = unique(brain_info);
        time_info = time_brains{mpm_indx, 1};
        time_threshold = time_info < params.MaxTimeAnalysis;
        colour_list = brewermap(numel(list_brains), 'Dark2');

        for roi_idx = 1:size(mpm_data{mpm_indx, 1}, 2)
            ax_time(3 * (mpm_indx - 1) + roi_idx) = nexttile(t);
            mpm_values = mpm_data{mpm_indx, 1}(:, roi_idx);
            vol_values = shrinkage_data{mpm_indx, 1}(:, roi_idx);
            product_values = vol_values .* mpm_values;
            valid_idx = ~isnan(mpm_values) & ~isnan(vol_values) & time_threshold & vol_values ~= 0;

            plot_correlation_panel(ax_time(3 * (mpm_indx - 1) + roi_idx), ...
                time_info(valid_idx), product_values(valid_idx), brain_info(valid_idx), ...
                list_brains, colour_list);

            grid minor;
            box off;

            if roi_idx == 1
                switch mpm_indx
                    case {1, 2}
                        ylabel([params.MPM_name(mpm_indx) ' \times rV_{SPM} [1/s]'], ...
                            'FontSize', 16, 'FontWeight', 'bold');
                    case 3
                        ylabel([params.MPM_name(mpm_indx) ' \times rV_{SPM} [p.u.]'], ...
                            'FontSize', 16, 'FontWeight', 'bold');
                end
            end

            if mpm_indx == 3
                xlabel('Time in fixative [days]', 'FontSize', 16, 'FontWeight', 'bold');
            end

            if mpm_indx == 1
                title(params.tissue_name(roi_idx), 'FontSize', 16, 'FontWeight', 'bold');
            end
        end

        linkaxes([ax_time(1 + 3 * (mpm_indx - 1)), ax_time(2 + 3 * (mpm_indx - 1)), ...
            ax_time(3 + 3 * (mpm_indx - 1))], 'xy');
    end

    leg = legend(list_brains', "Orientation", "horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf, 'Position', plot_pos));
    set(findobj(gcf, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    export_correlation_figure(params, 'MPM_x_Volume_Time');
end

end

function plot_correlation_panel(ax_plot, x_vals, y_vals, brain_info, list_brains, colour_list)

    axes(ax_plot);
    hold(ax_plot, 'on');

    if numel(x_vals) > 3
        [r_val, p_val] = corr(x_vals, y_vals);

        for brain_indx = 1:numel(list_brains)
            brain_mask = strcmp(list_brains(brain_indx), brain_info);
            scatter(ax_plot, x_vals(brain_mask), y_vals(brain_mask), 50, 'filled', ...
                'Color', colour_list(brain_indx, :), 'MarkerFaceAlpha', 0.8);
        end

        p_fit = polyfit(x_vals, y_vals, 1);
        x_range = [min(x_vals), max(x_vals)];
        plot(ax_plot, x_range, polyval(p_fit, x_range), '-', 'LineWidth', 2);

        if p_val < 0.001
            p_str = 'p < 0.001';
        else
            p_str = sprintf('p = %.3f', p_val);
        end

        if r_val > 0
            text_x = 0.05;
            text_align = 'left';
        else
            text_x = 0.95;
            text_align = 'right';
        end

        text(ax_plot, text_x, 0.95, sprintf('r = %.3f\n%s', r_val, p_str), ...
            'Units', 'normalized', 'FontSize', 15, 'FontWeight', 'bold', ...
            'VerticalAlignment', 'top', 'HorizontalAlignment', text_align, ...
            'BackgroundColor', 'white', 'EdgeColor', 'k');
    else
        text(ax_plot, 0.5, 0.5, 'Insufficient data', ...
            'Units', 'normalized', 'HorizontalAlignment', 'center', ...
            'FontSize', 12, 'Color', [0.5 0.5 0.5]);
    end
end

function export_correlation_figure(params, figure_tag)

    if strcmp(params.rVol_metric, 'ANTs')
        metric_tag = 'ANTsBased';
    else
        metric_tag = 'SPMBased';
    end

    print(gcf, fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_' figure_tag '_' metric_tag '_Correlation.svg']), '-dsvg');
end
