function [meanGroups, sdGroups] = ...
    get_figure_tissue_stage_comparison_6points_curve_without_Na_PBS(TableInVivo,TableMediumComparison,TablePBS_All,TableFixative,params)
    % This functions works only if Brain2 is not loaded
    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));
    
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    region_value_column = get_region_value_column(params);
    DifferenceArray = NaN*ones(3,3,5); % Per tissue class, per MPM, per difference
    group_comparison = {[1,1.5],[1.5,1.75],[1.75,2.5],[2.5,4],[4.5,5]};
    TableLastPFAMeasured = [];
    TableFixativeRed = TableFixative(TableFixative.Time <= 150,:);
    brain_list = unique(TableFixativeRed.Brain_Name);
    Parameter_for_table = numel(unique(TableFixative.ROI))*numel(unique(TableFixative.("MPM-Contrast")));
    commonTimePoints = linspace(0,150,151);

    fontSize = 24;
    titleFontSize = 26;
    percentFontSize = 20;
    lineWidthMain = 3.5;
    lineWidthCurve = 2.5;

    for brain_indx = 1:numel(brain_list)
        if strcmp(brain_list{brain_indx},'Brain2')
            continue;
        end
        TableLastPFAMeasured = [TableLastPFAMeasured;...
                                tail(sortrows(TableFixative(ismember(TableFixative.Fixative,'PFA') & ...
                                ismember(TableFixative.Brain_Name, brain_list{brain_indx}),:),'Time'),Parameter_for_table)];
    end

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1850 1850];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(3,3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";

    % Color palette
    invivo_color = [178,223,138]./256;
    insitu_color = [51,160,44]./256;
    fixation_color = [166,206,227]./256;
    hydration_color = [31,120,180]./256;

    annotation_ymax = NaN(3, 3);

    for tissue_indx = 1:3
        for MPM_indx = 1:3
            ax(3*(MPM_indx-1)+tissue_indx) = nexttile(t);

            MPMdata_invivo = get_invivo_values(TableInVivo, tissue_name(tissue_indx), MPM_name(MPM_indx), params); 

            [InSitu_MPMvalues, LastPFA_MPMvalues] = ...
                get_comparison_values(TableMediumComparison, TableLastPFAMeasured, tissue_name(tissue_indx), MPM_name(MPM_indx), region_value_column);
            [PBS_MPMvalues, pbsTimeSpreadPlot] = get_all_pbs_values( ...
                TablePBS_All, tissue_name(tissue_indx), MPM_name(MPM_indx), region_value_column);
            
            [meanCurve, CIcurve, stdCurve, transformedTimePoints] = get_data_interpolated(TableFixativeRed, tissue_name(tissue_indx), MPM_name(MPM_indx), commonTimePoints, brain_list, region_value_column);

             errorbar(1,MPMdata_invivo(1),MPMdata_invivo(2),':o','LineWidth',lineWidthMain,'Color',invivo_color, ...
                    'DisplayName','Mean (+ sd.) in vivo - Cohort 1'); hold on; 
             errorbar(1.5,mean(InSitu_MPMvalues),std(InSitu_MPMvalues),':o','Color',insitu_color,...
                    'LineWidth',lineWidthMain,'DisplayName','Mean (+ sd.) in situ (Brain 1-6)'); hold on;
             
            plot(transformedTimePoints,meanCurve,'.-','Color',fixation_color,'LineWidth',lineWidthCurve,...
                'DisplayName','Mean fix. ex vivo (Brain 1-6)'); hold on;
            fill([transformedTimePoints,fliplr(transformedTimePoints)],[CIcurve(2,:),...
                fliplr(CIcurve(1,:))],'k','FaceAlpha',0.15,'EdgeColor','none',...
                'DisplayName','95% CI mean'); hold on;

            plot(transformedTimePoints([1,31,end]),meanCurve([1,31,end]),'o','Color',fixation_color,'LineWidth',lineWidthMain); hold on;
            
            errorbarxy(4.5,mean(LastPFA_MPMvalues),0.2,std(LastPFA_MPMvalues),{fixation_color}); hold on;
            if ~isempty(PBS_MPMvalues)
                errorbarxy(5, mean(PBS_MPMvalues), pbsTimeSpreadPlot, std(PBS_MPMvalues), {hydration_color}); hold on;
            end
            
            % Statistics
            firstFixIdx = 1;
            day30Idx = 31;
            day90Idx = numel(meanCurve);

            mGroup1(MPM_indx,:,tissue_indx) = [MPMdata_invivo(1),mean(InSitu_MPMvalues),meanCurve([firstFixIdx,day30Idx])];
            sdGroup1(MPM_indx,:,tissue_indx) = [MPMdata_invivo(2),std(InSitu_MPMvalues),stdCurve([firstFixIdx,day30Idx])];
            
            mGroup2(MPM_indx,:,tissue_indx) = [mean(InSitu_MPMvalues),meanCurve([firstFixIdx,day30Idx,day90Idx])];
            sdGroup2(MPM_indx,:,tissue_indx) = [std(InSitu_MPMvalues),stdCurve([firstFixIdx,day30Idx,day90Idx])];
            
            mLastPFA(MPM_indx,1,tissue_indx) = mean(LastPFA_MPMvalues);
            sdLastPFA(MPM_indx,1,tissue_indx) = std(LastPFA_MPMvalues);

            nGroup1 = [25, 3, 4, 4];
            nGroup2 = [3, 4 ,4 ,4];

            DifferenceArray(MPM_indx,tissue_indx,1:4) = (mGroup2(MPM_indx,:,tissue_indx)./mGroup1(MPM_indx,:,tissue_indx)  - 1)*100;
            pooled_var = sdGroup1(MPM_indx,:,tissue_indx) .^2./nGroup1 + sdGroup2(MPM_indx,:,tissue_indx).^2/nGroup2;
            t_stat = (mGroup2(MPM_indx,:,tissue_indx) - mGroup1(MPM_indx,:,tissue_indx) )./ sqrt(pooled_var);
            df = pooled_var.^2 ./ ((sdGroup1(MPM_indx,:,tissue_indx) .^2./nGroup1).^2./(nGroup1 - 1) + (sdGroup2(MPM_indx,:,tissue_indx).^2./nGroup2).^2./(nGroup2 - 1));
            
            for group_indx = 1:4
                p_table(MPM_indx,tissue_indx,group_indx) = 2 * tcdf(-abs(t_stat(group_indx)),df(group_indx));
            end

            if ~isempty(PBS_MPMvalues) && ~isempty(LastPFA_MPMvalues)
                [~,p_table(MPM_indx,tissue_indx,5)] = ttest2(LastPFA_MPMvalues,PBS_MPMvalues,'Vartype','unequal');
                DifferenceArray(MPM_indx,tissue_indx,5) = (mean(PBS_MPMvalues) / mean(LastPFA_MPMvalues) - 1) * 100;
            else
                p_table(MPM_indx,tissue_indx,5) = 1;
            end
            
            dayLabels = 0:15:90;
            xPositions = transformedTimePoints(1) + (dayLabels/90) * (4 - transformedTimePoints(1));
            xPositions = [1, 1.5, xPositions, 4.5, 5];
            xlim([0.5,5.5]); xticks(xPositions);
            grid minor; box off;
            
            if MPM_indx == 3
                xticklabels({'In vivo','In situ','0','15','30','45','60','75','90','(96-609)','Hydration'});
                xtickangle(45);
            else
                xticklabels({[]});
            end
            plot_ctx = struct( ...
                'invivo_mean', MPMdata_invivo(1), ...
                'invivo_sd', MPMdata_invivo(2), ...
                'insitu_mean', mean(InSitu_MPMvalues, 'omitnan'), ...
                'insitu_sd', std(InSitu_MPMvalues, 'omitnan'), ...
                'lastPFA_mean', mean(LastPFA_MPMvalues, 'omitnan'), ...
                'lastPFA_sd', std(LastPFA_MPMvalues, 'omitnan'), ...
                'pbs_mean', mean(PBS_MPMvalues, 'omitnan'), ...
                'pbs_sd', std(PBS_MPMvalues, 'omitnan'), ...
                'tx', transformedTimePoints, ...
                'ci_upper', CIcurve(2, :));

            annotation_ymax(MPM_indx, tissue_indx) = draw_percent_difference_bars( ...
                ax(3*(MPM_indx-1)+tissue_indx), group_comparison, ...
                squeeze(DifferenceArray(MPM_indx, tissue_indx, :)), ...
                squeeze(p_table(MPM_indx, tissue_indx, :)), plot_ctx, percentFontSize);
        end
    end

    meanGroups = cat(2,mGroup1(:,1,:), mGroup2, mLastPFA);
    sdGroups = cat(2,sdGroup1(:,1,:), sdGroup2, sdLastPFA);
    
    title_margin_frac = 0.08;

    for fig_indx = 1:3
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3*fig_indx)], 'y');
        row_anno_ymax = max(annotation_ymax(fig_indx, :), [], 'omitnan');
        for ax_indx = 1:3
            ax_plot = ax(ax_indx + 3 * (fig_indx - 1));
            yl = ylim(ax_plot);
            y_range = yl(2) - yl(1);
            if fig_indx == 1
                y_top = max(yl(2), row_anno_ymax + title_margin_frac * y_range);
            else
                y_top = max(yl(2), row_anno_ymax + 0.03 * y_range);
            end
            ylim(ax_plot, [yl(1), y_top]);
            if fig_indx == 3
                ax_plot_ylim = ylim(ax_plot);
                text(ax_plot, 2.75, ax_plot_ylim(1) - 0.5, 'Fixation', ...
                    'FontSize', fontSize, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
            end
        end
    end
    
    ylabel(ax(1),'R_1 [1/s]','FontSize',titleFontSize,'FontWeight','bold');
    ylabel(ax(4),'R_2* [1/s]','FontSize',titleFontSize,'FontWeight','bold');
    ylabel(ax(7),'MTsat [p.u.]','FontSize',titleFontSize,'FontWeight','bold'); 
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',titleFontSize,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',titleFontSize,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',titleFontSize,'FontWeight','bold');
    leg = legend(ax(3));
    leg.NumColumns = 4;
    leg.Orientation = 'vertical';
    leg.Layout.Tile = 'south';
    leg.FontSize = fontSize;
    set(findobj(gcf,'type','axes'), 'FontSize', fontSize, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos))
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_TissueStagesComparison_6points.svg']),'-dsvg');
    %exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_TissueStagesComparison_6points.svg']),'Resolution',300);
