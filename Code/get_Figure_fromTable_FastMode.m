function get_Figure_fromTable_FastMode(TableName_fullpath,params)

load(TableName_fullpath,'TableTissue');
time_in_days = params.days.days_hh(params.time_tissue_indx);

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Figure section
%-FJv22(16.12): For plotting purposes, the table is reduced here.
TableforPlotting = TableTissue(:,["MPM-Contrast","ROI","Threshold"...
                                  "Mean_Region","Sd_mean_Region","SEM_mean_Region",...
                                  "Median_Region","Sd_median_Region","SEM_median_Region"]);
markers = {'o--';'-s'};
contrast_type = ["R_1";"R_2*";"MTsat";"A"];
ROI = params.ListName_ForPlot;

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1300 1000];
set(gcf,'Position',plot_pos);
t = tiledlayout(4,3);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "columnmajor";

for region_indx = 1:numel(ROI)
    for contrast_indx = 1:numel(contrast_type)
        TableValuesContrast =  TableforPlotting(TableforPlotting.("ROI") == ROI(region_indx) & ...
                                                TableforPlotting.("MPM-Contrast") == contrast_type(contrast_indx) & ...
                                                TableforPlotting.Threshold == 0.9,:);
        if isempty(TableValuesContrast)
            TableValuesContrast =  TableforPlotting(contains(TableforPlotting.("ROI"),ROI(region_indx)) & ...
                                                    TableforPlotting.("MPM-Contrast") == contrast_type(contrast_indx) & ...
                                                    TableforPlotting.Threshold == 0.9,:);
        end
        ax(contrast_indx + numel(contrast_type)*(region_indx - 1)) = nexttile(t);
        errorbar(time_in_days,TableValuesContrast.Median_Region,...
                 TableValuesContrast.SEM_median_Region,markers{1}); hold on;
    end
end

for fig_indx = 1:4
    linkaxes([ax(fig_indx) ax(fig_indx+4) ax(fig_indx+8)],'y');
end
grid(ax(12),'minor');

ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'A [a.u.]','FontSize',20,'FontWeight','bold'); 
title(ax(1),ROI(1),'FontSize',20,'FontWeight','bold');
title(ax(5),ROI(2),'FontSize',20,'FontWeight','bold');
title(ax(9),ROI(3),'FontSize',20,'FontWeight','bold');
xlabel(ax(8),'Time [days]','FontSize',20,'FontWeight','bold');
leg = legend({'Local bubble mask','Global bubble mask'},...
              "Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
[~,f,~] = fileparts(fileparts(params.folder_out));
exportgraphics(gcf,fullfile(pwd,[datestr(today,'yymmdd') '_PreliminaryResult_' f '_' params.ROI_analysed '_anLRSpaces_Comparison.png']),'Resolution',300);

end