function get_figure_pmi_vs_mpm_first_pfa(analysis_folder_paths, params)
%GET_FIGURE_PMI_VS_MPM_FIRST_PFA Standalone exploratory PMI vs MPM figure.
%
%   get_figure_pmi_vs_mpm_first_pfa()
%   get_figure_pmi_vs_mpm_first_pfa(analysis_folder_paths)
%   get_figure_pmi_vs_mpm_first_pfa(analysis_folder_paths, params)
%
% First PFA ex situ only (config first-PFA folder). x = Table PMI (fixation start).
% Brain1 excluded (already multi-day PFA by first scan). Scatter + OLS lines per
% tissue; OLS model and R^2 exported as a separate FitTable figure (descriptive only).

    ensure_project_code_on_path();

    if nargin < 1 || isempty(analysis_folder_paths)
        analysis_folder_paths = discover_analysis_folders('260108_Analysis');
    end
    if nargin < 2 || isempty(params)
        params = default_params(analysis_folder_paths);
    end

    [fixation_table, brain_paths] = load_fixation_rows(analysis_folder_paths, params);
    first_pfa_folder_by_brain = resolve_first_pfa_folders(brain_paths);

    region_value_column = get_region_value_column(params);
    tissues = ["dGM", "cGM", "WM"];
    contrasts = ["R_1", "R_2*", "MTsat"];
    y_labels = ["R_1 [1/s]", "R_2* [1/s]", "MTsat [p.u.]"];
    contrast_labels = ["R1", "R2*", "MTsat"];
    tissue_style = get_tissue_style();

    plot_table = build_pmi_plot_table( ...
        fixation_table, region_value_column, tissues, contrasts, ...
        get_table_pmi_hours(), first_pfa_folder_by_brain);

    if isempty(plot_table)
        warning('get_figure_pmi_vs_mpm_first_pfa:NoRows', ...
            'No first-PFA rows found for PMI figure.');
        return;
    end

    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    set(fig_handle, 'Position', [120 80 1200 560]);
    tiled = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');

    fit_records = {};
    for contrast_idx = 1:numel(contrasts)
        ax = nexttile(tiled);
        panel_rows = plot_table(plot_table.Contrast == contrasts(contrast_idx), :);
        panel_fits = plot_pmi_panel(ax, panel_rows, tissues, tissue_style, y_labels(contrast_idx));
        fit_records = append_panel_fit_records( ...
            fit_records, panel_fits, contrast_labels(contrast_idx), tissues);
        if contrast_idx == 1
            legend_handles = create_legend_proxies(ax, tissues, tissue_style);
        end
        set(ax, 'FontSize', 14, 'FontWeight', 'bold');
    end

    leg = legend(legend_handles, cellstr(tissues), ...
        'Orientation', 'horizontal', 'Box', 'off', 'FontSize', 11, 'FontWeight', 'normal');
    leg.Layout.Tile = 'south';
    leg.Title.String = ['First PFA ex situ only (Brain1 excluded). OLS lines per tissue ', ...
                        'for visual guidance (descriptive; not confirmatory). ', ...
                        'x = Table PMI at fixation start.'];
    leg.Title.FontSize = 10;
    leg.Title.FontWeight = 'normal';
    leg.Title.Interpreter = 'none';

    out_stem = fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_PMI_vs_MPM_FirstPFA']);
    print(fig_handle, [out_stem '.svg'], '-dsvg');
    exportgraphics(fig_handle, [out_stem '.png'], 'Resolution', 300);

    fit_summary = cell2table(vertcat(fit_records{:}), ...
        'VariableNames', {'Contrast', 'Tissue', 'Model', 'R2'});
    export_fit_table_figure(fit_summary, [out_stem '_FitTable']);
end

function analysis_folder_paths = discover_analysis_folders(analysis_folder_name)

    folder_query.GetSubfolder_List = 1;
    folder_query.FolderName = analysis_folder_name;
    folder_query.onlyfolder = 0;
    [~, analysis_folder_paths] = get_FileandFoldersList(folder_query);
end

function params = default_params(analysis_folder_paths)

    params = struct();
    params.output_results = fileparts(mfilename('fullpath'));  % Revision/pmi_vs_mpm
    params.stats = 'Median';
    params.threshold_tissue = 0.9;
    [~, brain_list] = fileparts(fileparts(analysis_folder_paths));
    params.data_to_remove = get_dates_to_remove(string(brain_list));
    if ~exist(params.output_results, 'dir')
        mkdir(params.output_results);
    end
