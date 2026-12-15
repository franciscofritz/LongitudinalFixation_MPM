function out = report_bubble_masking_effect_from_cache(data_root, varargin)
%REPORT_BUBBLE_MASKING_EFFECT_FROM_CACHE  Bubble-effect figure (S12 / S12_lowest).
%
%   OUT = report_bubble_masking_effect_from_cache(DATA_ROOT)
%   OUT = report_bubble_masking_effect_from_cache(DATA_ROOT, Name, Value, ...)
%
%   For each specimen, selects an eligible ex-situ timepoint from the S11
%   summary (excluding get_dates_to_remove), then shows R2* with vs without
%   bubble removal and tissue-median % change for R1, R2*, MTsat, and N_A
%   (N_A = median(A_tissue)/median(A_CSF)).
%
%   Name-value options:
%     BrainList              - default Brain1,2,3,5,6
%     OutputDir              - default <repo>/Revision/bubble_masking_qc
%     ScanTablePath          - S11 scan CSV (default under OutputDir)
%     FallbackDataRoot       - if TissueReg/{tp} missing under DATA_ROOT, look here
%                              (default: this repo root)
%     SelectionMode          - 'highest' (default) or 'lowest' % excluded
%     SkipExactZeroPctBrains - when lowest: skip exact 0% (default {'Brain5'})
%     TpmThreshold           - default 0.8
%     BarYLim                - default [-2 2]
%     SliceViewByBrain       - struct map brain->SliceDim/MidOffset/ApplyRot90
%     SaveFigure             - default true
%     FigureBasename         - default depends on SelectionMode

    if nargin < 1 || isempty(data_root)
        data_root = default_repo_root();
    end

    repo_root = default_repo_root();
    addpath(genpath(fullfile(repo_root, 'Code')));

    data_root = get_absolute_path(data_root);
    opts = parse_effect_options(varargin{:});

    scan_table = load_s11_scan_table(opts.ScanTablePath);
    selected = select_eligible_timepoints( ...
        scan_table, opts.BrainList, opts.SelectionMode, opts.SkipExactZeroPctBrains, ...
        data_root, opts.FallbackDataRoot);

    brain_results = cell(height(selected), 1);
    for i = 1:height(selected)
        brain_name = char(selected.Brain_Name(i));
        folder_name = char(selected.FolderName(i));
        fprintf('\n=== Bubble effect (%s): %s / %s (%.2f%% excluded) ===\n', ...
            opts.SelectionMode, brain_name, folder_name, selected.PctExcluded(i));
        brain_results{i} = collect_bubble_effect_for_brain( ...
            data_root, brain_name, folder_name, selected.PctExcluded(i), opts);
    end

    effect_table = build_effect_table(brain_results);
    selected_table = selected;

    out = struct();
    out.data_root = data_root;
    out.tpm_threshold = opts.TpmThreshold;
    out.selection_mode = opts.SelectionMode;
    out.selected_timepoints = selected_table;
    out.effect_table = effect_table;
    out.brain_results = brain_results;
    out.formula = '(median_after_bubble_removal / median_before - 1) * 100';
    out.na_definition = 'median(A_tissue)/median(A_CSF) under the same with/without mask';

    mat_path = fullfile(opts.OutputDir, [opts.FigureBasename '_summary.mat']);
    csv_path = fullfile(opts.OutputDir, [opts.FigureBasename '_summary.csv']);
    selected_csv = fullfile(opts.OutputDir, [opts.FigureBasename '_selected_timepoints.csv']);
    save(mat_path, 'out');
    writetable(effect_table, csv_path);
    writetable(selected_table, selected_csv);

    fprintf('\nSaved summary: %s\n', mat_path);
    fprintf('Saved effect table: %s\n', csv_path);
    disp(selected_table);
    disp(effect_table);

    if opts.SaveFigure
        fig = plot_bubble_masking_effect_figure(brain_results, opts);
        svg_path = fullfile(opts.OutputDir, [opts.FigureBasename '.svg']);
        png_path = fullfile(opts.OutputDir, [opts.FigureBasename '.png']);
        print(fig, svg_path, '-dsvg');
        exportgraphics(fig, png_path, 'Resolution', 300);
        out.figure_svg = svg_path;
        out.figure_png = png_path;
        fprintf('Saved figure: %s\n', svg_path);
    end
end

