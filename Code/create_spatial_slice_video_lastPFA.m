function create_spatial_slice_video_lastPFA(brain_folder, folder_type, pause_duration, output_path, clim_A)
%CREATE_SPATIAL_SLICE_VIDEO_LASTPFA 2x2 MPM movie scrolling through slices.
%   Uses the latest eligible PFA timepoint from brain_config (after
%   get_dates_to_remove) and requires that folder to exist on disk.
%   Scrolls 1:end along the bubble-masking axis with the same orientation.
%
%   Layout (2x2): R1 | R2* / MTsat | A
%
%   INPUT:
%       brain_folder:    Path or name (e.g. 'Brain1'). Brain4 is skipped.
%       folder_type:     'TissueReg' or 'TissueShrinkage' (default prompt)
%       pause_duration:  Seconds per slice (default: 0.05)
%       output_path:     Output directory (default: pwd / prompt)
%       clim_A:          Optional [min max]; skips A clim prompt if given
%
%   Example:
%       create_spatial_slice_video_lastPFA('Brain1', 'TissueReg', 0.05, ...
%           'Results/Videos', [1000 10000]);

    if nargin < 1 || isempty(brain_folder)
        brain_folder = input('Enter brain folder name (e.g., Brain1): ', 's');
        if isempty(brain_folder)
            error('Brain folder is required');
        end
    end

    if nargin < 2 || isempty(folder_type)
        fprintf('\nSelect folder type:\n  1. TissueReg\n  2. TissueShrinkage\n');
        choice = input('Enter choice (1 or 2) [1]: ', 's');
        if isempty(choice)
            choice = '1';
        end
        if strcmp(choice, '1')
            folder_type = 'TissueReg';
        elseif strcmp(choice, '2')
            folder_type = 'TissueShrinkage';
        else
            error('Invalid choice. Must be 1 or 2');
        end
    end

    if nargin < 3 || isempty(pause_duration)
        pause_str = input('Enter pause duration per slice in seconds [0.05]: ', 's');
        if isempty(pause_str)
            pause_duration = 0.05;
        else
            pause_duration = str2double(pause_str);
            if isnan(pause_duration) || pause_duration <= 0
                pause_duration = 0.05;
            end
        end
    end

    if nargin < 4 || isempty(output_path)
        output_path = input( ...
            'Enter output directory for video (or press Enter for current directory): ', 's');
        if isempty(output_path)
            output_path = pwd;
        end
    end

    if nargin < 5
        clim_A = [];
    end

    if ~contains(brain_folder, filesep)
        brain_folder = fullfile(pwd, brain_folder);
    end
    if ~exist(brain_folder, 'dir')
        error('Brain folder not found: %s', brain_folder);
    end

    [~, brain_name] = fileparts(brain_folder);
    if should_skip_brain_for_mpm_video(brain_name)
        warning('create_spatial_slice_video_lastPFA:SkipBrain', ...
            'Skipping %s: not supported for MPM slice videos.', brain_name);
        return;
    end

    fprintf('\n===============================================================\n');
    fprintf('Creating Spatial Slice Video (latest eligible PFA)\n');
    fprintf('===============================================================\n');
    fprintf('Brain folder: %s\n', brain_folder);
    fprintf('Folder type: %s\n', folder_type);
    fprintf('Pause duration: %.2f seconds per slice\n', pause_duration);
    fprintf('===============================================================\n\n');

    data_folder = resolve_typed_data_folder(brain_folder, folder_type);
    fprintf('Data folder: %s\n', data_folder);

    brain_config = load_brain_config(brain_folder);
    [pfa_folder, pfa_days, pfa_fixative] = ...
        get_latest_eligible_pfa_timepoint(brain_config, brain_name);
    timepoint_path = fullfile(data_folder, pfa_folder);
    if ~exist(timepoint_path, 'dir')
        error('create_spatial_slice_video_lastPFA:MissingLastPFA', ...
            ['Latest eligible PFA folder "%s" (%.1f days) is not present under ', ...
             '%s. Restore that timepoint before running this video.'], ...
            pfa_folder, pfa_days, data_folder);
    end
    fprintf('Latest eligible PFA: %s (%.1f days, %s)\n', ...
        pfa_folder, pfa_days, pfa_fixative);

    [R1_vol, R2s_vol, MTsat_vol, vol_size] = load_MPM_volumes(timepoint_path);
    A_vol = load_A_map(timepoint_path);

    [~, ~, locked_view_name] = resolve_locked_three_view_slices(brain_name, vol_size);
    slice_views = get_bubble_masking_slice_view_by_brain();
    spec = slice_views.(brain_name);
    scroll_dim = spec.SliceDim;
    apply_rot90 = spec.ApplyRot90;
    n_slices = vol_size(scroll_dim);
    fprintf('Scroll axis: dim %d (%s), full n_slices=%d, rot90=%d\n', ...
        scroll_dim, locked_view_name, n_slices, apply_rot90);

    default_clim_A = [1000, 10000];
    if isempty(clim_A)
        clim_A = default_clim_A;
        clim_A = prompt_for_clim_A_single_plane( ...
            A_vol, clim_A, scroll_dim, apply_rot90, vol_size, locked_view_name);
    else
        clim_A = double(clim_A(:))';
        if numel(clim_A) ~= 2 || ~(clim_A(1) < clim_A(2))
            error('clim_A must be [min max] with min < max.');
        end
        fprintf('Using provided A map color scale [%.0f, %.0f]\n', clim_A(1), clim_A(2));
    end

    mask_source = resolve_mask_source_folder(data_folder, timepoint_path);
    fprintf('Loading brain mask from: %s\n', mask_source);
    brain_mask = load_brain_mask(mask_source, vol_size);
    fprintf('Brain mask loaded. Voxel count: %d\n', sum(brain_mask(:)));

    R1_vol = R1_vol .* double(brain_mask);
    R2s_vol = R2s_vol .* double(brain_mask);
    MTsat_vol = MTsat_vol .* double(brain_mask);
    A_vol = A_vol .* double(brain_mask);
    volumes = {R1_vol; R2s_vol; MTsat_vol; A_vol};

    [slice_start, slice_end] = find_nonzero_slice_range(brain_mask, scroll_dim);
    fprintf('Skipping empty edges: using slices %d:%d (of 1:%d)\n', ...
        slice_start, slice_end, n_slices);

    clim_R1 = [0.1, 5];
    clim_R2s = [10, 60];
    clim_MTsat = [0.1, 2.5];
    all_clim = {clim_R1; clim_R2s; clim_MTsat; clim_A};
    contrast_names = {'R$_1$ [1/s]', 'R$_2^*$ [1/s]', 'MT$_{sat}$ [p.u.]', 'A [a.u.]'};
    panel_titles = { ...
        'R$_1$ [1/s]', 'R$_2^*$ [1/s]', 'MT$_{sat}$ [p.u.]', 'A [a.u.]'};

    if ~exist(output_path, 'dir')
        mkdir(output_path);
    end

    video_filename = fullfile(output_path, sprintf( ...
        '%s_%s_%s_lastPFA_%s_slice_video.avi', ...
        brain_name, datestr(now, 'yymmdd_HHMMSS'), folder_type, pfa_folder));
    v = VideoWriter(video_filename, 'Motion JPEG AVI');
    v.FrameRate = max(1 / pause_duration, 0.1);
    open(v);

    fig = figure('Position', [100, 100, 1200, 1000], 'Color', 'white', 'Visible', 'on');
    set(fig, get_default_figure_settings());

    try
        n_kept = slice_end - slice_start + 1;
        for kept_i = 1:n_kept
            slice_idx = slice_start + kept_i - 1;
            fprintf('  Slice %d/%d (volume index %d/%d)\n', ...
                kept_i, n_kept, slice_idx, n_slices);
            clf(fig);
            tl = tiledlayout(fig, 2, 2);
            tl.TileSpacing = 'compact';
            tl.Padding = 'compact';
            tl.OuterPosition = [0 0.06 1 0.88];

            for contrast_idx = 1:4
                ax = nexttile(tl);
                img = extract_slice_by_dim(volumes{contrast_idx}, slice_idx, scroll_dim);
                mask_slice = extract_slice_by_dim(double(brain_mask), slice_idx, scroll_dim);
                img = img .* double(mask_slice > 0.5);
                if apply_rot90
                    img = rot90(img);
                end
                imagesc(ax, img, all_clim{contrast_idx});
                colormap(ax, 'gray');
                set(ax, 'XTick', [], 'YTick', [], 'XColor', 'none', 'YColor', 'none', 'Box', 'off');
                axis(ax, 'image');
                title(ax, panel_titles{contrast_idx}, ...
                    'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                c = colorbar(ax, 'Location', 'eastoutside');
                c.Label.String = contrast_names{contrast_idx};
                c.Label.FontSize = 16;
                c.Label.FontWeight = 'bold';
                c.Label.Interpreter = 'latex';
                c.FontSize = 14;
            end

            title_str = sprintf( ...
                'PFA - fixation time = %.1f days | %s slice %d/%d (vol %d/%d) | folder %s', ...
                pfa_days, locked_view_name, kept_i, n_kept, slice_idx, n_slices, pfa_folder);
            annotation(fig, 'textbox', [0.05, 0.96, 0.9, 0.035], ...
                'String', title_str, ...
                'FontSize', 14, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', ...
                'VerticalAlignment', 'middle', ...
                'EdgeColor', 'none', ...
                'BackgroundColor', 'none', ...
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

function data_folder = resolve_typed_data_folder(brain_folder, folder_type)
    d = dir(brain_folder);
    d = d([d.isdir]);
    d = d(~ismember({d.name}, {'.', '..'}));
    matching_folders = d(contains({d.name}, folder_type));
    if isempty(matching_folders)
        error('No folder matching "%s" found in %s', folder_type, brain_folder);
    end
    if numel(matching_folders) > 1
        [~, idx_latest] = max([matching_folders.datenum]);
        matching_folders = matching_folders(idx_latest);
        fprintf('Multiple %s folders found. Using most recent: %s\n', ...
            folder_type, matching_folders.name);
    end
    data_folder = fullfile(brain_folder, matching_folders.name);
end

function mask_folder = resolve_mask_source_folder(data_folder, preferred_folder)
    if exist(fullfile(preferred_folder, 'tissue_classes'), 'dir')
        mask_folder = preferred_folder;
        return;
    end
    d = dir(data_folder);
    d = d([d.isdir]);
    d = d(~ismember({d.name}, {'.', '..'}));
    for i = 1:numel(d)
        candidate = fullfile(data_folder, d(i).name);
        if exist(fullfile(candidate, 'tissue_classes'), 'dir')
            mask_folder = candidate;
            return;
        end
    end
    mask_folder = preferred_folder;
end

function img = extract_slice_by_dim(vol, slice_num, slice_dim)
    switch slice_dim
        case 1
            img = squeeze(vol(slice_num, :, :));
        case 2
            img = squeeze(vol(:, slice_num, :));
        case 3
            img = squeeze(vol(:, :, slice_num));
        otherwise
            error('slice_dim must be 1, 2, or 3.');
    end
    if ndims(img) > 2
        img = img(:, :, 1);
    end
end

function [slice_start, slice_end] = find_nonzero_slice_range(mask_vol, slice_dim)
%FIND_NONZERO_SLICE_RANGE First/last indices with any non-zero voxels.
    mask_vol = mask_vol ~= 0;
    n_slices = size(mask_vol, slice_dim);
    has_signal = false(n_slices, 1);
    for i = 1:n_slices
        sl = extract_slice_by_dim(mask_vol, i, slice_dim);
        has_signal(i) = any(sl(:));
    end
    if ~any(has_signal)
        error('find_nonzero_slice_range:EmptyMask', ...
            'Brain mask has no non-zero slices along dim %d.', slice_dim);
    end
    slice_start = find(has_signal, 1, 'first');
    slice_end = find(has_signal, 1, 'last');
end

function clim_A = prompt_for_clim_A_single_plane( ...
        A_vol, clim_A, scroll_dim, apply_rot90, vol_size, view_name)
    fprintf('\n===============================================================\n');
    fprintf('A MAP COLOR SCALE LIMITS (for display)\n');
    fprintf('===============================================================\n');

    mid_slice = round(vol_size(scroll_dim) / 2);
    user_satisfied = false;
    current_clim_A = clim_A;
    while ~user_satisfied
        preview_fig = figure('Position', [100, 100, 500, 500], ...
            'Name', 'A Map Color Scale Preview');
        img = extract_slice_by_dim(A_vol, mid_slice, scroll_dim);
        if apply_rot90
            img = rot90(img);
        end
        imagesc(img, current_clim_A);
        colormap(gca, 'gray');
        axis image off;
        title(sprintf('A mid %s slice %d | [%0.f, %0.f]', ...
            view_name, mid_slice, current_clim_A(1), current_clim_A(2)), ...
            'FontSize', 12, 'FontWeight', 'bold');
        colorbar;

        fprintf('\nCurrent A map color scale: [%.0f, %.0f]\n', ...
            current_clim_A(1), current_clim_A(2));
        fprintf('Options: [Enter yes], [n], [<min max>], [q]\n');
        user_input = input('Your choice: ', 's');
        if isempty(user_input) || strcmpi(user_input, 'y') || strcmpi(user_input, 'yes')
            user_satisfied = true;
            clim_A = current_clim_A;
        elseif strcmpi(user_input, 'n') || strcmpi(user_input, 'no')
            new_limits_str = input('Enter new A limits (min max): ', 's');
            numbers = str2num(new_limits_str); %#ok<ST2NM>
            if numel(numbers) == 2 && numbers(1) < numbers(2)
                current_clim_A = double(numbers(:))';
            else
                fprintf('Invalid input. Keeping current scale.\n');
            end
        elseif strcmpi(user_input, 'q') || strcmpi(user_input, 'quit')
            error('User cancelled A map color scale selection.');
        else
            numbers = str2num(user_input); %#ok<ST2NM>
            if numel(numbers) == 2 && numbers(1) < numbers(2)
                current_clim_A = double(numbers(:))';
            else
                fprintf('Invalid input. Please try again.\n');
            end
        end
        close(preview_fig);
    end
    fprintf('Using A map color scale [%.0f, %.0f]\n', clim_A(1), clim_A(2));
end

function [R1_vol, R2s_vol, MTsat_vol, vol_size] = load_MPM_volumes(folder_path)
    patterns = {
        'optAntsLR_th*R1.nii*', 'optAntsLR_th*R2s_OLS.nii*', 'optAntsLR_th*MTsat.nii*';
        'optAntsLR_tr*R1.nii*', 'optAntsLR_tr*R2s_OLS.nii*', 'optAntsLR_tr*MTsat.nii*';
        '*R1.nii*', '*R2s_OLS.nii*', '*MTsat.nii*'
    };

    R1_file = [];
    R2s_file = [];
    MTsat_file = [];
    for p = 1:size(patterns, 1)
        R1_files = dir(fullfile(folder_path, patterns{p, 1}));
        R2s_files = dir(fullfile(folder_path, patterns{p, 2}));
        MTsat_files = dir(fullfile(folder_path, patterns{p, 3}));
        if ~isempty(R1_files) && ~isempty(R2s_files) && ~isempty(MTsat_files)
            R1_file = R1_files(1);
            R2s_file = R2s_files(1);
            MTsat_file = MTsat_files(1);
            break;
        end
    end
    if isempty(R1_file) || isempty(R2s_file) || isempty(MTsat_file)
        error('Could not find R1, R2s_OLS, or MTsat files in %s', folder_path);
    end

    R1_info = niftiinfo(fullfile(R1_file.folder, R1_file.name));
    R1_vol = apply_nifti_scaling(R1_info);
    R2s_info = niftiinfo(fullfile(R2s_file.folder, R2s_file.name));
    R2s_vol = apply_nifti_scaling(R2s_info);
    MTsat_info = niftiinfo(fullfile(MTsat_file.folder, MTsat_file.name));
    MTsat_vol = apply_nifti_scaling(MTsat_info);
    vol_size = size(R1_vol);
    if ~isequal(size(R2s_vol), vol_size) || ~isequal(size(MTsat_vol), vol_size)
        error('Volume size mismatch in %s', folder_path);
    end
end

function A_vol = load_A_map(folder_path)
    A_files = dir(fullfile(folder_path, '*bc_*A.nii*'));
    if isempty(A_files)
        A_files = dir(fullfile(folder_path, '*A.nii*'));
    end
    if isempty(A_files)
        error('Could not find A map file (*bc_*A.nii*) in %s', folder_path);
    end
    A_info = niftiinfo(fullfile(A_files(1).folder, A_files(1).name));
    A_vol = apply_nifti_scaling(A_info);
end

function brain_mask = load_brain_mask(timepoint_path, ref_size)
    brain_mask = [];
    tissue_class_folder = fullfile(timepoint_path, 'tissue_classes');

    if exist(tissue_class_folder, 'dir')
        mask_files = dir(fullfile(tissue_class_folder, '*brain*mask*.nii*'));
        if isempty(mask_files)
            mask_files = dir(fullfile(tissue_class_folder, '*Brain*Mask*.nii*'));
        end
        if ~isempty(mask_files)
            mask_info = niftiinfo(fullfile(mask_files(1).folder, mask_files(1).name));
            brain_mask = apply_nifti_scaling(mask_info);
            brain_mask = brain_mask > 0.5;
            fprintf('  Loaded brain mask from: %s\n', mask_files(1).name);
        end
    end

    if isempty(brain_mask) || ~isequal(size(brain_mask), ref_size)
        fprintf('  Creating brain mask from tissue classes...\n');
        if ~exist(tissue_class_folder, 'dir')
            error('tissue_classes folder not found in %s', timepoint_path);
        end
        c1_file = dir(fullfile(tissue_class_folder, 'c1*.nii*'));
        c2_file = dir(fullfile(tissue_class_folder, 'c2*.nii*'));
        c3_file = dir(fullfile(tissue_class_folder, 'c3*.nii*'));
        c4_file = dir(fullfile(tissue_class_folder, 'c4*.nii*'));
        if isempty(c1_file) || isempty(c2_file) || isempty(c3_file)
            error('Could not find c1, c2, c3 files in %s', tissue_class_folder);
        end

        c1_info = niftiinfo(fullfile(c1_file(1).folder, c1_file(1).name));
        c1_vol = apply_nifti_scaling(c1_info);
        c2_info = niftiinfo(fullfile(c2_file(1).folder, c2_file(1).name));
        c2_vol = apply_nifti_scaling(c2_info);
        c3_info = niftiinfo(fullfile(c3_file(1).folder, c3_file(1).name));
        c3_vol = apply_nifti_scaling(c3_info);
        sum_tissue = c1_vol + c2_vol + c3_vol;

        if ~isempty(c4_file)
            c4_info = niftiinfo(fullfile(c4_file(1).folder, c4_file(1).name));
            c4_vol = apply_nifti_scaling(c4_info);
            outside_remove_files = dir(fullfile(tissue_class_folder, '*Outside*Remove*.nii*'));
            if isempty(outside_remove_files)
                outside_remove_files = dir(fullfile(tissue_class_folder, '*remove*outside*.nii*'));
            end
            if ~isempty(outside_remove_files)
                outside_info = niftiinfo(fullfile( ...
                    outside_remove_files(1).folder, outside_remove_files(1).name));
                outside_vol = apply_nifti_scaling(outside_info);
                c4_vol(outside_vol > 0.5) = 0;
            end
            sum_tissue = sum_tissue + c4_vol;
        end

        brain_mask = sum_tissue > 0.8;
        CC = bwconncomp(brain_mask, 6);
        if CC.NumObjects > 0
            numPixels = cellfun(@numel, CC.PixelIdxList);
            [~, idx] = max(numPixels);
            brain_mask_cleaned = zeros(size(brain_mask));
            brain_mask_cleaned(CC.PixelIdxList{idx}) = 1;
            brain_mask = brain_mask_cleaned;
        end
    end

    if ~isequal(size(brain_mask), ref_size)
        warning('Resizing brain mask from %s to %s', ...
            mat2str(size(brain_mask)), mat2str(ref_size));
        brain_mask = imresize3(double(brain_mask), ref_size, 'nearest') > 0.5;
    end
    brain_mask = logical(brain_mask);
end
