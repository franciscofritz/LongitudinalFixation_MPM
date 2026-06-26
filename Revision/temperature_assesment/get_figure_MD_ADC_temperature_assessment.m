function fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir, varargin)
%GET_FIGURE_MD_ADC_TEMPERATURE_ASSESSMENT  Violin plots of MD across ADC measurements.
%
%   fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir)
%   fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir, 'SavePath', path)
%
%   Creates three figures:
%     fig_handles.md    - 3x1 MD violins per mask label (1 ventricles, 2 brain, 3 outside)
%     fig_handles.ratio - 1x1 voxelwise ratio violins (all labels > 0)
%     fig_handles.proxy - 3-panel SVG-ready temperature proxy summary
%
%   Ratio per voxel (reference = first available measurement):
%     ratio_percent = log(MD_f / MD_i) / log(MD_i) * 100
%   Voxels with MD_i <= 0 or MD_f <= 0 are excluded.
%
%   Default results_dir (if omitted or empty):
%     <project_root>/Brain6/260108_dicoms_for_temperature_assesment/200305/results

    if nargin < 1 || isempty(results_dir)
        local_root = fileparts(mfilename('fullpath'));
        results_dir = fullfile(local_root, 'Brain6', '200305', 'results');
        if ~isfolder(results_dir)
            paths = paths_config();
            results_dir = fullfile(paths.project_root, 'Brain6', ...
                '260108_dicoms_for_temperature_assesment', '200305', 'results');
        end
    end

    p = inputParser;
    addParameter(p, 'SavePath', '', @(x) ischar(x) || isstring(x));
    addParameter(p, 'SavePathRatio', '', @(x) ischar(x) || isstring(x));
    addParameter(p, 'SavePathProxy', '', @(x) ischar(x) || isstring(x));
    parse(p, varargin{:});
    save_path = char(p.Results.SavePath);
    save_path_ratio = char(p.Results.SavePathRatio);
    save_path_proxy = char(p.Results.SavePathProxy);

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
    first_mpm_measurement = 22;
    last_mpm_measurement = 52;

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

    % ---- Figure 3: compact supplementary temperature proxy summary ----
    ref_idx_session = 1;
    ref_idx_mpm = find(meas_nums < first_mpm_measurement, 1, 'last');
    if isempty(ref_idx_mpm)
        ref_idx_mpm = ref_idx_session;
    end

    [ratio_vals_session, ratio_groups_session] = collect_md_ratio_values( ...
        md_volumes, meas_nums, md_volumes{ref_idx_session}, roi_mask);
    last_adc_after_mpm_idx = find(meas_nums > last_mpm_measurement, 1, 'first');
    if isempty(last_adc_after_mpm_idx)
        last_adc_after_mpm_idx = numel(meas_nums);
    end
    [step_vals_session, step_groups_session] = collect_stepwise_md_ratio_values( ...
        md_volumes, meas_nums, roi_mask, ref_idx_session);

    fig_handles.proxy = figure;
    set(fig_handles.proxy, get_default_figure_settings());
    set(fig_handles.proxy, 'Position', [150 150 1050 650]);

    t_proxy = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

    ax_timeline = nexttile(t_proxy);
    plot_acquisition_timeline(ax_timeline, meas_nums, meas_nums(ref_idx_session), ...
        meas_nums(ref_idx_mpm), first_mpm_measurement);

    ax_session = nexttile(t_proxy);
    style_violin_axis(ax_session, ratio_vals_session, ratio_groups_session, ...
        meas_nums, x_limits, x_tick_values, y_limits_ratio, violin_width);
    ylabel(ax_session, 'ADC proxy change (%)');
    title(ax_session, sprintf('Reference: first ADC measurement (%d)', meas_nums(ref_idx_session)));
    add_cumulative_summary_text(ax_session, ratio_vals_session, ratio_groups_session, ...
        [meas_nums(ref_idx_mpm), meas_nums(last_adc_after_mpm_idx)], {'pre-MPM', 'post-MPM'});
    add_stepwise_between_violin_text(ax_session, step_vals_session, step_groups_session, ...
        meas_nums, meas_nums(last_adc_after_mpm_idx), y_limits_ratio);
    xlabel(ax_session, 'Measurement number');

    sgtitle(t_proxy, 'ADC-derived temperature proxy during the MPM acquisition session');

    if isempty(save_path_ratio) && ~isempty(save_path)
        [save_folder, save_name, save_ext] = fileparts(save_path);
        save_path_ratio = fullfile(save_folder, [save_name '_ratio' save_ext]);
    end
    if isempty(save_path_proxy)
        save_path_proxy = fullfile(fileparts(mfilename('fullpath')), ...
            'temperature_assessment_adc_proxy.svg');
    end

    save_figure_if_requested(fig_handles.md, save_path);
    save_figure_if_requested(fig_handles.ratio, save_path_ratio);
    save_figure_if_requested(fig_handles.proxy, save_path_proxy);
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

