function [nRMSE,nMAE,r_squared] = get_nRMSE_nMAE_Rsquare_fit_per_brain(TableFixative,TableFittingResults,FittedModels,table_min,params)

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";
    colour_list = brewermap(5,'Dark2');

    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    Solution_Normalisation = params.normalisationA;
    brain_list =  unique(TableFixative.Brain_Name);
    % The order that table_min has is the following: WM (1-4), 
    % cGM (5-8) and dGM (9-12). In each tissue class, the contrasts are
    % ordered as A, MTsat, R_1 and R_2*. This is the same order, along the
    % second axis, of the FittedModels variable.
    index_plot = [11,7,3,12,8,4,10,6,2,9,5,1];

    for tissue_indx = 1:3
        for mpm_indx = 1:4
            ReducedTable = TableFixative(ismember(TableFixative.("MPM-Contrast"),MPM_name(mpm_indx)) & ...
                                         ismember(TableFixative.("ROI"),tissue_name(tissue_indx)),:);
            
            p_indx = index_plot(tissue_indx + 3*(mpm_indx - 1));
            PrefModelIndex = TableFittingResults.RowIndex_FittedModel(ismember(TableFittingResults.("MPM-Contrast"),table_min.("MPM-Contrast")(p_indx)) & ...
                                                                      ismember(TableFittingResults.("ROI"),table_min.("ROI")(p_indx)) & ...
                                                                      TableFittingResults.dBIC_toIY == table_min.Min(p_indx));
            PlotIndex = TableFittingResults.ColumnIndex_FittedModel(ismember(TableFittingResults.("MPM-Contrast"),table_min.("MPM-Contrast")(p_indx)) & ...
                                                                      ismember(TableFittingResults.("ROI"),table_min.("ROI")(p_indx)) & ...
                                                                      TableFittingResults.dBIC_toIY == table_min.Min(p_indx));

            ax(3*(mpm_indx-1)+tissue_indx) = nexttile(t);

            for data_indx = 1:numel(brain_list)
                XData = unique(ReducedTable.Time(ismember(ReducedTable.Brain_Name,brain_list(data_indx))));
                mMPM_toPlot = ReducedTable.Median_Region(ismember(ReducedTable.Brain_Name,brain_list(data_indx)));
                %semMPM_toPlot = ReducedTable.SEM_median_Region(ismember(ReducedTable.Brain_Name,brain_list(data_indx)));

                if mpm_indx == 4 && data_indx > 2
                    mMPM_toPlot = mMPM_toPlot./Solution_Normalisation(data_indx - 1);
                    %semMPM_toPlot = semMPM_toPlot./Solution_Normalisation(data_indx - 1);
                elseif mpm_indx == 4 && data_indx == 2
                    mMPM_toPlot = mMPM_toPlot * NaN;
                    %semMPM_toPlot = semMPM_toPlot * NaN;
                elseif mpm_indx == 4 && data_indx == 1
                    mMPM_toPlot = mMPM_toPlot./Solution_Normalisation(data_indx);
                    %semMPM_toPlot = semMPM_toPlot./Solution_Normalisation(data_indx);
                end

                fitted_model_evaluation = FittedModels{PrefModelIndex,PlotIndex}(XData);
                S_residual = (mMPM_toPlot - fitted_model_evaluation).^2;
                SS_residual = sum(S_residual,'omitnan');
                SS_total = sum((mMPM_toPlot - mean(mMPM_toPlot)).^2);
                r_squared(mpm_indx,tissue_indx,data_indx) = 1 - SS_residual./SS_total;
                nMAE(mpm_indx,tissue_indx,data_indx) = mean(abs(mMPM_toPlot - fitted_model_evaluation))/mean(mMPM_toPlot);
                nRMSE(mpm_indx,tissue_indx,data_indx) = sqrt(SS_residual/numel(mMPM_toPlot))/mean(mMPM_toPlot);
                
                plot(ax(3*(mpm_indx-1)+tissue_indx),XData,S_residual/mean(mMPM_toPlot),...
                     'x','Color',colour_list(data_indx,:),'MarkerSize',15); grid minor; box off; ...
                     xlim([-0.5,150.5]); xticks(0:25:150); hold on;
            end
            
            mean_nRMSE = mean(nRMSE,3,'omitnan');
            %Ylim_Subplot = logical(mpm_indx == 1)*0.38 + logical(mpm_indx == 2)*0.15 + ...
            %               logical(mpm_indx == 3)*0.28 + logical(mpm_indx == 4)*0.42;
            Ylim_Subplot = logical(mpm_indx == 1)*0.095 + logical(mpm_indx == 2)*0.39 + ...
                           logical(mpm_indx == 3)*0.047 + logical(mpm_indx == 4)*0.047;
            text(ax(3*(mpm_indx-1)+tissue_indx),110,Ylim_Subplot,['<nRMSE>: ' num2str(mean_nRMSE(mpm_indx,tissue_indx)*100,'%.2f') '%'],'FontSize',18,'FontWeight','bold','HorizontalAlignment','center');          
        end
    end
    
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3+3*(fig_indx-1))],'y');
        switch fig_indx
            case 1
                ylim(ax(1+3*(fig_indx-1)),[0,0.1]);
            case 2
                ylim(ax(1+3*(fig_indx-1)),[0,0.4]);
            case 3
                ylim(ax(1+3*(fig_indx-1)),[0,0.05]);
            case 4
                ylim(ax(1+3*(fig_indx-1)),[0,0.05]);
        end
    end

    ylabel(ax(1),'nRMSE(R_1)','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'nRMSE(R_2*)','FontSize',20,'FontWeight','bold');
    ylabel(ax(7),'nRMSE(MTsat)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(10),'nRMSE(N_A)','FontSize',20,'FontWeight','bold'); 
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
    xlabel(ax(11),'Time [days]','FontSize',20,'FontWeight','bold');
    leg = legend(brain_list',"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_DataModel_FixationModelling.png']),'Resolution',300);

    %% second figure, <nMAE>

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
    colour_list = brewermap(5,'Dark2');

    tissue_name = params.tissue_name;
    brain_list =  unique(TableFixative.Brain_Name);

    for mpm_indx = 1:4
        ax(2*mpm_indx-1) = nexttile(t);
        boxplot(squeeze(nMAE(mpm_indx,:,:))'); grid minor; box off; hold on;
        xticklabels(tissue_name);
        ax(2*mpm_indx) = nexttile(t);
        boxplot(squeeze(r_squared(mpm_indx,:,:))'); grid minor; box off; hold on;
        yline(0,'.');
        xticklabels(tissue_name);
        for brain_indx = 1:size(nMAE,3)
            scatter(ax(2*mpm_indx-1),1:3,squeeze(nMAE(mpm_indx,:,brain_indx))',100,'o','MarkerFaceColor',colour_list(brain_indx,:));
            scatter(ax(2*mpm_indx),1:3,squeeze(r_squared(mpm_indx,:,brain_indx))',100,'o','MarkerFaceColor',colour_list(brain_indx,:));
        end
    end
    
    ylabel(ax(1),'nMAE(R_1)','FontSize',20,'FontWeight','bold');
    ylabel(ax(2),'R^2(R_1)','FontSize',20,'FontWeight','bold');
    ylabel(ax(3),'nMAE(R_2*)','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'R^2(R_2*)','FontSize',20,'FontWeight','bold');
    ylabel(ax(5),'nMAE(MTsat)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(6),'R^2(MTsat)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(7),'nMAE(N_A)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(8),'R^2(N_A)','FontSize',20,'FontWeight','bold'); 

    leg = legend(["",brain_list'],"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nMAE_Rsquared_DataModel_FixationModelling.png']),'Resolution',300);
end