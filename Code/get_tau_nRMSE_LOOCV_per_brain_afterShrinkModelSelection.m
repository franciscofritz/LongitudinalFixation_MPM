function [RMSE_per_brain_shrink, RMSE_shrink_quantiles,...
            corr_val_shrink, corr_shrink_quantiles] = get_tau_nRMSE_LOOCV_per_brain_afterShrinkModelSelection(TableFixative,TableFittingResults,FittedModels,table_min,params)

    brain_list = get_canonical_brain_list(unique(TableFixative.Brain_Name, 'stable'));

    for tissue_indx = 1:3
       p_indx = 4 - tissue_indx;
            
        for data_indx = 1:numel(brain_list)
            SummaryTable = TableFittingResults(ismember(TableFittingResults.("MPM-Contrast"),table_min.("MPM-Contrast")(p_indx)) & ...
                                               ismember(TableFittingResults.("ROI"),table_min.("ROI")(p_indx)) & ...
                                               ismember(TableFittingResults.BrainRemovedInFitting,brain_list(data_indx)) & ...
                                               ismember(TableFittingResults.Model,table_min.Model(p_indx)), ...
                                               {'RowIndex_FittedModel','ColumnIndex_FittedModel','SSE','RMSE','tau-corr'});
            
            if isempty(SummaryTable)
                continue;
            end

            corr_val_shrink(tissue_indx,data_indx) = SummaryTable.("tau-corr");
            RMSE_per_brain_shrink(tissue_indx,data_indx) = SummaryTable.RMSE;
        end
    end

    % second figure, <RMSE> & <tau>
    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1000 500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(1,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";
    colour_list = get_brain_plot_colours(brain_list);
    legend_handles = gobjects(numel(brain_list), 1);

    tissue_name = params.tissue_name;
    metric_label = {'\tau';'RMSE'};
    corr_shrink_quantiles = zeros(numel(tissue_name),2);
    RMSE_shrink_quantiles = zeros(numel(tissue_name),2);
    
    for tissue_indx = 1:3
        model_name = table_min.Model(ismember(table_min.("ROI"),tissue_name(tissue_indx)));
        switch model_name
            case "NULL_M1_model"
                label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineNull-";
            case "DIFF_M2_model"
                label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineDiff-";
            case "MONO_M3_model"
                label_plot(tissue_indx) = string(tissue_name(tissue_indx)) + "\newlineMono-";
        end
    end

    for metric_indx = 1:2
        switch metric_indx
            case 1
                metric_val = corr_val_shrink;
                corr_shrink_quantiles(:,1:2) = quantile(squeeze(metric_val(:,:))',[0.25,0.75])';
            case 2
                metric_val = RMSE_per_brain_shrink;
                RMSE_shrink_quantiles(:,1:2) = quantile(squeeze(metric_val(:,:))',[0.25,0.75])';
        end

        ax(metric_indx) = nexttile(t);
        boxplot(squeeze(metric_val(:,:))'); grid minor; box off; hold on;
        ax(metric_indx).TickLabelInterpreter = 'tex';
        xticklabels(ax(metric_indx),label_plot);
        ylabel(ax(metric_indx),[metric_label{metric_indx} '(rVol)'],'FontSize',20,'FontWeight','bold');
            
        for brain_indx = 1:size(metric_val,2)
            scatter_handle = scatter(ax(metric_indx),1:3,squeeze(metric_val(:,brain_indx))', ...
                100,'o','filled','Color',colour_list(brain_indx,:));
            if metric_indx == 1 && ~isgraphics(legend_handles(brain_indx))
                legend_handles(brain_indx) = scatter_handle;
            end
        end
    end

    valid_legend_handles = legend_handles(isgraphics(legend_handles));
    leg = legend(valid_legend_handles, string(brain_list(isgraphics(legend_handles))),"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_AfterModelSelection_ShrinkageModelling.svg']),'-dsvg');    
    %exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_AfterModelSelection_ShrinkageModelling.svg']),'Resolution',300);
end