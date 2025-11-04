function get_figure_insitu_prediction(PreferModel,PreferModel_noTime0,params)

tissue_name = params.tissue_name';
fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(4,1);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "columnmajor";

MeanValues = [PreferModel.MeanDifference_AvgInSitu,PreferModel_noTime0.MeanDifference_AvgInSitu]*100;
SdValues = [PreferModel.SdDifference_AvgInSitu,PreferModel_noTime0.SdDifference_AvgInSitu]*100;

for contrast_index = 1:4
    ax(contrast_index) = nexttile(t);
    errorbar(ax(contrast_index),0.95+(0:2),MeanValues((1:3)+3*(contrast_index-1),1),...
        SdValues((1:3)+3*(contrast_index-1),1),'o','LineWidth',2); hold on;
    errorbar(ax(contrast_index),1.05+(0:2),MeanValues((1:3)+3*(contrast_index-1),2),...
        SdValues((1:3)+3*(contrast_index-1),2),'o','LineWidth',2); hold on; grid minor; box off;
    xticks(ax(contrast_index),1:3);
    xticklabels(ax(contrast_index),tissue_name);
    ylim(ax(contrast_index),[-25,55]);
    if contrast_index == 4
        ylim(ax(contrast_index),[-150,150]);
    end
end

ylabel(ax(1),'\DeltaR_1 [%]','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'\DeltaR_2* [%]','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'\DeltaMTsat [%]','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'\DeltaA [%]','FontSize',20,'FontWeight','bold');

leg = legend({'Prediction difference w/in situ timepoint',...
              'Prediction difference wo/in situ timepoint'},...
              "Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_InSitu_Prediction.png']),'Resolution',300);
