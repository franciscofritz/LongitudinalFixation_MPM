function create_temporal_video_mtsat_jacobian(brain_folder, pause_duration, output_path, clim_jac)
%CREATE_TEMPORAL_VIDEO_MTSAT_JACOBIAN Fixed first-PFA MTsat + JacDet over time.
%   2x4 layout (cor / sag on row 1; tra + west colorbar on row 2):
%     (1,1)(1,2)(2,1)  first-PFA LongReg RESAMP MTsat (fixed)
%     (1,3)(1,4)(2,3)  JacDet_CompositeDefToFirstExVivo (per TP)
%     (2,2)(2,4)       dedicated west colorbars for MTsat and JacDet
%
%   Anatomy matches Step 5.5 SPM shrinkage reference (cleaned*MTsat*RESAMP).
%   Jac maps come from YYMMDD_TissueShrinkage. Mid-slices only (round(dim/2));
%   no rot90. Skips Brain4, in situ, first PFA, and get_dates_to_remove.
%
%   INPUT:
%       brain_folder:    Path or name (e.g. 'Brain1'). Brain4 is skipped.
%       pause_duration:  Seconds per frame (default: 2)
%       output_path:     Output directory (default: Results/Videos under pwd)
%       clim_jac:        Optional [min max] for JacDet. If empty, defaults are
%                        Brain1/Brain2: [0.95 1.05]; Brain3/5/6: [0.8 1.2].
%
%   Example:
%       create_temporal_video_mtsat_jacobian('Brain1', 2, 'Results/Videos');
%       create_temporal_video_mtsat_jacobian('Brain3', 2, 'Results/Videos', [0.8 1.2]);

    if nargin < 1 || isempty(brain_folder)
        brain_folder = input('Enter brain folder name (e.g., Brain1): ', 's');
        if isempty(brain_folder)
            error('Brain folder is required');
        end
    end
    if nargin < 2 || isempty(pause_duration)
        pause_duration = 2;
    end
    if nargin < 3 || isempty(output_path)
        output_path = fullfile(pwd, 'Results', 'Videos');
    end
    if nargin < 4
        clim_jac = [];
    end

    if ~isfolder(brain_folder)
        candidate = fullfile(pwd, brain_folder);
        if isfolder(candidate)
            brain_folder = candidate;
        else
            error('Brain folder not found: %s', brain_folder);
        end
    end
    brain_folder = get_absolute_path(brain_folder);

    [~, brain_name] = fileparts(brain_folder);
    if should_skip_brain_for_mpm_video(brain_name)
        warning('create_temporal_video_mtsat_jacobian:SkipBrain', ...
            'Skipping %s: not supported for MPM / JacDet videos.', brain_name);
        return;
    end

    fprintf('\n===============================================================\n');
    fprintf('Creating MTsat + JacDet temporal video\n');
    fprintf('===============================================================\n');
    fprintf('Brain folder: %s\n', brain_folder);
    fprintf('Pause duration: %.2f s per frame\n', pause_duration);
    fprintf('===============================================================\n\n');

    [shrinkage_root, shrinkage_name, run_date] = ...
        resolve_spm_tissue_shrinkage_folder(brain_folder);
    if isempty(shrinkage_root)
        error('create_temporal_video_mtsat_jacobian:NoTissueShrinkage', ...
            'No *_TissueShrinkage folder under %s.', brain_folder);
    end
    fprintf('TissueShrinkage: %s\n', shrinkage_name);

    longreg_root = resolve_longreg_folder(brain_folder, run_date);
    fprintf('LongReg: %s\n', longreg_root);

    brain_config = load_brain_config(brain_folder);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    first_pfa = shrinkage_ctx.first_pfa_folder;
    fprintf('First PFA (Jac reference): %s\n', first_pfa);

    mtsat_path = resolve_spm_resamp_reference_mtsat(longreg_root, first_pfa);
    fprintf('Reference MTsat: %s\n', mtsat_path);

    mtsat_info = niftiinfo(mtsat_path);
    mtsat_vol = apply_nifti_scaling(mtsat_info);
    vol_size = size(mtsat_vol);
    fprintf('MTsat grid: %s\n', mat2str(vol_size));

    frame_folders = select_jacdet_timepoints( ...
        shrinkage_root, shrinkage_ctx, brain_name, first_pfa);
    fprintf('JacDet frames after filters: %d\n', numel(frame_folders));
    for i = 1:numel(frame_folders)
        fprintf('  %d. %s\n', i, frame_folders{i});
    end
    if isempty(frame_folders)
        error('create_temporal_video_mtsat_jacobian:NoFrames', ...
            'No JacDet timepoints remain after filters for %s.', brain_name);
    end

    assert_jac_grids_match_mtsat(shrinkage_root, frame_folders, mtsat_path);

    slice_numbers = [ ...
        round(vol_size(2) / 2), ...
        round(vol_size(1) / 2), ...
        round(vol_size(3) / 2)];
    view_names = {'Coronal', 'Sagittal', 'Transversal'};
    fprintf('Mid slices (cor/sag/tra): %s\n', mat2str(slice_numbers));

    tp_meta = build_timepoint_metadata(brain_config, frame_folders);
    last_pfa_days = resolve_last_eligible_pfa_days(brain_config, brain_name);

    clim_mtsat = [0.1, 2.5];
    clim_jac = resolve_jacdet_clim(clim_jac, brain_name);
    fprintf('JacDet clim: [%g, %g]\n', clim_jac(1), clim_jac(2));
    cmap_jac = blue_white_red_colormap(256);

    if ~exist(output_path, 'dir')
        mkdir(output_path);
    end
    video_filename = fullfile(output_path, sprintf( ...
        '%s_%s_MTsat_JacDet_video.avi', ...
        brain_name, datestr(now, 'yymmdd_HHMMSS')));
    v = VideoWriter(video_filename, 'Motion JPEG AVI');
    v.FrameRate = max(1 / pause_duration, 0.1);
    open(v);

    fig = figure('Position', [80, 80, 1600, 900], 'Color', 'white', 'Visible', 'on');
    set(fig, get_default_figure_settings());

    try
        for t_idx = 1:numel(frame_folders)
            tp_name = frame_folders{t_idx};
            fprintf('  Frame %d/%d: %s\n', t_idx, numel(frame_folders), tp_name);

            jac_path = resolve_jacdet_path(fullfile(shrinkage_root, tp_name));
            jac_info = niftiinfo(jac_path);
            jac_vol = apply_nifti_scaling(jac_info);
            if ~isequal(size(jac_vol), vol_size)
                error('create_temporal_video_mtsat_jacobian:SizeMismatch', ...
                    'JacDet size %s != MTsat size %s (%s).', ...
                    mat2str(size(jac_vol)), mat2str(vol_size), jac_path);
            end

            clf(fig);
            tl = tiledlayout(fig, 2, 4);
            tl.TileSpacing = 'compact';
            tl.Padding = 'compact';
            tl.OuterPosition = [0 0.06 1 0.88];

            % Row 1: MTsat cor/sag | JacDet cor/sag
            plot_volume_slice_panel(nexttile(tl, 1), mtsat_vol, slice_numbers(1), ...
                'coronal', vol_size, clim_mtsat, 'gray', ...
                sprintf('MT$_{sat}$ - %s', view_names{1}), true);
            plot_volume_slice_panel(nexttile(tl, 2), mtsat_vol, slice_numbers(2), ...
                'sagittal', vol_size, clim_mtsat, 'gray', ...
                sprintf('MT$_{sat}$ - %s', view_names{2}), true);
            plot_volume_slice_panel(nexttile(tl, 3), jac_vol, slice_numbers(1), ...
                'coronal', vol_size, clim_jac, cmap_jac, ...
                sprintf('JacDet - %s', view_names{1}), false);
            plot_volume_slice_panel(nexttile(tl, 4), jac_vol, slice_numbers(2), ...
                'sagittal', vol_size, clim_jac, cmap_jac, ...
                sprintf('JacDet - %s', view_names{2}), false);

            % Row 2: MTsat tra | MTsat cbar | JacDet tra | JacDet cbar
            plot_volume_slice_panel(nexttile(tl, 5), mtsat_vol, slice_numbers(3), ...
                'transversal', vol_size, clim_mtsat, 'gray', ...
                sprintf('MT$_{sat}$ - %s', view_names{3}), true);
            add_west_colorbar_tile(nexttile(tl, 6), clim_mtsat, 'gray', ...
                'MT$_{sat}$ [p.u.]', true);
            plot_volume_slice_panel(nexttile(tl, 7), jac_vol, slice_numbers(3), ...
                'transversal', vol_size, clim_jac, cmap_jac, ...
                sprintf('JacDet - %s', view_names{3}), false);
            add_west_colorbar_tile(nexttile(tl, 8), clim_jac, cmap_jac, ...
                'JacDet (rel. first PFA)', false);

            title_str = format_frame_title(tp_meta(t_idx), last_pfa_days, first_pfa);
            annotation(fig, 'textbox', [0.08, 0.96, 0.84, 0.035], ...
                'String', title_str, ...
                'FontSize', 14, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', ...
                'VerticalAlignment', 'middle', ...
                'EdgeColor', 'none', 'BackgroundColor', 'none', ...
                'Interpreter', 'none');

            drawnow;
            writeVideo(v, getframe(fig));
            pause(pause_duration);
        end

        close(v);
        fprintf('\nVideo saved: %s\n', video_filename);
        fprintf('===============================================================\n');
    catch ME
        close(v);
        if exist(video_filename, 'file')
            delete(video_filename);
        end
        rethrow(ME);
    end

    close(fig);