function scan_table = load_s11_scan_table(scan_table_path)
%LOAD_S11_SCAN_TABLE  Read S11 CSV with FolderName kept as text (not numeric).
    import_opts = detectImportOptions(scan_table_path, 'TextType', 'string');
    text_vars = intersect(import_opts.VariableNames, ...
        {'Brain_Name', 'FolderName', 'Fixative', 'Medium', 'BubbleMatPath'}, 'stable');
    import_opts = setvartype(import_opts, text_vars, 'string');
    scan_table = readtable(scan_table_path, import_opts);
    scan_table.FolderName = string(scan_table.FolderName);
    scan_table.Brain_Name = string(scan_table.Brain_Name);
end

function opts = parse_effect_options(varargin)
    repo_root = default_repo_root();
    default_out = fullfile(repo_root, 'Revision', 'bubble_masking_qc');
    p = inputParser;
    p.addParameter('BrainList', {'Brain1', 'Brain2', 'Brain3', 'Brain5', 'Brain6'}, ...
        @(c) iscell(c) && all(cellfun(@ischar, c) | cellfun(@isstring, c)));
    p.addParameter('OutputDir', default_out, @ischar);
    p.addParameter('ScanTablePath', ...
        fullfile(default_out, 'bubble_masking_qc_S11_summary.csv'), @ischar);
    p.addParameter('FallbackDataRoot', repo_root, @ischar);
    p.addParameter('SelectionMode', 'highest', @(s) ischar(s) || isstring(s));
    p.addParameter('SkipExactZeroPctBrains', {'Brain5'}, ...
        @(c) iscell(c) && all(cellfun(@ischar, c) | cellfun(@isstring, c)));
    p.addParameter('TpmThreshold', 0.8, @(x) isnumeric(x) && isscalar(x) && x > 0 && x < 1);
    p.addParameter('BarYLim', [-2 2], @(x) isnumeric(x) && numel(x) == 2);
    p.addParameter('SliceViewByBrain', default_slice_view_by_brain(), @isstruct);
    p.addParameter('SaveFigure', true, @islogical);
    p.addParameter('FigureBasename', '', @(s) ischar(s) || isstring(s));
    p.parse(varargin{:});
    opts = p.Results;
    opts.BrainList = cellstr(opts.BrainList);
    opts.SkipExactZeroPctBrains = cellstr(opts.SkipExactZeroPctBrains);
    opts.SelectionMode = lower(char(opts.SelectionMode));
    if ~ismember(opts.SelectionMode, {'highest', 'lowest'})
        error('report_bubble_masking_effect_from_cache:BadSelectionMode', ...
            'SelectionMode must be ''highest'' or ''lowest'' (got %s).', opts.SelectionMode);
    end
    if strlength(string(opts.FigureBasename)) == 0
        if strcmp(opts.SelectionMode, 'lowest')
            opts.FigureBasename = 'bubble_masking_effect_S12_lowest';
        else
            opts.FigureBasename = 'bubble_masking_effect_S12';
        end
    else
        opts.FigureBasename = char(opts.FigureBasename);
    end
    opts.OutputDir = get_absolute_path(opts.OutputDir);
    opts.ScanTablePath = get_absolute_path(opts.ScanTablePath);
    opts.FallbackDataRoot = get_absolute_path(opts.FallbackDataRoot);
    opts.SliceViewByBrain = normalize_slice_view_by_brain(opts.SliceViewByBrain);
    if ~exist(opts.OutputDir, 'dir')
        mkdir(opts.OutputDir);
    end
    if ~exist(opts.ScanTablePath, 'file')
        error('report_bubble_masking_effect_from_cache:MissingScanTable', ...
            'S11 scan table not found: %s', opts.ScanTablePath);
    end
end

function slice_views = default_slice_view_by_brain()
%DEFAULT_SLICE_VIEW_BY_BRAIN  Locked illustrative slices (user-selected).
%   Brain1: map(:,round(end/2),:)
%   Brain2: map(:,round(end/2)+10,:)
%   Brain3: map(:,round(end/2)+20,:)
%   Brain5: rot90(map(:,:,round(end/2)-25))
%   Brain6: rot90(map(:,:,round(end/2)+15))
    slice_views = struct();
    slice_views.Brain1 = slice_view_spec(2, 0, false);
    slice_views.Brain2 = slice_view_spec(2, 10, false);
    slice_views.Brain3 = slice_view_spec(2, 20, false);
    slice_views.Brain5 = slice_view_spec(3, -25, true);
    slice_views.Brain6 = slice_view_spec(3, 15, true);
