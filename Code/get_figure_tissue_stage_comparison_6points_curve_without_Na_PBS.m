function [meanGroups, sdGroups] = ...
    get_figure_tissue_stage_comparison_6points_curve_without_Na_PBS(TableInVivo,TableMediumComparison,TablePBS_All,TableFixative,params)
    % This functions works only if Brain2 is not loaded
    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));
    
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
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
    plot_pos = [100 100 1650 1350];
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

    for tissue_indx = 1:3
        for MPM_indx = 1:3
            ax(3*(MPM_indx-1)+tissue_indx) = nexttile(t);

            MPMdata_invivo = get_invivo_values(TableInVivo, tissue_name(tissue_indx), MPM_name(MPM_indx), params); 

            [InSitu_MPMvalues, LastPFA_MPMvalues] = ...
                get_comparison_values(TableMediumComparison, TableLastPFAMeasured, tissue_name(tissue_indx), MPM_name(MPM_indx));
            [PBS_MPMvalues, pbsTimeSpreadPlot] = get_all_pbs_values( ...
                TablePBS_All, tissue_name(tissue_indx), MPM_name(MPM_indx));
            
            [meanCurve, CIcurve, stdCurve, transformedTimePoints] = get_data_interpolated(TableFixativeRed, tissue_name(tissue_indx), MPM_name(MPM_indx), commonTimePoints, brain_list);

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
            xline(2.5,'--k','LineWidth',lineWidthMain); hold on;
            xline(4,'--k','LineWidth',lineWidthMain); hold on;
            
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
            pvals_in_plot = squeeze(p_table(MPM_indx,tissue_indx,:));
            group_red_comparison = group_comparison(pvals_in_plot <= 1e-2);
            pvals_in_plot(pvals_in_plot > 1e-2) = [];
            sigstar(group_red_comparison,pvals_in_plot);
            switch MPM_indx
                case 1 
                    Ymin_for_text = 6.5;
                    y_offset_text = 0.30;
                case 2
                    Ymin_for_text = 45;
                    y_offset_text = 2.00;
                case 3
                    Ymin_for_text = 2.5;
                    y_offset_text = 0.12;
            end
            x_array_text = [1.25,1.625,2.125,3.25,4.85];
            y_array_text = Ymin_for_text - y_offset_text*[0,1,0,1,0];
            difference_text = compose("%.2f%%",squeeze(DifferenceArray(MPM_indx,tissue_indx,:)))';
            text(x_array_text,y_array_text,...
                difference_text,...
                "FontSize",percentFontSize,"FontWeight","bold","VerticalAlignment","top","HorizontalAlignment","center");
        end
    end

    meanGroups = cat(2,mGroup1(:,1,:), mGroup2, mLastPFA);
    sdGroups = cat(2,sdGroup1(:,1,:), sdGroup2, sdLastPFA);
    
    for fig_indx = 1:3
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3*fig_indx)],'y');
        Ymin_figure = logical(fig_indx == 1)*6.5 + logical(fig_indx == 2)*45 + ...
                      logical(fig_indx == 3)*2.5;
        for ax_indx = 1:3
            ax_plot = ax(ax_indx+3*(fig_indx-1));
            ax_plot_ylim = ylim(ax_plot);
            ylim(ax_plot, [ax_plot_ylim(1),Ymin_figure]);
            if fig_indx == 3
                % Move "Fixation" text further down to avoid overlap with tick labels
                text(ax_plot, 2.75, ax_plot_ylim(1)-0.5, 'Fixation', ...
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
    leg.NumColumns = 3;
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
    get_comparison_values(TableMediumComparison, TableLastPFAMeasured,tissue_roi, mpm_contrast)

    tissue_table_filter = ismember(TableMediumComparison.("ROI"), tissue_roi) & ismember(TableMediumComparison.("MPM-Contrast"),mpm_contrast);
    tissue_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), tissue_roi) & ismember(TableLastPFAMeasured.("MPM-Contrast"),mpm_contrast);

    InSituMedianVals = TableMediumComparison.Median_Region(tissue_table_filter & ismember(TableMediumComparison.Fixative,'In-Situ'));
    LastPFAMedianVals = TableLastPFAMeasured.Median_Region(tissue_tablePFA_filter);   
    
    if strcmp(mpm_contrast,'A')
        solution_table_filter = ismember(TableMediumComparison.("ROI"), 'CSF') & ismember(TableMediumComparison.("MPM-Contrast"),mpm_contrast);
        solution_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ismember(TableLastPFAMeasured.("MPM-Contrast"),mpm_contrast);

        InSituMedianVals = InSituMedianVals./TableMediumComparison.Median_Region(solution_table_filter & ismember(TableMediumComparison.Fixative,'In-Situ'));
        LastPFAMedianVals = LastPFAMedianVals./TableLastPFAMeasured.Median_Region(solution_tablePFA_filter);
    end
    
    InSituMedianVals(isnan(InSituMedianVals)) = [];
    LastPFAMedianVals(isnan(LastPFAMedianVals)) = [];
end

function [pbsVals, xSpreadPlot] = get_all_pbs_values(TablePBS_All, tissue_roi, mpm_contrast)

    tissue_filter = ismember(TablePBS_All.("ROI"), tissue_roi) & ...
        ismember(TablePBS_All.("MPM-Contrast"), mpm_contrast);
    pbsVals = TablePBS_All.Median_Region(tissue_filter);
    pbsTimes = TablePBS_All.Time(tissue_filter);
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

function [meanCurve, CIcurve, StdCurve, transformedTimePoints] = get_data_interpolated(TableFixativeRed, tissue_roi, mpm_contrast, commonTimePoints, brain_list)

    for brain_indx = 1:numel(brain_list)
        brain_fix_interpol = TableFixativeRed(TableFixativeRed.("ROI") == tissue_roi & ...
                                              TableFixativeRed.("MPM-Contrast") == mpm_contrast & ...
                                              ismember(TableFixativeRed.Fixative,'PFA') & ...
                                              ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}),{'Time','Median_Region'});

        if ~strcmp(mpm_contrast,'A')
            brain_data(brain_indx,:) = interp1(brain_fix_interpol.Time, brain_fix_interpol.Median_Region, commonTimePoints, 'linear', 'extrap');
        else
            brain_fix_norm = brain_fix_interpol.Median_Region./TableFixativeRed.Median_Region(ismember(TableFixativeRed.("ROI"),'CSF') & ...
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
