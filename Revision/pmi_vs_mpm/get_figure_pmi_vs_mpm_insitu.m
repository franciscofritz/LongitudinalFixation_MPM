function get_figure_pmi_vs_mpm_insitu(analysis_folder_paths, params)
%GET_FIGURE_PMI_VS_MPM_INSITU Standalone exploratory PMI vs MPM (in situ).
%
%   get_figure_pmi_vs_mpm_insitu()
%   get_figure_pmi_vs_mpm_insitu(analysis_folder_paths)
%   get_figure_pmi_vs_mpm_insitu(analysis_folder_paths, params)
%
% In situ only (config in-situ folder). Brains without in situ (e.g. Brain5) are skipped.
% x = Table PMI - 0.5 h (excision) - 1.5 h (in situ acquisition) = Table PMI - 2.0 h.
% One OLS line per tissue class (descriptive only).

    ensure_project_code_on_path();

    if nargin < 1 || isempty(analysis_folder_paths)
        analysis_folder_paths = discover_analysis_folders('260108_Analysis');
    end
    if nargin < 2 || isempty(params)
        params = default_params(analysis_folder_paths);
    end

    insitu_pmi_offset_h = 0.5 + 1.5;  % excision + acquisition

    [insitu_table, brain_paths] = load_insitu_rows(analysis_folder_paths, params);
    insitu_folder_by_brain = resolve_insitu_folders(brain_paths);

    region_value_column = get_region_value_column(params);
    tissues = ["dGM", "cGM", "WM"];
    contrasts = ["R_1", "R_2*", "MTsat"];
    y_labels = ["R_1 [1/s]", "R_2* [1/s]", "MTsat [p.u.]"];
    tissue_style = get_tissue_style();

    plot_table = build_pmi_plot_table( ...
        insitu_table, region_value_column, tissues, contrasts, ...
        get_table_pmi_hours(), insitu_folder_by_brain, insitu_pmi_offset_h);

    if isempty(plot_table)
        warning('get_figure_pmi_vs_mpm_insitu:NoRows', ...
            'No in situ rows found for PMI figure.');
        return;
    end

    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    set(fig_handle, 'Position', [120 80 1200 560]);
    tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');

    for contrast_idx = 1:numel(contrasts)
        ax = nexttile;
        panel_rows = plot_table(plot_table.Contrast == contrasts(contrast_idx), :);
        plot_pmi_panel(ax, panel_rows, tissues, tissue_style, y_labels(contrast_idx));
        if contrast_idx == 1
            legend_handles = create_legend_proxies(ax, tissues, tissue_style);
        end
        set(ax, 'FontSize', 14, 'FontWeight', 'bold');
    end

    leg = legend(legend_handles, cellstr(tissues), ...
        'Orientation', 'horizontal', 'Box', 'off', 'FontSize', 11, 'FontWeight', 'normal');
    leg.Layout.Tile = 'south';
    leg.Title.String = ['In situ only. OLS lines per tissue for visual guidance ', ...
                        '(descriptive; not confirmatory). x = Table PMI - 2.0 h ', ...
                        '(0.5 h excision + 1.5 h acquisition). ', ...
                        'Brain1 markers shown at reduced opacity (youngest donor).'];
    leg.Title.FontSize = 10;
    leg.Title.FontWeight = 'normal';
    leg.Title.Interpreter = 'none';

    out_stem = fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_PMI_vs_MPM_InSitu']);
    print(fig_handle, [out_stem '.svg'], '-dsvg');
    exportgraphics(fig_handle, [out_stem '.png'], 'Resolution', 300);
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