end

%%%%%%%%%%%%%%%%%---- HELPER FUNCTION ----%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function MPMdata_invivo = get_invivo_values(TableInVivo, tissue_roi, MPM_contrast, params)

    if strcmp(MPM_contrast,"A")
        MPM_contrast = "PD";
    end

    MPMdata_invivo = [TableInVivo.Mean_Region(TableInVivo.("Tissue Class") == tissue_roi & ...
                      TableInVivo.Threshold == params.threshold_tissue & ...
                      TableInVivo.("MPM-Contrast") == MPM_contrast),...
                      TableInVivo.Sd_mean_region(TableInVivo.("Tissue Class") == tissue_roi & ...
                      TableInVivo.Threshold == params.threshold_tissue & ...
                      TableInVivo.("MPM-Contrast") == MPM_contrast)];
    
    if strcmp(MPM_contrast,"PD")
        Solution_MPM = [TableInVivo.Mean_Region(TableInVivo.("Tissue Class") == "CSF" & ...
                        TableInVivo.Threshold == params.threshold_tissue & ...
                        TableInVivo.("MPM-Contrast") == MPM_contrast),...
                        TableInVivo.Sd_mean_region(TableInVivo.("Tissue Class") == "CSF" & ...
                        TableInVivo.Threshold == params.threshold_tissue & ...
                        TableInVivo.("MPM-Contrast") == MPM_contrast)];
        MPMdata_invivo = [MPMdata_invivo(1)./Solution_MPM(1),...
                         abs(MPMdata_invivo(1)./Solution_MPM(1))*sqrt((MPMdata_invivo(2)/MPMdata_invivo(1))^2+(Solution_MPM(2)/Solution_MPM(1))^2)];
    end
