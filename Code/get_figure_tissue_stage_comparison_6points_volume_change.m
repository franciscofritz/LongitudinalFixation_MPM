function [meanGroups, sdGroups] = ...
    get_figure_tissue_stage_comparison_6points_volume_change(TableMediumComparison,TablePBS_All,TableFixative,params)
    % Tissue-stage relative volume (rV_SPM) comparison, 1x3 by tissue class.
    % In vivo and in situ are excluded from the plot.
    % Uses params.MPM_name(1) only to avoid duplicated rV rows across contrasts.

    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));

    tissue_name = params.tissue_name;
    mpm_contrast = params.MPM_name(1);
    DifferenceArray = NaN(3, 3);
    p_table = NaN(3, 3);
    annotation_ymax = NaN(1, 3);
    group_comparison = {[1.75, 2.5], [2.5, 4], [4.5, 5]};
    TableLastPFAMeasured = [];
    TableFixativeRed = TableFixative(...
        ismember(TableFixative.("MPM-Contrast"), mpm_contrast) & ...
        TableFixative.Time <= 150, :);
    brain_list = unique(TableFixativeRed.Brain_Name);
    Parameter_for_table = numel(unique(TableFixative.ROI));
    commonTimePoints = linspace(0, 150, 151);
    TableFixativePFA = TableFixative(ismember(TableFixative.Fixative, 'PFA') & ...
        ismember(TableFixative.("MPM-Contrast"), mpm_contrast), :);

    fontSize = 24;
    titleFontSize = 26;
    percentFontSize = 20;
    lineWidthMain = 3.5;
    lineWidthCurve = 2.5;

    for brain_indx = 1:numel(brain_list)
        if strcmp(brain_list{brain_indx}, 'Brain2')
            continue;
        end
        TableLastPFAMeasured = [TableLastPFAMeasured; ...
            tail(sortrows(TableFixativePFA(ismember(TableFixativePFA.Brain_Name, ...
            brain_list{brain_indx}), :), 'Time'), Parameter_for_table)];
    end

    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    plot_pos = [100 100 1650 750];
    set(gcf, 'Position', plot_pos);
    t = tiledlayout(1, 3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    fixation_color = [166, 206, 227] ./ 256;
    hydration_color = [31, 120, 180] ./ 256;

    for tissue_indx = 1:3
        ax(tissue_indx) = nexttile(t);

        LastPFA_rVvalues = get_volume_comparison_values( ...
            TableLastPFAMeasured, tissue_name(tissue_indx));
        [PBS_rVvalues, pbsTimeSpreadPlot] = get_all_pbs_rV_values( ...
            TablePBS_All, tissue_name(tissue_indx), mpm_contrast);

        [meanCurve, CIcurve, stdCurve, transformedTimePoints] = get_volume_interpolated(...
            TableFixativeRed, tissue_name(tissue_indx), commonTimePoints, brain_list);

        plot(transformedTimePoints, meanCurve, '.-', 'Color', fixation_color, ...
            'LineWidth', lineWidthCurve, 'DisplayName', 'Mean fix. ex vivo (Brain 1-6)'); hold on;
        fill([transformedTimePoints, fliplr(transformedTimePoints)], [CIcurve(2, :), ...
            fliplr(CIcurve(1, :))], 'k', 'FaceAlpha', 0.15, 'EdgeColor', 'none', ...
            'DisplayName', '95% CI mean'); hold on;

        plot(transformedTimePoints([1, 31, end]), meanCurve([1, 31, end]), 'o', ...
            'Color', fixation_color, 'LineWidth', lineWidthMain); hold on;

        errorbarxy(4.5, mean(LastPFA_rVvalues), 0.2, std(LastPFA_rVvalues), {fixation_color}); hold on;
        if ~isempty(PBS_rVvalues)
            errorbarxy(5, mean(PBS_rVvalues), pbsTimeSpreadPlot, std(PBS_rVvalues), {hydration_color}); hold on;
        end

        firstFixIdx = 1;
        day30Idx = 31;
        day90Idx = numel(meanCurve);

        mGroup1(tissue_indx, :) = meanCurve([firstFixIdx, day30Idx]);
        sdGroup1(tissue_indx, :) = stdCurve([firstFixIdx, day30Idx]);

        mGroup2(tissue_indx, :) = meanCurve([day30Idx, day90Idx]);
        sdGroup2(tissue_indx, :) = stdCurve([day30Idx, day90Idx]);

        mLastPFA(tissue_indx, 1) = mean(LastPFA_rVvalues);
        sdLastPFA(tissue_indx, 1) = std(LastPFA_rVvalues);

        nGroup1 = [4, 4];
        nGroup2 = [4, 4];

        DifferenceArray(tissue_indx, 1:2) = (mGroup2(tissue_indx, :) ./ mGroup1(tissue_indx, :) - 1) * 100;
        pooled_var = sdGroup1(tissue_indx, :) .^ 2 ./ nGroup1 + sdGroup2(tissue_indx, :) .^ 2 ./ nGroup2;
        t_stat = (mGroup2(tissue_indx, :) - mGroup1(tissue_indx, :)) ./ sqrt(pooled_var);
        df = pooled_var .^ 2 ./ ((sdGroup1(tissue_indx, :) .^ 2 ./ nGroup1) .^ 2 ./ (nGroup1 - 1) + ...
            (sdGroup2(tissue_indx, :) .^ 2 ./ nGroup2) .^ 2 ./ (nGroup2 - 1));

        for group_indx = 1:2
            p_table(tissue_indx, group_indx) = 2 * tcdf(-abs(t_stat(group_indx)), df(group_indx));
        end

        if ~isempty(PBS_rVvalues) && ~isempty(LastPFA_rVvalues)
            [~, p_table(tissue_indx, 3)] = ttest2(LastPFA_rVvalues, PBS_rVvalues, 'Vartype', 'unequal');
            DifferenceArray(tissue_indx, 3) = (mean(PBS_rVvalues) / mean(LastPFA_rVvalues) - 1) * 100;
        else
            p_table(tissue_indx, 3) = 1;
        end

        group_comparison{1} = [transformedTimePoints(firstFixIdx), 2.5];

        dayLabels = 0:15:90;
        xPositions = transformedTimePoints(1) + (dayLabels / 90) * (4 - transformedTimePoints(1));
        xPositions = [xPositions, 4.5, 5];
        xlim([0.5, 5.5]);
        xticks(xPositions);
        grid minor;
        box off;

        if tissue_indx == 3
            xticklabels({'0', '15', '30', '45', '60', '75', '90', '(96-609)', 'Hydration'});
            xtickangle(45);
        else
            xticklabels({[]});
        end

        plot_ctx = struct( ...
            'lastPFA_mean', mean(LastPFA_rVvalues, 'omitnan'), ...
            'lastPFA_sd', std(LastPFA_rVvalues, 'omitnan'), ...
            'pbs_mean', mean(PBS_rVvalues, 'omitnan'), ...
            'pbs_sd', std(PBS_rVvalues, 'omitnan'), ...
            'tx', transformedTimePoints, ...
            'ci_upper', CIcurve(2, :));

        annotation_ymax(tissue_indx) = draw_percent_difference_bars( ...
            ax(tissue_indx), group_comparison, ...
            DifferenceArray(tissue_indx, :), p_table(tissue_indx, :), ...
            plot_ctx, percentFontSize);
    end

    meanGroups = cat(2, mGroup1, mGroup2, mLastPFA);
    sdGroups = cat(2, sdGroup1, sdGroup2, sdLastPFA);

    linkaxes([ax(1), ax(2), ax(3)], 'y');
    row_anno_ymax = max(annotation_ymax, [], 'omitnan');

    for ax_indx = 1:3
        ax_plot = ax(ax_indx);
        yl = ylim(ax_plot);
        y_range = yl(2) - yl(1);
        y_top = max(yl(2), row_anno_ymax + 0.03 * y_range);
        ylim(ax_plot, [yl(1), y_top]);
        if ax_indx == 3
            ax_plot_ylim = ylim(ax_plot);
            text(ax_plot, 2.75, ax_plot_ylim(1) - 0.01, 'Fixation', ...
                'FontSize', fontSize, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        end
    end

    ylabel(ax(1), 'Relative volume change (rV)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(1), 'Deep Gray Matter (dGM)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(2), 'Cortex (cGM)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(3), 'White Matter (WM)', 'FontSize', titleFontSize, 'FontWeight', 'bold');
    leg = legend(ax(3));
    leg.Orientation = 'horizontal';
    leg.Layout.Tile = 'south';
    leg.FontSize = fontSize;
    set(findobj(gcf, 'type', 'axes'), 'FontSize', fontSize, 'FontWeight', 'bold');
    set(findobj(gcf, 'Position', plot_pos));
    print(gcf, fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_TissueStagesVolumeComparison_6points.svg']), '-dsvg');
end

%%%%%%%%%%%%%%%%%---- HELPER FUNCTION ----%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function LastPFArVvals = get_volume_comparison_values(TableLastPFAMeasured, tissue_roi)

    tissue_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), tissue_roi);

    LastPFArVvals = TableLastPFAMeasured.rV_SPM(tissue_tablePFA_filter);

    LastPFArVvals(LastPFArVvals == 0 | isnan(LastPFArVvals)) = [];
end

function [pbsVals, xSpreadPlot] = get_all_pbs_rV_values(TablePBS_All, tissue_roi, mpm_contrast)

    tissue_filter = ismember(TablePBS_All.("ROI"), tissue_roi) & ...
        ismember(TablePBS_All.("MPM-Contrast"), mpm_contrast);
    subTable = TablePBS_All(tissue_filter, :);

    if isempty(subTable)
        pbsVals = [];
        xSpreadPlot = 0.05;
        return;
    end

    lastPbsTable = select_last_pbs_row_per_brain(subTable);
    pbsVals = lastPbsTable.rV_SPM;
    pbsTimes = lastPbsTable.Time;
    valid = pbsVals ~= 0 & ~isnan(pbsVals);
    pbsVals = pbsVals(valid);
    pbsTimes = pbsTimes(valid);

    xSpreadPlot = pbs_time_spread_to_plot_units(pbsTimes);
end

function xSpreadPlot = pbs_time_spread_to_plot_units(pbsTimes)
    pbsTimes = pbsTimes(:);
    if isempty(pbsTimes)
        xSpreadPlot = 0.05;
        return;
    end
    tRange = max(pbsTimes) - min(pbsTimes);
    if tRange > 0
        xSpreadPlot = min(0.25, max(0.05, tRange * (0.2 / 30)));
    else
        xSpreadPlot = 0.05;
    end
end

function [meanCurve, CIcurve, StdCurve, transformedTimePoints] = get_volume_interpolated(...
    TableFixativeRed, tissue_roi, commonTimePoints, brain_list)

    for brain_indx = 1:numel(brain_list)
        brain_fix_interpol = TableFixativeRed(TableFixativeRed.("ROI") == tissue_roi & ...
            ismember(TableFixativeRed.Fixative, 'PFA') & ...
            ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}), {'Time', 'rV_SPM'});

        rv = brain_fix_interpol.rV_SPM;
        tvec = brain_fix_interpol.Time;
        valid = rv ~= 0 & ~isnan(rv);
        tvec = tvec(valid);
        rv = rv(valid);

        if numel(tvec) >= 2
            brain_data(brain_indx, :) = interp1(tvec, rv, commonTimePoints, 'linear', 'extrap');
        else
            brain_data(brain_indx, :) = NaN(size(commonTimePoints));
        end
    end

    brain_data(2, 10:end) = NaN;
    meanCurve = mean(brain_data(:, 1:91), 1, 'omitnan');

    n = size(brain_data, 1);
    alpha = 0.05;

    StdCurve = std(brain_data(:, 1:91), 1, 'omitnan');
    semVals = StdCurve / sqrt(n);

    tval = tinv(1 - alpha / 2, n - 1);

    CIcurve(1, :) = meanCurve - tval * semVals;
    CIcurve(2, :) = meanCurve + tval * semVals;

    commonTimePoints(92:end) = [];
    transformedTimePoints = 1.75 + (commonTimePoints / 90) * 2.25;