end

function spec = slice_view_spec(slice_dim, mid_offset, apply_rot90)
    spec = struct('SliceDim', slice_dim, 'MidOffset', mid_offset, ...
        'ApplyRot90', logical(apply_rot90));
end

function slice_views = normalize_slice_view_by_brain(slice_views)
    brain_names = fieldnames(slice_views);
    for i = 1:numel(brain_names)
        spec = slice_views.(brain_names{i});
        if ~isfield(spec, 'SliceDim') || ~isfield(spec, 'MidOffset') || ...
                ~isfield(spec, 'ApplyRot90')
            error('report_bubble_masking_effect_from_cache:BadSliceView', ...
                'SliceViewByBrain.%s needs SliceDim, MidOffset, ApplyRot90.', ...
                brain_names{i});
        end
        if ~ismember(spec.SliceDim, [1 2 3])
            error('report_bubble_masking_effect_from_cache:BadSliceDim', ...
                'SliceDim must be 1, 2, or 3 (got %d).', spec.SliceDim);
        end
        slice_views.(brain_names{i}) = slice_view_spec( ...
            spec.SliceDim, spec.MidOffset, spec.ApplyRot90);
    end
end

function repo_root = default_repo_root()
    this_file = mfilename('fullpath');
    repo_root = fileparts(fileparts(this_file));
end

function selected = select_eligible_timepoints( ...
        scan_table, brain_list, selection_mode, skip_exact_zero_brains, ...
        data_root, fallback_data_root)
    remove_lists = get_dates_to_remove(string(brain_list));
    skip_exact_zero_brains = string(skip_exact_zero_brains);
    rows = cell(0, 5);

    for b = 1:numel(brain_list)
        brain_name = brain_list{b};
        brain_mask = strcmp(string(scan_table.Brain_Name), brain_name);
        brain_rows = scan_table(brain_mask, :);
        if isempty(brain_rows)
            error('report_bubble_masking_effect_from_cache:NoScans', ...
                'No S11 rows for %s.', brain_name);
        end

        blocked = string(remove_lists{b});
        if ~isempty(blocked)
            keep = ~ismember(string(brain_rows.FolderName), blocked);
            brain_rows = brain_rows(keep, :);
        end
        if isempty(brain_rows)
            error('report_bubble_masking_effect_from_cache:AllBlocked', ...
                'All S11 timepoints for %s are in get_dates_to_remove.', brain_name);
        end

        [tissue_reg_folder, ~] = get_latest_tissue_reg_folder( ...
            fullfile(data_root, brain_name));
        if isempty(tissue_reg_folder)
            error('report_bubble_masking_effect_from_cache:NoTissueReg', ...
                'No *_TissueReg folder under %s.', fullfile(data_root, brain_name));
        end
        on_disk = false(height(brain_rows), 1);
        for r = 1:height(brain_rows)
            on_disk(r) = ~isempty(resolve_tissue_reg_tp_folder( ...
                data_root, fallback_data_root, brain_name, tissue_reg_folder, ...
                char(brain_rows.FolderName(r)), false));
        end
        brain_rows = brain_rows(on_disk, :);
        if isempty(brain_rows)
            error('report_bubble_masking_effect_from_cache:NoOnDiskTp', ...
                ['No eligible %s TissueReg timepoints found under %s or fallback %s.'], ...
                brain_name, data_root, fallback_data_root);
        end

        pct = double(brain_rows.PctExcluded);
        if strcmp(selection_mode, 'lowest') && ...
                any(skip_exact_zero_brains == string(brain_name))
            non_zero = pct ~= 0;
            if ~any(non_zero)
                error('report_bubble_masking_effect_from_cache:AllZeroPct', ...
                    'All eligible %s scans have exact 0%% excluded.', brain_name);
            end
            brain_rows = brain_rows(non_zero, :);
            pct = pct(non_zero);
        end

        if strcmp(selection_mode, 'highest')
            [~, idx] = max(pct);
        else
            [~, idx] = min(pct);
        end
        pick = brain_rows(idx, :);
        rows(end + 1, :) = { ...
            brain_name, ...
            char(pick.FolderName), ...
            char(pick.Medium), ...
            double(pick.Time_days), ...
            double(pick.PctExcluded)}; %#ok<AGROW>
    end

    selected = cell2table(rows, 'VariableNames', { ...
        'Brain_Name', 'FolderName', 'Medium', 'Time_days', 'PctExcluded'});