end

function [InSituMedianVals, LastPFAMedianVals] = ...
    get_comparison_values(TableMediumComparison, TableLastPFAMeasured,tissue_roi, mpm_contrast, region_value_column)

    tissue_table_filter = ismember(TableMediumComparison.("ROI"), tissue_roi) & ismember(TableMediumComparison.("MPM-Contrast"),mpm_contrast);
    tissue_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), tissue_roi) & ismember(TableLastPFAMeasured.("MPM-Contrast"),mpm_contrast);

    InSituMedianVals = TableMediumComparison.(region_value_column)(tissue_table_filter & ismember(TableMediumComparison.Fixative,'In-Situ'));
    LastPFAMedianVals = TableLastPFAMeasured.(region_value_column)(tissue_tablePFA_filter);   
    
    if strcmp(mpm_contrast,'A')
        solution_table_filter = ismember(TableMediumComparison.("ROI"), 'CSF') & ismember(TableMediumComparison.("MPM-Contrast"),mpm_contrast);
        solution_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ismember(TableLastPFAMeasured.("MPM-Contrast"),mpm_contrast);

        InSituMedianVals = InSituMedianVals./TableMediumComparison.(region_value_column)(solution_table_filter & ismember(TableMediumComparison.Fixative,'In-Situ'));
        LastPFAMedianVals = LastPFAMedianVals./TableLastPFAMeasured.(region_value_column)(solution_tablePFA_filter);
    end
    
    InSituMedianVals(isnan(InSituMedianVals)) = [];
    LastPFAMedianVals(isnan(LastPFAMedianVals)) = [];
