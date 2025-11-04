function SolutionMedianValues = get_figure_tissue_stage_comparison_4points_curve_PBS(TableInVivo,TableMediumComparison,TableFixative,params)
    % This functions works only if Brain2 is not loaded
    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));
    addpath(genpath('/projects/crunchie/SoftwareTools/Violinplot-Matlab-master'));
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    DifferenceArray = NaN*ones(4,3,4); % Per tissue class, per MPM, per difference
    group_comparison = {[1,2],[2,3.2],[3.2,4.2],[4.5,5]};

    TableFixativeRed = TableFixative(TableFixative.Time <= 150,:);
    brain_list = unique(TableFixativeRed.Brain_Name);
    %commonTimePoints = linspace(0,150,151);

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
            commonTimePoints = linspace(0,150,151);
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
           PBSMedianVals_Solution = TableMediumComparison(ismember(TableMediumComparison.("ROI"), "Solution") & ...
                                                          ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                          ismember(TableMediumComparison.Fixative,'PBS'),{'Brain_Name','Median_Region'});
            
           InSituVals = TableMediumComparison(ismember(TableMediumComparison.("ROI"), tissue_name(tissue_indx)) & ...
                                              ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                              ismember(TableMediumComparison.Fixative,'In-Situ'),{'Time','Median_Region'});

           for brain_indx = 1:numel(brain_list)
                brain_fix_interpol = TableFixativeRed(TableFixativeRed.("ROI") == tissue_name(tissue_indx) & ...
                                                      TableFixativeRed.("MPM-Contrast") == MPM_name(MPM_indx) & ...
                                                      ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}),{'Time','Median_Region'});
                brain_data(brain_indx,:) = interp1(brain_fix_interpol.Time, brain_fix_interpol.Median_Region, commonTimePoints, 'linear', 'extrap');
                
                if MPM_indx == 4
                    if brain_indx == 2
                        PBSMedianValsSolution_median(brain_indx) = NaN;
                    else
                        PBSMedianValsSolution_median(brain_indx) = PBSMedianVals_Solution.Median_Region(ismember(PBSMedianVals_Solution.Brain_Name, brain_list{brain_indx}));
                    end
                    brain_data(brain_indx,:) = brain_data(brain_indx,:)/PBSMedianValsSolution_median(brain_indx);
                    SolutionMedianValues = PBSMedianValsSolution_median(~isnan(PBSMedianValsSolution_median));
                end
           end

            if MPM_indx ~= 4
                InSituMedianVals = InSituVals.Median_Region;
            else
                InSituMedianVals = [InSituVals.Median_Region(1:3)',NaN,InSituVals.Median_Region(end)]./PBSMedianValsSolution_median;
            end

            brain_data(2,10:end) = NaN;

            %medianCurve = median(brain_data,1,'omitnan');
            meanCurve = mean(brain_data,1,'omitnan');
            stdCurve = std(brain_data,1,'omitnan');
            %lowerCI = prctile(brain_data, 2.5, 1);
            %upperCI = prctile(brain_data, 97.5, 1);

            %medianCurve(:,92:end) = [];
            meanCurve(:,92:end) = [];
            commonTimePoints(92:end) = [];
            %upperCI(92:end) = [];
            %lowerCI(92:end) = [];
            stdCurve(:,92:end) = [];

            transformedTimePoints = 2.2 + (commonTimePoints/90) * 2;
        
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
                errorbar(1,MPMdata_invivo(1),MPMdata_invivo(2),'ok','LineWidth',3); hold on; 
             end

            %fill([transformedTimePoints,fliplr(transformedTimePoints)],[upperCI, fliplr(lowerCI)],'k','FaceAlpha',0.1,'EdgeColor',[0.6350, 0.0780, 0.1840]); hold on;
            %plot(transformedTimePoints,medianCurve,'.-','Color',[0.6350, 0.0780, 0.1840],'LineWidth',1);
            errorbar(2,mean(InSituMedianVals,'omitnan'),std(InSituMedianVals,'omitnan'),'o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3); hold on;
            plot(transformedTimePoints,meanCurve,'.-','Color',[0.6350, 0.0780, 0.1840],'LineWidth',0.5); hold on;
            fill([transformedTimePoints,fliplr(transformedTimePoints)],[meanCurve+stdCurve,...
                fliplr(meanCurve-stdCurve)],'k','FaceAlpha',0.2,'EdgeColor','none'); hold on;
            plot(transformedTimePoints([46,end]),meanCurve([46,end]),'o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3); hold on;

            xline(3.2,'--k',{'Fix. 30 days'},'LineWidth',2); hold on;
            xline(4.2,'--k',{'Fix. 90 days'},'LineWidth',2); hold on;

            PBSMedianVals = TableMediumComparison.Median_Region(TableMediumComparison.("ROI") == tissue_name(tissue_indx) & ...
                                                                ismember(TableMediumComparison.("MPM-Contrast"),MPM_name(MPM_indx)) & ...
                                                                ismember(TableMediumComparison.Fixative,'PBS'));
            if MPM_indx ==4
                PBSMedianVals = PBSMedianVals'./PBSMedianValsSolution_median(~isnan(PBSMedianValsSolution_median));
            end
            
            errorbar(5,mean(PBSMedianVals),std(PBSMedianVals),'o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3); hold on;

            %errorbar([4,5],[meanCurve(end),mean(PBSMedianVals)],[0,std(PBSMedianVals)],'--o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3); hold on; 
            
            % Statistics
            mGroup1 = [MPMdata_invivo(1),mean(InSituMedianVals,'omitnan'),meanCurve([46,end])];
            sdGroup1 = [MPMdata_invivo(2),std(InSituMedianVals,'omitnan'),stdCurve([46,end])];
            
            mGroup2 = [mean(InSituMedianVals,'omitnan'),meanCurve([46,end]),mean(PBSMedianVals)];
            sdGroup2 = [std(InSituMedianVals,'omitnan'),stdCurve([46,end]),std(PBSMedianVals)];
            
            if MPM_indx ~= 4
                nGroup1 = [25, 4*ones(1,3)];
                nGroup2 = 4*ones(1,4);
            else
                nGroup1 = [25, 3, 4, 4];
                nGroup2 = [3, 4 ,4 ,4];
            end

            DifferenceArray(MPM_indx,tissue_indx,:) = (mGroup2./mGroup1 - 1)*100;
            pooled_var = sdGroup1.^2./nGroup1 + sdGroup2.^2/nGroup2;
            t_stat = (mGroup1 - mGroup2)./ sqrt(pooled_var);
            df = pooled_var.^2 ./ ((sdGroup1.^2./nGroup1).^2./(nGroup1 - 1) + (sdGroup2.^2/nGroup2).^2./(nGroup2 - 1));
            
            for group_indx = 1:4
                p_table(MPM_indx,tissue_indx,group_indx) = 2 * tcdf(-abs(t_stat(group_indx)),df(group_indx));
            end
            p_table(4,:,1) = 1;
            p_table(:,:,end) = 1;
            
            xlim([0.5,5.5]),xticks([1,2,3.2,4.2,5]); grid minor; box off;
            
            if MPM_indx == 4
                xticklabels({'In vivo','In situ','','','Hydration'});
                xtickangle(45);
            else
                xticklabels({[]});
            end
            pvals_in_plot = squeeze(p_table(MPM_indx,tissue_indx,:));
            group_red_comparison = group_comparison(pvals_in_plot <= 1e-2);
            pvals_in_plot(pvals_in_plot > 1e-2) = [];
            sigstar(group_red_comparison,pvals_in_plot);
            switch MPM_indx
                case 1 
                    Ymin_for_text = 6.5;
                    x_array_text = [1.5,2.6,3.8];
                case 2
                    Ymin_for_text = 45;
                    x_array_text = [1.5,2.6,3.8];
                case 3
                    Ymin_for_text = 2.5;
                    x_array_text = [1.5,2.6,3.8];
                case 4
                    Ymin_for_text = 1.2;
                    x_array_text = [2.6,3.8];
            end
            %Ymin_for_text = min([MPMdata_invivo(1),mean(InSituMedianVals),mean(PFAMedianVals_cPFA),mean(PFAMedianVals_lPFA_AllPoints)]);
            text(x_array_text,Ymin_for_text*ones(1,3-(MPM_indx==4)),...
                compose("%.2f%%",squeeze(DifferenceArray(MPM_indx,tissue_indx,(2-(MPM_indx~=4)):end-1))),...
                "FontWeight","bold","VerticalAlignment","top","HorizontalAlignment","center");
        end
    end
    
    for fig_indx = 1:4
        linkaxes([ax(1+3*(fig_indx-1)) ax(2+3*(fig_indx-1)) ax(3*fig_indx)],'y');
        Ymin_figure = logical(fig_indx == 1)*6.5 + logical(fig_indx == 2)*45 + ...
                      logical(fig_indx == 3)*2.5 + logical(fig_indx == 4)*1.2;

        for ax_indx = 1:3
            ax_plot = ax(ax_indx+3*(fig_indx-1));
            ax_plot_ylim = ylim(ax_plot);
            ylim(ax_plot, [ax_plot_ylim(1),Ymin_figure]);
%             rectangle(ax_plot,'Position',[2,ax_plot_ylim(1),2,Ymin_figure-ax_plot_ylim(1)],...
%                       'FaceColor',[0.85 0.325 0.098],'EdgeColor', 'none');
            if fig_indx == 4
                text(ax_plot,3.2,ax_plot_ylim(1)-0.2,'Fixation','FontSize',20,'FontWeight','bold','HorizontalAlignment','center');
            end
        end
    end
    
    ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(4),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
    ylabel(ax(7),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
    ylabel(ax(10),'N_{A} [a.u.]','FontSize',20,'FontWeight','bold');
    title(ax(1),'Deep Gray Matter (dGM)','FontSize',20,'FontWeight','bold');
    title(ax(2),'Cortex (cGM)','FontSize',20,'FontWeight','bold');
    title(ax(3),'White Matter (WM)','FontSize',20,'FontWeight','bold');
%     leg = legend(ax(3),{'Mean (+ sd.) in vivo - Cohort 1',...
%                   'Mean ex vivo (Brain 1-6)',...
%                   'Fix. times under study',...
%                   'Sd. ex vivo (Brain 1-6)',...
%                   'Fix. time theory',...
%                   'Long fix. time'},...
%                   "Orientation","vertical","NumColumns",3);
%     leg.Layout.Tile = 'south';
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