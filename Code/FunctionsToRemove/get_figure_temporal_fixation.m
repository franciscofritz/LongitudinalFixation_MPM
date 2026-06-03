function [TablePreferredModels, TablePreferredModels_noTime0] = ...
    get_figure_temporal_fixation(TableFixative,TableFittingResults,FittedModels,table_min,...
                                 TableFittingResults_noTime0,FittedModels_noTime0,table_min_noTime0,params)

    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    Solution_Normalisation = params.normalisationA;
    brain_list =  unique(TableFixative.Brain_Name);
    colour_list = brewermap(5,'Dark2');

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";

    for tissue_indx = 1:3
        for mpm_indx = 1:4
            ax(3*(mpm_indx-1)+tissue_indx) = nexttile(t);
            ReducedTable = TableFixative(ismember(TableFixative.("MPM-Contrast"),MPM_name(mpm_indx)) & ...
                                         ismember(TableFixative.("ROI"),tissue_name(tissue_indx)),:);
            for data_indx = 1:numel(brain_list)
                XData = unique(ReducedTable.Time(ismember(ReducedTable.Brain_Name,brain_list(data_indx))));
                mMPM_toPlot = ReducedTable.Median_Region(ismember(ReducedTable.Brain_Name,brain_list(data_indx)));
                semMPM_toPlot = ReducedTable.SEM_median_Region(ismember(ReducedTable.Brain_Name,brain_list(data_indx)));

                if mpm_indx == 4 && data_indx > 2
                    mMPM_toPlot = mMPM_toPlot./Solution_Normalisation(data_indx - 1);
                    semMPM_toPlot = semMPM_toPlot./Solution_Normalisation(data_indx - 1);
                elseif mpm_indx == 4 && data_indx == 2
                    mMPM_toPlot = mMPM_toPlot * NaN;
                    semMPM_toPlot = semMPM_toPlot * NaN;
                elseif mpm_indx == 4 && data_indx == 1
                    mMPM_toPlot = mMPM_toPlot./Solution_Normalisation(data_indx);
                    semMPM_toPlot = semMPM_toPlot./Solution_Normalisation(data_indx);
                end
                
                errorbar(ax(3*(mpm_indx-1)+tissue_indx),XData,mMPM_toPlot,semMPM_toPlot,...
                             'x','Color',colour_list(data_indx,:),'MarkerSize',15); grid minor; box off; ...
                             xlim([-0.5,150.5]); xticks(0:25:150); hold on; 
            end
        end
    end

    TablePreferredModels = table;
    TablePreferredModels_noTime0 = table;

    index_plot = [11,7,3,12,8,4,10,6,2,9,5,1];
    for plot_indx = 1:12
        % The order that table_min has is the following: WM (1-4), 
        % cGM (5-8) and dGM (9-12). In each tissue class, the contrasts are
        % ordered as A, MTsat, R_1 and R_2*. This is the same order, along the
        % second axis, of the FittedModels variable.
        p_indx = index_plot(plot_indx);

        for study_indx = 1
            if study_indx == 1
                table_to_plot = TableFittingResults;
                table_min_to_plot = table_min;
            else
                table_to_plot = TableFittingResults_noTime0;
                table_min_to_plot = table_min_noTime0;
            end

            PrefModelIndex = table_to_plot.RowIndex_FittedModel(ismember(table_to_plot.("MPM-Contrast"),table_min_to_plot.("MPM-Contrast")(p_indx)) & ...
                                                                ismember(table_to_plot.("ROI"),table_min_to_plot.("ROI")(p_indx)) & ...
                                                                table_to_plot.dBIC_toIY == table_min_to_plot.Min(p_indx));
            PlotIndex = table_to_plot.ColumnIndex_FittedModel(ismember(table_to_plot.("MPM-Contrast"),table_min_to_plot.("MPM-Contrast")(p_indx)) & ...
                                                              ismember(table_to_plot.("ROI"),table_min_to_plot.("ROI")(p_indx)) & ...
                                                              table_to_plot.dBIC_toIY == table_min_to_plot.Min(p_indx));
            if study_indx == 1
                if strcmp(table_min_to_plot.("MPM-Contrast")(p_indx),'R_1') && strcmp(table_min_to_plot.("ROI")(p_indx),'cGM')
                    table_min_to_plot.Min(p_indx) = table_to_plot.dBIC_toIY(ismember(table_to_plot.("MPM-Contrast"),table_min_to_plot.("MPM-Contrast")(p_indx)) & ...
                                                                            ismember(table_to_plot.("ROI"),table_min_to_plot.("ROI")(p_indx)) & ...
                                                                            ismember(table_to_plot.("Model"),"SES_M1_model"));
                    PrefModelIndex = 2;
                end

                TablePreferredModels = [TablePreferredModels;table_to_plot(ismember(table_to_plot.("MPM-Contrast"),table_min_to_plot.("MPM-Contrast")(p_indx)) & ...
                                                                           ismember(table_to_plot.("ROI"),table_min_to_plot.("ROI")(p_indx)) & ...
                                                                           table_to_plot.dBIC_toIY == table_min_to_plot.Min(p_indx),:)];
                preferred_model{plot_indx} = ...
                    table_to_plot.Model(ismember(table_to_plot.("MPM-Contrast"),table_min_to_plot.("MPM-Contrast")(p_indx)) & ...
                                        ismember(table_to_plot.("ROI"),table_min_to_plot.("ROI")(p_indx)) & ...
                                        table_to_plot.dBIC_toIY == table_min_to_plot.Min(p_indx));
                
                fplot(ax(plot_indx),FittedModels{PrefModelIndex,PlotIndex},[0,150],'k','LineWidth',2); grid minor; box off; hold on;
            else
                TablePreferredModels_noTime0 = [TablePreferredModels_noTime0;table_to_plot(ismember(table_to_plot.("MPM-Contrast"),table_min_to_plot.("MPM-Contrast")(p_indx)) & ...
                                                                                           ismember(table_to_plot.("ROI"),table_min_to_plot.("ROI")(p_indx)) & ...
                                                                                           table_to_plot.dBIC_toIY == table_min_to_plot.Min(p_indx),:)];
                fplot(ax(plot_indx),FittedModels_noTime0{PrefModelIndex,PlotIndex},[0,150],'ok','LineWidth',2); grid minor; box off; hold on;
            end
        end
    end
    
    mean_correlation = TablePreferredModels.("R-squared");
    %mean_RMSE = mean(squeeze(params.RMSE_fit_per_brain(:,:,:,3)),3,'omitnan');
    mean_nAbsError = TablePreferredModels.("nMAE");

    % Labels and details
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3+3*(fig_indx-1))],'y');
        
        YtextMax = logical(fig_indx == 1)*4.5 + logical(fig_indx == 2)*42.5 ...
                        + logical(fig_indx == 3)*2.3 + logical(fig_indx == 4)*1.3;
        
        YMax = logical(fig_indx == 1)*4.8 + logical(fig_indx == 2)*45 ...
               + logical(fig_indx == 3)*2.45 + logical(fig_indx == 4)*1.375;
        
        for ax_indx = 1:3
            ax_plot = ax(ax_indx+3*(fig_indx-1));
            ax_plot_ylim = ylim(ax_plot);
            ylim(ax_plot,[ax_plot_ylim(1), YMax]);
            
            if strcmp(preferred_model{ax_indx + 3*(fig_indx-1)},"SES_M1_model")
                model_str = 'Mono-exponential';
            elseif strcmp(preferred_model{ax_indx + 3*(fig_indx-1)},"DES_M2_model")
                model_str = 'Bi-exponential';
            else
                model_str = 'Inverse YH';
            end

            text(ax_plot,75,YtextMax,{['nMAE: ' num2str(mean_nAbsError(3*(fig_indx-1)+ax_indx)*100,'%.2f') '%, R^2: ' num2str(mean_correlation(3*(fig_indx-1)+ax_indx),'%.2f')],model_str},'FontSize',18,'FontWeight','bold','HorizontalAlignment','center');          
        end
    end
    
    ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(7),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(10),'N_A [a.u.]','FontSize',20,'FontWeight','bold'); 
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
    xlabel(ax(11),'Time [days]','FontSize',20,'FontWeight','bold');
    leg = legend([brain_list','Pref. Saturation model'],...
                  "Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_FixationModelling.png']),'Resolution',300);

end