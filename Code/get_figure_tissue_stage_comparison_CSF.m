function SolutionMedianValues = get_figure_tissue_stage_comparison_CSF(TableInVivo,TableMediumComparison,params)
    % This functions works only if Brain5 is not loaded
    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    brain_list =  unique(TableMediumComparison.Brain_Name);
    brain_size = numel(brain_list);
    DifferenceArray = NaN*ones(3,4,4,brain_size); % Per tissue class, per MPM, per difference, across brains.
    PFA_points = params.PFA_points;

    if PFA_points == 2
        group_comparison = {[1,2],[2,3],[3,4],[4,5]};
    else
        group_comparison = {[1,2],[2,3],[3,4]};
    end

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
            PFAMedianVals = TableMediumComparison.Median_Region(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                                                ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                ismember(TableMediumComparison.Fixative,'PFA'));
            PBSMedianVals = TableMediumComparison.Median_Region(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                                                ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                ismember(TableMediumComparison.Fixative,'PBS'));
            
            if MPM_indx == 4

                CSFMedianVals_Solution = TableMediumComparison.Median_Region(ismember(TableMediumComparison.("ROI"), "Solution") & ...
                                                                             ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                             ismember(TableMediumComparison.Fixative,'In-Situ'));

                SolutionMedianValues = CSFMedianVals_Solution;
                InSituMedianVals = InSituMedianVals./CSFMedianVals_Solution;
                if numel(PFAMedianVals) == 2*numel(CSFMedianVals_Solution([1,3,4]))
                    duplicate_CSF_solution = repmat(CSFMedianVals_Solution([1,3,4])',2,1);
                    PFAMedianVals = PFAMedianVals./duplicate_CSF_solution(:);
                else
                    PFAMedianVals = PFAMedianVals./CSFMedianVals_Solution([1,3,4]);
                end
                PBSMedianVals = PBSMedianVals./CSFMedianVals_Solution([1,3,4]);
            end

            AuxDifference = ((InSituMedianVals./MPMdata_invivo(1))-1)*100;
            DifferenceArray(tissue_indx,MPM_indx,1,1:length(AuxDifference)) = AuxDifference;
            
            % Statistics: one-sample t-test [in-vivo & Brains 1,2,3,6]
            [~,p,~,stats] = ttest(InSituMedianVals,MPMdata_invivo(1),'Alpha',0.05,'Tail','both');
            p_table(MPM_indx,tissue_indx,1) = p;
            tstat(MPM_indx,tissue_indx,1) = stats.tstat;

            % The order in which the data is retrieved is: MTsat, R_1 and R_2*.
            errorbar(1,MPMdata_invivo(1),MPMdata_invivo(2),'ok','LineWidth',3); hold on;   
                               
            if PFA_points == 2
                errorbar(2:5,[mean(InSituMedianVals),mean(PFAMedianVals(2*(1:brain_size-1)-1)),mean(PFAMedianVals(2*(1:brain_size-1))),mean(PBSMedianVals)],...
                             [std(InSituMedianVals),std(PFAMedianVals(2*(1:brain_size-1)-1)),std(PFAMedianVals(2*(1:brain_size-1))),std(PBSMedianVals)],'--o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',2); hold on; %
                
                AuxDifference = (PFAMedianVals(2*(1:brain_size-1)-1)./InSituMedianVals([1,3,4])-1)*100;
                DifferenceArray(tissue_indx,MPM_indx,2,1:length(AuxDifference)) = AuxDifference;
                
                % Statistics: mixed-design ANOVA [Brains 1,2,3,6 & Brains
                % 1,3,6]
                data = table(brain_list,...
                            InSituMedianVals,[PFAMedianVals(1);NaN;PFAMedianVals([3,5])],...
                            'VariableNames',{'Brain','time1','time2'});
                data{:,{'time1','time2'}} = fillmissing([data.time1(:),data.time2(:)],...
                                   'constant',median([data.time1(:), data.time2(:)],'omitnan'));
                [~,p,~,stats] = ttest(data.time1,data.time2);
                p_table(MPM_indx,tissue_indx,2) = p;
                tstat(MPM_indx,tissue_indx,2) = stats.tstat;
                                
                AuxDifference = (PFAMedianVals(2*(1:brain_size-1))./PFAMedianVals(2*(1:brain_size-1)-1)-1)*100;
                DifferenceArray(tissue_indx,MPM_indx,3,1:length(AuxDifference)) = AuxDifference;
            
                % Statistics: paired t-test [Brains 1,3,6]
                [~,p,~,stats] = ttest(PFAMedianVals(2*(1:brain_size-1)-1),PFAMedianVals(2*(1:brain_size-1)));
                p_table(MPM_indx,tissue_indx,3) = p;
                tstat(MPM_indx,tissue_indx,3) = stats.tstat;

                AuxDifference = (PBSMedianVals./PFAMedianVals(2*(1:brain_size-1))-1)*100;
                DifferenceArray(tissue_indx,MPM_indx,4,1:length(AuxDifference)) = AuxDifference;
                
                % Statistics: paired t-test [Brains 1,3,6]
                [~,p,~,stats] = ttest(PFAMedianVals(2*(1:brain_size-1)),PBSMedianVals);
                p_table(MPM_indx,tissue_indx,4) = p;
                tstat(MPM_indx,tissue_indx,4) = stats.tstat;
            end
            
            xlim([0.5,5.5]),xticks(1:5); grid minor; box off;
            if MPM_indx == 4
                 xticklabels({'In vivo','In situ','Fix. (35-46 d)','Fix. (90-150 d)','Hydration'});
            else
                xticklabels({[]});
            end
            pvals_in_plot = squeeze(p_table(MPM_indx,tissue_indx,:));
            group_red_comparison = group_comparison(pvals_in_plot < 0.05);
            pvals_in_plot(pvals_in_plot > 0.05) = [];
            sigstar(group_red_comparison,pvals_in_plot);
            Ymin_for_text = min([MPMdata_invivo(1),mean(InSituMedianVals),mean(PFAMedianVals(2*(1:brain_size-1)-1)),mean(PFAMedianVals(2*(1:brain_size-1)))]);
            text(1.5:4.5,Ymin_for_text*ones(1,4).*0.9,...
                compose("%.2f%%",mean(squeeze(DifferenceArray(tissue_indx,MPM_indx,:,:)),2,'omitnan')),...
                "FontWeight","bold","VerticalAlignment","bottom","HorizontalAlignment","center");

        end
    end
    
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3+3*(fig_indx-1))],'y');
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

    figure(6);
    for tissue_indx = 1:3
        for MPM_indx = 1:4
            DataToPlot_Squeezed = squeeze(DifferenceArray(tissue_indx,MPM_indx,:,:));
            subplot(4,3,3*(MPM_indx-1) + tissue_indx), boxplot(DataToPlot_Squeezed'); hold on;
            subplot(4,3,3*(MPM_indx-1) + tissue_indx), plot(mean(DataToPlot_Squeezed,2,'omitnan'),'o');
        end
    end

end