function [all_vals, all_groups] = collect_stepwise_md_ratio_values(md_volumes, meas_nums, roi_mask, start_idx)
    all_vals = [];
    all_groups = [];

    for f = (start_idx + 1):numel(md_volumes)
        md_prev = md_volumes{f - 1};
        md_f = md_volumes{f};
        log_md_prev = log(md_prev);
        valid = roi_mask & isfinite(md_prev) & md_prev > 0 & ...
            isfinite(md_f) & md_f > 0 & isfinite(log_md_prev) & log_md_prev ~= 0;

        ratio_percent = log(md_f(valid) ./ md_prev(valid)) ./ log_md_prev(valid) * 100;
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

function plot_acquisition_timeline(ax, meas_nums, session_ref, mpm_ref, first_mpm_measurement)
    cla(ax);
    hold(ax, 'on');

    x_limits = [0 77];
    ylim(ax, [0 1]);
    xlim(ax, x_limits);

    % Approximate sequence epochs from the scanner order: MPM magnitude/phase
    % pairs are shown as one acquisition block.
    add_timeline_block(ax, [22 27], [0.40 0.76], [0.00 0.45 0.70], 'MPM set 1');
    add_timeline_block(ax, [33 38], [0.40 0.76], [0.00 0.45 0.70], 'MPM set 2');
    add_timeline_block(ax, [41 52], [0.40 0.76], [0.00 0.45 0.70], 'MPM set 3');
    add_timeline_block(ax, [30 32], [0.18 0.34], [0.55 0.55 0.55], 'B1/B0');
    add_timeline_block(ax, [55 62], [0.18 0.34], [0.55 0.55 0.55], 'b0');

    pause_measurements = [7 13 19 65 77];
    for i = 1:numel(pause_measurements)
        add_timeline_block(ax, pause_measurements(i) + [-0.4 0.4], ...
            [0.80 0.96], [0.90 0.62 0.00], 'pause');
    end

    for i = 1:numel(meas_nums)
        line(ax, [meas_nums(i) meas_nums(i)], [0.03 0.16], ...
            'Color', [0.20 0.45 0.75], 'LineWidth', 1.5);
    end

    line(ax, [session_ref session_ref], [0 1], ...
        'Color', [0 0 0], 'LineStyle', '--', 'LineWidth', 1.2);
    text(ax, session_ref + 0.8, 0.08, 'R0', 'FontWeight', 'bold');

    line(ax, [mpm_ref mpm_ref], [0 1], ...
        'Color', [0.55 0 0.55], 'LineStyle', '--', 'LineWidth', 1.2);
    text(ax, mpm_ref + 0.8, 0.18, 'R_{MPM}', 'FontWeight', 'bold', ...
        'Color', [0.55 0 0.55]);

    line(ax, [first_mpm_measurement first_mpm_measurement], [0.36 0.80], ...
        'Color', [0 0.30 0.45], 'LineStyle', ':', 'LineWidth', 1.2);
    text(ax, first_mpm_measurement + 0.8, 0.72, 'first MPM', ...
        'Color', [0 0.30 0.45]);

    yticks(ax, []);
    xticks(ax, 0:7:77);
    xticklabels(ax, string(0:7:77));
    title(ax, 'Acquisition timeline and ADC proxy reference points');
    xlabel(ax, 'Measurement number');
    box(ax, 'off');
    hold(ax, 'off');
end

