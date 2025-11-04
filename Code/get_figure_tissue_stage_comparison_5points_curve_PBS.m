function get_figure_tissue_stage_comparison_5points_curve_PBS(TableInVivo,TableMediumComparison,TableFixative,params)
    % This functions works only if Brain2 is not loaded
    addpath(genpath('/projects/crunchie/SoftwareTools/signstar_plot_matlab'));
    
    tissue_name = params.tissue_name;
    MPM_name = params.MPM_name;
    DifferenceArray = NaN*ones(4,3,5); % Per tissue class, per MPM, per difference
    group_comparison = {[1,1.5],[1.5,2.5],[2.5,4],[4.5,5]};
    TableLastPFAMeasured = [];
    TableFixativeRed = TableFixative(TableFixative.Time <= 150,:);
    brain_list = unique(TableFixativeRed.Brain_Name);
    Parameter_for_table = numel(unique(TableFixative.ROI))*numel(unique(TableFixative.("MPM-Contrast")));
    commonTimePoints = linspace(0,150,151);

    for brain_indx = 1:numel(brain_list)
        if strcmp(brain_list{brain_indx},'Brain2')
            continue;
        end
        TableLastPFAMeasured = [TableLastPFAMeasured;...
                                tail(sortrows(TableFixative(ismember(TableFixative.Fixative,'PFA') & ...
                                ismember(TableFixative.Brain_Name, brain_list{brain_indx}),:),'Time'),Parameter_for_table)];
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
            
            ax(3*(MPM_indx-1)+tissue_indx) = nexttile(t);

            MPMdata_invivo = get_invivo_values(TableInVivo, tissue_name(tissue_indx), MPM_name(MPM_indx), params); 

            [InSitu_MPMvalues, LastPFA_MPMvalues, PBS_MPMvalues] = ...
                get_comparison_values(TableMediumComparison, TableLastPFAMeasured, tissue_name(tissue_indx), MPM_name(MPM_indx));
            
            [meanCurve, CIcurve, stdCurve, transformedTimePoints] = get_data_interpolated(TableFixativeRed, tissue_name(tissue_indx), MPM_name(MPM_indx), commonTimePoints, brain_list);

             if MPM_indx ~= 4
                errorbar(1,MPMdata_invivo(1),MPMdata_invivo(2),'ok','LineWidth',3,...
                    'DisplayName','Mean (+ sd.) in vivo - Cohort 1'); hold on; 
                errorbar(1.5,mean(InSitu_MPMvalues),std(InSitu_MPMvalues),'o','Color',[0.6350, 0.0780, 0.1840],...
                    'LineWidth',3,'DisplayName','Mean (+ sd.) in situ (Brain 1-6)'); hold on;
             else
                 errorbar(1,MPMdata_invivo(1),MPMdata_invivo(2),':o','LineWidth',3,'Color',[0.75, 0.75, 0.75], ...
                    'DisplayName','Mean (+ sd.) in vivo - Cohort 1'); hold on; 
                 errorbar(1.5,mean(InSitu_MPMvalues),std(InSitu_MPMvalues),':o','Color',[0.90875, 0.7695, 0.7960],...
                    'LineWidth',3,'DisplayName','Mean (+ sd.) in situ (Brain 1-6)'); hold on;
             end

            plot(transformedTimePoints,meanCurve,'.-','Color',[0.6350, 0.0780, 0.1840],'LineWidth',0.5,...
                'DisplayName','Mean fix. ex vivo (Brain 1-6)'); hold on;
            fill([transformedTimePoints,fliplr(transformedTimePoints)],[CIcurve(2,:),...
                fliplr(CIcurve(1,:))],'k','FaceAlpha',0.2,'EdgeColor','none',...
                'DisplayName','95% CI mean'); hold on;

            plot(transformedTimePoints([31,end]),meanCurve([31,end]),'o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3); hold on;
            xline(2.5,'--k',{'Fix. 30 days'},'LineWidth',2); hold on;
            xline(4,'--k',{'Fix. 90 days'},'LineWidth',2); hold on;
            
            errorbarxy(4.5,mean(LastPFA_MPMvalues),0.2,std(LastPFA_MPMvalues),{'sc','c','c'}); hold on;
            errorbar(5,mean(PBS_MPMvalues),std(PBS_MPMvalues),'o','Color',[0.6350, 0.0780, 0.1840],'LineWidth',3,...
                'DisplayName','Mean (+ sd.) hydration ex vivo (Brain 1-6)'); hold on;
            
            % Statistics
            mGroup1 = [MPMdata_invivo(1),mean(InSitu_MPMvalues),meanCurve([31,end])];
            sdGroup1 = [MPMdata_invivo(2),std(InSitu_MPMvalues),stdCurve([31,end])];
            
            mGroup2 = [mean(InSitu_MPMvalues),meanCurve([31,end]),mean(LastPFA_MPMvalues)];
            sdGroup2 = [std(InSitu_MPMvalues),stdCurve([31,end]),std(LastPFA_MPMvalues)];
            
            if MPM_indx ~= 4
                nGroup1 = [25, 4*ones(1,3)];
                nGroup2 = 4*ones(1,4);
            else
                nGroup1 = [25, 3, 4, 4];
                nGroup2 = [3, 4 ,4 ,4];
            end

            DifferenceArray(MPM_indx,tissue_indx,1:4) = (mGroup2./mGroup1 - 1)*100;
            pooled_var = sdGroup1.^2./nGroup1 + sdGroup2.^2/nGroup2;
            t_stat = (mGroup1 - mGroup2)./ sqrt(pooled_var);
            df = pooled_var.^2 ./ ((sdGroup1.^2./nGroup1).^2./(nGroup1 - 1) + (sdGroup2.^2/nGroup2).^2./(nGroup2 - 1));
            
            for group_indx = 1:4
                p_table(MPM_indx,tissue_indx,group_indx) = 2 * tcdf(-abs(t_stat(group_indx)),df(group_indx));
            end

            [~,p_table(MPM_indx,tissue_indx,5)] = ttest2(LastPFA_MPMvalues,PBS_MPMvalues,'Vartype','unequal');
            DifferenceArray(MPM_indx,tissue_indx,5) = mean((PBS_MPMvalues./LastPFA_MPMvalues - 1)*100);

            p_table(4,:,1:2) = 1; % This avoida thesignificance value on plot for Na
            p_table(:,:,end-1) = 1;
            
            xlim([0.5,5.5]),xticks([1,1.5,2.6889,4,4.5,5]); grid minor; box off;
            
            if MPM_indx == 4
                xticklabels({'In vivo','In situ','','','','Hydration'});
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
                    x_array_text = [1.25,2.09,3.4,4.85];
                case 2
                    Ymin_for_text = 45;
                    x_array_text = [1.25,2.09,3.4,4.85];
                case 3
                    Ymin_for_text = 2.5;
                    x_array_text = [1.25,2.09,3.4,4.85];
                case 4
                    Ymin_for_text = 1.2;
                    x_array_text = [2.09,3.4,4.85];
            end
            text(x_array_text,Ymin_for_text*ones(1,4-(MPM_indx==4)),...
                compose("%.2f%%",squeeze(DifferenceArray(MPM_indx,tissue_indx,[(2-(MPM_indx~=4)):(end-2),end]))),...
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
            if fig_indx == 4
                text(ax_plot,3,ax_plot_ylim(1)-0.2,'Fixation','FontSize',20,'FontWeight','bold','HorizontalAlignment','center');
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
    leg = legend(ax(3));
    leg.NumColumns = 3;
    leg.Orientation = 'vertical';
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos))
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_TissueStagesComparison.png']),'Resolution',300);
end

