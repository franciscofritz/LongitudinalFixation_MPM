function get_figure_lastPFA_PBS_voxel_violins(brain_list, params)
%GET_FIGURE_LASTPFA_PBS_VOXEL_VIOLINS Voxel-wise last-PFA vs PBS box plots.
%
%   Standalone Revision figure (not wired into MainCode).
%   Box plots show voxel MPM values inside tissue masks (TPM > threshold),
%   matching session list of get_figure_zoom_in_lastPFA_PBS_comparison
%   (last formaldehyde + all eligible PBS #1..#N per brain).
%
%   get_figure_lastPFA_PBS_voxel_violins()
%   get_figure_lastPFA_PBS_voxel_violins(brain_list)
%   get_figure_lastPFA_PBS_voxel_violins(brain_list, params)
%
% Assumptions (commented choices):
%   - Brain2 excluded (no PBS).
%   - params.threshold_tissue = 0.9 (matches pipeline Median tissue figures).
%   - Common reference TPMs + per-timepoint bubble masks (Step-6 style).
%   - PBS sessions = all eligible PBS after dates_to_remove, sorted by time,
%     numbered #1..#N (same ordinal logic as hydration_table zoom-in figure).
%   - Missing anLR maps: session keeps its # slot but no box is drawn.

    ensure_project_code_on_path();

    if nargin < 1 || isempty(brain_list)
        brain_list = ["Brain1", "Brain3", "Brain5", "Brain6"];
    end
    brain_list = get_canonical_brain_list(string(brain_list));
    brain_list = brain_list(brain_list ~= "Brain2");

    if nargin < 2 || isempty(params)
        params = default_params();
    end
    params = fill_default_params(params);

    fprintf('Extracting voxel-wise last-PFA / PBS values (threshold=%.2f)...\n', ...
        params.threshold_tissue);
    fprintf('data_root: %s\n', params.data_root);
    cache_path = resolve_voxel_cache_path(params);
    if isfield(params, 'force_reextract') && params.force_reextract && exist(cache_path, 'file')
        delete(cache_path);
    end

    need_extract = true;
    if exist(cache_path, 'file') && ~(isfield(params, 'force_reextract') && params.force_reextract)
        fprintf('Loading voxel cache: %s\n', cache_path);
        cache = load(cache_path);
        if isfield(cache, 'brain_list_cached') && isfield(cache, 'threshold_cached') && ...
                isfield(cache, 'session_logic') && isfield(cache, 'data_root') && ...
                isequal(cache.brain_list_cached, brain_list) && ...
                cache.threshold_cached == params.threshold_tissue && ...
                strcmp(cache.session_logic, 'all_eligible_pbs_v1') && ...
                strcmpi(char(cache.data_root), char(params.data_root))
            voxel_data = cache.voxel_data;
            max_pbs = cache.max_pbs;
            need_extract = false;
        else
            fprintf('Cache outdated (data_root / session logic / brains / threshold); re-extracting.\n');
        end
    end

    if need_extract
        [voxel_data, max_pbs] = extract_all_brain_voxels(brain_list, params);
        brain_list_cached = brain_list; %#ok<NASGU>
        threshold_cached = params.threshold_tissue; %#ok<NASGU>
        session_logic = 'all_eligible_pbs_v1'; %#ok<NASGU>
        data_root = params.data_root; %#ok<NASGU>
        save(cache_path, 'voxel_data', 'brain_list_cached', 'threshold_cached', ...
            'max_pbs', 'session_logic', 'data_root', '-v7.3');
        fprintf('Saved voxel cache: %s (max PBS slots = %d)\n', cache_path, max_pbs);
    end
    if isempty(voxel_data)
        error('get_figure_lastPFA_PBS_voxel_violins:NoData', ...
            'No voxel data extracted. Check TissueReg folders and bubble caches.');
    end

    report_session_coverage(voxel_data, brain_list, max_pbs);
    plot_and_export(voxel_data, brain_list, max_pbs, params);
end

%% -------------------------------------------------------------------------
function params = default_params()

    this_dir = fileparts(mfilename('fullpath'));
    params = struct();
    params.output_results = this_dir;
    params.threshold_tissue = 0.9;
    params.stats = 'Median';
    params.tissue_name = ["dGM", "cGM", "WM"];
    params.MPM_name = ["R_1", "R_2*", "MTsat"];
    params.repo_root = fileparts(fileparts(this_dir));
    % Optional override: brains under data_root (default = repo_root).
    params.data_root = '';
end

function params = fill_default_params(params)

    defaults = default_params();
    fields = fieldnames(defaults);
    for i = 1:numel(fields)
        if ~isfield(params, fields{i}) || isempty(params.(fields{i}))
            params.(fields{i}) = defaults.(fields{i});
        end
    end
    if ~isfield(params, 'data_root') || isempty(params.data_root)
        params.data_root = params.repo_root;
    end
    if ~isfield(params, 'force_reextract')
        params.force_reextract = false;
    end
    if ~exist(params.output_results, 'dir')
        mkdir(params.output_results);
    end
end

function cache_path = resolve_voxel_cache_path(params)
% Prefer explicit params.cache_file; else tag by data_root vs repo_root.

    if isfield(params, 'cache_file') && ~isempty(params.cache_file)
        fname = params.cache_file;
    else
        data_root = char(params.data_root);
        repo_root = char(params.repo_root);
        if strcmpi(data_root, repo_root)
            fname = 'lastPFA_PBS_voxel_cache.mat';
        else
            [~, root_name] = fileparts(data_root);
            if isempty(root_name)
                root_name = 'ext';
            end
            % G:\LongitudinalDeformations_HHBrains -> Gdrive (drive letter) when possible
            drive = '';
            if numel(data_root) >= 2 && data_root(2) == ':'
                drive = upper(data_root(1));
            end
            if strcmpi(drive, 'G')
                tag = 'Gdrive';
            else
                tag = regexprep(root_name, '[^A-Za-z0-9]+', '_');
            end
            fname = sprintf('lastPFA_PBS_voxel_cache_%s.mat', tag);
        end
    end
    cache_path = fullfile(params.output_results, fname);
end

function report_session_coverage(voxel_data, brain_list, max_pbs)
% Print which brain x session slots have voxel boxes (>=1 tissue/contrast).
% Per brain, only report up to that brain's highest session_ord present or
% implied gaps (so Brain1 is not flagged missing for global #2..#5).

    fprintf('\nSession coverage (box if any tissue/contrast has voxels):\n');
    fprintf('(Global max PBS slots on axis = %d)\n', max_pbs);
    for b = 1:numel(brain_list)
        brain_name = brain_list(b);
        ords = [];
        for i = 1:numel(voxel_data)
            if voxel_data(i).brain == brain_name
                ords(end + 1) = voxel_data(i).session_ord; %#ok<AGROW>
            end
        end
        ords = unique(ords);
        if isempty(ords)
            fprintf('  %s: NO voxels for any session\n', brain_name);
            continue;
        end
        max_ord_b = max(ords);
        tags = strings(0);
        missing = strings(0);
        for ord = 0:max_ord_b
            if ord == 0
                label = "last_formaldehyde";
            else
                label = "#" + string(ord);
            end
            if ismember(ord, ords)
                tags(end + 1) = label; %#ok<AGROW>
            else
                missing(end + 1) = label; %#ok<AGROW>
            end
        end
        if isempty(missing)
            miss_str = '(none)';
        else
            miss_str = strjoin(cellstr(missing), ', ');
        end
        fprintf('  %s: present [%s]; missing within 0..%d [%s]\n', ...
            brain_name, strjoin(cellstr(tags), ', '), max_ord_b, miss_str);
    end
end

function ensure_project_code_on_path()

    this_dir = fileparts(mfilename('fullpath'));
    project_root = fileparts(fileparts(this_dir));
    code_dir = fullfile(project_root, 'Code');
    if exist(code_dir, 'dir')
        addpath(genpath(code_dir));
    end
end

%% -------------------------------------------------------------------------
function [voxel_data, max_pbs] = extract_all_brain_voxels(brain_list, params)

    voxel_data = struct('brain', {}, 'session_tag', {}, 'session_kind', {}, ...
        'session_ord', {}, 'tissue', {}, 'contrast', {}, 'values', {});
    max_pbs = 0;

    for brain_idx = 1:numel(brain_list)
        brain_name = char(brain_list(brain_idx));
        brain_path = fullfile(params.data_root, brain_name);
        fprintf('\n=== %s ===\n', brain_name);

        try
            [brain_rows, n_pbs] = extract_brain_voxels(brain_path, brain_name, params);
            voxel_data = [voxel_data, brain_rows]; %#ok<AGROW>
            max_pbs = max(max_pbs, n_pbs);
        catch ME
            warning('get_figure_lastPFA_PBS_voxel_violins:BrainFailed', ...
                '%s skipped: %s', brain_name, ME.message);
        end
    end
end

function [brain_rows, n_pbs] = extract_brain_voxels(brain_path, brain_name, params)

    brain_config = load_brain_config(brain_path);
    [tissue_reg_name, tissue_reg_date] = get_latest_tissue_reg_folder(brain_path);
    if isempty(tissue_reg_name)
        error('No *_TissueReg folder under %s.', brain_path);
    end
    tissue_reg_path = fullfile(brain_path, tissue_reg_name);

    sessions = resolve_last_pfa_and_pbs_sessions( ...
        brain_config, brain_name, tissue_reg_path);
    if isempty(sessions)
        error('No last-PFA / PBS sessions for %s.', brain_name);
    end
    pbs_ords = [sessions.ord];
    n_pbs = max([0, pbs_ords(pbs_ords > 0)]);

    ref_tp = resolve_tissue_reg_reference_timepoint(brain_config);
    tissue_classes_folder = fullfile(tissue_reg_path, ref_tp, 'tissue_classes');
    if ~has_shrinkage_tpm_classes(tissue_classes_folder)
        error('Missing reference tissue_classes: %s', tissue_classes_folder);
    end

    [tpm_stack, ~, ~] = load_TPMs_for_analysis(tissue_classes_folder);
    tpm_vec = reshape(tpm_stack, [], size(tpm_stack, 4));

    bubble_mat = resolve_bubble_mask_mat_path(brain_path, tissue_reg_date);
    bubble_S = load(bubble_mat, 'BrainMask_anLR_lBubbleRemoved');
    bubble_masks = bubble_S.BrainMask_anLR_lBubbleRemoved;
    bubble_index = map_folder_to_bubble_index(brain_config, size(bubble_masks, 4));

    tissues = params.tissue_name;
    contrasts = params.MPM_name;
    brain_rows = struct('brain', {}, 'session_tag', {}, 'session_kind', {}, ...
        'session_ord', {}, 'tissue', {}, 'contrast', {}, 'values', {});

    for s = 1:numel(sessions)
        sess = sessions(s);
        tp_path = fullfile(tissue_reg_path, sess.folder_name);
        fprintf('  %s (%s) ...\n', sess.tag, sess.folder_name);

        if ~has_anlr_mpm_maps(tp_path)
            warning('get_figure_lastPFA_PBS_voxel_violins:MissingMaps', ...
                '%s / %s (%s): no complete anLR/optAntsLR maps; slot kept, no voxels.', ...
                brain_name, sess.tag, sess.folder_name);
            continue;
        end
        if ~isKey(bubble_index, sess.folder_name)
            warning('get_figure_lastPFA_PBS_voxel_violins:MissingBubble', ...
                '%s / %s: no bubble-mask volume; slot kept, no voxels.', ...
                brain_name, sess.tag);
            continue;
        end

        bub_idx = bubble_index(sess.folder_name);
        bubble_vec = reshape(bubble_masks(:, :, :, bub_idx) > 0, [], 1);

        try
            [mtsat, r1, r2s, ~] = load_anLR_MPMs_for_analysis(tp_path);
        catch ME
            warning('get_figure_lastPFA_PBS_voxel_violins:LoadFailed', ...
                '%s / %s load failed (%s); slot kept, no voxels.', ...
                brain_name, sess.tag, ME.message);
            continue;
        end
        contrast_vols = {r1, r2s, mtsat};

        for tissue_idx = 1:3
            tissue_mask = (tpm_vec(:, tissue_idx) > params.threshold_tissue) & bubble_vec;
            for contrast_idx = 1:3
                vals = contrast_vols{contrast_idx}(tissue_mask);
                vals = vals(isfinite(vals) & vals > 0);
                if isempty(vals)
                    continue;
                end
                row = struct( ...
                    'brain', string(brain_name), ...
                    'session_tag', string(sess.tag), ...
                    'session_kind', string(sess.kind), ...
                    'session_ord', sess.ord, ...
                    'tissue', tissues(tissue_idx), ...
                    'contrast', contrasts(contrast_idx), ...
                    'values', vals);
                brain_rows(end + 1) = row; %#ok<AGROW>
            end
        end
        clear mtsat r1 r2s contrast_vols;
    end
end

function sessions = resolve_last_pfa_and_pbs_sessions(brain_config, brain_name, tissue_reg_path)
% Match zoom-in / hydration_table: last PFA + all eligible PBS by time (#1..#N).

    [pfa_folder, pfa_days] = resolve_last_pfa_with_maps(brain_config, brain_name, tissue_reg_path);

    sessions = struct('folder_name', {}, 'kind', {}, 'tag', {}, 'ord', {}, 'time_days', {});
    sessions(1) = struct( ...
        'folder_name', pfa_folder, ...
        'kind', 'PFA', ...
        'tag', 'last_formaldehyde', ...
        'ord', 0, ...
        'time_days', pfa_days);

    folder_names = cellstr(brain_config.folder_names(:));
    days_hh = double(brain_config.days_hh(:));
    fixatives = cellstr(brain_config.fixative(:));

    is_pbs = contains(string(fixatives), 'PBS', 'IgnoreCase', true);
    pbs_folders = folder_names(is_pbs);
    pbs_days = days_hh(is_pbs);

    [eligible_pbs, ~] = filter_timepoint_folders_by_dates_to_remove(pbs_folders, brain_name);
    keep = ismember(string(pbs_folders), string(eligible_pbs));
    pbs_folders = pbs_folders(keep);
    pbs_days = pbs_days(keep);
    [pbs_days, order] = sort(pbs_days);
    pbs_folders = pbs_folders(order);

    % Include every eligible PBS in #1..#N (do not drop for missing maps here).
    for i = 1:numel(pbs_folders)
        sessions(end + 1) = struct( ...
            'folder_name', pbs_folders{i}, ...
            'kind', 'PBS', ...
            'tag', sprintf('#%d', i), ...
            'ord', i, ...
            'time_days', pbs_days(i)); %#ok<AGROW>
    end
end

function [pfa_folder, pfa_days] = resolve_last_pfa_with_maps(brain_config, brain_name, tissue_reg_path)
% Prefer the same last-PFA session as the hydration / zoom-in figure.
% Do not fall back to an older PFA (that would mislabel the left slot).

    [pfa_folder, pfa_days] = get_latest_eligible_pfa_timepoint(brain_config, brain_name);
    if ~has_anlr_mpm_maps(fullfile(tissue_reg_path, pfa_folder))
        warning('get_figure_lastPFA_PBS_voxel_violins:MissingLastPFAMaps', ...
            ['%s: last eligible PFA "%s" (%.1f d) has no complete TissueReg maps; ', ...
             'left slot kept empty (no older-PFA substitute).'], ...
            brain_name, pfa_folder, pfa_days);
    end
end

function tf = has_anlr_mpm_maps(tp_path)

    tf = false;
    if ~exist(tp_path, 'dir')
        return;
    end
    has_mtsat = ~isempty(dir(fullfile(tp_path, 'anLR_*MTsat.nii.gz'))) || ...
        ~isempty(dir(fullfile(tp_path, 'optAntsLR_*MTsat.nii.gz')));
    has_r1 = ~isempty(dir(fullfile(tp_path, 'anLR_*R1.nii.gz'))) || ...
        ~isempty(dir(fullfile(tp_path, 'optAntsLR_*R1.nii.gz')));
    has_r2s = ~isempty(dir(fullfile(tp_path, 'anLR_*R2s_OLS.nii.gz'))) || ...
        ~isempty(dir(fullfile(tp_path, 'optAntsLR_*R2s_OLS.nii.gz')));
    tf = has_mtsat && has_r1 && has_r2s;
end

function bubble_index = map_folder_to_bubble_index(brain_config, n_vols)

    folder_names = cellstr(brain_config.folder_names(:));
    bubble_index = containers.Map('KeyType', 'char', 'ValueType', 'double');
    if numel(folder_names) ~= n_vols
        error(['Bubble cache has %d volumes but brain_config has %d folders. ', ...
            'Cannot index bubble masks safely.'], n_vols, numel(folder_names));
    end
    for i = 1:numel(folder_names)
        bubble_index(folder_names{i}) = i;
    end
end

function mat_path = resolve_bubble_mask_mat_path(brain_path, tissue_reg_date)

    tmp_root = fullfile(brain_path, 'tmp_preprocessing_folder');
    preferred_dir = fullfile(tmp_root, [tissue_reg_date '_BubbleMasking']);
    if exist(preferred_dir, 'dir')
        files = dir(fullfile(preferred_dir, '*_BrainBubbleMasked_anLR.mat'));
        if ~isempty(files)
            [~, ix] = max([files.datenum]);
            mat_path = fullfile(files(ix).folder, files(ix).name);
            return;
        end
    end

    files = dir(fullfile(tmp_root, '**', '*_BrainBubbleMasked_anLR.mat'));
    if isempty(files)
        error('No bubble-mask cache under %s.', tmp_root);
    end
    [~, ix] = max([files.datenum]);
    mat_path = fullfile(files(ix).folder, files(ix).name);
end

%% -------------------------------------------------------------------------
function plot_and_export(voxel_data, brain_list, max_pbs, params)

    colour_list = get_brain_plot_colours(brain_list);
    tissues = params.tissue_name;
    contrasts = params.MPM_name;
    y_labels = ["R_1 [1/s]", "R_2* [1/s]", "MTsat [p.u.]"];
    tissue_titles = [ ...
        "Deep Gray Matter (dGM)", "Cortex (cGM)", "White Matter (WM)"];

    if max_pbs < 1
        max_pbs = max([0, voxel_data.session_ord]);
    end

    layout = struct( ...
        'xLastPFA', 1.0, ...
        'xDivider', 1.45, ...
        'pbsStart', 1.95, ...
        'pbsStep', 0.95, ...
        'boxWidth', 0.14, ...
        'brainGap', 0.18);

    n_brains = numel(brain_list);
    brain_offsets = ((1:n_brains) - (n_brains + 1) / 2) * layout.brainGap;

    fontSize = 18;
    titleFontSize = 20;
    plot_pos = [80 60 2000 1700];

    fig_handle = figure('Visible', 'off');
    set(fig_handle, get_default_figure_settings());
    set(fig_handle, 'Position', plot_pos, 'Color', 'w');
    t = tiledlayout(3, 3);
    t.TileSpacing = 'loose';
    t.Padding = 'tight';
    t.TileIndexing = 'columnmajor';

    legend_handles = gobjects(n_brains, 1);
    ax = gobjects(9, 1);

    for tissue_idx = 1:3
        for mpm_idx = 1:3
            ax_idx = 3 * (mpm_idx - 1) + tissue_idx;
            ax(ax_idx) = nexttile(t);
            ax_plot = ax(ax_idx);
            hold(ax_plot, 'on');

            for brain_idx = 1:n_brains
                brain_name = brain_list(brain_idx);
                color = colour_list(brain_idx, :);

                for ord = 0:max_pbs
                    vals = find_values(voxel_data, brain_name, tissues(tissue_idx), ...
                        contrasts(mpm_idx), ord);
                    if isempty(vals)
                        continue;
                    end
                    x0 = session_x(ord, layout) + brain_offsets(brain_idx);
                    h = plot_box_median_iqr(ax_plot, x0, vals, color, layout.boxWidth);
                    if ax_idx == 1 && ~isgraphics(legend_handles(brain_idx)) && isgraphics(h)
                        legend_handles(brain_idx) = h;
                        set(h, 'DisplayName', char(brain_name));
                    end
                end
            end

            ylim(ax_plot, panel_ylim(voxel_data, tissues(tissue_idx), contrasts(mpm_idx)));

            x_positions = arrayfun(@(o) session_x(o, layout), 0:max_pbs);
            x_right = session_x(max_pbs, layout) + 0.65;
            xlim(ax_plot, [0.35, x_right]);
            xticks(ax_plot, x_positions);
            set(ax_plot, 'TickLabelInterpreter', 'none');

            if mpm_idx == 3
                % Plain #1..#N ticks; multi-line last-PFA label via text()
                % (R2025b splits \n in XTickLabel; TeX makes print -dsvg rasterize).
                tick_labels = cell(1, numel(x_positions));
                tick_labels{1} = '';
                for k = 2:numel(x_positions)
                    tick_labels{k} = sprintf('#%d', k - 1);
                end
                xticklabels(ax_plot, tick_labels);
                xtickangle(ax_plot, 25);
            else
                xticklabels(ax_plot, {});
            end

            xline(ax_plot, layout.xDivider, 'Color', [0.3 0.3 0.3], 'LineWidth', 1.5, ...
                'Label', 'Last fixation to PBS wash-out', ...
                'LabelVerticalAlignment', 'bottom', ...
                'FontSize', round(fontSize * 0.6), 'FontWeight', 'bold');

            grid(ax_plot, 'on');
            box(ax_plot, 'off');
            set(ax_plot, 'FontSize', fontSize, 'FontWeight', 'bold');
        end
    end

    for mpm_idx = 1:3
        linkaxes(ax(3 * (mpm_idx - 1) + (1:3)), 'y');
    end

    % Bottom-row: multi-line last-PFA tick + one "PBS ex situ scans" group label.
    for tissue_idx = 1:3
        ax_plot = ax(6 + tissue_idx);
        yl = ylim(ax_plot);
        y_range = yl(2) - yl(1);
        ylim(ax_plot, [yl(1) - 0.22 * y_range, yl(2)]);
        yl = ylim(ax_plot);
        y_lab = yl(1) + 0.02 * (yl(2) - yl(1));

        text(ax_plot, session_x(0, layout), y_lab, ...
            sprintf('last formaldehyde\nex situ scan'), ...
            'Rotation', 25, 'HorizontalAlignment', 'right', ...
            'VerticalAlignment', 'top', ...
            'FontSize', fontSize, 'FontWeight', 'bold', ...
            'Interpreter', 'none', 'Clipping', 'off');

        if max_pbs >= 1
            pbs_center = (session_x(1, layout) + session_x(max_pbs, layout)) / 2;
            text(ax_plot, pbs_center, y_lab, 'PBS ex situ scans', ...
                'FontSize', fontSize, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', 'Interpreter', 'none');
        end
    end

    ylabel(ax(1), y_labels(1), 'FontSize', titleFontSize, 'FontWeight', 'bold');
    ylabel(ax(4), y_labels(2), 'FontSize', titleFontSize, 'FontWeight', 'bold');
    ylabel(ax(7), y_labels(3), 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(1), tissue_titles(1), 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(2), tissue_titles(2), 'FontSize', titleFontSize, 'FontWeight', 'bold');
    title(ax(3), tissue_titles(3), 'FontSize', titleFontSize, 'FontWeight', 'bold');

    valid = isgraphics(legend_handles);
    if any(valid)
        leg = legend(legend_handles(valid), string(brain_list(valid)));
        leg.NumColumns = min(4, nnz(valid));
        leg.Orientation = 'horizontal';
        leg.Layout.Tile = 'south';
        leg.FontSize = fontSize;
        leg.Box = 'off';
    end

    out_stem = fullfile(params.output_results, ...
        [datestr(today, 'yymmdd') '_LastPFA_PBS_voxel_boxplots']);
    set(fig_handle, 'Renderer', 'painters');
    print(fig_handle, [out_stem '.svg'], '-dsvg', '-painters');
    exportgraphics(fig_handle, [out_stem '.png'], 'Resolution', 300);
    fprintf('\nSaved:\n  %s.svg\n  %s.png\n', out_stem, out_stem);
    close(fig_handle);
end

function x = session_x(ord, layout)

    if ord <= 0
        x = layout.xLastPFA;
    else
        x = layout.pbsStart + (ord - 1) * layout.pbsStep;
    end
end

function vals = find_values(voxel_data, brain_name, tissue, contrast, ord)

    vals = [];
    for i = 1:numel(voxel_data)
        if voxel_data(i).brain == brain_name && ...
                voxel_data(i).tissue == tissue && ...
                voxel_data(i).contrast == contrast && ...
                voxel_data(i).session_ord == ord
            vals = voxel_data(i).values;
            return;
        end
    end
end

function h = plot_box_median_iqr(ax, x, values, color, box_width)
% Fast box from quantiles only (no boxchart over all voxels).
% Box = IQR, center line = median; light whiskers to 5th/95th percentiles.

    values = values(isfinite(values(:)));
    h = gobjects(1);
    if numel(values) < 20
        return;
    end

    q = quantile(values, [0.05, 0.25, 0.5, 0.75, 0.95]);
    half_w = box_width / 2;
    x_box = [x - half_w, x + half_w, x + half_w, x - half_w];
    y_box = [q(2), q(2), q(4), q(4)];

    h = patch(ax, x_box, y_box, color, ...
        'FaceAlpha', 0.45, 'EdgeColor', color * 0.55, 'LineWidth', 1.0);
    plot(ax, [x - half_w, x + half_w], [q(3), q(3)], '-', ...
        'Color', [0.1 0.1 0.1], 'LineWidth', 1.6);
    plot(ax, [x, x], [q(1), q(2)], '-', 'Color', color * 0.65, 'LineWidth', 1.0);
    plot(ax, [x, x], [q(4), q(5)], '-', 'Color', color * 0.65, 'LineWidth', 1.0);
    plot(ax, [x - half_w * 0.45, x + half_w * 0.45], [q(1), q(1)], '-', ...
        'Color', color * 0.65, 'LineWidth', 1.0);
    plot(ax, [x - half_w * 0.45, x + half_w * 0.45], [q(5), q(5)], '-', ...
        'Color', color * 0.65, 'LineWidth', 1.0);
end

function yl = panel_ylim(voxel_data, tissue, contrast)
% Percentiles per series (avoid concatenating millions of voxels).

    lo = inf;
    hi = -inf;
    for i = 1:numel(voxel_data)
        if voxel_data(i).tissue ~= tissue || voxel_data(i).contrast ~= contrast
            continue;
        end
        v = voxel_data(i).values;
        v = v(isfinite(v));
        if numel(v) < 20
            continue;
        end
        p = prctile(v, [0.5, 99.5]);
        lo = min(lo, p(1));
        hi = max(hi, p(2));
    end
    if ~isfinite(lo) || ~isfinite(hi) || lo >= hi
        yl = [0, 1];
        return;
    end
    pad = 0.05 * (hi - lo + eps);
    yl = [max(0, lo - pad), hi + pad];
end