end

function clim_jac = resolve_jacdet_clim(clim_jac, brain_name)
%RESOLVE_JACDET_CLIM Use override if given; else brain-specific defaults.
    if ~isempty(clim_jac)
        clim_jac = double(clim_jac(:)).';
        if numel(clim_jac) ~= 2 || ~(clim_jac(1) < clim_jac(2))
            error('create_temporal_video_mtsat_jacobian:BadClimJac', ...
                'clim_jac must be [min max] with min < max.');
        end
        return;
    end

    brain_name = char(string(brain_name));
    switch upper(brain_name)
        case {'BRAIN1', 'BRAIN2'}
            clim_jac = [0.95, 1.05];
        case {'BRAIN3', 'BRAIN5', 'BRAIN6'}
            clim_jac = [0.8, 1.2];
        otherwise
            error('create_temporal_video_mtsat_jacobian:NoDefaultClim', ...
                'No default JacDet clim for "%s". Pass clim_jac explicitly.', ...
                brain_name);
    end
end

function longreg_root = resolve_longreg_folder(brain_folder, run_date)
    tmp_dir = fullfile(brain_folder, 'tmp_preprocessing_folder');
    if ~exist(tmp_dir, 'dir')
        error('create_temporal_video_mtsat_jacobian:NoTmp', ...
            'Missing tmp_preprocessing_folder under %s.', brain_folder);
    end

    if ~isempty(run_date)
        candidate = fullfile(tmp_dir, [char(run_date) '_LongReg']);
        if exist(candidate, 'dir')
            longreg_root = candidate;
            return;
        end
    end

    list = dir(fullfile(tmp_dir, '*_LongReg'));
    list = list([list.isdir]);
    if isempty(list)
        error('create_temporal_video_mtsat_jacobian:NoLongReg', ...
            'No *_LongReg folder under %s.', tmp_dir);
    end

    dates = nan(numel(list), 1);
    for k = 1:numel(list)
        name = list(k).name;
        if numel(name) >= 6 && all(isstrprop(name(1:6), 'digit'))
            dates(k) = str2double(name(1:6));
        end
    end
    if any(~isnan(dates))
        [~, idx] = max(dates);
    else
        [~, idx] = max([list.datenum]);
    end
    longreg_root = fullfile(tmp_dir, list(idx).name);