end

function annotation_ymax = draw_percent_difference_bars(ax_plot, group_pairs, percent_values, p_values, plot_ctx, fontSize)

    axes(ax_plot);
    hold(ax_plot, 'on');
    yl = ylim(ax_plot);
    y_range = max(yl(2) - yl(1), eps);
    margin_y = 0.04 * y_range;
    stack_gap = 0.06 * y_range;
    tick_h = 0.02 * y_range;
    label_y_offset = 0.14 * y_range;

    y_lines = NaN(1, numel(group_pairs));
    label_tops = NaN(1, numel(group_pairs));

    for k = 1:numel(group_pairs)
        if isnan(percent_values(k))
            continue;
        end
        x1 = group_pairs{k}(1);
        x2 = group_pairs{k}(2);
        y_line = local_ymax_between(plot_ctx, x1, x2) + margin_y;

        for j = 1:k-1
            if ~isnan(y_lines(j)) && intervals_overlap(x1, x2, group_pairs{j}(1), group_pairs{j}(2))
                y_line = max(y_line, y_lines(j) + stack_gap);
            end
        end

        y_lines(k) = y_line;
        plot(ax_plot, [x1, x2], [y_line, y_line], 'k-', 'LineWidth', 1.5);
        plot(ax_plot, [x1, x1], [y_line - tick_h, y_line], 'k-', 'LineWidth', 1.5);
        plot(ax_plot, [x2, x2], [y_line - tick_h, y_line], 'k-', 'LineWidth', 1.5);

        label_str = percent_label_with_stars(percent_values(k), p_values(k));
        label_x = mean([x1, x2]);
        label_y = y_line + label_y_offset;
        text(ax_plot, label_x, label_y, label_str, ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
            'FontSize', fontSize, 'FontWeight', 'bold', 'Rotation', 90);
        label_tops(k) = label_y + 0.10 * y_range;
    end

    if all(isnan(label_tops))
        annotation_ymax = yl(2);
    else
        annotation_ymax = max(label_tops, [], 'omitnan');
    end