end

function tp_folder = resolve_tissue_reg_tp_folder( ...
        data_root, fallback_data_root, brain_name, tissue_reg_folder, folder_name, do_error)
%RESOLVE_TISSUE_REG_TP_FOLDER  Prefer DATA_ROOT, then FALLBACK_DATA_ROOT.
    if nargin < 6 || isempty(do_error)
        do_error = true;
    end
    candidates = { ...
        fullfile(data_root, brain_name, tissue_reg_folder, folder_name), ...
        fullfile(fallback_data_root, brain_name, tissue_reg_folder, folder_name)};
    % De-duplicate when data_root == fallback_data_root
    candidates = unique(candidates, 'stable');
    for i = 1:numel(candidates)
        if exist(candidates{i}, 'dir')
            tp_folder = candidates{i};
            return;
        end
    end
    tp_folder = '';
    if do_error
        error('report_bubble_masking_effect_from_cache:MissingTissueRegTp', ...
            'Missing TissueReg timepoint folder %s/%s under %s (and fallback %s).', ...
            tissue_reg_folder, folder_name, data_root, fallback_data_root);
    end
end

function result = collect_bubble_effect_for_brain( ...
        data_root, brain_name, folder_name, pct_excluded, opts)
    brain_path = fullfile(data_root, brain_name);
    brain_config = load_brain_config(brain_path);
    [tissue_reg_folder, tissue_reg_date] = get_latest_tissue_reg_folder(brain_path);
    if isempty(tissue_reg_folder)
        error('No *_TissueReg folder under %s.', brain_path);
    end
    tissue_reg_path = fullfile(brain_path, tissue_reg_folder);
    tp_folder = resolve_tissue_reg_tp_folder( ...
        data_root, opts.FallbackDataRoot, brain_name, tissue_reg_folder, folder_name, true);
    if ~strcmpi(tp_folder, fullfile(tissue_reg_path, folder_name))
        fprintf('  TissueReg TP fallback: %s\n', tp_folder);
    end

    bubble_mat_path = resolve_bubble_mask_mat_path(brain_path, tissue_reg_date);
    bubble_data = load(bubble_mat_path, 'BrainMask_anLR_lBubbleRemoved');
    bubble_masks = bubble_data.BrainMask_anLR_lBubbleRemoved;

    config_names = cellstr(brain_config.folder_names(:));
    tp_idx = find(strcmp(config_names, folder_name), 1);
    if isempty(tp_idx)
        error('Folder %s not in brain_config.folder_names for %s.', folder_name, brain_name);
    end
    if tp_idx > size(bubble_masks, 4)
        error('Bubble cache has %d volumes; config index for %s is %d.', ...
            size(bubble_masks, 4), folder_name, tp_idx);
    end
    bubble_keep = bubble_masks(:, :, :, tp_idx) > 0;

    ref_tp = resolve_tissue_reg_reference_timepoint(brain_config);
    tissue_classes_folder = fullfile(tissue_reg_path, ref_tp, 'tissue_classes');
    if ~has_shrinkage_tpm_classes(tissue_classes_folder)
        error('Missing reference tissue_classes: %s', tissue_classes_folder);
    end
    [tpm_stack, ~, ~] = load_TPMs_for_analysis(tissue_classes_folder);
    if ~isequal(size(tpm_stack, 1:3), size(bubble_keep))
        error('TPM size %s != bubble size %s for %s.', ...
            mat2str(size(tpm_stack, 1:3)), mat2str(size(bubble_keep)), brain_name);
    end

    [mtsat_vec, r1_vec, r2s_vec, a_vec] = load_anLR_MPMs_for_analysis(tp_folder);
    vol_size = size(bubble_keep);
    n_vox = prod(vol_size);
    if numel(r2s_vec) ~= n_vox
        error('MPM vector length (%d) != bubble voxels (%d) for %s/%s.', ...
            numel(r2s_vec), n_vox, brain_name, folder_name);
    end

    maps = struct();
    maps.R1 = reshape(r1_vec, vol_size);
    maps.R2s = reshape(r2s_vec, vol_size);
    maps.MTsat = reshape(mtsat_vec, vol_size);
    maps.A = reshape(a_vec, vol_size);

    tissue_names = {'dGM', 'cGM', 'WM', 'CSF'};
    tissue_masks_with = false([vol_size, 4]);
    tissue_masks_without = false([vol_size, 4]);
    for t = 1:4
        tissue_with = tpm_stack(:, :, :, t) > opts.TpmThreshold;
        tissue_masks_with(:, :, :, t) = tissue_with;
        tissue_masks_without(:, :, :, t) = tissue_with & bubble_keep;
    end

    brain_mask = any(tissue_masks_with(:, :, :, 1:4), 4);
    medians_before = compute_tissue_medians(maps, tissue_masks_with);
    medians_after = compute_tissue_medians(maps, tissue_masks_without);
    pct_change = compute_pct_change_including_na(medians_before, medians_after);

    slice_view = resolve_slice_view_for_brain(opts.SliceViewByBrain, brain_name);
    r2s_with = maps.R2s;
    r2s_with(~brain_mask) = NaN;
    r2s_without = maps.R2s;
    r2s_without(~(brain_mask & bubble_keep)) = NaN;
    [slice_with, slice_idx] = extract_display_slice(r2s_with, slice_view);
    [slice_without, ~] = extract_display_slice(r2s_without, slice_view);

    result = struct();
    result.Brain_Name = brain_name;
    result.FolderName = folder_name;
    result.PctExcluded = pct_excluded;
    result.BubbleMatPath = bubble_mat_path;
    result.TissueRegFolder = tp_folder;
    result.SliceDim = slice_view.SliceDim;
    result.SliceMidOffset = slice_view.MidOffset;
    result.SliceIndex = slice_idx;
    result.ApplyRot90 = slice_view.ApplyRot90;
    result.TissueNames = tissue_names(1:3);
    result.ParamNames = {'R1', 'R2*', 'MTsat', 'N_A'};
    result.MediansBefore = medians_before;
    result.MediansAfter = medians_after;
    result.PctChange = pct_change; % 3 tissues x 4 params
    result.R2sSliceWith = slice_with;
    result.R2sSliceWithout = slice_without;