end

function frame_folders = select_jacdet_timepoints( ...
        shrinkage_root, shrinkage_ctx, brain_name, first_pfa)
    candidates = shrinkage_ctx.timepoint_folders(:);
    [candidates, removed] = ...
        filter_timepoint_folders_by_dates_to_remove(candidates, brain_name);
    if ~isempty(removed)
        fprintf('Excluded via get_dates_to_remove:\n');
        for i = 1:numel(removed)
            fprintf('  - %s\n', removed{i});
        end
    end

    keep = true(numel(candidates), 1);
    for i = 1:numel(candidates)
        tp = candidates{i};
        if strcmp(tp, first_pfa)
            keep(i) = false;
            fprintf('Skipping first PFA (identity JacDet): %s\n', tp);
            continue;
        end
        tp_dir = fullfile(shrinkage_root, tp);
        if ~exist(tp_dir, 'dir')
            keep(i) = false;
            warning('create_temporal_video_mtsat_jacobian:MissingTP', ...
                'No TissueShrinkage folder for %s; skipping.', tp);
            continue;
        end
        jac_files = find_spm_shrinkage_jacobian_files(tp_dir);
        if isempty(jac_files)
            keep(i) = false;
            warning('create_temporal_video_mtsat_jacobian:MissingJac', ...
                'No JacDet file in %s; skipping.', tp_dir);
        end
    end
    frame_folders = candidates(keep);