end

function ymax_local = local_ymax_between(plot_ctx, x1, x2)

    x_samples = linspace(x1, x2, max(20, ceil(40 * (x2 - x1))));
    y_samples = arrayfun(@(x) ymax_at_x(plot_ctx, x), x_samples);
    ymax_local = max(y_samples);
end

function y_top = ymax_at_x(plot_ctx, x)

    y_top = -inf;

    if x >= plot_ctx.tx(1) - 0.05 && x <= plot_ctx.tx(end) + 0.05
        y_top = max(y_top, interp1(plot_ctx.tx, plot_ctx.ci_upper, x, 'linear', 'extrap'));
    end

    if abs(x - 4.5) < 0.2
        y_top = max(y_top, plot_ctx.lastPFA_mean + plot_ctx.lastPFA_sd);
    end

    if abs(x - 5) < 0.35
        y_top = max(y_top, plot_ctx.pbs_mean + plot_ctx.pbs_sd);
    end

    if ~isfinite(y_top)
        y_top = plot_ctx.ci_upper(end);
    end
end

function overlap = intervals_overlap(x1a, x1b, x2a, x2b)

    overlap = ~(max(x1a, x1b) < min(x2a, x2b) || max(x2a, x2b) < min(x1a, x1b));
end

function label_str = percent_label_with_stars(percent_value, p_value)

    star_label = p_value_to_stars(p_value);
    if isempty(star_label)
        label_str = sprintf('%.2f%%', percent_value);
    else
        label_str = sprintf('%.2f%% %s', percent_value, star_label);
    end
end

function star_label = p_value_to_stars(p_value)

    if isnan(p_value) || p_value > 0.05
        star_label = '';
    elseif p_value <= 0.001
        star_label = '***';
    elseif p_value <= 0.01
        star_label = '**';
    else
        star_label = '*';
    end
end