end

function medians = compute_tissue_medians(maps, tissue_masks)
%COMPUTE_TISSUE_MEDIANS  Medians for R1, R2*, MTsat, A across 4 tissue classes.
    param_fields = {'R1', 'R2s', 'MTsat', 'A'};
    medians = NaN(4, 4); % tissue x param
    for t = 1:4
        mask = tissue_masks(:, :, :, t);
        for p = 1:4
            vals = maps.(param_fields{p})(mask);
            vals = vals(isfinite(vals));
            if isempty(vals)
                medians(t, p) = NaN;
            else
                medians(t, p) = median(vals);
            end
        end
    end
end

function pct_change = compute_pct_change_including_na(medians_before, medians_after)
% Rows: dGM,cGM,WM; cols: R1, R2*, MTsat, N_A
    pct_change = NaN(3, 4);
    for t = 1:3
        for p = 1:3
            pct_change(t, p) = relative_pct_change( ...
                medians_after(t, p), medians_before(t, p));
        end
        na_before = medians_before(t, 4) / medians_before(4, 4);
        na_after = medians_after(t, 4) / medians_after(4, 4);
        pct_change(t, 4) = relative_pct_change(na_after, na_before);
    end
end

function pct = relative_pct_change(after_val, before_val)
    if ~isfinite(after_val) || ~isfinite(before_val) || before_val == 0
        pct = NaN;
    else
        pct = (after_val / before_val - 1) * 100;
    end
end

function slice_view = resolve_slice_view_for_brain(slice_views, brain_name)
    if ~isfield(slice_views, brain_name)
        error('report_bubble_masking_effect_from_cache:MissingSliceView', ...
            'No SliceViewByBrain entry for %s.', brain_name);
    end
    slice_view = slice_views.(brain_name);
end

function [slice_img, slice_idx] = extract_display_slice(vol3d, slice_view)
    n_slices = size(vol3d, slice_view.SliceDim);
    slice_idx = round(n_slices / 2) + slice_view.MidOffset;
    slice_idx = max(1, min(n_slices, slice_idx));
    switch slice_view.SliceDim
        case 1
            slice_img = squeeze(vol3d(slice_idx, :, :));
        case 2
            slice_img = squeeze(vol3d(:, slice_idx, :));
        case 3
            slice_img = squeeze(vol3d(:, :, slice_idx));
        otherwise
            error('Unsupported SliceDim=%d.', slice_view.SliceDim);
    end
    if slice_view.ApplyRot90
        slice_img = rot90(slice_img);
    end
