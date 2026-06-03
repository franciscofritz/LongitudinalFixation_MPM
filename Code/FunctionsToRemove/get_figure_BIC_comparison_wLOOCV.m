function [table_min] = get_figure_BIC_comparison_wLOOCV(TableResults,params)

tissue_name = params.tissue_name';
mpm_name = params.MPM_name;
colour_list = brewermap(3,'Dark2');
model_pref = zeros(4,3,3);

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(4,2);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

for indx_ROI = 1:3
    for indx_mpm = 1:4
        ReducedTable_dBIC = TableResults.dBIC_toIY(ismember(TableResults.ROI,tissue_name(indx_ROI)) & ...
                                                  ismember(TableResults.("MPM-Contrast"),mpm_name(indx_mpm)));
        dBIC_IY = reshape(ReducedTable_dBIC,[],3);
        [~,I] = min(dBIC_IY,[],2);
        model_pref(indx_mpm,indx_ROI,:) = [numel(find(I == 1)),...
                                           numel(find(I == 2)),...
                                           numel(find(I == 3))]./numel(I);
    end
end

ReducedTableResults = TableResults(ismember(TableResults.BrainRemovedInFitting,"None"),:);

table_min = table;
[G,table_min.("ROI"),table_min.("MPM-Contrast")] = ...
    findgroups(ReducedTableResults.("ROI"),...
               ReducedTableResults.("MPM-Contrast"));
table_min.Min = splitapply(@min, ReducedTableResults.dBIC_toIY, G);

for contrast_index = 1:4 
    diffBIC = ReducedTableResults.dBIC_toIY(9*(contrast_index-1)+1:9*contrast_index);
    diffBIC = reshape(diffBIC,[],3);
    [~,I] = min(diffBIC,[],1);
    diffBIC(1,:) = [];
    
    ax(2*(contrast_index)-1) = nexttile(t);
    bar(ax(2*(contrast_index)-1),diffBIC','grouped'); grid minor; box off; hold on;
    
    for bar_indx = 1:2
        ax(2*(contrast_index)-1).Children(bar_indx).FaceColor = colour_list(4-bar_indx,:);
        ax(2*(contrast_index)-1).Children(bar_indx).FaceAlpha = 0.75;
    end

    ax(2*contrast_index) = nexttile(t);
    bar(ax(2*contrast_index),squeeze(model_pref(contrast_index,:,:))*100,'grouped'); grid minor; box off; hold on;
    
    x_marker = [];
    y_marker = [];

    for bar_indx = 1:3
        ax(2*contrast_index).Children(bar_indx).FaceColor = colour_list(4-bar_indx,:);
        ax(2*contrast_index).Children(bar_indx).FaceAlpha = 0.75;
        if any((4-bar_indx) == I)
            Xaxis = ax(2*contrast_index).Children(bar_indx).XData + ax(2*contrast_index).Children(bar_indx).XOffset;
            Yaxis = ax(2*contrast_index).Children(bar_indx).YData;
            indx = find((4-bar_indx) == I);
            x_marker = [x_marker, Xaxis(indx)];
            y_marker = [y_marker, Yaxis(indx)];
        end
    end
    plot(x_marker,y_marker,'*k','MarkerSize',10,'LineWidth',6);
end

ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(5),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
ylabel(ax(7),'N_A [n.u.]','FontSize',20,'FontWeight','bold');

for ax_indx = 1:8
    xticklabels(ax(ax_indx),tissue_name);
    if rem(ax_indx,2) == 0
        ylabel(ax(ax_indx),'% model preference');
    end
end

leg = legend(ax(7),{'\DeltaBIC(Mono-exponential,Inverse Yong-Hing)','\DeltaBIC(Bi-exponential, Inverse Yong-Hing)'},...
              "Orientation","horizontal","NumColumns",1);
leg.Layout.Tile = 'south';

leg2 = legend(ax(8),{'Inverse Yong-Hing','Mono-exponential','Bi-exponential'},...
              "Orientation","horizontal","NumColumns",1);
leg2.Layout.Tile = 'south';

set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_BIC_Comparison_Models_wLOOCV.png']),'Resolution',300);

end