function [table_min, table_min_noTime0] = get_figure_BIC_comparison(TableResults,TableResults_noTime0,params)

table_min = table;
[G,table_min.("ROI"),table_min.("MPM-Contrast")] = ...
    findgroups(TableResults.("ROI"),...
               TableResults.("MPM-Contrast"));
table_min.Min = splitapply(@min, TableResults.dBIC_toIY, G);

table_min_noTime0 = table;
[G,table_min_noTime0.("ROI"),table_min_noTime0.("MPM-Contrast")] = ...
    findgroups(TableResults_noTime0.("ROI"),...
               TableResults_noTime0.("MPM-Contrast"));
table_min_noTime0.Min = splitapply(@min, TableResults_noTime0.dBIC_toIY, G);

tissue_name = params.tissue_name';
FaceBarColors = {[0 0.4470 0.7410];[0.8500 0.3250 0.0980]};
FaceBarAlphas = [0.5,0.75];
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
    diffBIC_noTime0 = TableResults_noTime0.dBIC_toIY(9*(contrast_index-1)+1:9*contrast_index);
    
    diffBIC(diffBIC == 0) = [];
    diffBIC_noTime0(diffBIC_noTime0 == 0) = [];

    diffBIC = reshape(diffBIC,2,3);
    diffBIC_noTime0 = reshape(diffBIC_noTime0,2,3);

    ax(contrast_index) = nexttile(t);
    bar(ax(contrast_index),[diffBIC;diffBIC_noTime0]','grouped'); hold on;
    for bar_indx = 1:4
        ax(contrast_index).Children(bar_indx).FaceColor = FaceBarColors{rem(bar_indx,2)+1};
        ax(contrast_index).Children(bar_indx).FaceAlpha = FaceBarAlphas(floor((bar_indx+1)/2));
    end
    %bar(diffBIC_noTime0','grouped','FaceAlpha',0.5); grid minor; box off;
end

ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'A [a.u.]','FontSize',20,'FontWeight','bold');
xticklabels(ax(1),tissue_name);
xticklabels(ax(2),tissue_name);
xticklabels(ax(3),tissue_name);
xticklabels(ax(4),tissue_name);

leg = legend({'\DeltaBIC(M1-IY) w/InSitu','\DeltaBIC(M2-IY) w/InSitu',...
              '\DeltaBIC(M1-IY) wo/InSitu','\DeltaBIC(M2-IY) wo/InSitu'},...
              "Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_BIC_Comparison_Models.png']),'Resolution',300);

end