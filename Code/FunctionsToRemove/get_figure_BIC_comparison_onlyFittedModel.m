function [table_min] = get_figure_BIC_comparison_onlyFittedModel(TableResults,params)

table_min = table;
[G,table_min.("ROI"),table_min.("MPM-Contrast")] = ...
    findgroups(TableResults.("ROI"),...
               TableResults.("MPM-Contrast"));
table_min.Min = splitapply(@min, TableResults.dBIC_toIY, G);

tissue_name = params.tissue_name';
FaceBarColors = {[0 0.4470 0.7410];[0.8500 0.3250 0.0980]};
FaceBarAlphas = 0.75;

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(4,1);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "columnmajor";

for contrast_index = 1:4 
    diffBIC = TableResults.dBIC_toIY(9*(contrast_index-1)+1:9*contrast_index);
    diffBIC(diffBIC == 0) = [];
    diffBIC = reshape(diffBIC,2,3);

    ax(contrast_index) = nexttile(t);
    bar(ax(contrast_index),diffBIC','grouped'); grid minor; box off; hold on;
    for bar_indx = 1:2
        ax(contrast_index).Children(bar_indx).FaceColor = FaceBarColors{rem(bar_indx,2)+1};
        ax(contrast_index).Children(bar_indx).FaceAlpha = FaceBarAlphas(floor((bar_indx+1)/2));
    end
end

ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'N_A [n.u.]','FontSize',20,'FontWeight','bold');
xticklabels(ax(1),tissue_name);
xticklabels(ax(2),tissue_name);
xticklabels(ax(3),tissue_name);
xticklabels(ax(4),tissue_name);

leg = legend({'\DeltaBIC(Mono-exponential,IY)','\DeltaBIC(Bi-exponential,IY)'},...
              "Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_BIC_Comparison_Models.png']),'Resolution',300);

end