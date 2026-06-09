function get_figure_zoom_in_lastPFA_PBS_comparison(TableMediumComparison, TablePBS_All, TableFixative, params)
    
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    region_value_column = get_region_value_column(params);

    TableLastPFAMeasured = [];
    TableFixativeRed = TableFixative(TableFixative.Time <= 150,:);
    brain_list = unique(TableFixativeRed.Brain_Name);
    Parameter_for_table = numel(unique(TableFixative.ROI))*numel(unique(TableFixative.("MPM-Contrast")));

    for brain_indx = [1,3:numel(brain_list)]
        TableLastPFAMeasured = [TableLastPFAMeasured;...
                                tail(sortrows(TableFixative(ismember(TableFixative.Fixative,'PFA') & ...
                                ismember(TableFixative.Brain_Name, brain_list{brain_indx}),:),{'Time','Brain_Name',region_value_column}),Parameter_for_table)];
    end

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1250];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";

    for tissue_indx = 1:3
        for MPM_indx = 1:4
            ax(3*(MPM_indx-1)+tissue_indx) = nexttile(t);

            time_all_lastPFA = TableLastPFAMeasured.Time(ismember(TableLastPFAMeasured.("ROI"), tissue_name(tissue_indx)) & ...
                                                         ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));
                
            x_value_all_lastPFA = ((4.7-4.3)/(620-92)*(time_all_lastPFA-92)+4.3);
            x_value_all_lastPFA(3:5) = x_value_all_lastPFA(2:4);
            x_value_all_lastPFA(2) = NaN;

            pbsSubTable = TablePBS_All(ismember(TablePBS_All.("ROI"), tissue_name(tissue_indx)) & ...
                                       ismember(TablePBS_All.("MPM-Contrast"), MPM_name(MPM_indx)), :);
            pbsTimesAll = pbsSubTable.Time(~isnan(pbsSubTable.(region_value_column)));
            xPBS_min = 4.85;
            xPBS_max = 5.0;

            for brain_indx = [1,3:numel(brain_list)]
                brain_name = brain_list(brain_indx);
                
                x_lastPFA = x_value_all_lastPFA(brain_indx);
                y_lastPFA = TableLastPFAMeasured.(region_value_column)(ismember(TableLastPFAMeasured.Brain_Name, brain_name) &...
                                                                   ismember(TableLastPFAMeasured.("ROI"), tissue_name(tissue_indx)) & ...
                                                                   ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));
                y_lastPFA = mean(y_lastPFA, 'omitnan');

                pbsBrain = pbsSubTable(ismember(pbsSubTable.Brain_Name, brain_name), :);
                x_pbs = map_pbs_time_to_zoom_x(pbsBrain.Time, pbsTimesAll, xPBS_min, xPBS_max);
                y_pbs = pbsBrain.(region_value_column);

                if MPM_indx == 4
                    csf_lastPFA = TableLastPFAMeasured.(region_value_column)(ismember(TableLastPFAMeasured.Brain_Name, brain_name) &...
                        ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ...
                        ismember(TableLastPFAMeasured.("MPM-Contrast"), MPM_name(MPM_indx)));
                    y_lastPFA = y_lastPFA ./ mean(csf_lastPFA, 'omitnan');

                    csfRows = TablePBS_All(ismember(TablePBS_All.Brain_Name, brain_name) & ...
                        ismember(TablePBS_All.("ROI"), 'CSF') & ...
                        ismember(TablePBS_All.("MPM-Contrast"), MPM_name(MPM_indx)), :);
                    for pbs_i = 1:numel(y_pbs)
                        csf_match = csfRows.(region_value_column)(abs(csfRows.Time - pbsBrain.Time(pbs_i)) < 1e-6);
                        if ~isempty(csf_match)
                            y_pbs(pbs_i) = y_pbs(pbs_i) ./ csf_match(1);
                        else
                            y_pbs(pbs_i) = y_pbs(pbs_i) ./ mean(csfRows.(region_value_column), 'omitnan');
                        end
                    end
                end

                y_pbs(isnan(y_pbs)) = [];
                x_pbs(isnan(y_pbs)) = [];

                if ~isempty(y_pbs)
                    plot([x_lastPFA, x_pbs'], [y_lastPFA, y_pbs'], '--o', 'LineWidth', 2, 'DisplayName', brain_name);
                    hold on;
                else
                    plot(x_lastPFA, y_lastPFA, '--o', 'LineWidth', 2, 'DisplayName', brain_name);
                    hold on;
                end
            end

            pbsTickTimes = unique(pbsTimesAll);
            if isempty(pbsTickTimes)
                pbsTickX = 5;
                pbsTickLabels = "~ +9 d";
            else
                pbsTickX = map_pbs_time_to_zoom_x(pbsTickTimes, pbsTimesAll, xPBS_min, xPBS_max);
                pbsTickLabels = string(round(pbsTickTimes, 1)) + " d";
            end
            xticks([x_value_all_lastPFA(~isnan(x_value_all_lastPFA))', pbsTickX]);
            xticklabels([string(time_all_lastPFA(~isnan(x_value_all_lastPFA)))', pbsTickLabels]);
            xtickangle(45);
            hold on;

            LastPFAVals = TableLastPFAMeasured.(region_value_column)(ismember(TableLastPFAMeasured.("ROI"), tissue_name(tissue_indx)) & ...
                                                             ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));

            [PBSMedianVals, pbsTimeSpreadPlot] = get_all_pbs_mpm_values(pbsSubTable, TableMediumComparison, tissue_name(tissue_indx), MPM_name(MPM_indx), region_value_column);
            
            if MPM_indx == 4
               LastPFAVals = LastPFAVals./TableLastPFAMeasured.(region_value_column)(ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ...
                                                                             ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));
            end

            LastPFAVals(isnan(LastPFAVals)) = [];
            
            errorbarxy(4.5,mean(LastPFAVals),0.2,std(LastPFAVals),{'sc','c','c'}); hold on;
            if ~isempty(PBSMedianVals)
                errorbarxy(5, mean(PBSMedianVals), pbsTimeSpreadPlot, std(PBSMedianVals), {[0.6350, 0.0780, 0.1840]}); hold on;
            end
            xline(4.75,'Label','Last fixation to hydration','FontSize',10,'FontWeight','bold');
            xlim([4.25,5.05]); grid minor; box off;  
        end
    end
    
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3*fig_indx)],'y');
    end
    
    ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(7),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(10),'N_{A} [a.u.]','FontSize',20,'FontWeight','bold');
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
    leg = legend(ax(3));
    leg.String(6) = {'Mean (+ sd - specimen & time) last fix. measurement'};
    leg.String(5) = {''};
    leg.NumColumns = 2;
    leg.Orientation = 'horizontal';
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos))
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_LastPFA_Hydration_Comparison_perSpecimen.png']),'Resolution',300);
end

