function [table_min] = get_figure_ranking_wLOOCV(TableResults,params)

tissue_name = params.tissue_name';
mpm_name = params.MPM_name;
colour_list = brewermap(4,'Dark2');
model_pref = zeros(4,3,3);

Desired_order = {'IY','Mono-\newlinedGM','Bi-','IY','Mono-\newlinecGM','Bi-','IY','Mono-\newlineWM','Bi-'};

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(2,2);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

for mpm_indx = 1:4
    ReducedTableMPM = TableResults(ismember(TableResults.("MPM-Contrast"),mpm_name(mpm_indx)),:);
 
%     ax(2*mpm_indx-1) = nexttile(t);
%     boxplot(ReducedTableMPM.("tau-corr"), {ReducedTableMPM.ROI, ReducedTableMPM.Model},'FactorGap',10,'Labels',Desired_order); 
%         grid minor; box off; hold on;
%     ax(2*mpm_indx-1).TickLabelInterpreter = 'tex';
%     ax(2*mpm_indx-1).XTickLabelRotation = 0;
        
    ax(mpm_indx) = nexttile(t);
    for indx_ROI = 1:3
        ReducedTable_ranking = ReducedTableMPM(ismember(ReducedTableMPM.ROI,tissue_name(indx_ROI)),...
                                               {'Model','nRMSE','tau-corr'});
        nRMSE_to_compare = reshape(ReducedTable_ranking.nRMSE,[],3);
        tau_to_compare = reshape(ReducedTable_ranking.("tau-corr"),[],3);
        
        median_nRMSE = median(nRMSE_to_compare,1);
        sd_nRMSE = mad(nRMSE_to_compare,[],1);
        median_tau = median(tau_to_compare,1,'omitnan');
        sd_tau = mad(tau_to_compare,[],1);
        
        for indx_metric = 1:4
            switch indx_metric
                case 1
                    [~,Imetric] = min_weight(median_nRMSE);
                case 2
                    [~,Imetric] = min_weight(sd_nRMSE);
                case 3
                    [~,Imetric] = max_weight(median_tau);
                case 4
                    [~,Imetric] = min_weight(sd_tau);
            end
            model_pref(mpm_indx,indx_ROI,:,indx_metric) = Imetric;
        end
    end

    pref_to_plot = squeeze(model_pref(mpm_indx,:,:,:));
    
    % Count off the number of bins
    groupBins = 1:size(pref_to_plot,1);
    MaxGroupWidth = 0.7; % Fraction of 1. If 1, then we have all bars in groups touching
    groupOffset = MaxGroupWidth/size(pref_to_plot,2);
    extra_offset = [-0.05,0,0.05];

    for indx_stacks = 1:size(pref_to_plot,2)       
        % Center the bars:
        internalPosCount = indx_stacks - ((size(pref_to_plot,2)+1) / 2);
        
        % Offset the group draw positions:
        groupDrawPos(1,(3*(indx_stacks-1)+1):3*indx_stacks) = (internalPosCount)* groupOffset + groupBins + extra_offset(indx_stacks);
        
        bar(ax(mpm_indx),squeeze(pref_to_plot(:,indx_stacks,:)),'stacked',...
                        'BarWidth',groupOffset,'XData',groupDrawPos(1,(3*(indx_stacks-1)+1):3*indx_stacks));...
                        grid minor; box off; hold on;

%         for child_indx = 1:4
%             set(ax(mpm_indx).Children(child_indx),'CData',repmat(colour_list(child_indx,:),3,1));
%         end
    end

    set(ax(mpm_indx),'XLim',[0.5,3.5]);
    set(ax(mpm_indx),'XTickLabelRotation',0);
    set(ax(mpm_indx),'XTickMode','manual');
    set(ax(mpm_indx),'XTick',sort(groupDrawPos));
    set(ax(mpm_indx),'XTickLabelMode','manual');
    set(ax(mpm_indx),'XTickLabel',Desired_order);
end

%'FaceColor', colour_list(indx_stacks,:),...
ylabel(ax(1),'Model ranking R_1','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'Model ranking R_2*','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'Model ranking MTsat','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'Model ranking N_A','FontSize',20,'FontWeight','bold');
linkaxes(ax(1:4),'y');

% for ax_indx = 1:4
%     xticklabels(ax(ax_indx),tissue_name);
% end

leg = legend(ax(4),{'Lowest median nRMSE','Lowest mad nRMSE','Highest median \tau',...
                    'Lowest mad \tau'},"Orientation","horizontal","NumColumns",2);
leg.Layout.Tile = 'south';

set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_Ranking_Comparison_Models_wLOOCV.png']),'Resolution',300);
end

function [value, index] = min_weight(array)

    min_array = min(array,[],2);
    value = min_array;
    index = zeros(size(array));

    for indx_array = 1:size(min_array,1)
        min_indx = find(array(indx_array,:) == min_array(indx_array));
        index(indx_array,min_indx) = 1;
    end
end

function [value, index] = max_weight(array)

    max_array = max(array,[],2);
    value = max_array;
    index = zeros(size(array));

    for indx_array = 1:size(max_array,1)
        max_indx = find(array(indx_array,:) == max_array(indx_array));
        index(indx_array,max_indx) = 1;
    end
end