function [insitu_table, brain_paths] = load_insitu_rows(analysis_folder_paths, params)

    region_value_column = get_region_value_column(params);
    insitu_table = table();
    brain_paths = strings(0, 1);

    for brain_idx = 1:numel(analysis_folder_paths)
        analysis_path = analysis_folder_paths{brain_idx};
        brain_path = fileparts(analysis_path);
        [~, brain_name] = fileparts(brain_path);
        brain_paths(end+1, 1) = string(brain_path); %#ok<AGROW>

        [TableTissue, table_path] = load_tissue_summary_table_for_analysis(analysis_path);
        if isempty(table_path)
            error('get_figure_pmi_vs_mpm_insitu:MissingTable', ...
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

        brain_table = brain_table(string(brain_table.Fixative) == "In-Situ", :);
        if isempty(brain_table)
            fprintf('No in situ rows for %s; skipping.\n', brain_name);
            continue;
        end
        insitu_table = [insitu_table; brain_table]; %#ok<AGROW>
    end
end

function insitu_folder_by_brain = resolve_insitu_folders(brain_paths)

    insitu_folder_by_brain = containers.Map('KeyType', 'char', 'ValueType', 'char');
    for brain_idx = 1:numel(brain_paths)
        brain_path = char(brain_paths(brain_idx));
        [~, brain_name] = fileparts(brain_path);
        shrinkage_ctx = resolve_shrinkage_timepoints(load_brain_config(brain_path));
        if isempty(shrinkage_ctx.insitu_folder)
            fprintf('No in situ folder in brain_config for %s; skipping.\n', brain_name);
            continue;
        end
        insitu_folder_by_brain(brain_name) = shrinkage_ctx.insitu_folder;
        fprintf('In situ for %s: %s\n', brain_name, shrinkage_ctx.insitu_folder);
    end
end

function pmi_by_brain = get_table_pmi_hours()

    pmi_by_brain = containers.Map( ...
        {'Brain1', 'Brain2', 'Brain3', 'Brain5', 'Brain6'}, ...
        {21, 12, 15, 24, 18});
end

function tissue_style = get_tissue_style()

    tissue_style = struct();
    tissue_style.dGM = struct('color', [0, 114, 178] / 255, 'marker', 'o');
    tissue_style.cGM = struct('color', [0, 158, 115] / 255, 'marker', 's');
    tissue_style.WM  = struct('color', [230, 159, 0] / 255, 'marker', '^');
end

function plot_table = build_pmi_plot_table( ...
        insitu_table, value_column, tissues, contrasts, ...
        pmi_by_brain, insitu_folder_by_brain, insitu_pmi_offset_h)

    T = insitu_table;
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
        if ~isKey(pmi_by_brain, brain_key) || ~isKey(insitu_folder_by_brain, brain_key)
            warning('get_figure_pmi_vs_mpm_insitu:SkipBrain', ...
                'Missing PMI or in situ folder for %s; skipping.', brain);
            continue;
        end

        pmi_h = pmi_by_brain(brain_key) - insitu_pmi_offset_h;
        insitu_folder = string(insitu_folder_by_brain(brain_key));
        brain_rows = T(T.Brain_Name == brain, :);

        for contrast_idx = 1:numel(contrasts)
            for tissue_idx = 1:numel(tissues)
                records = append_insitu_record(records, brain_rows, brain, ...
                    contrasts(contrast_idx), tissues(tissue_idx), value_column, ...
                    pmi_h, insitu_folder);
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

function records = append_insitu_record( ...
        records, brain_rows, brain, contrast, tissue, value_column, pmi_h, insitu_folder)

    stage_rows = brain_rows( ...
        brain_rows.("MPM-Contrast") == contrast & ...
        brain_rows.ROI == tissue & ...
        brain_rows.FolderName == insitu_folder, :);
    if isempty(stage_rows)
        warning('get_figure_pmi_vs_mpm_insitu:MissingInSituRow', ...
            'No table row for %s %s %s folder %s.', brain, contrast, tissue, insitu_folder);
        return;
    end
    records{end+1, 1} = {brain, contrast, tissue, pmi_h, stage_rows.(value_column)(1)}; %#ok<AGROW>
end

function plot_pmi_panel(ax, panel_rows, tissues, tissue_style, y_label)

    brain1_face_alpha = 0.4;
    other_face_alpha = 1.0;

    hold(ax, 'on');
    for tissue_idx = 1:numel(tissues)
        tissue = tissues(tissue_idx);
        style = tissue_style.(tissue);
        tissue_rows = panel_rows(panel_rows.Tissue == tissue, :);
        if isempty(tissue_rows)
            continue;
        end

        is_brain1 = tissue_rows.Brain == "Brain1";
        scatter_tissue_points(ax, tissue_rows(is_brain1, :), style, brain1_face_alpha);
        scatter_tissue_points(ax, tissue_rows(~is_brain1, :), style, other_face_alpha);

        if height(tissue_rows) >= 2
            x = tissue_rows.PMI_h;
            y = tissue_rows.Value;
            x_fit = [min(x), max(x)];
            plot(ax, x_fit, polyval(polyfit(x, y, 1), x_fit), '-', ...
                'Color', style.color, 'LineWidth', 1.2);
        end
    end

    xlabel(ax, 'PMI (h)');
    ylabel(ax, y_label);
    box(ax, 'off');
    ax.YGrid = 'on';
    ax.XGrid = 'off';
    ax.YMinorGrid = 'off';
    hold(ax, 'off');
end

function scatter_tissue_points(ax, rows, style, face_alpha)

    if isempty(rows)
        return;
    end
    scatter(ax, rows.PMI_h, rows.Value, 70, ...
        'Marker', style.marker, ...
        'MarkerFaceColor', style.color, ...
        'MarkerEdgeColor', [0.15 0.15 0.15], ...
        'MarkerFaceAlpha', face_alpha, ...
        'MarkerEdgeAlpha', face_alpha, ...
        'LineWidth', 0.8);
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
