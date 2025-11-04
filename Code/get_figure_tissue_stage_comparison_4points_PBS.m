function SolutionMedianValues = get_figure_tissue_stage_comparison_4points_PBS(TableInVivo,TableMediumComparison,params)
    % This functions works only if Brain2 is not loaded
    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));
    addpath(genpath('/projects/crunchie/SoftwareTools/Violinplot-Matlab-master'));
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    brain_list =  unique(TableMediumComparison.Brain_Name);
    DifferenceArray = NaN*ones(4,3,4); % Per tissue class, per MPM, per difference
    group_comparison = {[1,2],[2,3],[3,4],[4,5]};

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1500 1250];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,3);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";

    for tissue_indx = 1:3
        for MPM_indx = 1:4
            if MPM_indx == 4
                MPM_name(MPM_indx) = "PD";
            end
            MPMdata_invivo = [TableInVivo.Mean_Region(TableInVivo.("Tissue Class") == tissue_name(tissue_indx) & ...
                              TableInVivo.Threshold == params.threshold_tissue & ...
                              TableInVivo.("MPM-Contrast") == MPM_name(MPM_indx)),...
                              TableInVivo.Sd_mean_region(TableInVivo.("Tissue Class") == tissue_name(tissue_indx) & ...
                              TableInVivo.Threshold == params.threshold_tissue & ...
                              TableInVivo.("MPM-Contrast") == MPM_name(MPM_indx))];
            if MPM_indx == 4
                Solution_MPM = [TableInVivo.Mean_Region(TableInVivo.("Tissue Class") == "CSF" & ...
                                TableInVivo.Threshold == params.threshold_tissue & ...
                                TableInVivo.("MPM-Contrast") == MPM_name(MPM_indx)),...
                                TableInVivo.Sd_mean_region(TableInVivo.("Tissue Class") == "CSF" & ...
                                TableInVivo.Threshold == params.threshold_tissue & ...
                                TableInVivo.("MPM-Contrast") == MPM_name(MPM_indx))];
                MPMdata_invivo = [MPMdata_invivo(1)./Solution_MPM(1),...
                                 abs(MPMdata_invivo(1)./Solution_MPM(1))*sqrt((MPMdata_invivo(2)/MPMdata_invivo(1))^2+(Solution_MPM(2)/Solution_MPM(1))^2)];
                MPM_name(MPM_indx) = "A";
            end

            ax(3*(MPM_indx-1)+tissue_indx) = nexttile(t);

%             for brain_indx = 1:numel(brain_list)
%                 brain_name = brain_list(brain_indx);
%                 x_values = CorrectXIndicesFixative(TableMediumComparison(ismember(TableMediumComparison.Brain_Name, brain_name) &...
%                                                                          ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)),:), PFA_points);
%                 y_values = TableMediumComparison.Median_Region(ismember(TableMediumComparison.Brain_Name, brain_name) &...
%                                                       ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) &...
%                                                       ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)));
% 
%                 if MPM_indx == 4
%                     y_values_solution = TableMediumComparison.Median_Region(ismember(TableMediumComparison.Brain_Name, brain_name) &...
%                                                                             ismember(TableMediumComparison.("ROI"), "Solution") &...
%                                                                             ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)));
%                     y_values = y_values./y_values_solution(end);
%                 end
%                 
%                 scatter(x_values',y_values','filled'); hold on;
%                 %plot(x_values',y_values','--o','LineWidth',2); hold on;
%             end

            InSituMedianVals = TableMediumComparison.Median_Region(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                                                   ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                   ismember(TableMediumComparison.Fixative,'In-Situ'));

            PFAMedianVals_cPFA = TableMediumComparison(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                                       ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                       ismember(TableMediumComparison.Fixative,'PFA') & ...
                                                       TableMediumComparison.Time >= 35 & TableMediumComparison.Time <= 46,{'Brain_Name','Median_Region'});
            
            PFAMedianVals_lPFA = TableMediumComparison(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                                       ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                       ismember(TableMediumComparison.Fixative,'PFA') & ...
                                                       TableMediumComparison.Time >= 90,{'Brain_Name','Median_Region'});
            
            PBSMedianVals = TableMediumComparison(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                                  ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                  ismember(TableMediumComparison.Fixative,'PBS'),{'Brain_Name','Median_Region'});
            
            params.MPM_index_value = MPM_indx;
            params.tissue_index_value = tissue_indx;
            [DifferenceArray(MPM_indx,tissue_indx,:),weighted_mean,weighted_sd,tstat(MPM_indx,tissue_indx,:),p_table(MPM_indx,tissue_indx,:),SolutionMedianValues] = ...
                get_statistics_group_4points_comparison(MPMdata_invivo,InSituMedianVals,PFAMedianVals_cPFA,PFAMedianVals_lPFA,PBSMedianVals,TableMediumComparison,params);