%%%%%%%%%%%%%%%%%---- HELPER FUNCTION ----%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function MPMdata_invivo = get_invivo_values(TableInVivo, tissue_roi, MPM_contrast, params)

    if strcmp(MPM_contrast,"A")
        MPM_contrast = "PD";
    end

    MPMdata_invivo = [TableInVivo.Mean_Region(TableInVivo.("Tissue Class") == tissue_roi & ...
                      TableInVivo.Threshold == params.threshold_tissue & ...
                      TableInVivo.("MPM-Contrast") == MPM_contrast),...
                      TableInVivo.Sd_mean_region(TableInVivo.("Tissue Class") == tissue_roi & ...
                      TableInVivo.Threshold == params.threshold_tissue & ...
                      TableInVivo.("MPM-Contrast") == MPM_contrast)];
    
    if strcmp(MPM_contrast,"PD")
        Solution_MPM = [TableInVivo.Mean_Region(TableInVivo.("Tissue Class") == "CSF" & ...
                        TableInVivo.Threshold == params.threshold_tissue & ...
                        TableInVivo.("MPM-Contrast") == MPM_contrast),...
                        TableInVivo.Sd_mean_region(TableInVivo.("Tissue Class") == "CSF" & ...
                        TableInVivo.Threshold == params.threshold_tissue & ...
                        TableInVivo.("MPM-Contrast") == MPM_contrast)];
        MPMdata_invivo = [MPMdata_invivo(1)./Solution_MPM(1),...
                         abs(MPMdata_invivo(1)./Solution_MPM(1))*sqrt((MPMdata_invivo(2)/MPMdata_invivo(1))^2+(Solution_MPM(2)/Solution_MPM(1))^2)];
    end