end

function assert_jac_grids_match_mtsat(shrinkage_root, frame_folders, mtsat_path)
    for i = 1:numel(frame_folders)
        jac_path = resolve_jacdet_path(fullfile(shrinkage_root, frame_folders{i}));
        if ~nifti_volumes_share_grid(mtsat_path, jac_path)
            error('create_temporal_video_mtsat_jacobian:GridMismatch', ...
                ['JacDet and reference MTsat grids differ.\n  MTsat: %s\n  Jac: %s\n', ...
                 'Use LongReg cleaned*RESAMP (Step 5.5 reference), not avg_/wcleaned_.'], ...
                mtsat_path, jac_path);
        end
    end
    fprintf('Grid check OK for %d JacDet file(s) vs reference MTsat.\n', numel(frame_folders));
end

function jac_path = resolve_jacdet_path(tp_dir)
    jac_files = find_spm_shrinkage_jacobian_files(tp_dir);
    if isempty(jac_files)
        error('create_temporal_video_mtsat_jacobian:NoJac', ...
            'No JacDet file in %s.', tp_dir);
    end
    % Prefer CompositeDefToFirstExVivo naming, then j_JacDet*
    scores = zeros(numel(jac_files), 1);
    for k = 1:numel(jac_files)
        name = jac_files(k).name;
        if contains(name, 'CompositeDefToFirstExVivo')
            scores(k) = scores(k) + 100;
        end
        if startsWith(name, 'j_JacDet')
            scores(k) = scores(k) + 50;
        end
        if endsWith(name, '.nii') && ~endsWith(name, '.nii.gz')
            scores(k) = scores(k) + 10;
        end
    end
    [~, ord] = sort(scores, 'descend');
    jac_files = jac_files(ord);
    jac_path = fullfile(jac_files(1).folder, jac_files(1).name);
end

function tp_meta = build_timepoint_metadata(brain_config, frame_folders)
    folder_names = cellstr(brain_config.folder_names(:));
    fixatives = cellstr(brain_config.fixative(:));
    days_hh = brain_config.days_hh(:);
    tp_meta = struct('folder_name', {}, 'fixative', {}, 'time', {});
    for i = 1:numel(frame_folders)
        tp = frame_folders{i};
        idx = find(strcmpi(folder_names, tp), 1);
        tp_meta(i).folder_name = tp;
        if isempty(idx)
            tp_meta(i).fixative = 'Unknown';
            tp_meta(i).time = NaN;
        else
            tp_meta(i).fixative = fixatives{idx};
            tp_meta(i).time = days_hh(idx);
        end
    end
end

function last_pfa_days = resolve_last_eligible_pfa_days(brain_config, brain_name)
    last_pfa_days = NaN;
    try
        [~, last_pfa_days] = get_latest_eligible_pfa_timepoint(brain_config, brain_name);
    catch
        % Optional for PBS hydration wording only
    end
end

