function figure_paths = plot_rv_method_correlation_figure(spm_table_path, ants_table_path, figures_folder, brain_name)
%PLOT_RV_METHOD_CORRELATION_FIGURE 1x3 SPM vs ANTs scatter per tissue class.

    spm_data = load(spm_table_path, 'TableTissue');
    ants_data = load(ants_table_path, 'TableTissue');
    spm_table = spm_data.TableTissue;
    ants_table = ants_data.TableTissue;

    correlation_threshold = 0.9;
    spm_table = spm_table(spm_table.Threshold == correlation_threshold, :);
    ants_table = ants_table(ants_table.Threshold == correlation_threshold, :);

    tissue_classes = {'dGM', 'cGM', 'WM'};
    figure_paths = struct('scatter_png', '', 'scatter_svg', '');

    if ~exist(figures_folder, 'dir')
        mkdir(figures_folder);
    end

    fig = figure;
    set(fig, get_default_figure_settings());
    plot_pos = [100 100 1200 400];
    set(fig, 'Position', plot_pos);
    tiled = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
    title(tiled, ['rV_{SPM} vs rV_{ANTs} — ' brain_name], 'Interpreter', 'tex');

    for tissue_idx = 1:numel(tissue_classes)
        tissue = tissue_classes{tissue_idx};
        ax = nexttile(tiled);
        spm_tissue = spm_table(spm_table.ROI == tissue, :);
        ants_tissue = ants_table(ants_table.ROI == tissue, :);
        [folder_names, spm_idx, ants_idx] = intersect( ...
            spm_tissue.FolderName, ants_tissue.FolderName, 'stable');
        spm_vals = spm_tissue.rV_SPM(spm_idx);
        ants_vals = ants_tissue.rV_ANTs(ants_idx);
        n = numel(folder_names);

        scatter(ax, spm_vals, ants_vals, 36, 'filled', 'MarkerFaceAlpha', 0.75);
        hold(ax, 'on');
        lims = compute_plot_limits([spm_vals; ants_vals]);
        plot(ax, lims, lims, 'k--', 'LineWidth', 1);
        xlim(ax, lims);
        ylim(ax, lims);
        xlabel(ax, 'rV_{SPM}');
        ylabel(ax, 'rV_{ANTs}');
        title(ax, tissue);

        if n >= 3
            [r_pearson, p_pearson] = corrcoef(spm_vals, ants_vals);
            subtitle(ax, sprintf('Pearson r = %.3f, p = %.3g, n = %d', ...
                r_pearson(1, 2), p_pearson(1, 2), n));
        else
            subtitle(ax, sprintf('n = %d (too few for correlation)', n));
        end

        for pt = 1:n
            text(ax, spm_vals(pt), ants_vals(pt), [' ' folder_names(pt)], ...
                'FontSize', 8, 'VerticalAlignment', 'bottom');
        end
        grid(ax, 'on');
    end

    base_name = [datestr(today, 'yymmdd') '_' brain_name '_rVSPM_vs_rVANTs_correlation'];
    figure_paths.scatter_png = fullfile(figures_folder, [base_name '.png']);
    figure_paths.scatter_svg = fullfile(figures_folder, [base_name '.svg']);
    exportgraphics(fig, figure_paths.scatter_png, 'Resolution', 200);
    print(fig, figure_paths.scatter_svg, '-dsvg');
    drawnow;
    fprintf('. Saved correlation figure: %s\n', figure_paths.scatter_png);
    fprintf('. Saved correlation figure: %s\n', figure_paths.scatter_svg);
end

function lims = compute_plot_limits(values)
    min_val = min(values, [], 'omitnan');
    max_val = max(values, [], 'omitnan');
    margin = 0.02 * (max_val - min_val);
    if margin == 0
        margin = 0.01;
    end
    lims = [min_val - margin, max_val + margin];
end
