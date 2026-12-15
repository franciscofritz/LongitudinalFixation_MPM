function [RMSE_per_brain,RMSE_quartiles,...
            corr_val, corr_quartiles] = get_tau_nRMSE_LOOCV_per_brain_afterModelSelection(TableFixative,TableFittingResults,FittedModels,table_min,params)

    % % Residuals plotting
    % fig_handle = figure;
    % set(fig_handle,get_default_figure_settings());
    % plot_pos = [100 100 1500 1500];
    % set(gcf,'Position',plot_pos);
    % t = tiledlayout(4,3);
    % t.TileSpacing = "loose";
    % t.Padding = "tight";
    % t.TileIndexing = "columnmajor";

    tissue_name = params.tissue_name;
     MPM_name = params.MPM_name;
    % region_value_column = get_region_value_column(params);
    brain_list = get_canonical_brain_list(unique(TableFixative.Brain_Name, 'stable'));
    % colour_list = get_brain_plot_colours(brain_list);
    % legend_handles = gobjects(numel(brain_list), 1);
    % The order that table_min has is the following: WM (1-4), 
    % cGM (5-8) and dGM (9-12). In each tissue class, the contrasts are
    % ordered as A, MTsat, R_1 and R_2*. This is the same order, along the
    % second axis, of the FittedModels variable.
    index_plot = [11,7,3,12,8,4,10,6,2,9,5,1];

    for tissue_indx = 1:3
        for mpm_indx = 1:4
            % ReducedTable = TableFixative(ismember(TableFixative.("MPM-Contrast"),MPM_name(mpm_indx)) & ...
            %                              ismember(TableFixative.("ROI"),tissue_name(tissue_indx)),:);

            p_indx = index_plot(tissue_indx + 3*(mpm_indx - 1));
            % 
            % ax(3*(mpm_indx-1)+tissue_indx) = nexttile(t);

            for data_indx = 1:numel(brain_list)
                SummaryTable = TableFittingResults(ismember(TableFittingResults.("MPM-Contrast"),table_min.("MPM-Contrast")(p_indx)) & ...
                                                   ismember(TableFittingResults.("ROI"),table_min.("ROI")(p_indx)) & ...
                                                   ismember(TableFittingResults.BrainRemovedInFitting,brain_list(data_indx)) & ...
                                                   ismember(TableFittingResults.Model,table_min.Model(p_indx)), ...
                                                   {'RowIndex_FittedModel','ColumnIndex_FittedModel','SSE','RMSE','tau-corr'});

                if isempty(SummaryTable)
                    continue;
                end

                % PrefModelIndex = SummaryTable.RowIndex_FittedModel;
                % PlotIndex = SummaryTable.ColumnIndex_FittedModel;
                % 
                % XData = unique(ReducedTable.Time(ismember(ReducedTable.Brain_Name,brain_list(data_indx))));
                % mMPM_toPlot = ReducedTable.(region_value_column)(ismember(ReducedTable.Brain_Name,brain_list(data_indx)));
                % 
                % if mpm_indx == 4
                %     CSF_vals = TableFixative.(region_value_column)(ismember(TableFixative.("MPM-Contrast"),MPM_name(mpm_indx)) & ...
                %                                            ismember(TableFixative.("ROI"),'CSF') & ...
                %                                            ismember(TableFixative.Brain_Name,brain_list(data_indx)));
                %     mMPM_toPlot = mMPM_toPlot./CSF_vals;
                % end
                % 
                % fitted_model_evaluation = FittedModels{PrefModelIndex,PlotIndex,data_indx}(XData);
                corr_val(mpm_indx,tissue_indx,data_indx) = SummaryTable.("tau-corr");
                RMSE_per_brain(mpm_indx,tissue_indx,data_indx) = SummaryTable.RMSE;

                % error_time = (mMPM_toPlot-fitted_model_evaluation);

                % scatter_handle = scatter(ax(3*(mpm_indx-1)+tissue_indx),XData,error_time, ...
                %     50,'o','filled','Color',colour_list(data_indx,:));
                % if tissue_indx == 1 && mpm_indx == 1 && ~isgraphics(legend_handles(data_indx))
                %     legend_handles(data_indx) = scatter_handle;
                % end
                %      grid minor; box off; xlim([-0.5,150.5]); xticks(0:25:150); hold on;                
            end
        end
    end

    % for fig_indx = 1:4
    %     linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3+3*(fig_indx-1))],'y');
    % end
    % 
    % ylabel(ax(1),'\DeltaR_1','FontSize',20,'FontWeight','bold');
    % ylabel(ax(4),'\DeltaR_2*','FontSize',20,'FontWeight','bold');
    % ylabel(ax(7),'\DeltaMTsat','FontSize',20,'FontWeight','bold'); 
    % ylabel(ax(10),'\DeltaN_A','FontSize',20,'FontWeight','bold'); 
    % title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    % title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    % title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
    % xlabel(ax(11),'Time [days]','FontSize',20,'FontWeight','bold');
    % valid_legend_handles = legend_handles(isgraphics(legend_handles));
    % leg = legend(valid_legend_handles, string(brain_list(isgraphics(legend_handles))),"Orientation","horizontal");
    % leg.Layout.Tile = 'south';
    % set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    % set(findobj(gcf,'Position',plot_pos));
    % exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_ErrorDataModel_FixationModelling.png']),'Resolution',300);
    % print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_ErrorDataModel_FixationModelling.svg']),'-dsvg');

    %% second figure, <RMSE> & <tau>

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
    tissue_name = params.tissue_name;
    brain_list = get_canonical_brain_list(unique(TableFixative.Brain_Name, 'stable'));
    colour_list = get_brain_plot_colours(brain_list);
    legend_handles = gobjects(numel(brain_list), 1);
    MPM_label = {'R_1';'R_2*';'MTsat';'N_A'};
    metric_label = {'\tau';'RMSE'};
    corr_quartiles = zeros(numel(MPM_label),numel(tissue_name),2);
    RMSE_quartiles = zeros(numel(MPM_label),numel(tissue_name),2);
    
    for mpm_indx = 1:4
        for tissue_indx = 1:3
            model_name = table_min.Model(ismember(table_min.("MPM-Contrast"),MPM_name(mpm_indx)) & ...
                                         ismember(table_min.("ROI"),tissue_name(tissue_indx)));
            switch model_name
                case "SES_M1_model"
                    label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineMono-";
                case "DES_M2_model"
                    label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineBi-";
                case "NULL_M3_model"
                    label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineNull-";
                case "IY_model"
                    label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineIY-";
            end
        end

        for metric_indx = 1:2
            switch metric_indx
                case 1
                    metric_val = corr_val;
                    corr_quartiles(mpm_indx,:,1:2) = quantile(squeeze(metric_val(mpm_indx,:,:))',[0.25,0.75])';
                case 2
                    metric_val = RMSE_per_brain;
                    RMSE_quartiles(mpm_indx,:,1:2) = quantile(squeeze(metric_val(mpm_indx,:,:))',[0.25,0.75])';
            end

            ax(metric_indx + 2*(mpm_indx-1)) = nexttile(t);
            boxplot(squeeze(metric_val(mpm_indx,:,:))'); grid minor; box off; hold on;
            ax(metric_indx + 2*(mpm_indx-1)).TickLabelInterpreter = 'tex';
            xticklabels(ax(metric_indx + 2*(mpm_indx-1)),label_plot);
            ylabel(ax(metric_indx + 2*(mpm_indx-1)),[metric_label{metric_indx} '(' MPM_label{mpm_indx} ')'],'FontSize',20,'FontWeight','bold');
            
            for brain_indx = 1:size(metric_val,3)
                scatter_handle = scatter(ax(metric_indx + 2*(mpm_indx-1)),1:3,squeeze(metric_val(mpm_indx,:,brain_indx))', ...
                    100,'o','filled','Color',colour_list(brain_indx,:));
                if metric_indx == 1 && mpm_indx == 1 && ~isgraphics(legend_handles(brain_indx))
                    legend_handles(brain_indx) = scatter_handle;
                end
            end
        end

    end

    linkaxes([ax(1), ax(3), ax(5), ax(7)],'y');

    valid_legend_handles = legend_handles(isgraphics(legend_handles));
    leg = legend(valid_legend_handles, string(brain_list(isgraphics(legend_handles))),"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_AfterModelSelection_FixationModelling.png']),'Resolution',300);
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_AfterModelSelection_FixationModelling.svg']),'-dsvg');
end