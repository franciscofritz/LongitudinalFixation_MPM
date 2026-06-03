function [meanGroups, sdGroups] = ...
    get_figure_tissue_stage_comparison_6points_volume_change(TableMediumComparison,TablePBS_All,TableFixative,params)
    % Tissue-stage relative volume (rV_SPM) comparison, 1x3 by tissue class.
    % In situ is fixed to 1 (not yet estimated). In vivo is excluded.
    % Uses params.MPM_name(1) only to avoid duplicated rV rows across contrasts.

    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));

    tissue_name = params.tissue_name;
    mpm_contrast = params.MPM_name(1);
    DifferenceArray = NaN(3, 4);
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
    plot_pos = [100 100 1650 550];
    set(gcf, 'Position', plot_pos);
    t = tiledlayout(1, 3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    insitu_color = [51, 160, 44] ./ 256;
    fixation_color = [166, 206, 227] ./ 256;
    hydration_color = [31, 120, 180] ./ 256;

    for tissue_indx = 1:3
        ax(tissue_indx) = nexttile(t);

        [~, LastPFA_rVvalues] = get_volume_comparison_values( ...
            TableLastPFAMeasured, tissue_name(tissue_indx));
        [PBS_rVvalues, pbsTimeSpreadPlot] = get_all_pbs_rV_values( ...
            TablePBS_All, tissue_name(tissue_indx), mpm_contrast);

        [meanCurve, CIcurve, stdCurve, transformedTimePoints] = get_volume_interpolated(...
            TableFixativeRed, tissue_name(tissue_indx), commonTimePoints, brain_list);

        errorbar(1, 1, 0, ':o', 'LineWidth', lineWidthMain, 'Color', insitu_color, ...
            'DisplayName', 'In situ (reference = 1)'); hold on;

        plot(transformedTimePoints, meanCurve, '.-', 'Color', fixation_color, ...
            'LineWidth', lineWidthCurve, 'DisplayName', 'Mean fix. ex vivo (Brain 1-6)'); hold on;
        fill([transformedTimePoints, fliplr(transformedTimePoints)], [CIcurve(2, :), ...
            fliplr(CIcurve(1, :))], 'k', 'FaceAlpha', 0.15, 'EdgeColor', 'none', ...
            'DisplayName', '95% CI mean'); hold on;

        plot(transformedTimePoints([1, 31, end]), meanCurve([1, 31, end]), 'o', ...
            'Color', fixation_color, 'LineWidth', lineWidthMain); hold on;
        xline(2.5, '--k', 'LineWidth', lineWidthMain); hold on;
        xline(4, '--k', 'LineWidth', lineWidthMain); hold on;

        errorbarxy(4.5, mean(LastPFA_rVvalues), 0.2, std(LastPFA_rVvalues), {fixation_color}); hold on;
        if ~isempty(PBS_rVvalues)
            errorbarxy(5, mean(PBS_rVvalues), pbsTimeSpreadPlot, std(PBS_rVvalues), {hydration_color}); hold on;
        end

        firstFixIdx = 1;
        day30Idx = 31;
        day90Idx = numel(meanCurve);

        inSituRef = 1;
        sdInSituRef = 0;

        mGroup1(tissue_indx, :) = [inSituRef, meanCurve([firstFixIdx, day30Idx])];
        sdGroup1(tissue_indx, :) = [sdInSituRef, stdCurve([firstFixIdx, day30Idx])];

        mGroup2(tissue_indx, :) = [meanCurve([firstFixIdx, day30Idx, day90Idx])];
        sdGroup2(tissue_indx, :) = [stdCurve([firstFixIdx, day30Idx, day90Idx])];

        mLastPFA(1, tissue_indx) = mean(LastPFA_rVvalues);
        sdLastPFA(1, tissue_indx) = std(LastPFA_rVvalues);

        DifferenceArray(tissue_indx, 1:3) = (mGroup2(tissue_indx, :) ./ mGroup1(tissue_indx, :) - 1) * 100;
        if ~isempty(PBS_rVvalues) && ~isempty(LastPFA_rVvalues)
            DifferenceArray(tissue_indx, 4) = (mean(PBS_rVvalues) / mean(LastPFA_rVvalues) - 1) * 100;
        end

        dayLabels = 0:15:90;
        xPositions = transformedTimePoints(1) + (dayLabels / 90) * (4 - transformedTimePoints(1));
        xPositions = [1, xPositions, 4.5, 5];
        xlim([0.5, 5.5]);
        xticks(xPositions);
        grid minor;
        box off;

        if tissue_indx == 3
            xticklabels({'In situ', '0', '15', '30', '45', '60', '75', '90', '(96-609)', 'Hydration'});
            xtickangle(45);
        else
            xticklabels({[]});
        end

        Ymin_for_text = 1.045;
        y_offset_text = 0.008;
        x_array_text = [1.375, 2.125, 3.25, 4.75];
        y_array_text = Ymin_for_text - y_offset_text * [0, 1, 0, 1];
        difference_text = compose("%.2f%%", DifferenceArray(tissue_indx, :))';
        text(x_array_text, y_array_text, difference_text, ...
            'FontSize', percentFontSize, 'FontWeight', 'bold', ...
            'VerticalAlignment', 'top', 'HorizontalAlignment', 'center');
    end

    meanGroups = cat(2, mGroup1, mGroup2, mLastPFA);
    sdGroups = cat(2, sdGroup1, sdGroup2, sdLastPFA);

    linkaxes([ax(1), ax(2), ax(3)], 'y');
    YMax = 1.05;
    Ymin_for_text = 1.045;

    for ax_indx = 1:3
        ax_plot = ax(ax_indx);
        ax_plot_ylim = ylim(ax_plot);
        ylim(ax_plot, [ax_plot_ylim(1), YMax]);
        if ax_indx == 2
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

function [~, LastPFArVvals] = get_volume_comparison_values(TableLastPFAMeasured, tissue_roi)

    tissue_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), tissue_roi);

    LastPFArVvals = TableLastPFAMeasured.rV_SPM(tissue_tablePFA_filter);

    LastPFArVvals(LastPFArVvals == 0 | isnan(LastPFArVvals)) = [];
end

function [pbsVals, xSpreadPlot] = get_all_pbs_rV_values(TablePBS_All, tissue_roi, mpm_contrast)

    tissue_filter = ismember(TablePBS_All.("ROI"), tissue_roi) & ...
        ismember(TablePBS_All.("MPM-Contrast"), mpm_contrast);
    pbsVals = TablePBS_All.rV_SPM(tissue_filter);
    pbsTimes = TablePBS_All.Time(tissue_filter);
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