function xPBS = map_pbs_time_to_zoom_x(pbsTimes, pbsTimesAll, xMin, xMax)
    pbsTimes = pbsTimes(:);
    refTimes = pbsTimesAll(:);
    refTimes = refTimes(~isnan(refTimes));
    if isempty(refTimes)
        xPBS = mean([xMin, xMax]) * ones(size(pbsTimes));
        return;
    end
    tMin = min(refTimes);
    tMax = max(refTimes);
    if tMax == tMin
        xPBS = mean([xMin, xMax]) * ones(size(pbsTimes));
    else
        xPBS = xMin + (pbsTimes - tMin) / (tMax - tMin) * (xMax - xMin);
    end
end

function [pbsVals, xSpreadPlot] = get_all_pbs_mpm_values(pbsSubTable, TableMediumComparison, tissue_roi, mpm_contrast, region_value_column)

    pbsVals = pbsSubTable.(region_value_column);
    pbsTimes = pbsSubTable.Time;
    valid = ~isnan(pbsVals);
    pbsVals = pbsVals(valid);
    pbsTimes = pbsTimes(valid);

    if strcmp(mpm_contrast, 'A')
        csfVals = TableMediumComparison.(region_value_column)(ismember(TableMediumComparison.("ROI"), 'CSF') & ...
            ismember(TableMediumComparison.("MPM-Contrast"), mpm_contrast) & ...
            ismember(TableMediumComparison.Fixative, 'PBS'));
        csfVals = csfVals(~isnan(csfVals));
        if numel(csfVals) == numel(pbsVals)
            pbsVals = pbsVals ./ csfVals;
        elseif ~isempty(csfVals)
            pbsVals = pbsVals ./ mean(csfVals, 'omitnan');
        end
    end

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