end

function ensure_project_code_on_path()

    this_dir = fileparts(mfilename('fullpath'));
    project_root = fileparts(fileparts(this_dir));  % .../Revision/pmi_vs_mpm -> project
    code_dir = fullfile(project_root, 'Code');
    if exist(code_dir, 'dir')
        addpath(code_dir);
    end
end

function [fixation_table, brain_paths] = load_fixation_rows(analysis_folder_paths, params)

    region_value_column = get_region_value_column(params);
    fixation_table = table();
    brain_paths = strings(0, 1);

    for brain_idx = 1:numel(analysis_folder_paths)
        analysis_path = analysis_folder_paths{brain_idx};
        brain_path = fileparts(analysis_path);
        [~, brain_name] = fileparts(brain_path);
        if string(brain_name) == "Brain1"
            continue;  % first PFA scan already multi-day in fixative
        end
        brain_paths(end+1, 1) = string(brain_path); %#ok<AGROW>

        [TableTissue, table_path] = load_tissue_summary_table_for_analysis(analysis_path);
        if isempty(table_path)
            error('get_figure_pmi_vs_mpm_first_pfa:MissingTable', ...
                'No TableSummaryMPMs_wTS.mat found in %s.', analysis_path);
        end

        keep_vars = ["MPM-Contrast", "ROI", "Time", "FolderName", "Fixative", ...
            string(region_value_column)];
        brain_table = TableTissue(TableTissue.Threshold == params.threshold_tissue, keep_vars);
        brain_table.Brain_Name = repmat(string(brain_name), height(brain_table), 1);

        if isfield(params, 'data_to_remove') && brain_idx <= numel(params.data_to_remove) ...
                && ~isempty(params.data_to_remove{brain_idx})
            brain_table = brain_table( ...
                ~ismember(brain_table.FolderName, params.data_to_remove{brain_idx}), :);
        end

        brain_table = brain_table(string(brain_table.Fixative) == "PFA", :);
        fixation_table = [fixation_table; brain_table]; %#ok<AGROW>
    end
end

function first_pfa_folder_by_brain = resolve_first_pfa_folders(brain_paths)

    first_pfa_folder_by_brain = containers.Map('KeyType', 'char', 'ValueType', 'char');
    for brain_idx = 1:numel(brain_paths)
        brain_path = char(brain_paths(brain_idx));
        [~, brain_name] = fileparts(brain_path);
        shrinkage_ctx = resolve_shrinkage_timepoints(load_brain_config(brain_path));
        if isempty(shrinkage_ctx.first_pfa_folder)
            error('get_figure_pmi_vs_mpm_first_pfa:NoFirstPFA', ...
                'No first PFA folder in brain_config for %s.', brain_name);
        end
        first_pfa_folder_by_brain(brain_name) = shrinkage_ctx.first_pfa_folder;
        fprintf('First PFA for %s: %s\n', brain_name, shrinkage_ctx.first_pfa_folder);
    end
end

function pmi_by_brain = get_table_pmi_hours()
% Brain1 omitted: first PFA scan already multi-day in fixative.

    pmi_by_brain = containers.Map( ...
        {'Brain2', 'Brain3', 'Brain5', 'Brain6'}, ...
        {12, 15, 24, 18});
end

function tissue_style = get_tissue_style()
% Okabe-Ito colors; shape redundant with color.

    tissue_style = struct();
    tissue_style.dGM = struct('color', [0, 114, 178] / 255, 'marker', 'o');   % blue
    tissue_style.cGM = struct('color', [0, 158, 115] / 255, 'marker', 's');   % green
    tissue_style.WM  = struct('color', [230, 159, 0] / 255, 'marker', '^');  % orange
end

