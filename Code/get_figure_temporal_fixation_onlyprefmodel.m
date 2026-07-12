function [TablePreferredModels,PreferredModel_sorted] = get_figure_temporal_fixation_onlyprefmodel(TableFixative,...
                                TableFittingResults,FittedModels,table_min,params)

    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    region_value_column = get_region_value_column(params);
    brain_list = get_canonical_brain_list(unique(TableFixative.Brain_Name, 'stable'));
    colour_list = get_brain_plot_colours(brain_list);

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
                mMPM_toPlot = ReducedTable.(region_value_column)(ismember(ReducedTable.Brain_Name,brain_list(data_indx)));

                if mpm_indx == 4
                    CSF_vals = TableFixative.(region_value_column)(ismember(TableFixative.("MPM-Contrast"),MPM_name(mpm_indx)) & ...
                                                           ismember(TableFixative.("ROI"),'CSF') & ...
                                                           ismember(TableFixative.Brain_Name,brain_list(data_indx)));
                    mMPM_toPlot = mMPM_toPlot./CSF_vals;
                    mMPM_toPlot(XData == 0) = [];
                    XData(XData == 0) = [];
                    disp([XData;mMPM_toPlot]);
                end
                
                scatter(ax(3*(mpm_indx-1)+tissue_indx),XData,mMPM_toPlot,...%,semMPM_toPlot,...
                        50,'o','filled','Color',colour_list(data_indx,:)); grid minor; box off; ...
                        xlim([-0.5,150.5]); xticks(0:25:150); hold on; 
            end
        end
    end

    TablePreferredModels = table;

    index_plot = [11,7,3,12,8,4,10,6,2,9,5,1];
    for plot_indx = 1:12
        % The order that table_min has is the following: WM (1-4), 
        % cGM (5-8) and dGM (9-12). In each tissue class, the contrasts are
        % ordered as A, MTsat, R_1 and R_2*. This is the same order, along the
        % second axis, of the FittedModels variable.
        p_indx = index_plot(plot_indx);

        SummaryTable = TableFittingResults(ismember(TableFittingResults.("MPM-Contrast"),table_min.("MPM-Contrast")(p_indx)) & ...
                                           ismember(TableFittingResults.("ROI"),table_min.("ROI")(p_indx)) & ...
                                           ismember(TableFittingResults.Model,table_min.Model(p_indx)),:);
        
        indx_row = 1*strcmp(table_min.("MPM-Contrast")(p_indx),"R_1")+2*strcmp(table_min.("MPM-Contrast")(p_indx),"R_2*")...
                  +3*strcmp(table_min.("MPM-Contrast")(p_indx),"MTsat")+4*strcmp(table_min.("MPM-Contrast")(p_indx),"A");

        indx_col = 1*strcmp(table_min.("ROI")(p_indx),"dGM")+2*strcmp(table_min.("ROI")(p_indx),"cGM")...
                  +3*strcmp(table_min.("ROI")(p_indx),"WM");

        PrefModelIndex = SummaryTable.RowIndex_FittedModel;
        PlotIndex = SummaryTable.ColumnIndex_FittedModel;
        
        TablePreferredModels = [TablePreferredModels;SummaryTable];
        preferred_model{plot_indx} = SummaryTable.Model;

        PreferredModel_sorted{indx_row,indx_col} = FittedModels{PrefModelIndex,PlotIndex};
        
        plot_preferred_model_curve(ax(plot_indx), FittedModels{PrefModelIndex,PlotIndex});
        grid minor; box off; hold on;
    end

    % Labels and details
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3+3*(fig_indx-1))],'y');
        
        YtextMax = logical(fig_indx == 1)*4.5 + logical(fig_indx == 2)*42.5 ...
                        + logical(fig_indx == 3)*2.3 + logical(fig_indx == 4)*1;
        
        YMax = logical(fig_indx == 1)*4.55 + logical(fig_indx == 2)*43 ...
               + logical(fig_indx == 3)*2.35 + logical(fig_indx == 4)*1.02;
        
        for ax_indx = 1:3
            ax_plot = ax(ax_indx+3*(fig_indx-1));
            ax_plot_ylim = ylim(ax_plot);
            ylim(ax_plot,[ax_plot_ylim(1), YMax]);

            if (fig_indx == 1 && ax_indx == 3) || (fig_indx == 3 && ax_indx == 2) || ...
                    fig_indx == 4
                not_important_indicator = '*';
            else
                not_important_indicator = '';
            end
            
            if strcmp(preferred_model{ax_indx + 3*(fig_indx-1)},"SES_M1_model")
                model_str = ['Mono-exponential' not_important_indicator];
            elseif strcmp(preferred_model{ax_indx + 3*(fig_indx-1)},"DES_M2_model")
                model_str = ['Bi-exponential' not_important_indicator];
            elseif strcmp(preferred_model{ax_indx + 3*(fig_indx-1)},"NULL_M3_model")
                model_str = ['Null model' not_important_indicator];
            else
                model_str = ['Inverse Yong-Hing' not_important_indicator];
            end

            text(ax_plot,75,YtextMax,model_str,'FontSize',18,'FontWeight','bold','HorizontalAlignment','center');          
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
    leg = legend([brain_list, "Pref. Saturation model"], ...
                  "Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_FixationModelling.png']),'Resolution',300);
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_FixationModelling.svg']),'-dsvg');

end

function plot_preferred_model_curve(ax_plot, model_fun)

    x_plot = linspace(0, 150, 500);
    y_plot = arrayfun(model_fun, x_plot);
    plot(ax_plot, x_plot, y_plot, 'k', 'LineWidth', 2);

end