function add_timeline_block(ax, x_range, y_range, color_rgb, label_text)
    patch(ax, [x_range(1) x_range(2) x_range(2) x_range(1)], ...
        [y_range(1) y_range(1) y_range(2) y_range(2)], color_rgb, ...
        'EdgeColor', color_rgb, 'FaceAlpha', 0.20, 'LineWidth', 0.8);
    text(ax, mean(x_range), mean(y_range), label_text, ...
        'HorizontalAlignment', 'center', 'FontSize', 8, 'Color', color_rgb);
end

function add_cumulative_summary_text(ax, all_vals, all_groups, target_measurements, target_labels)
    summary_lines = cell(numel(target_measurements), 1);
    for i = 1:numel(target_measurements)
        vals = all_vals(all_groups == target_measurements(i));
        vals = vals(isfinite(vals));

        if isempty(vals)
            summary_lines{i} = sprintf('%s ADC %d: n/a', target_labels{i}, target_measurements(i));
            continue;
        end

        q = prctile(vals, [25 50 75]);
        summary_lines{i} = sprintf('%s ADC %d: median %.2f%%, IQR [%.2f, %.2f]%%', ...
            target_labels{i}, target_measurements(i), q(2), q(1), q(3));
    end

    summary_text = strjoin(summary_lines, newline);
    text(ax, 0.98, 0.92, summary_text, 'Units', 'normalized', ...
        'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', ...
        'BackgroundColor', [1 1 1], 'EdgeColor', [0.75 0.75 0.75], ...
        'Margin', 4, 'FontSize', 9);
end

function add_stepwise_between_violin_text(ax, step_vals, step_groups, meas_nums, max_measurement, y_limits)
    y_positions = [y_limits(2) - 0.10 * diff(y_limits), y_limits(2) - 0.22 * diff(y_limits)];

    for i = 2:numel(meas_nums)
        if meas_nums(i) > max_measurement
            break;
        end

        vals = step_vals(step_groups == meas_nums(i));
        vals = vals(isfinite(vals));
        if isempty(vals)
            continue;
        end

        median_step = median(vals);
        x_mid = mean(meas_nums([i - 1, i]));
        y_pos = y_positions(1 + mod(i, 2));

        text(ax, x_mid, y_pos, sprintf('%d->%d\n%+.2f%%', ...
            meas_nums(i - 1), meas_nums(i), median_step), ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
            'FontSize', 8, 'Color', [0.15 0.15 0.15], ...
            'BackgroundColor', [1 1 1], 'EdgeColor', [0.75 0.75 0.75], ...
            'Margin', 2);
    end

    text(ax, 0.02, 0.06, 'Labels between violins show median consecutive ADC proxy change.', ...
        'Units', 'normalized', 'HorizontalAlignment', 'left', ...
        'VerticalAlignment', 'bottom', 'FontSize', 8, 'Color', [0.25 0.25 0.25]);
end

function add_stepwise_summary_text(ax, all_vals, all_groups, meas_nums)
    medians = nan(size(meas_nums));
    q25 = nan(size(meas_nums));
    q75 = nan(size(meas_nums));

    for i = 1:numel(meas_nums)
        vals = all_vals(all_groups == meas_nums(i));
        vals = vals(isfinite(vals));
        if isempty(vals)
            continue;
        end

        q = prctile(vals, [25 50 75]);
        q25(i) = q(1);
        medians(i) = q(2);
        q75(i) = q(3);
    end

    valid = isfinite(medians);
    if ~any(valid)
        return;
    end

    valid_idx = find(valid);
    [~, local_idx] = max(abs(medians(valid_idx)));
    idx = valid_idx(local_idx);
    prev_idx = find(meas_nums < meas_nums(idx), 1, 'last');
    if isempty(prev_idx)
        return;
    end

    summary_text = sprintf('Largest step median: %d->%d = %.2f%%\nIQR [%.2f, %.2f]%%', ...
        meas_nums(prev_idx), meas_nums(idx), medians(idx), q25(idx), q75(idx));
    text(ax, 0.98, 0.92, summary_text, 'Units', 'normalized', ...
        'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', ...
        'BackgroundColor', [1 1 1], 'EdgeColor', [0.75 0.75 0.75], ...
        'Margin', 4, 'FontSize', 9);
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