function plot_table = build_pmi_plot_table( ...
        fixation_table, value_column, tissues, contrasts, ...
        pmi_by_brain, first_pfa_folder_by_brain)

    T = fixation_table;
    T.Brain_Name = string(T.Brain_Name);
    T.ROI = string(T.ROI);
    T.("MPM-Contrast") = string(T.("MPM-Contrast"));
    T.FolderName = string(T.FolderName);
    T = T(ismember(T.ROI, tissues) & ismember(T.("MPM-Contrast"), contrasts), :);

    records = {};
    brains = unique(T.Brain_Name, 'stable');
    for brain_idx = 1:numel(brains)
        brain = brains(brain_idx);
        brain_key = char(brain);
        if brain == "Brain1"
            continue;  % first PFA scan already multi-day in fixative
        end
        if ~isKey(pmi_by_brain, brain_key) || ~isKey(first_pfa_folder_by_brain, brain_key)
            warning('get_figure_pmi_vs_mpm_first_pfa:SkipBrain', ...
                'Missing PMI or first-PFA folder for %s; skipping.', brain);
            continue;
        end

        table_pmi = pmi_by_brain(brain_key);
        first_pfa_folder = string(first_pfa_folder_by_brain(brain_key));
        brain_rows = T(T.Brain_Name == brain, :);

        for contrast_idx = 1:numel(contrasts)
            for tissue_idx = 1:numel(tissues)
                records = append_first_pfa_record(records, brain_rows, brain, ...
                    contrasts(contrast_idx), tissues(tissue_idx), value_column, ...
                    table_pmi, first_pfa_folder);
            end
        end
    end

    if isempty(records)
        plot_table = table();
        return;
    end

    plot_table = cell2table(vertcat(records{:}), ...
        'VariableNames', {'Brain', 'Contrast', 'Tissue', 'PMI_h', 'Value'});
    plot_table.Brain = string(plot_table.Brain);
    plot_table.Contrast = string(plot_table.Contrast);
    plot_table.Tissue = string(plot_table.Tissue);
end

function records = append_first_pfa_record( ...
        records, brain_rows, brain, contrast, tissue, value_column, pmi_h, first_pfa_folder)

    stage_rows = brain_rows( ...
        brain_rows.("MPM-Contrast") == contrast & ...
        brain_rows.ROI == tissue & ...
        brain_rows.FolderName == first_pfa_folder, :);
    if isempty(stage_rows)
        warning('get_figure_pmi_vs_mpm_first_pfa:MissingFirstPFARow', ...
            'No table row for %s %s %s folder %s.', brain, contrast, tissue, first_pfa_folder);
        return;
    end
    records{end+1, 1} = {brain, contrast, tissue, pmi_h, stage_rows.(value_column)(1)}; %#ok<AGROW>
end

function panel_fits = plot_pmi_panel(ax, panel_rows, tissues, tissue_style, y_label)

    hold(ax, 'on');
    panel_fits = struct('tissue', {}, 'slope', {}, 'intercept', {}, 'r2', {});

    for tissue_idx = 1:numel(tissues)
        tissue = tissues(tissue_idx);
        style = tissue_style.(tissue);
        tissue_rows = panel_rows(panel_rows.Tissue == tissue, :);
        if isempty(tissue_rows)
            continue;
        end

        scatter(ax, tissue_rows.PMI_h, tissue_rows.Value, 70, ...
            'Marker', style.marker, ...
            'MarkerFaceColor', style.color, ...
            'MarkerEdgeColor', [0.15 0.15 0.15], ...
            'LineWidth', 0.8);

        fit = fit_tissue_ols(tissue_rows.PMI_h, tissue_rows.Value);
        if isempty(fit)
            continue;
        end
        plot(ax, fit.x_line, fit.y_line, '-', 'Color', style.color, 'LineWidth', 1.2);
        panel_fits(end+1) = struct( ...
            'tissue', tissue, ...
            'slope', fit.slope, ...
            'intercept', fit.intercept, ...
            'r2', fit.r2); %#ok<AGROW>
    end

    xlabel(ax, 'PMI (h)');
    ylabel(ax, y_label);
    box(ax, 'off');
    ax.YGrid = 'on';
    ax.XGrid = 'off';
    ax.YMinorGrid = 'off';
    hold(ax, 'off');
end

function fit_records = append_panel_fit_records(fit_records, panel_fits, contrast_label, tissues)

    for tissue_idx = 1:numel(tissues)
        tissue = tissues(tissue_idx);
        match = arrayfun(@(f) f.tissue == tissue, panel_fits);
        if ~any(match)
            continue;
        end
        fit = panel_fits(match);
        model_str = sprintf('y = %.3gx%+.3g', fit.slope, fit.intercept);
        r2_str = sprintf('%.2f', fit.r2);
        fit_records{end+1, 1} = {char(contrast_label), char(tissue), model_str, r2_str}; %#ok<AGROW>
    end
end

