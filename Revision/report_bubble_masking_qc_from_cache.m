function out = report_bubble_masking_qc_from_cache(data_root, varargin)
%REPORT_BUBBLE_MASKING_QC_FROM_CACHE  Retrospective bubble-masking QC (Figure S11).
%
%   OUT = report_bubble_masking_qc_from_cache(DATA_ROOT)
%   OUT = report_bubble_masking_qc_from_cache(DATA_ROOT, Name, Value, ...)
%
%   Loads cached Step-6 bubble masks and reference tissue_classes TPMs
%   (common anLR space). No ANTs/SPM calls; assumes preprocessing outputs exist.
%
%   Minimal on-disk inputs per brain:
%     - brain_config.mat
%     - *_TissueReg/{ref_tp}/tissue_classes/ (+ ref anLR MPM in ref_tp folder)
%     - tmp_preprocessing_folder/*BubbleMasking/*_BrainBubbleMasked_anLR.mat
%   Per-timepoint TissueReg subfolders and R2* maps are NOT required (cache-only).
%
%   Name-value options:
%     BrainList      - cell of brain folder names (default: Brain1,2,3,5,6)
%     OutputDir      - figure/table output folder (default: <data_root>/Revision/bubble_masking_qc)
%     TpmThreshold   - TPM sum threshold for brain mask (default: 0.8)
%     SaveFigure     - logical (default: true)
%     FigureBasename - default 'bubble_masking_qc_S11'
%     VerifyR2sGrid  - optional per-timepoint R2* grid check (default: false)
%
%   Writes bubble_masking_qc_S11.svg/.png, summary .mat/.csv, and
%   bubble_masking_qc_S11_tissue_mask_comparison.csv under OutputDir.

    if nargin < 1 || isempty(data_root)
        data_root = default_repo_root();
    end

    repo_root = default_repo_root();
    addpath(genpath(fullfile(repo_root, 'Code')));

    data_root = get_absolute_path(data_root);

    opts = parse_qc_options(varargin{:});

    scan_rows = {};
    skipped_brains = {};

    for brain_idx = 1:numel(opts.BrainList)
        brain_name = opts.BrainList{brain_idx};
        brain_path = fullfile(data_root, brain_name);
        fprintf('\n=== Bubble QC: %s ===\n', brain_name);

        if ~exist(brain_path, 'dir')
            warning('report_bubble_masking_qc_from_cache:MissingBrain', ...
                'Brain folder not found: %s', brain_path);
            skipped_brains{end + 1} = brain_name; %#ok<AGROW>
            continue;
        end

        try
            brain_rows = collect_bubble_qc_for_brain(brain_path, brain_name, opts);
            scan_rows = [scan_rows; brain_rows]; %#ok<AGROW>
        catch ME
            warning('report_bubble_masking_qc_from_cache:BrainFailed', ...
                '%s skipped: %s', brain_name, ME.message);
            skipped_brains{end + 1} = brain_name; %#ok<AGROW>
        end
    end

    if isempty(scan_rows)
        error('report_bubble_masking_qc_from_cache:NoData', ...
            'No ex situ bubble QC rows were computed. Check bubble caches and TissueReg folders.');
    end

    scan_table = cell2table(scan_rows, 'VariableNames', { ...
        'Brain_Name', 'FolderName', 'Fixative', 'Medium', 'Time_days', ...
        'PctExcluded', 'PctExcluded_3Tissue', 'N_PreMask', 'N_PostMask', 'BubbleMatPath'});

    specimen_table = summarize_bubble_qc_by_specimen(scan_table, 'PctExcluded');
    specimen_table_3tissue = summarize_bubble_qc_by_specimen(scan_table, 'PctExcluded_3Tissue');
    tissue_mask_comparison_table = build_tissue_mask_comparison_table( ...
        specimen_table, specimen_table_3tissue);

    out = struct();
    out.data_root = data_root;
    out.tpm_threshold = opts.TpmThreshold;
    out.scan_table = scan_table;
    out.specimen_table = specimen_table;
    out.specimen_table_3tissue = specimen_table_3tissue;
    out.tissue_mask_comparison_table = tissue_mask_comparison_table;
    out.skipped_brains = skipped_brains;
    out.mask_definition = 'sum(dGM,cGM,WM,fluid TPM) > threshold';
    out.mask_definition_3tissue = 'sum(dGM,cGM,WM TPM) > threshold';

    mat_path = fullfile(opts.OutputDir, [opts.FigureBasename '_summary.mat']);
    csv_path = fullfile(opts.OutputDir, [opts.FigureBasename '_summary.csv']);
    comparison_csv_path = fullfile(opts.OutputDir, ...
        [opts.FigureBasename '_tissue_mask_comparison.csv']);
    save(mat_path, 'out');
    writetable(scan_table, csv_path);
    writetable(tissue_mask_comparison_table, comparison_csv_path);

    fprintf('\nSaved summary: %s\n', mat_path);
    fprintf('Saved scan table: %s\n', csv_path);
    fprintf('Saved tissue-mask comparison: %s\n', comparison_csv_path);
    disp(specimen_table);
    disp(tissue_mask_comparison_table);

    if opts.SaveFigure
        fig = plot_bubble_masking_qc_figure(scan_table, opts);
        svg_path = fullfile(opts.OutputDir, [opts.FigureBasename '.svg']);
        png_path = fullfile(opts.OutputDir, [opts.FigureBasename '.png']);
        print(fig, svg_path, '-dsvg');
        exportgraphics(fig, png_path, 'Resolution', 300);
        out.figure_svg = svg_path;
        out.figure_png = png_path;
        fprintf('Saved figure: %s\n', svg_path);
    end
end

function opts = parse_qc_options(varargin)
    repo_root = default_repo_root();
    p = inputParser;
    p.addParameter('BrainList', {'Brain1', 'Brain2', 'Brain3', 'Brain5', 'Brain6'}, ...
        @(c) iscell(c) && all(cellfun(@ischar, c) | cellfun(@isstring, c)));
    p.addParameter('OutputDir', fullfile(repo_root, 'Revision', 'bubble_masking_qc'), @ischar);
    p.addParameter('TpmThreshold', 0.8, @(x) isnumeric(x) && isscalar(x) && x > 0 && x < 1);
    p.addParameter('SaveFigure', true, @islogical);
    p.addParameter('FigureBasename', 'bubble_masking_qc_S11', @ischar);
    p.addParameter('VerifyR2sGrid', false, @islogical);
    p.parse(varargin{:});
    opts = p.Results;
    opts.BrainList = cellstr(opts.BrainList);
    opts.OutputDir = get_absolute_path(opts.OutputDir);
    if ~exist(opts.OutputDir, 'dir')
        mkdir(opts.OutputDir);
    end
end

function repo_root = default_repo_root()
    this_file = mfilename('fullpath');
    repo_root = fileparts(fileparts(this_file));
end

function scan_rows = collect_bubble_qc_for_brain(brain_path, brain_name, opts)
    brain_config = load_brain_config(brain_path);
    [tissue_reg_folder, tissue_reg_date] = get_latest_tissue_reg_folder(brain_path);
    if isempty(tissue_reg_folder)
        error('No *_TissueReg folder under %s.', brain_path);
    end
    tissue_reg_path = fullfile(brain_path, tissue_reg_folder);

    bubble_mat_path = resolve_bubble_mask_mat_path(brain_path, tissue_reg_date);
    bubble_data = load(bubble_mat_path, 'BrainMask_anLR_lBubbleRemoved');
    bubble_masks = bubble_data.BrainMask_anLR_lBubbleRemoved;

    ref_tp = resolve_tissue_reg_reference_timepoint(brain_config);
    tissue_classes_folder = fullfile(tissue_reg_path, ref_tp, 'tissue_classes');
    if ~has_shrinkage_tpm_classes(tissue_classes_folder)
        error('Missing reference tissue_classes: %s', tissue_classes_folder);
    end

    [tpm_stack, ~, ref_mpm] = load_TPMs_for_analysis(tissue_classes_folder);
    pre_mask = build_pre_mask_from_tpm_stack(tpm_stack, opts.TpmThreshold, 1:4);
    pre_mask_3tissue = build_pre_mask_from_tpm_stack(tpm_stack, opts.TpmThreshold, 1:3);
    if ~isequal(size(pre_mask), size(bubble_masks, 1:3))
        error(['TPM brain mask size %s does not match bubble mask size %s. ', ...
            'Expected common anLR grid.'], mat2str(size(pre_mask)), ...
            mat2str(size(bubble_masks, 1:3)));
    end

    [timepoint_names, config_indices] = resolve_bubble_qc_timepoints( ...
        brain_config, size(bubble_masks, 4), tissue_reg_path);

    metadata = get_analysis_metadata_from_config(brain_config, config_indices);
    scan_rows = cell(0, 10);

    for tp_idx = 1:numel(timepoint_names)
        fixative_label = metadata.fixative{tp_idx};
        if is_insitu_fixative_label(fixative_label)
            continue;
        end

        if opts.VerifyR2sGrid
            verify_timepoint_grid_if_possible(tissue_reg_path, timepoint_names{tp_idx}, ...
                ref_mpm, bubble_masks(:, :, :, tp_idx));
        end

        bubble_slice = bubble_masks(:, :, :, tp_idx) > 0;
        [pct_excluded, n_pre, n_post] = compute_pct_excluded(pre_mask, bubble_slice);
        pct_excluded_3tissue = compute_pct_excluded(pre_mask_3tissue, bubble_slice);
        if n_pre == 0
            warning('report_bubble_masking_qc_from_cache:EmptyPreMask', ...
                '%s %s: pre-mask is empty.', brain_name, timepoint_names{tp_idx});
        end

        scan_rows(end + 1, :) = { ...
            brain_name, ...
            timepoint_names{tp_idx}, ...
            fixative_label, ...
            classify_medium(fixative_label), ...
            metadata.time_days(tp_idx), ...
            pct_excluded, ...
            pct_excluded_3tissue, ...
            n_pre, ...
            n_post, ...
            bubble_mat_path}; %#ok<AGROW>
    end

    if isempty(scan_rows)
        error('No ex situ scan sessions found for %s.', brain_name);
    end
end

function pre_mask = build_pre_mask_from_tpm_stack(tpm_stack, tpm_threshold, tissue_indices)
    if nargin < 3
        tissue_indices = 1:size(tpm_stack, 4);
    end
    tpm_sum = sum(tpm_stack(:, :, :, tissue_indices), 4);
    pre_mask = tpm_sum > tpm_threshold;
end

function [pct_excluded, n_pre, n_post] = compute_pct_excluded(pre_mask, bubble_slice)
    post_mask = pre_mask & bubble_slice;
    n_pre = nnz(pre_mask);
    n_post = nnz(post_mask);
    if n_pre == 0
        pct_excluded = NaN;
    else
        pct_excluded = 100 * (n_pre - n_post) / n_pre;
    end
end

function [timepoint_names, config_indices] = resolve_bubble_qc_timepoints( ...
        brain_config, bubble_n_vols, tissue_reg_path)
%RESOLVE_BUBBLE_QC_TIMEPOINTS  Map bubble-mask volumes to brain_config timepoints.
%
%   Uses brain_config.folder_names (pipeline order) so per-timepoint TissueReg
%   subfolders do not need to be present on disk. Falls back to TissueReg
%   directory listing only when config count mismatches bubble volume count.

    config_folder_names = cellstr(brain_config.folder_names(:));
    config_indices = (1:numel(config_folder_names))';
    timepoint_names = config_folder_names;

    if numel(timepoint_names) == bubble_n_vols
        return;
    end

    [tp_from_disk, idx_from_disk, ~] = resolve_tissue_reg_timepoints_for_analysis( ...
        tissue_reg_path, config_folder_names);
    if numel(tp_from_disk) == bubble_n_vols
        warning('report_bubble_masking_qc_from_cache:UsingTissueRegFolderList', ...
            ['brain_config lists %d timepoints but bubble cache has %d volumes; ', ...
             'using %d TissueReg subfolder(s) on disk for indexing.'], ...
            numel(timepoint_names), bubble_n_vols, numel(tp_from_disk));
        timepoint_names = tp_from_disk;
        config_indices = idx_from_disk;
        return;
    end

    error(['Bubble mask has %d volumes but brain_config.folder_names has %d ', ...
        'entries (%d TissueReg subfolder(s) on disk). Check bubble cache vs config.'], ...
        bubble_n_vols, numel(timepoint_names), numel(tp_from_disk));
end

function verify_timepoint_grid_if_possible(tissue_reg_path, timepoint_name, ref_mpm, bubble_slice)
    tp_dir = fullfile(tissue_reg_path, timepoint_name);
    if ~exist(tp_dir, 'dir')
        return;
    end

    r2s_path = try_resolve_anlr_r2s_for_bubble_mask(tp_dir);
    if isempty(r2s_path)
        return;
    end

    ref_size = niftiinfo(ref_mpm).ImageSize(1:3);
    r2s_size = niftiinfo(r2s_path).ImageSize(1:3);
    bubble_size = size(bubble_slice, 1:3);
    if ~isequal(ref_size, bubble_size) || ~isequal(r2s_size, bubble_size)
        warning('report_bubble_masking_qc_from_cache:GridSizeMismatch', ...
            'Grid size mismatch for %s (TPM/bubble/R2*).', timepoint_name);
    end
end

function r2s_path = try_resolve_anlr_r2s_for_bubble_mask(folder_path)
    r2s_path = '';
    if ~exist(folder_path, 'dir')
        return;
    end

    try
        r2s_path = resolve_anlr_r2s_for_bubble_mask(folder_path);
    catch
        return;
    end
end

function medium = classify_medium(fixative_label)
    fixative_label = char(fixative_label);
    if contains(fixative_label, 'PBS', 'IgnoreCase', true)
        medium = 'PBS';
    elseif contains(fixative_label, 'PFA', 'IgnoreCase', true)
        medium = 'PFA';
    else
        medium = 'Other';
    end
end

function tf = is_insitu_fixative_label(fixative_str)
    tf = contains(fixative_str, 'InSitu', 'IgnoreCase', true) || ...
         contains(fixative_str, 'In-Situ', 'IgnoreCase', true) || ...
         contains(fixative_str, 'In Situ', 'IgnoreCase', true);
end

function mat_path = resolve_bubble_mask_mat_path(brain_path, tissue_reg_date)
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
            latest_file = pick_latest_mat_by_filename_date(file_list);
            mat_path = fullfile(latest_file.folder, latest_file.name);
            return;
        end
    end

    file_list = collect_bubble_mask_mat_files(tmp_root);
    if isempty(file_list)
        file_list = collect_bubble_mask_mat_files(brain_path);
    end
    if isempty(file_list)
        error('No *_BrainBubbleMasked_anLR.mat under %s.', brain_path);
    end

    latest_file = pick_latest_mat_by_filename_date(file_list);
    mat_path = fullfile(latest_file.folder, latest_file.name);
end

function file_list = collect_bubble_mask_mat_files(search_root)
    file_list = [];
    if ~exist(search_root, 'dir')
        return;
    end
    bubble_dirs = dir(fullfile(search_root, '*BubbleMasking'));
    bubble_dirs = bubble_dirs([bubble_dirs.isdir]);
    for dir_idx = 1:numel(bubble_dirs)
        hits = dir(fullfile(bubble_dirs(dir_idx).folder, bubble_dirs(dir_idx).name, ...
            '*_BrainBubbleMasked_anLR.mat'));
        file_list = [file_list; hits(:)]; %#ok<AGROW>
    end
end

function latest_file = pick_latest_mat_by_filename_date(file_list)
    dates = zeros(1, numel(file_list));
    for k = 1:numel(file_list)
        dates(k) = parse_yyymmdd_from_filename(file_list(k).name);
    end
    [~, idx] = max(dates);
    latest_file = file_list(idx);
end

function date_num = parse_yyymmdd_from_filename(filename)
    date_num = 0;
    if numel(filename) >= 6 && all(isstrprop(filename(1:6), 'digit'))
        date_num = str2double(filename(1:6));
    end
end

function specimen_table = summarize_bubble_qc_by_specimen(scan_table, value_field)
    if nargin < 2
        value_field = 'PctExcluded';
    end
    brain_names = unique(scan_table.Brain_Name, 'stable');
    rows = cell(numel(brain_names), 6);
    for i = 1:numel(brain_names)
        brain_name = brain_names{i};
        mask = strcmp(scan_table.Brain_Name, brain_name);
        vals = scan_table.(value_field)(mask);
        rows(i, :) = { ...
            brain_name, ...
            numel(vals), ...
            median(vals, 'omitnan'), ...
            prctile(vals, 25), ...
            prctile(vals, 75), ...
            sum(strcmp(scan_table.Medium(mask), 'PBS'))};
    end
    specimen_table = cell2table(rows, 'VariableNames', { ...
        'Brain_Name', 'N_ExSitu_Scans', 'Median_PctExcluded', ...
        'IQR25_PctExcluded', 'IQR75_PctExcluded', 'N_PBS_Scans'});
end

function comparison_table = build_tissue_mask_comparison_table( ...
        specimen_table_4tissue, specimen_table_3tissue)
    comparison_table = specimen_table_4tissue(:, {'Brain_Name', 'N_ExSitu_Scans', 'N_PBS_Scans'});
    comparison_table.Median_PctExcluded_4Tissue = specimen_table_4tissue.Median_PctExcluded;
    comparison_table.IQR25_PctExcluded_4Tissue = specimen_table_4tissue.IQR25_PctExcluded;
    comparison_table.IQR75_PctExcluded_4Tissue = specimen_table_4tissue.IQR75_PctExcluded;
    comparison_table.Median_PctExcluded_3Tissue = specimen_table_3tissue.Median_PctExcluded;
    comparison_table.IQR25_PctExcluded_3Tissue = specimen_table_3tissue.IQR25_PctExcluded;
    comparison_table.IQR75_PctExcluded_3Tissue = specimen_table_3tissue.IQR75_PctExcluded;
    comparison_table.Delta_Median_4minus3 = ...
        comparison_table.Median_PctExcluded_4Tissue - comparison_table.Median_PctExcluded_3Tissue;
end

function fig = plot_bubble_masking_qc_figure(scan_table, opts)
    medium_colors = struct('PFA', [0 114 178] / 255, 'PBS', [86 180 233] / 255, 'Other', [0.45 0.45 0.45]);

    brain_order = unique(scan_table.Brain_Name, 'stable');
    n_brains = numel(brain_order);
    x_positions = 1:n_brains;

    fig_settings = get_default_figure_settings();
    fig = figure('Color', 'w', 'Position', [120 120 980 520]);
    apply_figure_settings(fig, fig_settings);
    hold on;

    grey = [0.82 0.82 0.82];
    for i = 1:n_brains
        brain_name = brain_order{i};
        vals = scan_table.PctExcluded(strcmp(scan_table.Brain_Name, brain_name));
        vals = vals(isfinite(vals));
        if isempty(vals)
            continue;
        end
        q1 = prctile(vals, 25);
        q3 = prctile(vals, 75);
        med = median(vals);
        patch([i - 0.22, i + 0.22, i + 0.22, i - 0.22], ...
            [q1, q1, q3, q3], grey, 'EdgeColor', [0.35 0.35 0.35], ...
            'FaceAlpha', 0.55, 'LineWidth', 0.8);
        plot([i - 0.22, i + 0.22], [med med], 'k-', 'LineWidth', 1.4);
    end

    rng(42);
    for row_idx = 1:height(scan_table)
        brain_name = scan_table.Brain_Name{row_idx};
        x_base = find(strcmp(brain_order, brain_name), 1);
        medium = scan_table.Medium{row_idx};
        if isfield(medium_colors, medium)
            dot_color = medium_colors.(medium);
        else
            dot_color = medium_colors.Other;
        end
        jitter = (rand - 0.5) * 0.28;
        scatter(x_base + jitter, scan_table.PctExcluded(row_idx), 28, ...
            dot_color, 'filled', 'MarkerFaceAlpha', 0.85, ...
            'MarkerEdgeColor', [0.2 0.2 0.2], 'LineWidth', 0.3);
    end

    hold off;
    xlim([0.4, n_brains + 0.6]);
    xticks(x_positions);
    xticklabels(brain_order);
    xtickangle(0);
    ylabel('Brain-mask voxels excluded (%)', 'FontWeight', 'bold');
    xlabel('Specimen', 'FontWeight', 'bold');
    title(sprintf('Bubble masking QC (TPM sum > %.1f; ex situ scans)', opts.TpmThreshold));
    grid on;
    box off;
    ax = gca;
    set(ax, 'FontWeight', 'bold', 'GridAlpha', 0.2);

    hold on;
    h_pfa = scatter(nan, nan, 28, medium_colors.PFA, 'filled');
    h_pbs = scatter(nan, nan, 28, medium_colors.PBS, 'filled');
    legend([h_pfa, h_pbs], {'PFA ex situ scans', 'PBS ex situ scans'}, ...
        'Location', 'southoutside', 'Orientation', 'horizontal');
    hold off;
end

function apply_figure_settings(fig, figure_settings)
    fields = fieldnames(figure_settings);
    for i = 1:numel(fields)
        set(fig, fields{i}, figure_settings.(fields{i}));
    end
end

function r2s_path = resolve_anlr_r2s_for_bubble_mask(folder_path)
% Same search order as get_BubbleMasks.m (R2* maps in TissueReg timepoint folders).

    patterns = {
        'anLR*_ReEstimated_R2s_errorESTATICS*.nii'
        'anLR*_ReEstimated_R2s_errorESTATICS*.nii.gz'
        'optAntsLR*_ReEstimated_R2s_errorESTATICS*.nii'
        'optAntsLR*_ReEstimated_R2s_errorESTATICS*.nii.gz'
        'anLR*_ReEstimated_R2s*.nii'
        'anLR*_ReEstimated_R2s*.nii.gz'
        'optAntsLR*_ReEstimated_R2s*.nii'
        'optAntsLR*_ReEstimated_R2s*.nii.gz'
        'anLR_*R2s_OLS*.nii'
        'anLR_*R2s_OLS*.nii.gz'
        'optAntsLR_*R2s_OLS*.nii'
        'optAntsLR_*R2s_OLS*.nii.gz'
        'anLR_*R2s*.nii'
        'anLR_*R2s*.nii.gz'
        'optAntsLR_*R2s*.nii'
        'optAntsLR_*R2s*.nii.gz'};

    for pat_idx = 1:numel(patterns)
        files = dir(fullfile(folder_path, patterns{pat_idx}));
        files = files(~[files.isdir]);
        if isempty(files)
            continue;
        end
        candidate = fullfile(files(1).folder, files(1).name);
        if endsWith(candidate, '.gz')
            gunzip(candidate);
            candidate = erase(candidate, '.gz');
        end
        if exist(candidate, 'file')
            r2s_path = candidate;
            return;
        end
    end

    error('No bubble-detection R2* map in %s.', folder_path);
end