end

function [pbsVals, xSpreadPlot] = get_all_pbs_values(TablePBS_All, tissue_roi, mpm_contrast, region_value_column)

    tissue_filter = ismember(TablePBS_All.("ROI"), tissue_roi) & ...
        ismember(TablePBS_All.("MPM-Contrast"), mpm_contrast);
    subTable = TablePBS_All(tissue_filter, :);

    if isempty(subTable)
        pbsVals = [];
        xSpreadPlot = 0.05;
        return;
    end

    lastPbsTable = select_last_pbs_row_per_brain(subTable);
    pbsVals = lastPbsTable.(region_value_column);
    pbsTimes = lastPbsTable.Time;
    valid = ~isnan(pbsVals);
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

function [meanCurve, CIcurve, StdCurve, transformedTimePoints] = get_data_interpolated(TableFixativeRed, tissue_roi, mpm_contrast, commonTimePoints, brain_list, region_value_column)

    for brain_indx = 1:numel(brain_list)
        brain_fix_interpol = TableFixativeRed(TableFixativeRed.("ROI") == tissue_roi & ...
                                              TableFixativeRed.("MPM-Contrast") == mpm_contrast & ...
                                              ismember(TableFixativeRed.Fixative,'PFA') & ...
                                              ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}),{'Time',region_value_column});

        if ~strcmp(mpm_contrast,'A')
            brain_data(brain_indx,:) = interp1(brain_fix_interpol.Time, brain_fix_interpol.(region_value_column), commonTimePoints, 'linear', 'extrap');
        else
            brain_fix_norm = brain_fix_interpol.(region_value_column)./TableFixativeRed.(region_value_column)(ismember(TableFixativeRed.("ROI"),'CSF') & ...
                                                                                              TableFixativeRed.("MPM-Contrast") == mpm_contrast & ...
                                                                                              ismember(TableFixativeRed.Fixative,'PFA') & ...
                                                                                              ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}));
            brain_data(brain_indx,:) = interp1(brain_fix_interpol.Time, brain_fix_norm, commonTimePoints, 'linear', 'extrap');
        end
    end

    brain_data(2,10:end) = NaN;
    meanCurve = mean(brain_data(:,1:91),1,'omitnan');
    
    n = size(brain_data,1);
    alpha = 0.05;
    
    StdCurve  = std(brain_data(:,1:91),1,'omitnan'); % column std (N-1 normalization)
    semVals  = StdCurve / sqrt(n);    % standard error
    
    % t critical value
    tval = tinv(1-alpha/2, n-1);
    
    % 95% CI
    CIcurve(1,:) = meanCurve - tval*semVals;
    CIcurve(2,:) = meanCurve + tval*semVals;

    commonTimePoints(92:end) = [];
    transformedTimePoints = 1.75 + (commonTimePoints/90) * 2.25;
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

    if abs(x - 1) < 0.08
        y_top = max(y_top, plot_ctx.invivo_mean + plot_ctx.invivo_sd);
    end

    if abs(x - 1.5) < 0.08
        y_top = max(y_top, plot_ctx.insitu_mean + plot_ctx.insitu_sd);
    end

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
