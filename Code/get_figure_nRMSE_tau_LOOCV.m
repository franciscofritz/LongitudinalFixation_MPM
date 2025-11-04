function get_figure_nRMSE_tau_LOOCV(TableFittingResults,params)

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1500];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
    colour_list = brewermap(5,'Dark2');

    ReducedTable = TableFittingResults(~ismember(TableFittingResults.BrainRemovedInFitting,"None"),:);
    MPM_name = params.MPM_name;
    Desired_order = {'IY','Mono-\newlinedGM','Bi-','IY','Mono-\newlinecGM','Bi-','IY','Mono-\newlineWM','Bi-'};
    x_coords = [];

    for mpm_indx = 1:4
        ReducedTableMPM = ReducedTable(ismember(ReducedTable.("MPM-Contrast"),MPM_name(mpm_indx)),:);
        brain_list =  unique(ReducedTableMPM.BrainRemovedInFitting,'stable');
        
        ax(2*mpm_indx-1) = nexttile(t);
        boxplot(ReducedTableMPM.nRMSE, {ReducedTableMPM.ROI, ReducedTableMPM.Model},'FactorGap',10,'Labels',Desired_order); 
        grid minor; box off; hold on;
        ax(2*mpm_indx-1).TickLabelInterpreter = 'tex';
        ax(2*mpm_indx-1).XTickLabelRotation = 0;
        
        for i = 1:length(ax(2*mpm_indx-1).Children(1).Children)
            if strcmp(ax(2*mpm_indx-1).Children(1).Children(i).Type,'line') && ~isnan(ax(2*mpm_indx-1).Children(1).Children(i).XData(1))
                x_coords = [x_coords;ax(2*mpm_indx-1).Children(1).Children(i).XData(1)];
            end
        end
        x_coords = sort(x_coords(54:-1:46));
        ax(2*mpm_indx) = nexttile(t);
        boxplot(ReducedTableMPM.("tau-corr"), {ReducedTableMPM.ROI, ReducedTableMPM.Model},'FactorGap',10,'Labels',Desired_order); 
        grid minor; box off; hold on;
        ax(2*mpm_indx).TickLabelInterpreter = 'tex';
        ax(2*mpm_indx).XTickLabelRotation = 0;
        %ax(2*mpm_indx).YLabelInterpreter = 'tex';
        
        for brain_indx = 1:numel(brain_list)
            ReducedTableBrain = ReducedTableMPM(ismember(ReducedTableMPM.BrainRemovedInFitting,brain_list(brain_indx)),:);
            if mpm_indx == 4 && brain_indx > 1
                brain_indx = brain_indx + 1;
            end
            
            scatter(ax(2*mpm_indx-1),x_coords,ReducedTableBrain.nRMSE,...
                    100,'o','MarkerFaceColor',colour_list(brain_indx,:));
            scatter(ax(2*mpm_indx),x_coords,ReducedTableBrain.("tau-corr"),...
                    100,'o','MarkerFaceColor',colour_list(brain_indx,:));
        end
    end
    
    ylabel(ax(1),'nRMSE(R_1)','FontSize',20,'FontWeight','bold');
    ylabel(ax(2),'\tau(R_1)','FontSize',20,'FontWeight','bold');
    ylabel(ax(3),'nRMSE(R_2*)','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'\tau(R_2*)','FontSize',20,'FontWeight','bold');
    ylabel(ax(5),'nRMSE(MTsat)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(6),'\tau(MTsat)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(7),'nRMSE(N_A)','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(8),'\tau(N_A)','FontSize',20,'FontWeight','bold'); 

    leg = legend(brain_list',"Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_nRMSE_tau_LOOCV_FixationModelling.png']),'Resolution',300);
end