end

function [InSituMedianVals, LastPFAMedianVals, PBSMedianVals] = ...
    get_comparison_values(TableMediumComparison, TableLastPFAMeasured,tissue_roi, mpm_contrast)

    tissue_table_filter = ismember(TableMediumComparison.("ROI"), tissue_roi) & ismember(TableMediumComparison.("MPM-Contrast"),mpm_contrast);
    tissue_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), tissue_roi) & ismember(TableLastPFAMeasured.("MPM-Contrast"),mpm_contrast);

    InSituMedianVals = TableMediumComparison.Median_Region(tissue_table_filter & ismember(TableMediumComparison.Fixative,'In-Situ'));
    LastPFAMedianVals = TableLastPFAMeasured.Median_Region(tissue_tablePFA_filter);  
    PBSMedianVals = TableMediumComparison.Median_Region(tissue_table_filter & ismember(TableMediumComparison.Fixative,'PBS'));   
    
    if strcmp(mpm_contrast,'A')
        solution_table_filter = ismember(TableMediumComparison.("ROI"), 'CSF') & ismember(TableMediumComparison.("MPM-Contrast"),mpm_contrast);
        solution_tablePFA_filter = ismember(TableLastPFAMeasured.("ROI"), 'CSF') & ismember(TableLastPFAMeasured.("MPM-Contrast"),mpm_contrast);

        InSituMedianVals = InSituMedianVals./TableMediumComparison.Median_Region(solution_table_filter & ismember(TableMediumComparison.Fixative,'In-Situ'));
        LastPFAMedianVals = LastPFAMedianVals./TableLastPFAMeasured.Median_Region(solution_tablePFA_filter);
        PBSMedianVals = PBSMedianVals./TableMediumComparison.Median_Region(solution_table_filter & ismember(TableMediumComparison.Fixative,'PBS'));
    end
    
    InSituMedianVals(isnan(InSituMedianVals)) = [];
    LastPFAMedianVals(isnan(LastPFAMedianVals)) = [];
    PBSMedianVals(isnan(PBSMedianVals)) = [];
end

function [meanCurve, CIcurve, StdCurve, transformedTimePoints] = get_data_interpolated(TableFixativeRed, tissue_roi, mpm_contrast, commonTimePoints, brain_list)

    for brain_indx = 1:numel(brain_list)
        brain_fix_interpol = TableFixativeRed(TableFixativeRed.("ROI") == tissue_roi & ...
                                              TableFixativeRed.("MPM-Contrast") == mpm_contrast & ...
                                              ismember(TableFixativeRed.Fixative,'PFA') & ...
                                              ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}),{'Time','Median_Region'});

        if ~strcmp(mpm_contrast,'A')
            brain_data(brain_indx,:) = interp1(brain_fix_interpol.Time, brain_fix_interpol.Median_Region, commonTimePoints, 'linear', 'extrap');
        else
            brain_fix_norm = brain_fix_interpol.Median_Region./TableFixativeRed.Median_Region(ismember(TableFixativeRed.("ROI"),'CSF') & ...
                                                                                              TableFixativeRed.("MPM-Contrast") == mpm_contrast & ...
                                                                                              ismember(TableFixativeRed.Fixative,'PFA') & ...
                                                                                              ismember(TableFixativeRed.Brain_Name, brain_list{brain_indx}));
            brain_data(brain_indx,:) = interp1(brain_fix_interpol.Time, brain_fix_norm, commonTimePoints, 'linear', 'extrap');
        end
    end

    brain_data(2,10:end) = NaN;
    meanCurve = mean(brain_data(:,1:91),1,'omitnan');
    
    n = size(brain_data,1);
    alpha = 0.05;
    
    StdCurve  = std(brain_data(:,1:91),1,'omitnan'); % column std (N-1 normalization)
    semVals  = StdCurve / sqrt(n);    % standard error
    
    % t critical value
    tval = tinv(1-alpha/2, n-1);
    
    % 95% CI
    CIcurve(1,:) = meanCurve - tval*semVals;
    CIcurve(2,:) = meanCurve + tval*semVals;

    commonTimePoints(92:end) = [];
    transformedTimePoints = 1.75 + (commonTimePoints/90) * 2.25;
end