%             
%             %AuxDifference = ((InSituMedianVals./MPMdata_invivo(1))-1)*100;           
%             p_table(MPM_indx,tissue_indx,1) = 1;
%             tstat(MPM_indx,tissue_indx,1) = 1;
%             % Statistics: one-sample t-test [in-vivo & Brains 1,2,3,6]
             if MPM_indx ~= 4
%                 AuxDifference = (mean(InSituMedianVals)/MPMdata_invivo(1) - 1)*100;
%                 DifferenceArray(tissue_indx,MPM_indx,1) = AuxDifference;
%                 [~,p,~,stats] = ttest(InSituMedianVals,MPMdata_invivo(1),'Alpha',0.05,'Tail','both');
%                 p_table(MPM_indx,tissue_indx,1) = p;
%                 tstat(MPM_indx,tissue_indx,1) = stats.tstat;
                figure; 
                errorbar(1,MPMdata_invivo(1),MPMdata_invivo(2),'ok','LineWidth',3); hold on; 
             end
            
            group_order = {'In vivo','In situ','Fix. (35-46 d)','Fix. (90-150 d)','Hydration'};
            FullDataset = [InSituMedianVals;PFAMedianVals_cPFA.Median_Region;...
                      PFAMedianVals_lPFA.Median_Region;PBSMedianVals.Median_Region];
            Categories =[repmat({'In situ'},numel(InSituMedianVals),1);
                         repmat({'Fix. (35-46 d)'},numel(PFAMedianVals_cPFA.Median_Region),1);
                         repmat({'Fix. (90-150 d)'},numel(PFAMedianVals_lPFA.Median_Region),1);
                         repmat({'Hydration'},numel(PBSMedianVals.Median_Region),1)];
            for plot_pos = 2:5
                Violin({FullDataset(strcmp(Categories,group_order{plot_pos}))},...
                       plot_pos,...
                       'ShowMean',true,...
                       'ViolinColor',{[0.6350, 0.0780, 0.1840]});
            end
            %errorbar(2:5, weighted_mean(2:end)', weighted_sd(2:end)','--o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',2); hold on;
            %errorbar(2:6,[mean(InSituMedianVals),mean(PFAMedianVals_nPFA_AllPoints),mean(PFAMedianVals_cPFA_AllPoints),...
            %              mean(PFAMedianVals_lPFA_AllPoints),mean(PBSMedianVals)],...
            %             [std(InSituMedianVals),std(PFAMedianVals_nPFA_AllPoints),std(PFAMedianVals_cPFA_AllPoints),...
            %             std(PFAMedianVals_lPFA_AllPoints),std(PBSMedianVals)],...
            %             '--o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',2); hold on; %
            
%             if MPM_indx ~= 4
%                 AuxDifference = (PFAMedianVals_cPFA([1,2,4])./InSituMedianVals([1,3,4]) - 1)*100;
%             else
%                 AuxDifference = (PFAMedianVals_cPFA([1,2,4])./InSituMedianVals - 1)*100;
%             end
            %AuxDifference = (mean(PFAMedianVals_nPFA_AllPoints)./mean(InSituMedianVals) - 1)*100;
            %DifferenceArray(tissue_indx,MPM_indx,2) = AuxDifference;
            
            % Statistics: mixed-design ANOVA [Brains 1,2,3,6 & Brains
            % 1,3,5,6]
%             data = table(brain_list,...
%                         [InSituMedianVals(1:3);NaN;InSituMedianVals(end)],...
%                         [PFAMedianVals_nPFA_MeanPoints(1);NaN;PFAMedianVals_nPFA_MeanPoints(2:end)],...
%                         'VariableNames',{'Brain','time1','time2'});
%             data{:,{'time1','time2'}} = fillmissing([data.time1(:),data.time2(:)],...
%                                'constant',median([data.time1(:), data.time2(:)],'omitnan'));
%             [~,p,~,stats] = ttest2(data.time1,data.time2,'Vartype','unequal');
%             p_table(MPM_indx,tissue_indx,2) = p;
%             tstat(MPM_indx,tissue_indx,2) = stats.tstat;
% 
%             AuxDifference = (mean(PFAMedianVals_cPFA_AllPoints)./mean(PFAMedianVals_nPFA_AllPoints) - 1)*100;
%             DifferenceArray(tissue_indx,MPM_indx,3) = AuxDifference;
            
            % Statistics: mixed-design ANOVA [Brains 1,2,3,6 & Brains
            % 1,3,5,6]