end

function effect_table = build_effect_table(brain_results)
    rows = cell(0, 11);
    for i = 1:numel(brain_results)
        r = brain_results{i};
        for t = 1:3
            for p = 1:4
                rows(end + 1, :) = { ...
                    r.Brain_Name, ...
                    r.FolderName, ...
                    r.PctExcluded, ...
                    r.TissueNames{t}, ...
                    r.ParamNames{p}, ...
                    r.PctChange(t, p), ...
                    r.SliceDim, ...
                    r.SliceMidOffset, ...
                    r.SliceIndex, ...
                    r.ApplyRot90, ...
                    r.TissueRegFolder}; %#ok<AGROW>
            end
        end
    end
    effect_table = cell2table(rows, 'VariableNames', { ...
        'Brain_Name', 'FolderName', 'PctExcluded', 'Tissue', 'Parameter', ...
        'PctChange_Median', 'SliceDim', 'SliceMidOffset', 'SliceIndex', ...
        'ApplyRot90', 'TissueRegFolder'});
end

function fig = plot_bubble_masking_effect_figure(brain_results, opts)
    n_brains = numel(brain_results);
    tissue_colors = brewermap(3, 'Dark2');
    param_labels = {'R_1', 'R_2*', 'MT_{sat}', 'N_A'};
    clim = shared_r2s_clim(brain_results);

    fig_settings = get_default_figure_settings();
    fig = figure('Color', 'w', 'Position', [80 60 1600 900]);
    set(fig, fig_settings);
    tl = tiledlayout(fig, 3, n_brains, 'TileSpacing', 'compact', 'Padding', 'compact');

    ax_images = gobjects(2, n_brains);
    for i = 1:n_brains
        r = brain_results{i};
        ax_images(1, i) = nexttile(tl, i);
        show_r2s_slice(ax_images(1, i), r.R2sSliceWith, clim);
        title(ax_images(1, i), sprintf('%s\n%s (%.1f%% excl.)', ...
            r.Brain_Name, r.FolderName, r.PctExcluded), ...
            'FontWeight', 'bold', 'FontSize', 10);
        if i == 1
            text(ax_images(1, i), -0.08, 0.5, 'R2* with bubbles', ...
                'Units', 'normalized', 'Rotation', 90, ...
                'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 10);
        end
    end

    for i = 1:n_brains
        r = brain_results{i};
        ax_images(2, i) = nexttile(tl, n_brains + i);
        show_r2s_slice(ax_images(2, i), r.R2sSliceWithout, clim);
        if i == 1
            text(ax_images(2, i), -0.08, 0.5, 'R2* bubbles removed', ...
                'Units', 'normalized', 'Rotation', 90, ...
                'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 10);
        end
    end

    cb = colorbar(ax_images(1, end));
    cb.Layout.Tile = 'east';
    ylabel(cb, 'R_2* (s^{-1})', 'FontWeight', 'bold');

    legend_handles = gobjects(1, 3);
    for i = 1:n_brains
        r = brain_results{i};
        axb = nexttile(tl, 2 * n_brains + i);
        legend_handles = plot_tissue_param_bars( ...
            axb, r.PctChange, tissue_colors, param_labels, opts.BarYLim);
        title(axb, r.Brain_Name, 'FontWeight', 'bold', 'FontSize', 10);
        if i == 1
            ylabel(axb, '%\Delta median', 'FontWeight', 'bold');
        end
    end
    lg = legend(legend_handles, {'dGM', 'cGM', 'WM'}, ...
        'Orientation', 'horizontal', 'Box', 'off');
    lg.Layout.Tile = 'south';

    if strcmp(opts.SelectionMode, 'lowest')
        fig_title = 'Bubble-masking effect on MPM tissue medians (lowest eligible ex-situ TP)';
    else
        fig_title = 'Bubble-masking effect on MPM tissue medians (worst eligible ex-situ TP)';
    end
    title(tl, fig_title, 'FontWeight', 'bold', 'FontSize', 12);
end

function clim = shared_r2s_clim(brain_results)
    all_r2s = [];
    for i = 1:numel(brain_results)
        vals_with = brain_results{i}.R2sSliceWith(:);
        vals_without = brain_results{i}.R2sSliceWithout(:);
        all_r2s = [all_r2s; vals_with(isfinite(vals_with)); vals_without(isfinite(vals_without))]; %#ok<AGROW>
    end
    if isempty(all_r2s)
        clim = [0 1];
        return;
    end
    clim = [prctile(all_r2s, 2), prctile(all_r2s, 98)];
    if clim(1) >= clim(2)
        clim = [min(all_r2s), max(all_r2s)];
    end
end

function show_r2s_slice(ax, slice_img, clim)
    imagesc(ax, slice_img);
    axis(ax, 'image');
    set(ax, 'XTick', [], 'YTick', []);
    colormap(ax, gray);
    caxis(ax, clim);
    set(ax, 'Box', 'on');
end

function legend_handles = plot_tissue_param_bars(ax, pct_change, tissue_colors, param_labels, ylims)
%PLOT_TISSUE_PARAM_BARS  Triplets (dGM/cGM/WM) per contrast, with gaps between contrasts.
    n_params = size(pct_change, 2);
    n_tissues = size(pct_change, 1);
    % Compact within-contrast cluster; leave empty space between contrasts.
    cluster_width = 0.55;
    bar_width = cluster_width / n_tissues;
    group_centers = 1:n_params;
    legend_handles = gobjects(1, n_tissues);
    hold(ax, 'on');
    for t = 1:n_tissues
        xs = zeros(1, n_params);
        ys = zeros(1, n_params);
        for p = 1:n_params
            xs(p) = group_centers(p) - cluster_width / 2 + (t - 0.5) * bar_width;
            ys(p) = pct_change(t, p);
        end
        legend_handles(t) = bar(ax, xs, ys, bar_width * 0.92, ...
            'FaceColor', tissue_colors(t, :), ...
            'EdgeColor', [0.2 0.2 0.2], ...
            'LineWidth', 0.5);
    end
    yline(ax, 0, 'k-', 'LineWidth', 1);
    hold(ax, 'off');
    xlim(ax, [0.4, n_params + 0.6]);
    ylim(ax, ylims);
    xticks(ax, group_centers);
    xticklabels(ax, param_labels);
    set(ax, 'FontWeight', 'bold', 'Box', 'off');
    grid(ax, 'on');
end

function mat_path = resolve_bubble_mask_mat_path(brain_path, tissue_reg_date)
% Local copy of S11 resolver (kept self-contained for Revision/).
    tmp_root = fullfile(brain_path, 'tmp_preprocessing_folder');
    preferred_dir = fullfile(tmp_root, [tissue_reg_date '_BubbleMasking']);
    preferred_mat = fullfile(preferred_dir, [tissue_reg_date '_BrainBubbleMasked_anLR.mat']);

    if exist(preferred_mat, 'file')
        mat_path = preferred_mat;
        return;
    end

    if exist(preferred_dir, 'dir')
        file_list = dir(fullfile(preferred_dir, '*_BrainBubbleMasked_anLR.mat'));
        if ~isempty(file_list)
            mat_path = path_of_latest_mat(file_list);
            return;
        end
    end

    file_list = [];
    bubble_dirs = dir(fullfile(tmp_root, '*BubbleMasking'));
    bubble_dirs = bubble_dirs([bubble_dirs.isdir]);
    for d = 1:numel(bubble_dirs)
        hits = dir(fullfile(bubble_dirs(d).folder, bubble_dirs(d).name, ...
            '*_BrainBubbleMasked_anLR.mat'));
        file_list = [file_list; hits(:)]; %#ok<AGROW>
    end
    if isempty(file_list)
        error('No *_BrainBubbleMasked_anLR.mat under %s.', brain_path);
    end
    mat_path = path_of_latest_mat(file_list);
end

function mat_path = path_of_latest_mat(file_list)
    dates = zeros(1, numel(file_list));
    for k = 1:numel(file_list)
        fn = file_list(k).name;
        if numel(fn) >= 6 && all(isstrprop(fn(1:6), 'digit'))
            dates(k) = str2double(fn(1:6));
        end
    end
    [~, idx] = max(dates);
    mat_path = fullfile(file_list(idx).folder, file_list(idx).name);
end