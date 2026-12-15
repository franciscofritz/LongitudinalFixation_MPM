function get_figure_CSF_mediumComparison(TableMediumComparison_CSF,params)

region_value_column = get_region_value_column(params);
T = TableMediumComparison_CSF;

% 1) Keep only CSF rows
T = T(strcmp(T.ROI, 'CSF'), :);

% 3) Create figure
fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [200 200 1000 500];
set(gcf,'Position',plot_pos);
t = tiledlayout(1,4);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

list_brains = unique(T.Brain_Name, 'stable');
list_brains(strcmp(list_brains,"Brain2")) = [];
colour_list = get_brain_plot_colours(list_brains);

for i = 1:numel(params.MPM_name)
    ax(i) = nexttile(t);

    indx_boxplot = ismember(T.("MPM-Contrast"),params.MPM_name{i});
    % ---- Boxplot ----
    mpm_values = T.(region_value_column)(indx_boxplot);
    fixative_values = T.Fixative(indx_boxplot);
    boxplot(ax(i),mpm_values, fixative_values);
    hold on;

    for brain_indx = 1:numel(list_brains)
        indx_scatter = indx_boxplot & ismember(T.("Brain_Name"),list_brains{brain_indx});
        scatter(ax(i), [1,2], T.(region_value_column)(indx_scatter), 50, 'filled', ...
                'ColorVariable', colour_list(brain_indx,:),... 
                'MarkerFaceAlpha', 0.8); hold on;
    end
    switch i
        case {1,2}
            ax(i), ylabel([params.MPM_name{i} ' [1/s]']);
        case 3
            ax(i), ylabel([params.MPM_name{i} ' [p.u.]']);
        case 4
            ax(i), ylabel([params.MPM_name{i} ' []']);
    end

    ax(i), grid minor; box off;
end

leg = legend(list_brains',"Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'Position',plot_pos));
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
% Export
total_brains = numel(list_brains);
print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_ComparisonCSF_LastPFA_PBS' num2str(total_brains) 'specimens.svg']),'-dsvg');

end