function title_str = format_frame_title(meta, last_pfa_days, first_pfa)
    fixative_type = meta.fixative;
    time_value = meta.time;
    if contains(fixative_type, 'PFA', 'IgnoreCase', true)
        if ~isnan(time_value)
            time_str = sprintf('fixation time = %.1f days', time_value);
        else
            time_str = 'fixation time = unknown';
        end
        tissue_str = 'PFA';
    elseif contains(fixative_type, 'PBS', 'IgnoreCase', true)
        if ~isnan(time_value) && ~isnan(last_pfa_days)
            hydration_time = time_value - last_pfa_days;
            time_str = sprintf( ...
                'hydration = %.1f days since last PFA (total fixation %.1f days)', ...
                hydration_time, last_pfa_days);
        elseif ~isnan(time_value)
            time_str = sprintf('hydration time = %.1f days', time_value);
        else
            time_str = 'hydration time = unknown';
        end
        tissue_str = 'PBS';
    else
        tissue_str = fixative_type;
        if ~isnan(time_value)
            time_str = sprintf('time = %.1f days', time_value);
        else
            time_str = '';
        end
    end

    if isempty(time_str)
        title_str = sprintf('%s | %s | JacDet vs first PFA %s | mid-slices', ...
            tissue_str, meta.folder_name, first_pfa);
    else
        title_str = sprintf('%s — %s | %s | JacDet vs first PFA %s | mid-slices', ...
            tissue_str, time_str, meta.folder_name, first_pfa);
    end
end

function plot_volume_slice_panel(ax, vol, slice_num, view_type, vol_size, ...
        clim, cmap, title_str, use_latex_title)
    img = extract_slice_from_volume(vol, slice_num, view_type, vol_size);
    imagesc(ax, img, clim);
    colormap(ax, cmap);
    axis(ax, 'image');
    set(ax, 'XTick', [], 'YTick', [], 'XColor', 'none', 'YColor', 'none', 'Box', 'off');
    if use_latex_title
        title(ax, title_str, 'FontSize', 16, 'FontWeight', 'bold', 'Interpreter', 'latex');
    else
        title(ax, title_str, 'FontSize', 16, 'FontWeight', 'bold', 'Interpreter', 'none');
    end
end

function add_west_colorbar_tile(ax, clim, cmap, label_str, use_latex_label)
%ADD_WEST_COLORBAR_TILE Empty tile hosting a west colorbar for the given clim.
    set(ax, 'Visible', 'off', 'CLim', clim(:).');
    colormap(ax, cmap);
    c = colorbar(ax, 'Location', 'west');
    c.Label.String = label_str;
    c.Label.FontSize = 12;
    c.FontSize = 11;
    if use_latex_label
        c.Label.Interpreter = 'latex';
    else
        c.Label.Interpreter = 'none';
    end
end

function img = extract_slice_from_volume(vol, slice_num, view_type, vol_size)
    switch lower(view_type)
        case 'coronal'
            if slice_num < 1 || slice_num > vol_size(2)
                error('Coronal slice %d out of range (1-%d).', slice_num, vol_size(2));
            end
            img = squeeze(vol(:, slice_num, :));
        case 'sagittal'
            if slice_num < 1 || slice_num > vol_size(1)
                error('Sagittal slice %d out of range (1-%d).', slice_num, vol_size(1));
            end
            img = squeeze(vol(slice_num, :, :));
        case 'transversal'
            if slice_num < 1 || slice_num > vol_size(3)
                error('Transversal slice %d out of range (1-%d).', slice_num, vol_size(3));
            end
            img = squeeze(vol(:, :, slice_num));
        otherwise
            error('Unknown view type: %s', view_type);
    end
    if ndims(img) > 2
        img = img(:, :, 1);
    end
end

function cmap = blue_white_red_colormap(n)
%BLUE_WHITE_RED_COLORMAP Diverging map for JacDet (blue < 1 < red).
    if nargin < 1 || isempty(n)
        n = 256;
    end
    n = max(2, round(n));
    half = floor(n / 2);
    rem_n = n - half;
    r = [linspace(0, 1, half), ones(1, rem_n)]';
    g = [linspace(0, 1, half), linspace(1, 0, rem_n)];
    b = [ones(1, half), linspace(1, 0, rem_n)];
    cmap = [r(:), g(:), b(:)];
end
