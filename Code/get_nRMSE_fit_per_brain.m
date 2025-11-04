function [nRMSE_per_brain,corr_val] = get_nRMSE_fit_per_brain(TableFixative,TableFittingResults,FittedModels,table_min,params)

    % Residuals plotting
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
                                                                      TableFittingResults.AICc == table_min.Min(p_indx));
            PlotIndex = TableFittingResults.ColumnIndex_FittedModel(ismember(TableFittingResults.("MPM-Contrast"),table_min.("MPM-Contrast")(p_indx)) & ...
                                                                      ismember(TableFittingResults.("ROI"),table_min.("ROI")(p_indx)) & ...
                                                                      TableFittingResults.AICc == table_min.Min(p_indx));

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
                SS_residual = sum((fitted_model_evaluation - mMPM_toPlot).^2);

                corr_val(mpm_indx,tissue_indx,data_indx) = corr(mMPM_toPlot,fitted_model_evaluation,'type','Kendall');
                nRMSE_per_brain(mpm_indx,tissue_indx,data_indx) = sqrt(SS_residual/numel(mMPM_toPlot))/mean(mMPM_toPlot);
                abs_normalised_error_time = (abs(mMPM_toPlot./fitted_model_evaluation - 1));

                plot(ax(3*(mpm_indx-1)+tissue_indx),XData,abs_normalised_error_time,...
                     'x','Color',colour_list(data_indx,:),'MarkerSize',15); grid minor; box off; ...
                     xlim([-0.5,150.5]); xticks(0:25:150); hold on;                
            end
        end
    end
    
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3+3*(fig_indx-1))],'y');
        switch fig_indx
            case 1
                ylim(ax(1+3*(fig_indx-1)),[0,0.28]);
            case 2
                ylim(ax(1+3*(fig_indx-1)),[0,0.18]);
            case 3
                ylim(ax(1+3*(fig_indx-1)),[0,0.21]);
            case 4
                ylim(ax(1+3*(fig_indx-1)),[0,0.31]);
        end
    end

    ylabel(ax(1),'n|\DeltaR_1|','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'n|\DeltaR_2*|','FontSize',20,'FontWeight','bold');
    ylabel(ax(7),'n|\DeltaMTsat|','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(10),'n|\DeltaN_A|','FontSize',20,'FontWeight','bold'); 
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
    xlabel(ax(11),'Time [days]','FontSize',20,'FontWeight','bold');
    leg = legend(brain_list',"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_NormalisedErrorDataModel_FixationModelling.png']),'Resolution',300);

    %% second figure, <nRMSE>

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(2,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
    colour_list = brewermap(5,'Dark2');

    tissue_name = params.tissue_name;
    brain_list =  unique(TableFixative.Brain_Name);

    for mpm_indx = 1:4
        ax(mpm_indx) = nexttile(t);
        boxplot(squeeze(nRMSE_per_brain(mpm_indx,:,:))'); grid minor; box off; hold on;
        xticklabels(tissue_name);
        
        for brain_indx = 1:size(nRMSE_per_brain,3)
            scatter(ax(mpm_indx),1:3,squeeze(nRMSE_per_brain(mpm_indx,:,brain_indx))',100,'o','MarkerFaceColor',colour_list(brain_indx,:));
        end
    end

    linkaxes([ax(1), ax(2), ax(3), ax(4)],'y');
        
    ylabel(ax(1),'nRMSE(R_1)','FontSize',20,'FontWeight','bold');
    ylabel(ax(2),'nRMSE(R_2*)','FontSize',20,'FontWeight','bold');
    ylabel(ax(3),'nRMSE(MTsat)','FontSize',20,'FontWeight','bold');  
    ylabel(ax(4),'nRMSE(N_A)','FontSize',20,'FontWeight','bold'); 

    leg = legend(["",brain_list'],"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_DataModel_FixationModelling.png']),'Resolution',300);

end