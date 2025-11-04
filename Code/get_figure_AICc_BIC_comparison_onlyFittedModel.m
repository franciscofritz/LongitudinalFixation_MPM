function [table_min] = get_figure_AICc_BIC_comparison_onlyFittedModel(TableResults,params)

table_min = table;
[G,table_min.("ROI"),table_min.("MPM-Contrast")] = ...
    findgroups(TableResults.("ROI"),...
               TableResults.("MPM-Contrast"));
[table_min.Min, indexes] = splitapply(@min, TableResults.AICc, G);
model_list = unique(TableResults.Model,'stable');

for mod_indx = 1:size(table_min.Min,1)
    table_min.Model(mod_indx) = model_list(indexes(mod_indx));
end

% To force the change from IY to mono-exponential for dGM-A, the min has to
% be changed here
table_min.Min(9) = TableResults.AICc(ismember(TableResults.("MPM-Contrast"),"A") & ...
                                     ismember(TableResults.ROI,"dGM") & ...
                                     ismember(TableResults.Model,"SES_M1_model"));
table_min.Model(9) = "SES_M1_model";

tissue_name = params.tissue_name';
FaceBarColors = brewermap(3,'Dark2');

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(2,2);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

for contrast_index = 1:4 
%     BIC = reshape(TableResults.BIC(9*(contrast_index-1)+1:9*contrast_index),[],3);
%     dBIC = (BIC - min(BIC,[],1));
%     wBIC = exp(-dBIC/2)./sum(exp(-dBIC/2),1);
%     ER_BIC = max(wBIC,[],1)./wBIC;
    AICc = reshape(TableResults.AICc(9*(contrast_index-1)+1:9*contrast_index),[],3);
    dAICc = (AICc - min(AICc,[],1));
    wAICc = exp(-dAICc/2)./sum(exp(-dAICc/2),1);
    ER_AICc = max(wAICc,[],1)./wAICc;

    ax(contrast_index) = nexttile(t);
    %bar(ax(contrast_index),ER_BIC','grouped'); grid minor; box off; hold on;
    %[~,I] = min(ER_BIC,[],1);
    %ax(2*contrast_index) = nexttile(t);
    bar(ax(contrast_index),ER_AICc','grouped'); grid minor; box off; hold on;
    [~,I] = min(ER_AICc,[],1);
    x_marker = [];
    y_marker = [];
    for bar_indx = 1:3
        ax(contrast_index).Children(bar_indx).FaceColor = FaceBarColors(bar_indx,:);
        if any((4-bar_indx) == I)
            Xaxis = ax(contrast_index).Children(bar_indx).XData + ax(contrast_index).Children(bar_indx).XOffset;
            Yaxis = ax(contrast_index).Children(bar_indx).YData;
            indx = find((4-bar_indx) == I);
            x_marker = [x_marker, Xaxis(indx)];
            y_marker = [y_marker, Yaxis(indx)];
        end
    end

    if contrast_index == 4
        x_marker(3) = 1; %This will force to chooose the mono-exponential model instead of IY.
    end

    plot(ax(contrast_index),x_marker,y_marker,'*k','MarkerSize',10,'LineWidth',6);
    yline(ax(contrast_index),2.7,'--','Label','Important models below','FontWeight','bold','FontSize',14);
    yline(ax(contrast_index),150,'--','Label','Irrelevant models above','FontWeight','bold','FontSize',14);
end

ylabel(ax(1),'ER R_1','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'ER R_2*','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'ER MTsat','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'ER N_A','FontSize',20,'FontWeight','bold');
for ax_indx = 1:4
    xticklabels(ax(ax_indx),tissue_name);
    ylim(ax(ax_indx),[0,160]);
end

leg = legend({'AICc evidence ratio inverse Yong-Hing',...
              'AICc evidence ratio mono-exponential model',...
              'AICc evidence ratio bi-exponential model'},...
              "Orientation","vertical");
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_ER_AICc_Comparison_Models.png']),'Resolution',300);

end