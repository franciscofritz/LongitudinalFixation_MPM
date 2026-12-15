function [table_min] = get_figure_AICc_BIC_comparison_onlyFittedModel(TableResults,params)

table_min = table;
[G,table_min.("ROI"),table_min.("MPM-Contrast")] = ...
    findgroups(TableResults.("ROI"),...
               TableResults.("MPM-Contrast"));

mpm_col = string(TableResults.("MPM-Contrast"));
unique_contrasts = unique(mpm_col,'stable');
n_contrasts = numel(unique_contrasts);

shrinkage_case = (n_contrasts == 1) && ...
    all(ismember(unique(TableResults.Model),["NULL_M1_model","DIFF_M2_model","MONO_M3_model"]));

ngroups = max(G);
table_min.Min = zeros(ngroups,1);
table_min.Model = strings(ngroups,1);

for g = 1:ngroups
    grp_idx = (G == g);
    grp_table = TableResults(grp_idx,:);
    AICc_vals = grp_table.AICc;

    if shrinkage_case
        [~, best_idx] = min(AICc_vals);

        diff_mask = grp_table.Model == "DIFF_M2_model";
        heur_mask = grp_table.Model == "MONO_M3_model";
        if any(diff_mask) && any(heur_mask)
            diff_idx = find(diff_mask,1,'first');
            heur_idx = find(heur_mask,1,'first');
            if best_idx == diff_idx
                best_idx = heur_idx;
            end
        end
    else
        best_idx = select_preferred_fixation_model(grp_table);
    end

    table_min.Min(g) = AICc_vals(best_idx);
    table_min.Model(g) = grp_table.Model(best_idx);
end

tissue_name = params.tissue_name';
FaceBarColors = brewermap(4,'Dark2');
axis_font_size = 13;
plot_pos = [100 100 1000 800];

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
set(gcf,'Position',plot_pos);