%             [~,p,~,stats] = ttest2(PFAMedianVals_nPFA_AllPoints,PFAMedianVals_cPFA_AllPoints,'Vartype','unequal');
%             p_table(MPM_indx,tissue_indx,3) = p;
%             tstat(MPM_indx,tissue_indx,3) = stats.tstat;
%                             
%             AuxDifference = (mean(PFAMedianVals_lPFA_AllPoints)./mean(PFAMedianVals_cPFA_AllPoints) - 1)*100;
%             DifferenceArray(tissue_indx,MPM_indx,4) = AuxDifference;
        
            % Statistics: paired t-test [Brains 1,3,5,6]
%             [~,p,~,stats] = ttest2(PFAMedianVals_cPFA_AllPoints,PFAMedianVals_lPFA_AllPoints,'Vartype','unequal');
%             p_table(MPM_indx,tissue_indx,4) = p;
%             tstat(MPM_indx,tissue_indx,4) = stats.tstat;
% 
%             AuxDifference = (mean(PBSMedianVals)./mean(PFAMedianVals_lPFA_AllPoints) - 1)*100;
%             DifferenceArray(tissue_indx,MPM_indx,5) = AuxDifference;
            
            % Statistics: paired t-test [Brains 1,3,5,6]
%             [~,p,~,stats] = ttest2(PFAMedianVals_lPFA_AllPoints,PBSMedianVals);
%             p_table(MPM_indx,tissue_indx,5) = p;
%             tstat(MPM_indx,tissue_indx,5) = stats.tstat;

            xlim([0.5,5.5]),xticks(1:5); grid minor; box off;
            if MPM_indx == 4
                xticklabels({'In vivo','In situ','Fix. (35-46 d)','Fix. (90-150 d)','Hydration'});
            else
                xticklabels({[]});
            end
            pvals_in_plot = squeeze(p_table(MPM_indx,tissue_indx,:));
            group_red_comparison = group_comparison(pvals_in_plot < 1e-2);
            pvals_in_plot(pvals_in_plot > 1e-2) = [];
            sigstar(group_red_comparison,pvals_in_plot);
            switch MPM_indx
                case {1,3,4} 
                    Ymin_for_text = 0.5;
                case 2
                    Ymin_for_text = 15;
            end
            %Ymin_for_text = min([MPMdata_invivo(1),mean(InSituMedianVals),mean(PFAMedianVals_cPFA),mean(PFAMedianVals_lPFA_AllPoints)]);
            text(1.5:4.5,Ymin_for_text*ones(1,4),...
                compose("%.2f%%",squeeze(DifferenceArray(MPM_indx,tissue_indx,:))),...
                "FontWeight","bold","VerticalAlignment","bottom","HorizontalAlignment","center");
        end
    end
    
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3*fig_indx)],'y');
        Ymin_figure = logical(fig_indx == 2)*15 + logical(fig_indx ~= 2)*0.5;
        ax1 = ylim(ax(1+3*(fig_indx-1)));
        ax2 = ylim(ax(2+3*(fig_indx-1)));
        ax3 = ylim(ax(3*fig_indx));
        ylim(ax(1+3*(fig_indx-1)), [Ymin_figure, ax1(2)]);
        ylim(ax(2+3*(fig_indx-1)), [Ymin_figure, ax2(2)]);
        ylim(ax(3*fig_indx), [Ymin_figure, ax3(2)]);
    end
    
    ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(7),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(10),'N_{PD,A} [a.u.]','FontSize',20,'FontWeight','bold');
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
    leg = legend({'Mean (+ sd.) in vivo - Cohort 1','Mean (+ sd.) ex vivo - Brain 1 to 6'},...
                  "Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos))
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_TissueStagesComparison.png']),'Resolution',300);

%     figure(6);
%     for tissue_indx = 1:3
%         for MPM_indx = 1:4
%             DataToPlot_Squeezed = squeeze(DifferenceArray(tissue_indx,MPM_indx,:,:));
%             subplot(4,3,3*(MPM_indx-1) + tissue_indx), boxplot(DataToPlot_Squeezed'); hold on;
%             subplot(4,3,3*(MPM_indx-1) + tissue_indx), plot(mean(DataToPlot_Squeezed,2,'omitnan'),'o');
%         end
%     end

end