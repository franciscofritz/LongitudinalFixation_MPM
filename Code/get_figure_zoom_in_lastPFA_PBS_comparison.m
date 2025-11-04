function get_figure_zoom_in_lastPFA_PBS_comparison(TableMediumComparison,TableFixative,params)
    
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;

    TableLastPFAMeasured = [];
    TableFixativeRed = TableFixative(TableFixative.Time <= 150,:);
    brain_list = unique(TableFixativeRed.Brain_Name);
    Parameter_for_table = numel(unique(TableFixative.ROI))*numel(unique(TableFixative.("MPM-Contrast")));

    for brain_indx = [1,3:numel(brain_list)]
        TableLastPFAMeasured = [TableLastPFAMeasured;...
                                tail(sortrows(TableFixative(ismember(TableFixative.Fixative,'PFA') & ...
                                ismember(TableFixative.Brain_Name, brain_list{brain_indx}),:),{'Time','Brain_Name','Median_Region'}),Parameter_for_table)];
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

            for brain_indx = [1,3:numel(brain_list)]
                brain_name = brain_list(brain_indx);
                
                x_values = [x_value_all_lastPFA(brain_indx),5];
                y_values(1,1) = TableLastPFAMeasured.Median_Region(ismember(TableLastPFAMeasured.Brain_Name, brain_name) &...
                                                                   ismember(TableLastPFAMeasured.("ROI"), tissue_name(tissue_indx)) & ...
                                                                   ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));
                y_values(1,2) = TableMediumComparison.Median_Region(ismember(TableMediumComparison.Brain_Name, brain_name) &...
                                                                    ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) &...
                                                                    ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) &...
                                                                    ismember(TableMediumComparison.Fixative,'PBS'));
                if MPM_indx == 4
                    y_values(1,1) = y_values(1,1)/TableLastPFAMeasured.Median_Region(ismember(TableLastPFAMeasured.Brain_Name, brain_name) &...
                                                                                     ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ...
                                                                                     ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));

                    y_values(1,2) = y_values(1,2)./TableMediumComparison.Median_Region(ismember(TableMediumComparison.Brain_Name, brain_name) &...
                                                                                       ismember(TableMediumComparison.("ROI"), 'CSF') &...
                                                                                       ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) &...
                                                                                       ismember(TableMediumComparison.Fixative,'PBS'));
                end
                plot(x_values',y_values','--o','LineWidth',2,'DisplayName',brain_name); hold on;
            end
            xticks([x_value_all_lastPFA(~isnan(x_value_all_lastPFA))',5]); xticklabels([string(time_all_lastPFA)',"~ +9 d"]); xtickangle(45); hold on;

            LastPFAVals = TableLastPFAMeasured.Median_Region(ismember(TableLastPFAMeasured.("ROI"), tissue_name(tissue_indx)) & ...
                                                             ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));

            PBSMedianVals = TableMediumComparison.Median_Region(TableMediumComparison.("ROI") == tissue_name(tissue_indx) & ...
                                                                ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                ismember(TableMediumComparison.Fixative,'PBS'));
            
            if MPM_indx == 4
               LastPFAVals = LastPFAVals./TableLastPFAMeasured.Median_Region(ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ...
                                                                             ismember(TableLastPFAMeasured.("MPM-Contrast"),MPM_name(MPM_indx)));

               PBSMedianVals = PBSMedianVals./TableMediumComparison.Median_Region(ismember(TableMediumComparison.("ROI"), 'CSF') & ...
                                                                                  ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                                  ismember(TableMediumComparison.Fixative,'PBS'));
            end

            LastPFAVals(isnan(LastPFAVals)) = [];
            PBSMedianVals(isnan(PBSMedianVals)) = [];
            
            errorbarxy(4.5,mean(LastPFAVals),0.2,std(LastPFAVals),{'sc','c','c'}); hold on;
            errorbar(5,mean(PBSMedianVals),std(PBSMedianVals),'o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3,...
                'DisplayName','Mean (+ sd.) hydration ex vivo (Brain 1-6)'); hold on;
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