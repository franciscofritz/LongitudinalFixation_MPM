function correlation_shrinkage_MPM(mpm_data, shrinkage_data, brain_names, time_brains, params)

plot_inv_rv_fit_figure = should_plot_inv_rv_fit(params);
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
    list_brains = unique(brain_info, 'stable');
    time_info = time_brains{mpm_indx, 1};
    time_threshold = time_info < params.MaxTimeAnalysis;
    colour_list = get_brain_plot_colours(list_brains);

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
            xlabel('Relative volume change (rV_{SPM})', 'FontSize', 16, 'FontWeight', 'bold');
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
export_correlation_figure(params, 'MPM_Volume', 'Correlation');

%% Inverse-rV fit MPM = A + B/rV, with parameter uncertainty (CSV; figure optional)
fit_table = inverse_rv_fit_table_row("", "", empty_inverse_rv_fit_result(0));
fit_table(1, :) = [];

if plot_inv_rv_fit_figure
    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    set(gcf, 'Position', plot_pos);
    t = tiledlayout(3, 3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
end

for mpm_indx = 1:n_mpm
    brain_info = brain_names{mpm_indx, 1};
    list_brains = unique(brain_info, 'stable');
    time_info = time_brains{mpm_indx, 1};
    time_threshold = time_info < params.MaxTimeAnalysis;
    colour_list = get_brain_plot_colours(list_brains);

    for roi_idx = 1:size(mpm_data{mpm_indx, 1}, 2)
        mpm_values = mpm_data{mpm_indx, 1}(:, roi_idx);
        vol_values = shrinkage_data{mpm_indx, 1}(:, roi_idx);
        valid_idx = ~isnan(mpm_values) & ~isnan(vol_values) & time_threshold & vol_values ~= 0;

        fit_result = fit_mpm_vs_inv_rv(vol_values(valid_idx), mpm_values(valid_idx));
        fit_table = [fit_table; inverse_rv_fit_table_row( ...
            params.MPM_name(mpm_indx), params.tissue_name(roi_idx), fit_result)]; %#ok<AGROW>

        if ~plot_inv_rv_fit_figure
            continue
        end

        ax_fit(3 * (mpm_indx - 1) + roi_idx) = nexttile(t);
        plot_rv_taylor_fit_panel(ax_fit(3 * (mpm_indx - 1) + roi_idx), ...
            vol_values(valid_idx), mpm_values(valid_idx), brain_info(valid_idx), ...
            list_brains, colour_list, params.MPM_name(mpm_indx), fit_result);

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
            xlabel('Relative volume change (rV_{SPM})', 'FontSize', 16, 'FontWeight', 'bold');
        end

        if mpm_indx == 1
            title(params.tissue_name(roi_idx), 'FontSize', 16, 'FontWeight', 'bold');
        end
    end

    if plot_inv_rv_fit_figure
        linkaxes([ax_fit(1 + 3 * (mpm_indx - 1)), ax_fit(2 + 3 * (mpm_indx - 1)), ...
            ax_fit(3 + 3 * (mpm_indx - 1))], 'xy');
    end
end

export_inverse_rv_fit_table(params, fit_table);

if plot_inv_rv_fit_figure
    leg = legend(list_brains', "Orientation", "horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf, 'Position', plot_pos));
    set(findobj(gcf, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    export_correlation_figure(params, 'MPM_vs_rV_inverse', 'Fit');
end

end

function plot_flag = should_plot_inv_rv_fit(params)

    if isfield(params, 'plot_MPM_vs_rV_inverse_fit')
        plot_flag = params.plot_MPM_vs_rV_inverse_fit;
    elseif isfield(params, 'plot_MPM_vs_inv_rV_fit')
        plot_flag = params.plot_MPM_vs_inv_rV_fit;
    elseif isfield(params, 'plot_MPM_x_rV_time_correlation')
        plot_flag = params.plot_MPM_x_rV_time_correlation;
    else
        plot_flag = false;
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

function fit_result = fit_mpm_vs_inv_rv(rv_vals, mpm_vals)

    fit_result = empty_inverse_rv_fit_result(numel(rv_vals));

    if numel(rv_vals) <= 3
        return
    end

    [fit_result.r, fit_result.p] = corr(1 ./ rv_vals, mpm_vals);
    [fit_coeff, fit_stats] = robustfit(1 ./ rv_vals, mpm_vals);
    fit_result.A = fit_coeff(1);
    fit_result.B = fit_coeff(2);
    fit_result.A_SE = fit_stats.se(1);
    fit_result.B_SE = fit_stats.se(2);

    if fit_stats.dfe >= 1
        t_crit = tinv(0.975, fit_stats.dfe);
        fit_result.A_CI95_low = fit_result.A - t_crit * fit_result.A_SE;
        fit_result.A_CI95_high = fit_result.A + t_crit * fit_result.A_SE;
        fit_result.B_CI95_low = fit_result.B - t_crit * fit_result.B_SE;
        fit_result.B_CI95_high = fit_result.B + t_crit * fit_result.B_SE;
    end
end

function fit_result = empty_inverse_rv_fit_result(n_points)

    fit_result = struct( ...
        'A', NaN, 'B', NaN, 'A_SE', NaN, 'B_SE', NaN, ...
        'A_CI95_low', NaN, 'A_CI95_high', NaN, ...
        'B_CI95_low', NaN, 'B_CI95_high', NaN, ...
        'N', n_points, 'r', NaN, 'p', NaN);
end

function row = inverse_rv_fit_table_row(contrast_name, tissue_name, fit_result)

    row = table(string(contrast_name), string(tissue_name), ...
        fit_result.A, fit_result.A_SE, fit_result.A_CI95_low, fit_result.A_CI95_high, ...
        fit_result.B, fit_result.B_SE, fit_result.B_CI95_low, fit_result.B_CI95_high, ...
        fit_result.N, ...
        'VariableNames', {'Contrast', 'Tissue', 'A', 'A_SE', 'A_CI95_low', 'A_CI95_high', ...
        'B', 'B_SE', 'B_CI95_low', 'B_CI95_high', 'N'});
end

function plot_rv_taylor_fit_panel(ax_plot, rv_vals, mpm_vals, brain_info, list_brains, colour_list, mpm_name, fit_result)

    axes(ax_plot);
    hold(ax_plot, 'on');

    if isfinite(fit_result.A)
        for brain_indx = 1:numel(list_brains)
            brain_mask = strcmp(list_brains(brain_indx), brain_info);
            scatter(ax_plot, rv_vals(brain_mask), mpm_vals(brain_mask), 50, 'filled', ...
                'Color', colour_list(brain_indx, :), 'MarkerFaceAlpha', 0.8);
        end

        rv_range = linspace(min(rv_vals), max(rv_vals), 100);
        plot(ax_plot, rv_range, fit_result.A + fit_result.B ./ rv_range, 'k-', 'LineWidth', 2);

        annotate_rv_taylor_fit(ax_plot, mpm_name, fit_result.A, fit_result.B, ...
            fit_result.r, fit_result.p);
    else
        text(ax_plot, 0.5, 0.5, 'Insufficient data', ...
            'Units', 'normalized', 'HorizontalAlignment', 'center', ...
            'FontSize', 12, 'Color', [0.5 0.5 0.5]);
    end
end

function annotate_rv_taylor_fit(ax_plot, mpm_name, A, B, r_val, p_val)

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

    eq_label = sprintf('%s = %.3g + %.3g/rV', mpm_name, A, B);
    text(ax_plot, text_x, 0.95, sprintf('%s\nr = %.3f\n%s', eq_label, r_val, p_str), ...
        'Units', 'normalized', 'FontSize', 14, 'FontWeight', 'bold', ...
        'VerticalAlignment', 'top', 'HorizontalAlignment', text_align, ...
        'BackgroundColor', 'white', 'EdgeColor', 'k');
end

function export_inverse_rv_fit_table(params, fit_table)

    csv_name = [datestr(today, 'yymmdd') '_MPM_vs_rV_inverse_' ...
        volume_metric_tag(params) '_FitParams.csv'];
    writetable(fit_table, fullfile(params.output_results, csv_name));
end

function export_correlation_figure(params, figure_tag, output_suffix)

    if nargin < 3
        output_suffix = 'Correlation';
    end

    print(gcf, fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_' figure_tag '_' volume_metric_tag(params) '_' output_suffix '.svg']), '-dsvg');
end

function metric_tag = volume_metric_tag(params)

    if strcmp(params.rVol_metric, 'ANTs')
        metric_tag = 'ANTsBased';
    else
        metric_tag = 'SPMBased';
    end
end