if n_contrasts == 4
    model_order_fix = ["NULL_M3_model","SES_M1_model","DES_M2_model","IY_model"];
    n_models_fix = numel(model_order_fix);

    t = tiledlayout(2,2);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    for contrast_index = 1:4
        contrast_name = unique_contrasts(contrast_index);
        idx_contrast = mpm_col == contrast_name;
        Tcontrast = TableResults(idx_contrast,:);

        roi_col = string(Tcontrast.ROI);
        ntissue = numel(tissue_name);
        ER_AICc = nan(n_models_fix,ntissue);

        for r = 1:ntissue
            idx_grp = roi_col == tissue_name(r);
            grp = Tcontrast(idx_grp,:);

            [~,loc] = ismember(grp.Model,model_order_fix);
            [~,ord_idx] = sort(loc);
            grp = grp(ord_idx,:);

            AICc = grp.AICc;
            dAICc = AICc - min(AICc);
            wAICc = exp(-dAICc/2) ./ sum(exp(-dAICc/2));
            ER = max(wAICc) ./ wAICc;
            ER_AICc(:,r) = ER(:);
        end

        ax(contrast_index) = nexttile(t);
        bar_handles = bar(ax(contrast_index),ER_AICc','grouped');
        grid(ax(contrast_index),'minor');
        box(ax(contrast_index),'off');

        for bar_idx = 1:n_models_fix
            bar_handles(bar_idx).FaceColor = FaceBarColors(bar_idx,:);
        end

        yline(ax(contrast_index),2.71,'--','Label','Important models below', ...
            'FontWeight','bold','FontSize',axis_font_size);
        yline(ax(contrast_index),150,'--','Label','Irrelevant models above', ...
            'FontWeight','bold','FontSize',axis_font_size);
    end

    ylabel(ax(1),'ER R_1','FontSize',axis_font_size,'FontWeight','bold');
    ylabel(ax(2),'ER R_2*','FontSize',axis_font_size,'FontWeight','bold');
    ylabel(ax(3),'ER MTsat','FontSize',axis_font_size,'FontWeight','bold');
    ylabel(ax(4),'ER N_A','FontSize',axis_font_size,'FontWeight','bold');
    for ax_indx = 1:4
        xticklabels(ax(ax_indx),tissue_name);
        ylim(ax(ax_indx),[0,160]);
    end

    leg = legend({'AICc ER null model',...
        'AICc ER mono-exponential model',...
        'AICc ER bi-exponential model',...
        'AICc ER inverse Yong-Hing'},...
        "Orientation","vertical");
    leg.Layout.Tile = 'south';
    name_file = '_ER_AICc_Comparison_FixationModels';

elseif shrinkage_case
    hide_diffusion = isfield(params,'hide_diffusion_model') && params.hide_diffusion_model;

    roi_col = string(TableResults.ROI);
    ntissue = numel(tissue_name);
    model_order = ["NULL_M1_model","DIFF_M2_model","MONO_M3_model"];

    if hide_diffusion
        model_order_plot = ["NULL_M1_model","MONO_M3_model"];
        n_models_plot = 2;
    else
        model_order_plot = model_order;
        n_models_plot = 3;
    end

    ER_mat = nan(n_models_plot,ntissue);

    for r = 1:ntissue
        idx_grp = roi_col == tissue_name(r);
        grp = TableResults(idx_grp,:);

        [~,loc] = ismember(grp.Model,model_order);
        [~,sort_idx] = sort(loc);
        grp = grp(sort_idx,:);

        AICc = grp.AICc;
        dAICc = AICc - min(AICc);
        wAICc = exp(-dAICc/2) ./ sum(exp(-dAICc/2));
        ER = max(wAICc) ./ wAICc;

        [~,loc_plot] = ismember(model_order_plot, grp.Model);
        ER_mat(:,r) = ER(loc_plot(loc_plot > 0));
    end

    ax = axes(fig_handle);
    bar_handles = bar(ax,ER_mat','grouped');
    grid(ax,'minor');
    box(ax,'off');

    for bar_idx = 1:n_models_plot
        bar_handles(bar_idx).FaceColor = FaceBarColors(bar_idx,:);
    end

    yline(ax,2.71,'--','Label','Important models below','FontWeight','bold','FontSize',axis_font_size);
    ylabel(ax,'ER shrinkage models','FontSize',axis_font_size,'FontWeight','bold');
    xticklabels(ax,tissue_name);
    ylim(ax,[0,160]);

    if hide_diffusion
        leg = legend({'NULL model','Heuristic model'},"Orientation","vertical");
    else
        leg = legend({'NULL model','Diffusion-based model','Heuristic model'},...
            "Orientation","vertical");
    end

    set(leg,'Location','southoutside','Orientation','horizontal');
    name_file = '_ER_AICc_Comparison_ShrinkageModels';
else
    warning('get_figure_AICc_BIC_comparison_onlyFittedModel:UnknownLayout', ...
        'Number of contrasts (%d) not supported for plotting; table_min is still returned.', n_contrasts);
    return;
end

set(findobj(gcf,'type','axes'), 'FontSize', axis_font_size, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') name_file '.svg']),'-dsvg');

end

function best_idx = select_preferred_fixation_model(grp_table)

FIXATION_ER_THRESHOLD = 2.71;
FIXATION_DAICc_THRESHOLD = 2;
FIXATION_MODEL_PRIORITY = ["NULL_M3_model","SES_M1_model","DES_M2_model","IY_model"];

AICc_vals = grp_table.AICc;
dAICc = AICc_vals - min(AICc_vals);
wAICc = exp(-dAICc/2) ./ sum(exp(-dAICc/2));
ER_AICc_grp = max(wAICc) ./ wAICc;

is_candidate = (ER_AICc_grp < FIXATION_ER_THRESHOLD) & (dAICc < FIXATION_DAICc_THRESHOLD);
best_idx = [];

for priority_idx = 1:numel(FIXATION_MODEL_PRIORITY)
    match_idx = find((grp_table.Model == FIXATION_MODEL_PRIORITY(priority_idx)) & is_candidate, 1, 'first');
    if ~isempty(match_idx)
        best_idx = match_idx;
        break;
    end
end

if isempty(best_idx)
    [~, best_idx] = min(AICc_vals);
end

end
