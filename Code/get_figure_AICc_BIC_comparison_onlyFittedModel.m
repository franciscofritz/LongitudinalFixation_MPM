function [table_min] = get_figure_AICc_BIC_comparison_onlyFittedModel(TableResults,params)

table_min = table;
[G,table_min.("ROI"),table_min.("MPM-Contrast")] = ...
    findgroups(TableResults.("ROI"),...
               TableResults.("MPM-Contrast"));

% Work with string arrays to avoid cell/char comparison issues
mpm_col         = string(TableResults.("MPM-Contrast"));
unique_contrasts = unique(mpm_col,'stable');
n_contrasts      = numel(unique_contrasts);

% Flag for shrinkage-case usage (1 contrast, 3 specific models)
shrinkage_case = (n_contrasts == 1) && ...
                 all(ismember(unique(TableResults.Model),["NULL_M1_model","DIFF_M2_model","MONO_M3_model"]));
%----------------------------------------------------------------------
% Model selection per (ROI, contrast) group using AICc and ER(AICc)
%
% Default: choose model with minimum AICc.
% Override: if the preferred model is bi-exponential (DES_M2_model) but
%           the mono-exponential (SES_M1_model) has:
%              - |ΔAICc| < 1 with respect to the bi-exponential, and
%              - ER_AICc(mono) < 2.7 (i.e. also well supported),
%           then select the mono-exponential model instead.
%----------------------------------------------------------------------
ngroups = max(G);
table_min.Min   = zeros(ngroups,1);
table_min.Model = strings(ngroups,1);

for g = 1:ngroups
    grp_idx   = (G == g);
    grp_table = TableResults(grp_idx,:);

    AICc_vals = grp_table.AICc;

    % Evidence ratios for this (ROI, contrast) across all models
    dAICc = AICc_vals - min(AICc_vals);
    wAICc = exp(-dAICc/2) ./ sum(exp(-dAICc/2));
    ER_AICc_grp = max(wAICc) ./ wAICc;

    % Default: model with minimum AICc
    [~, best_idx] = min(AICc_vals);

    % Apply mono-vs-bi rule when relevant (DES vs SES) for fixation models
    mono_mask = grp_table.Model == "SES_M1_model";  % mono-exponential
    bi_mask   = grp_table.Model == "DES_M2_model";  % bi-exponential

    if any(mono_mask) && any(bi_mask)
        mono_idx = find(mono_mask,1,'first');
        bi_idx   = find(bi_mask,1,'first');

        if best_idx == bi_idx
            ER_mono       = ER_AICc_grp(mono_idx);

            if ER_mono < 2.7
                best_idx = mono_idx;
            end
        end
    end

    % Additional rule for shrinkage modelling (1-contrast case):
    % If the diffusion-based model (DIFF_M2_model) is preferred, but the
    % heuristic model (MONO_M3_model) is also fitted, force selection of
    % the heuristic model instead.
    if shrinkage_case
        diff_mask = grp_table.Model == "DIFF_M2_model";
        heur_mask = grp_table.Model == "MONO_M3_model";
        if any(diff_mask) && any(heur_mask)
            diff_idx = find(diff_mask,1,'first');
            heur_idx = find(heur_mask,1,'first');
            if best_idx == diff_idx
                best_idx = heur_idx;
            end
        end
    end

    table_min.Min(g)   = AICc_vals(best_idx);
    table_min.Model(g) = grp_table.Model(best_idx);
end

tissue_name   = params.tissue_name';
FaceBarColors = brewermap(4,'Dark2');  % up to 4 models

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);