function draw_fit_summary_table(ax, fit_summary, style)

    if nargin < 3 || isempty(style)
        style = struct();
    end
    style = fill_table_style_defaults(style);

    cla(ax);
    axis(ax, 'off');
    hold(ax, 'on');
    xlim(ax, [0 1]);
    ylim(ax, [0 1]);

    if ~isempty(style.title_label)
        text(ax, 0.02, 0.96, style.title_label, ...
            'FontSize', style.title_font, 'FontWeight', 'bold', ...
            'Interpreter', 'none', 'VerticalAlignment', 'top');
    end

    n_rows = height(fit_summary);
    col_x = [0.05, 0.20, 0.36, 0.78];
    headers = {'MPM', 'Tissue', 'OLS model', 'R^2'};
    y_header = 0.78;
    if n_rows <= 1
        row_ys = 0.58;
    else
        row_ys = linspace(0.60, 0.10, n_rows);
    end

    for col_idx = 1:numel(headers)
        text(ax, col_x(col_idx), y_header, headers{col_idx}, ...
            'FontSize', style.header_font, 'FontWeight', 'bold', ...
            'Interpreter', 'none', 'VerticalAlignment', 'middle');
    end
    plot(ax, [0.03 0.97], [0.70 0.70], 'Color', [0.4 0.4 0.4], 'LineWidth', 1.0);

    for row_idx = 1:n_rows
        y = row_ys(row_idx);
        vals = {fit_summary.Contrast{row_idx}, fit_summary.Tissue{row_idx}, ...
            fit_summary.Model{row_idx}, fit_summary.R2{row_idx}};
        for col_idx = 1:numel(vals)
            text(ax, col_x(col_idx), y, vals{col_idx}, ...
                'FontSize', style.body_font, 'FontWeight', 'bold', ...
                'Interpreter', 'none', 'VerticalAlignment', 'middle', ...
                'FontName', 'FixedWidth');
        end
    end

    text(ax, 0.05, 0.02, ...
        'OLS fits are descriptive only (not confirmatory).', ...
        'FontSize', style.footnote_font, 'FontWeight', 'bold', ...
        'Color', [0.25 0.25 0.25], 'Interpreter', 'none');
    hold(ax, 'off');
end

function style = fill_table_style_defaults(style)

    defaults = struct( ...
        'title_label', '', ...
        'title_font', 12, ...
        'header_font', 11, ...
        'body_font', 11, ...
        'footnote_font', 9);
    fields = fieldnames(defaults);
    for field_idx = 1:numel(fields)
        name = fields{field_idx};
        if ~isfield(style, name) || isempty(style.(name))
            style.(name) = defaults.(name);
        end
    end
end

function export_fit_table_figure(fit_summary, out_stem)

    fig_table = figure;
    set(fig_table, get_default_figure_settings());
    set(fig_table, 'Position', [200 200 620 300]);
    ax = axes(fig_table, 'Position', [0.04 0.06 0.92 0.88]);
    draw_fit_summary_table(ax, fit_summary, struct( ...
        'title_label', 'OLS fit summary (first PFA vs PMI)', ...
        'title_font', 12, ...
        'header_font', 11, ...
        'body_font', 11, ...
        'footnote_font', 9));
    print(fig_table, [out_stem '.svg'], '-dsvg');
    exportgraphics(fig_table, [out_stem '.png'], 'Resolution', 300);
    close(fig_table);
end

function fit = fit_tissue_ols(x, y)

    fit = [];
    if numel(x) < 2
        return;
    end

    coeffs = polyfit(x, y, 1);
    y_hat = polyval(coeffs, x);
    ss_res = sum((y - y_hat).^2);
    ss_tot = sum((y - mean(y)).^2);
    if ss_tot == 0
        r2 = NaN;
    else
        r2 = 1 - ss_res / ss_tot;
    end

    x_line = [min(x), max(x)];
    fit = struct( ...
        'slope', coeffs(1), ...
        'intercept', coeffs(2), ...
        'r2', r2, ...
        'x_line', x_line, ...
        'y_line', polyval(coeffs, x_line));
end

function legend_handles = create_legend_proxies(ax, tissues, tissue_style)

    hold(ax, 'on');
    legend_handles = gobjects(1, numel(tissues));
    for tissue_idx = 1:numel(tissues)
        tissue = tissues(tissue_idx);
        style = tissue_style.(tissue);
        legend_handles(tissue_idx) = scatter(ax, NaN, NaN, 70, ...
            'Marker', style.marker, ...
            'MarkerFaceColor', style.color, ...
            'MarkerEdgeColor', [0.15 0.15 0.15]);
    end
    hold(ax, 'off');
end
