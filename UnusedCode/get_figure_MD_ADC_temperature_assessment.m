function fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir, varargin)
%GET_FIGURE_MD_ADC_TEMPERATURE_ASSESSMENT  Violin plots of MD across ADC measurements.
%
%   fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir)
%   fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir, 'SavePath', path)
%
%   Creates two figures:
%     fig_handles.md    - 3x1 MD violins per mask label (1 ventricles, 2 brain, 3 outside)
%     fig_handles.ratio - 1x1 voxelwise ratio violins (all labels > 0)
%
%   Ratio per voxel (reference = first available measurement):
%     ratio_percent = log(MD_f / MD_i) / log(MD_i) * 100
%   Voxels with MD_i <= 0 or MD_f <= 0 are excluded.
%
%   Default results_dir (if omitted or empty):
%     <project_root>/Brain6/260108_dicoms_for_temperature_assesment/200305/results

    if nargin < 1 || isempty(results_dir)
        paths = paths_config();
        results_dir = fullfile(paths.project_root, 'Brain6', ...
            '260108_dicoms_for_temperature_assesment', '200305', 'results');
    end

    p = inputParser;
    addParameter(p, 'SavePath', '', @(x) ischar(x) || isstring(x));
    addParameter(p, 'SavePathRatio', '', @(x) ischar(x) || isstring(x));
    parse(p, varargin{:});
    save_path = char(p.Results.SavePath);
    save_path_ratio = char(p.Results.SavePathRatio);

    mask_path = fullfile(results_dir, 'labels_to_study.nii.gz');
    if ~isfile(mask_path)
        error('get_figure_MD_ADC_temperature_assessment:MaskNotFound', ...
            'Mask not found: %s', mask_path);
    end

    label_mask = double(niftiread(niftiinfo(mask_path)));

    [adc_dirs, meas_nums] = list_adc_measurements(results_dir);
    [md_volumes, meas_nums] = load_md_volumes(adc_dirs, meas_nums, label_mask);

    labels = [1 2 3];
    label_names = {'Ventricles', 'Brain', 'Outside liquid'};
    x_limits = [0 77];
    x_tick_values = 0:7:77;
    y_limits_md = [0 3e-3];
    y_limits_ratio = [-10 10];
    violin_width = 1.8;

    fig_handles = struct();

    % ---- Figure 1: MD by label ----
    fig_handles.md = figure;
    set(fig_handles.md, get_default_figure_settings());
    set(fig_handles.md, 'Position', [200 200 900 900]);

    t = tiledlayout(3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

    for lab_idx = 1:numel(labels)
        this_label = labels(lab_idx);
        [all_vals, all_groups] = collect_md_values(md_volumes, meas_nums, label_mask, this_label);

        ax = nexttile(t);
        style_violin_axis(ax, all_vals, all_groups, meas_nums, x_limits, ...
            x_tick_values, y_limits_md, violin_width);
        ylabel(ax, 'MD');
        title(ax, sprintf('Label %d: %s', this_label, label_names{lab_idx}));

        if lab_idx == numel(labels)
            xlabel(ax, 'Measurement number');
        end
    end

    sgtitle(t, 'Mean diffusivity (MD) across ADC measurements');

    % ---- Figure 2: ratio vs first measurement (all labels > 0) ----
    md_ref = md_volumes{1};
    roi_mask = label_mask > 0;
    [ratio_vals, ratio_groups] = collect_md_ratio_values( ...
        md_volumes, meas_nums, md_ref, roi_mask);

    fig_handles.ratio = figure;
    set(fig_handles.ratio, get_default_figure_settings());
    set(fig_handles.ratio, 'Position', [250 250 900 500]);

    ax_ratio = axes(fig_handles.ratio);
    style_violin_axis(ax_ratio, ratio_vals, ratio_groups, meas_nums, x_limits, ...
        x_tick_values, y_limits_ratio, violin_width);
    ylabel(ax_ratio, 'Ratio [%]');
    xlabel(ax_ratio, 'Measurement number');
    title(ax_ratio, sprintf( ...
        'log(MD_f/MD_i)/log(MD_i) \\times 100%%  (MD_i = measurement %d, all mask labels)', ...
        meas_nums(1)));

    if isempty(save_path_ratio) && ~isempty(save_path)
        [save_folder, save_name, save_ext] = fileparts(save_path);
        save_path_ratio = fullfile(save_folder, [save_name '_ratio' save_ext]);
    end

    save_figure_if_requested(fig_handles.md, save_path);
    save_figure_if_requested(fig_handles.ratio, save_path_ratio);
end

function [adc_dirs, meas_nums] = list_adc_measurements(results_dir)
    adc_dirs = dir(fullfile(results_dir, '*_adc'));
    adc_dirs = adc_dirs([adc_dirs.isdir]);

    meas_nums = nan(numel(adc_dirs), 1);
    for i = 1:numel(adc_dirs)
        tok = regexp(adc_dirs(i).name, '^(\d+)_adc$', 'tokens', 'once');
        if ~isempty(tok)
            meas_nums(i) = str2double(tok{1});
        end
    end

    valid = ~isnan(meas_nums);
    adc_dirs = adc_dirs(valid);
    meas_nums = meas_nums(valid);
    [meas_nums, order] = sort(meas_nums);
    adc_dirs = adc_dirs(order);

    if isempty(adc_dirs)
        error('get_figure_MD_ADC_temperature_assessment:NoAdcFolders', ...
            'No *_adc folders found in %s', results_dir);
    end
end

function [md_volumes, meas_nums] = load_md_volumes(adc_dirs, meas_nums, label_mask)
    md_volumes = cell(numel(adc_dirs), 1);

    for i = 1:numel(adc_dirs)
        md_path = fullfile(adc_dirs(i).folder, adc_dirs(i).name, ...
            'dti_analysis__MD.nii.gz');
        if ~isfile(md_path)
            error('get_figure_MD_ADC_temperature_assessment:MissingMD', ...
                'MD file not found: %s', md_path);
        end

        md = double(niftiread(niftiinfo(md_path)));
        if ~isequal(size(md), size(label_mask))
            error('get_figure_MD_ADC_temperature_assessment:SizeMismatch', ...
                'MD size mismatch for %s (expected %s).', md_path, mat2str(size(label_mask)));
        end

        md_volumes{i} = md;
    end
end

function [all_vals, all_groups] = collect_md_values(md_volumes, meas_nums, label_mask, this_label)
    all_vals = [];
    all_groups = [];

    for i = 1:numel(md_volumes)
        vals = md_volumes{i}(label_mask == this_label);
        vals = vals(isfinite(vals) & vals > 0);

        all_vals = [all_vals; vals(:)]; %#ok<AGROW>
        all_groups = [all_groups; repmat(meas_nums(i), numel(vals), 1)]; %#ok<AGROW>
    end
end

function [all_vals, all_groups] = collect_md_ratio_values(md_volumes, meas_nums, md_ref, roi_mask)
    log_md_ref = log(md_ref);
    valid_ref = roi_mask & isfinite(md_ref) & md_ref > 0 & isfinite(log_md_ref) & log_md_ref ~= 0;

    all_vals = [];
    all_groups = [];

    for f = 1:numel(md_volumes)
        md_f = md_volumes{f};
        valid = valid_ref & isfinite(md_f) & md_f > 0;

        ratio_percent = log(md_f(valid) ./ md_ref(valid)) ./ log_md_ref(valid) * 100;
        ratio_percent = ratio_percent(isfinite(ratio_percent));

        all_vals = [all_vals; ratio_percent(:)]; %#ok<AGROW>
        all_groups = [all_groups; repmat(meas_nums(f), numel(ratio_percent), 1)]; %#ok<AGROW>
    end
end

function style_violin_axis(ax, all_vals, all_groups, meas_nums, x_limits, ...
    x_tick_values, y_limits, violin_width)

    if isempty(all_vals)
        text(ax, 0.5, 0.5, 'No valid voxels', 'Units', 'normalized', ...
            'HorizontalAlignment', 'center');
    else
        hold(ax, 'on');
        add_gap_shading(ax, meas_nums, y_limits);
        plot_md_violins(ax, all_vals, all_groups, meas_nums, violin_width);
        hold(ax, 'off');
    end

    xlim(ax, x_limits);
    ylim(ax, y_limits);
    xticks(ax, x_tick_values);
    xticklabels(ax, string(x_tick_values));
    grid(ax, 'on');
    box(ax, 'off');
end

function save_figure_if_requested(fig_handle, save_path)
    if isempty(save_path)
        return;
    end

    [save_folder, ~, ~] = fileparts(save_path);
    if ~isempty(save_folder) && ~exist(save_folder, 'dir')
        mkdir(save_folder);
    end
    print(fig_handle, save_path, '-dsvg');
    fprintf('Saved figure to %s\n', save_path);
end

function add_gap_shading(ax, meas_nums, y_limits)
    for gap_idx = 1:(numel(meas_nums) - 1)
        x1 = meas_nums(gap_idx) + 0.5;
        x2 = meas_nums(gap_idx + 1) - 0.5;

        if x2 <= x1
            continue;
        end

        patch(ax, [x1 x2 x2 x1], [y_limits(1) y_limits(1) y_limits(2) y_limits(2)], ...
            [0.8 0.8 0.8], 'EdgeColor', 'none', 'FaceAlpha', 0.15, ...
            'HandleVisibility', 'off');
    end
end

function plot_md_violins(ax, all_vals, all_groups, meas_nums, violin_width)
    violin_color = [0.2 0.45 0.75];

    for i = 1:numel(meas_nums)
        vals_i = all_vals(all_groups == meas_nums(i));
        vals_i = vals_i(isfinite(vals_i));

        if isempty(vals_i)
            continue;
        end

        if numel(vals_i) == 1 || numel(unique(vals_i)) == 1
            plot(ax, meas_nums(i), vals_i(1), 'ko', ...
                'MarkerFaceColor', 'k', 'MarkerSize', 4);
            continue;
        end

        [density, y_values] = ksdensity(vals_i);
        density = density ./ max(density) .* violin_width;

        patch(ax, [meas_nums(i) - density, fliplr(meas_nums(i) + density)], ...
            [y_values, fliplr(y_values)], violin_color, ...
            'EdgeColor', 'none', 'FaceAlpha', 0.45);

        plot(ax, [meas_nums(i) meas_nums(i)], prctile(vals_i, [25 75]), ...
            'k-', 'LineWidth', 2);
        plot(ax, meas_nums(i), median(vals_i), 'ko', ...
            'MarkerFaceColor', 'k', 'MarkerSize', 4);
    end
end