if n_contrasts == 4
    %------------------------------------------------------------------
    % 4-contrast layout (R1, R2*, MTsat, A) with up to 4 models:
    % IY_model, SES_M1_model, DES_M2_model, NULL_M3_model
    %------------------------------------------------------------------
    model_order_fix = ["IY_model","SES_M1_model","DES_M2_model","NULL_M3_model"];
    n_models_fix    = numel(model_order_fix);

    t = tiledlayout(2,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    for contrast_index = 1:4 
        contrast_name = unique_contrasts(contrast_index);
        idx_contrast  = mpm_col == contrast_name;
        Tcontrast     = TableResults(idx_contrast,:);

        % group by tissue - ensure order matches params.tissue_name
        roi_col = string(Tcontrast.ROI);
        ntissue = numel(tissue_name);
        ER_AICc = nan(n_models_fix,ntissue);

        for r = 1:ntissue
            % Find data for this tissue (in params.tissue_name order)
            idx_grp = roi_col == tissue_name(r);
            grp     = Tcontrast(idx_grp,:);

            % reorder according to fixed model order
            [~,loc]     = ismember(grp.Model,model_order_fix);
            [~,ord_idx] = sort(loc);
            grp         = grp(ord_idx,:);

            AICc = grp.AICc;
            dAICc = AICc - min(AICc);
            wAICc = exp(-dAICc/2) ./ sum(exp(-dAICc/2));
            ER    = max(wAICc) ./ wAICc;
            ER_AICc(:,r) = ER(:);
        end

        ax(contrast_index) = nexttile(t);
        bar(ax(contrast_index),ER_AICc','grouped'); grid minor; box off; hold on;

        % Mark best model (min ER) per tissue
        [~,I] = min(ER_AICc,[],1);   % I: 1 x ntissue (model index)
        x_marker = [];
        y_marker = [];
        for bar_indx = 1:n_models_fix
            % Children are stored in reverse model order
            model_idx = n_models_fix + 1 - bar_indx;
            ax(contrast_index).Children(bar_indx).FaceColor = FaceBarColors(bar_indx,:);
            if any(model_idx == I)
                Xaxis = ax(contrast_index).Children(bar_indx).XData + ax(contrast_index).Children(bar_indx).XOffset;
                Yaxis = ax(contrast_index).Children(bar_indx).YData;
                idx_m = find(model_idx == I);
                x_marker = [x_marker, Xaxis(idx_m)];
                y_marker = [y_marker, Yaxis(idx_m)];
            end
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

    leg = legend({'AICc ER inverse Yong-Hing',...
                  'AICc ER mono-exponential model',...
                  'AICc ER bi-exponential model',...
                  'AICc ER null model'},...
                  "Orientation","vertical");
    leg.Layout.Tile = 'south';
    name_file = '_ER_AICc_Comparison_FixationModels';

elseif shrinkage_case
    %------------------------------------------------------------------
    % 1-contrast shrinkage case: NULL, DIFF, HEURISTIC models
    %------------------------------------------------------------------
    % Check if diffusion model should be hidden
    hide_diffusion = isfield(params,'hide_diffusion_model') && params.hide_diffusion_model;
    
    % Compute ER(AICc) per tissue across the shrinkage models
    roi_col = string(TableResults.ROI);
    ntissue = numel(tissue_name);
    model_order = ["NULL_M1_model","DIFF_M2_model","MONO_M3_model"];
    
    % Determine which models to include
    if hide_diffusion
        model_order_plot = ["NULL_M1_model","MONO_M3_model"];
        n_models_plot = 2;
    else
        model_order_plot = model_order;
        n_models_plot = 3;
    end
    
    ER_mat = nan(n_models_plot,ntissue);

    for r = 1:ntissue
        % Find data for this tissue (in params.tissue_name order)
        idx_grp = roi_col == tissue_name(r);
        grp     = TableResults(idx_grp,:);

        % Re-order according to model_order
        [~,loc] = ismember(grp.Model,model_order);
        [~,sort_idx] = sort(loc);
        grp = grp(sort_idx,:);

        AICc = grp.AICc;
        dAICc = AICc - min(AICc);
        wAICc = exp(-dAICc/2) ./ sum(exp(-dAICc/2));
        ER    = max(wAICc) ./ wAICc;
        
        % Extract ER values for models to plot (in model_order_plot order)
        [~,loc_plot] = ismember(model_order_plot, grp.Model);
        ER_mat(:,r) = ER(loc_plot(loc_plot > 0));
    end

    ax = axes(fig_handle);
    bar(ax,ER_mat','grouped'); grid minor; box off; hold on;
    for bar_indx = 1:n_models_plot
        ax.Children(bar_indx).FaceColor = FaceBarColors(bar_indx,:);
    end
    yline(ax,2.7,'--','Label','Important models below','FontWeight','bold','FontSize',14);
    ylabel(ax,'ER shrinkage models','FontSize',20,'FontWeight','bold');
    xticklabels(ax,tissue_name);
    ylim(ax,[0,160]);
    
    % Legend depends on whether diffusion model is shown
    if hide_diffusion
        leg = legend({'NULL model','Heuristic model'},...
                      "Orientation","vertical");
    else
        leg = legend({'NULL model','Diffusion-based model','Heuristic model'},...
                      "Orientation","vertical");
    end

    % Place legend below the plot for the shrinkage case (no tiled layout)
    set(leg,'Location','southoutside','Orientation','horizontal');
  
    name_file = '_ER_AICc_Comparison_ShrinkageModels';
else
    % Fallback: do not plot if layout is unknown
    warning('get_figure_AICc_BIC_comparison_onlyFittedModel:UnknownLayout', ...
        'Number of contrasts (%d) not supported for plotting; table_min is still returned.', n_contrasts);
end

set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') name_file '.svg']),'-dsvg');

end