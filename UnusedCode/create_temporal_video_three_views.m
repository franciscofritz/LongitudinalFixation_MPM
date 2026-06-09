function create_temporal_video_three_views(brain_folder, folder_type, pause_duration, output_path)
%CREATE_TEMPORAL_VIDEO_THREE_VIEWS Create video showing three views simultaneously
%   Creates a video showing coronal, sagittal, and transversal views
%   simultaneously for R1, R2s_OLS, and MTsat contrasts across all time points.
%
%   INPUT:
%       brain_folder:    Path to brain folder (e.g., 'Brain1', 'Brain3')
%                        If empty, user will be prompted
%       folder_type:      'TissueReg' or 'TissueShrinkage' (default: user prompt)
%       pause_duration:   Pause duration per time point in seconds (default: 2)
%       output_path:     Directory to save video. If empty, user will be prompted
%
%   Example:
%       create_temporal_video_three_views('Brain3', 'TissueReg', 2, 'Results/Videos')

    % Set defaults and prompt user if needed
    if nargin < 1 || isempty(brain_folder)
        brain_folder = input('Enter brain folder name (e.g., Brain3): ', 's');
        if isempty(brain_folder)
            error('Brain folder is required');
        end
    end
    
    if nargin < 2 || isempty(folder_type)
        fprintf('\nSelect folder type:\n');
        fprintf('  1. TissueReg\n');
        fprintf('  2. TissueShrinkage\n');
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
        pause_str = input('Enter pause duration per time point in seconds [2]: ', 's');
        if isempty(pause_str)
            pause_duration = 2;
        else
            pause_duration = str2double(pause_str);
            if isnan(pause_duration) || pause_duration <= 0
                pause_duration = 2;
            end
        end
    end
    
    if nargin < 4 || isempty(output_path)
        output_path = input('Enter output directory for video (or press Enter for current directory): ', 's');
        if isempty(output_path)
            output_path = pwd;
        end
    end
    
    % Convert to full path if relative
    if ~contains(brain_folder, filesep)
        brain_folder = fullfile(pwd, brain_folder);
    end
    
    if ~exist(brain_folder, 'dir')
        error('Brain folder not found: %s', brain_folder);
    end
    
    fprintf('\n===============================================================\n');
    fprintf('Creating Temporal Video with Three Views\n');
    fprintf('===============================================================\n');
    fprintf('Brain folder: %s\n', brain_folder);
    fprintf('Folder type: %s\n', folder_type);
    fprintf('Pause duration: %.2f seconds per time point\n', pause_duration);
    fprintf('===============================================================\n\n');
    
    % ========================================================================
    % Find the folder (TissueReg or TissueShrinkage)
    % ========================================================================
    % Look for folders matching pattern: YYMMDD_TissueReg or YYMMDD_TissueShrinkage
    d = dir(brain_folder);
    d = d([d.isdir]);
    d = d(~ismember({d.name}, {'.', '..'}));
    
    folder_pattern = ['*' folder_type];
    matching_folders = d(contains({d.name}, folder_type));
    
    if isempty(matching_folders)
        error('No folder matching pattern "%s" found in %s', folder_pattern, brain_folder);
    end
    
    % Use the most recent folder if multiple exist
    if numel(matching_folders) > 1
        [~, idx_latest] = max([matching_folders.datenum]);
        data_folder = fullfile(brain_folder, matching_folders(idx_latest).name);
        fprintf('Multiple %s folders found. Using most recent: %s\n', folder_type, matching_folders(idx_latest).name);
    else
        data_folder = fullfile(brain_folder, matching_folders.name);
    end
    
    fprintf('Data folder: %s\n', data_folder);
    
    % ========================================================================
    % Find all time point folders
    % ========================================================================
    d = dir(data_folder);
    d = d([d.isdir]);
    d = d(~ismember({d.name}, {'.', '..'}));
    timepoint_folders = sort({d.name}');
    
    if isempty(timepoint_folders)
        error('No time point folders found in %s', data_folder);
    end
    
    fprintf('\nFound %d time point(s):\n', numel(timepoint_folders));
    for t = 1:numel(timepoint_folders)
        fprintf('  %d. %s\n', t, timepoint_folders{t});
    end
    
    % ========================================================================
    % Load brain_config to get fixative type and time information
    % ========================================================================
    fprintf('\nLoading tissue information from brain_config...\n');
    timepoint_info = struct();
    last_pfa_time = [];
    
    try
        brain_config = load_brain_config(brain_folder);
        fprintf('Loaded brain_config.mat\n');
        
        % Extract information from brain_config
        folder_names = brain_config.folder_names;
        days_hh = brain_config.days_hh;
        
        % Get fixative information
        if isfield(brain_config, 'fixative')
            if iscell(brain_config.fixative)
                fixative_names = brain_config.fixative;
            else
                fixative_names = cellstr(brain_config.fixative);
            end
        else
            fixative_names = cell(numel(folder_names), 1);
            fixative_names(:) = {'Unknown'};
        end
        
        % Map timepoint folders to brain_config information
        for t = 1:numel(timepoint_folders)
            folder_name = timepoint_folders{t};
            
            % Find matching folder in brain_config
            folder_match_idx = find(strcmpi(folder_names, folder_name), 1);
            
            if ~isempty(folder_match_idx)
                timepoint_info(t).fixative = fixative_names{folder_match_idx};
                timepoint_info(t).time = days_hh(folder_match_idx);
                timepoint_info(t).folder_name = folder_name;
            else
                % Try partial match (in case folder name format differs)
                folder_match_idx = find(contains(folder_names, folder_name) | contains(folder_name, folder_names), 1);
                if ~isempty(folder_match_idx)
                    timepoint_info(t).fixative = fixative_names{folder_match_idx};
                    timepoint_info(t).time = days_hh(folder_match_idx);
                    timepoint_info(t).folder_name = folder_name;
                else
                    timepoint_info(t).fixative = 'Unknown';
                    timepoint_info(t).time = NaN;
                    timepoint_info(t).folder_name = folder_name;
                    warning('Could not find folder "%s" in brain_config', folder_name);
                end
            end
        end
        
        % Find last PFA time
        pfa_indices = find(contains(fixative_names, 'PFA', 'IgnoreCase', true));
        if ~isempty(pfa_indices)
            last_pfa_time = max(days_hh(pfa_indices));
        end
        
        fprintf('Successfully mapped %d/%d timepoints to brain_config\n', ...
            sum(~isnan([timepoint_info.time])), numel(timepoint_folders));
        
    catch ME
        warning('Could not load brain_config: %s. Using defaults.', ME.message);
        % Set defaults if brain_config not available
        for t = 1:numel(timepoint_folders)
            timepoint_info(t).fixative = 'Unknown';
            timepoint_info(t).time = NaN;
            timepoint_info(t).folder_name = timepoint_folders{t};
        end
    end
    
    % ========================================================================
    % Load first time point to get volume dimensions
    % ========================================================================
    first_timepoint_path = fullfile(data_folder, timepoint_folders{1});
    [R1_vol, R2s_vol, MTsat_vol, vol_size] = load_MPM_volumes(first_timepoint_path);
    
    % Load A map from first timepoint for preview (if needed)
    try
        A_vol_preview = load_A_map(first_timepoint_path);
    catch
        A_vol_preview = [];
        warning('Could not load A map from first timepoint for preview');
    end
    
    fprintf('\nVolume dimensions: %s\n', mat2str(vol_size));

    % ========================================================================
    % A map color scale limits (prompt early with preview)
    % ========================================================================
    clim_A = [1000, 10000];  % Default, can be adjusted per brain/specimen
    fprintf('\n===============================================================\n');
    fprintf('A MAP COLOR SCALE LIMITS (for display)\n');
    fprintf('===============================================================\n');
    fprintf('Default A range: [%.0f, %.0f]\n', clim_A(1), clim_A(2));
    
    % Show preview of A map with current scale
    if ~isempty(A_vol_preview)
        user_satisfied_A = false;
        current_clim_A = clim_A;
        
        while ~user_satisfied_A
            % Create preview figure showing A map in three views
            preview_fig_A = figure('Position', [100, 100, 1200, 400], 'Name', 'A Map Color Scale Preview');
            
            % Show preview for coronal, sagittal, transversal views
            preview_views = {'coronal', 'sagittal', 'transversal'};
            preview_slice_nums = [round(vol_size(2)/2), round(vol_size(1)/2), round(vol_size(3)/2)];
            
            for p = 1:3
                subplot(1, 3, p);
                view_name = preview_views{p};
                slice_num = preview_slice_nums(p);
                
                img = extract_slice_from_volume(A_vol_preview, slice_num, view_name, vol_size);
                
                imagesc(img, current_clim_A);
                colormap(gca, 'gray');
                axis off;
                title(sprintf('A map - %s view\nRange: [%.0f, %.0f]', ...
                    view_name, current_clim_A(1), current_clim_A(2)), ...
                    'FontSize', 12, 'FontWeight', 'bold');
                colorbar;
            end
            
            sgtitle(sprintf('A Map Preview - Color Scale: [%.0f, %.0f]', ...
                current_clim_A(1), current_clim_A(2)), ...
                'FontSize', 14, 'FontWeight', 'bold');
            
            % Prompt user
            fprintf('\nCurrent A map color scale: [%.0f, %.0f]\n', current_clim_A(1), current_clim_A(2));
            fprintf('Options:\n');
            fprintf('  [Enter] or [y] - Use this scale and continue\n');
            fprintf('  [n] - Try different scale\n');
            fprintf('  [<min max>] - Enter new limits as two numbers (e.g., 2000 8000)\n');
            fprintf('  [q] - Quit\n');
            
            user_input = input('Your choice: ', 's');
            
            if isempty(user_input) || strcmpi(user_input, 'y') || strcmpi(user_input, 'yes')
                user_satisfied_A = true;
                clim_A = current_clim_A;
                fprintf('Using A map color scale [%.0f, %.0f]\n', clim_A(1), clim_A(2));
            elseif strcmpi(user_input, 'n') || strcmpi(user_input, 'no')
                % Ask for new scale limits
                new_limits_str = input('Enter new A limits as [min, max] or two numbers (min max): ', 's');
                if ~isempty(new_limits_str)
                    try
                        % Try to parse as [min, max] or as two numbers
                        if contains(new_limits_str, '[') || contains(new_limits_str, ',')
                            clim_A_user = eval(new_limits_str);
                        else
                            % Parse as two space-separated numbers
                            numbers = str2num(new_limits_str);
                            if numel(numbers) == 2
                                clim_A_user = numbers;
                            else
                                error('Need exactly 2 numbers');
                            end
                        end
                        if isnumeric(clim_A_user) && numel(clim_A_user) == 2 && all(isfinite(clim_A_user)) && clim_A_user(1) < clim_A_user(2)
                            current_clim_A = double(clim_A_user(:))';
                        else
                            fprintf('Invalid input. Must be [min, max] with min < max. Keeping current scale.\n');
                        end
                    catch
                        fprintf('Invalid input format. Keeping current scale.\n');
                    end
                end
            elseif strcmpi(user_input, 'q') || strcmpi(user_input, 'quit')
                error('User cancelled A map color scale selection.');
            else
                % Try to parse as two numbers
                try
                    numbers = str2num(user_input);
                    if numel(numbers) == 2 && all(isfinite(numbers)) && numbers(1) < numbers(2)
                        current_clim_A = double(numbers(:))';
                    else
                        fprintf('Invalid input. Please enter two numbers with min < max.\n');
                    end
                catch
                    fprintf('Invalid input. Please try again.\n');
                end
            end
            
            close(preview_fig_A);
        end
    else
        % If A map not available for preview, just ask for limits
        a_limits_str = input('Enter custom A limits as [min, max] or press Enter for default: ', 's');
        if ~isempty(a_limits_str)
            try
                clim_A_user = eval(a_limits_str);
                if isnumeric(clim_A_user) && numel(clim_A_user) == 2 && all(isfinite(clim_A_user))
                    clim_A = double(clim_A_user(:))';
                else
                    warning('Invalid A limits input. Using default [1000, 10000].');
                end
            catch
                warning('Invalid A limits input. Using default [1000, 10000].');
            end
        end
    end
    
    fprintf('===============================================================\n\n');
    
    % ========================================================================
    % Request slice numbers for each view iteratively
    % ========================================================================
    fprintf('\n===============================================================\n');
    fprintf('SLICE SELECTION\n');
    fprintf('===============================================================\n');
    
    views = {'coronal', 'sagittal', 'transversal'};
    slice_numbers = zeros(1, 3);
    rotation_angles = zeros(1, 3);  % Store rotation angles for each view
    
    for v = 1:3
        view_name = views{v};
        
        % Determine max slice for this view
        switch view_name
            case 'coronal'
                max_slice = vol_size(2);
            case 'sagittal'
                max_slice = vol_size(1);
            case 'transversal'
                max_slice = vol_size(3);
        end
        
        fprintf('\n--- %s view ---\n', upper(view_name));
        fprintf('Available slice range: 1 to %d\n', max_slice);
        fprintf('Starting with middle slice: %d\n', round(max_slice/2));
        
        current_slice = round(max_slice / 2);
        current_rotation = 0;  % Start with no rotation
        user_satisfied = false;
        
        while ~user_satisfied
            % Create preview figure
            preview_fig = figure('Position', [100, 100, 1200, 400], 'Name', sprintf('%s View Preview', upper(view_name)));
            
            % Show preview for R1, R2s, MTsat, A
            preview_volumes = {R1_vol, R2s_vol, MTsat_vol};
            preview_names = {'R1', 'R2s_OLS', 'MTsat'};
            preview_clim = {[0.1, 5], [10, 60], [0.1, 2.5]};
            
            for p = 1:3
                subplot(1, 3, p);
                vol = preview_volumes{p};
                img = extract_slice_from_volume(vol, current_slice, view_name, vol_size);
                
                % Apply rotation
                if current_rotation ~= 0
                    num_rotations = current_rotation / 90;
                    img = rot90(img, num_rotations);
                end
                
                imagesc(img, preview_clim{p});
                colormap(gca, 'gray');
                axis off;
                title(sprintf('%s - Slice %d/%d (Rot: %d°)', preview_names{p}, current_slice, max_slice, current_rotation), ...
                    'FontSize', 12, 'FontWeight', 'bold');
            end
            
            sgtitle(sprintf('Preview: %s view, Slice %d/%d, Rotation: %d°', ...
                view_name, current_slice, max_slice, current_rotation), ...
                'FontSize', 14, 'FontWeight', 'bold');
            
            % Prompt user
            fprintf('\nCurrent slice: %d/%d, Rotation: %d°\n', current_slice, max_slice, current_rotation);
            fprintf('Options:\n');
            fprintf('  [Enter] or [y] - Use this slice and rotation, continue\n');
            fprintf('  [n] - Try different slice\n');
            fprintf('  [r] - Change rotation (0, 90, 180, 270 degrees)\n');
            fprintf('  [<number>] - Jump to specific slice number\n');
            fprintf('  [q] - Quit\n');
            
            user_input = input('Your choice: ', 's');
            
            if isempty(user_input) || strcmpi(user_input, 'y') || strcmpi(user_input, 'yes')
                user_satisfied = true;
                slice_numbers(v) = current_slice;
                rotation_angles(v) = current_rotation;
                fprintf('Using slice %d with rotation %d° for %s view\n', current_slice, current_rotation, view_name);
            elseif strcmpi(user_input, 'n') || strcmpi(user_input, 'no')
                % Ask for new slice number
                new_slice_str = input(sprintf('Enter new slice number (1-%d): ', max_slice), 's');
                new_slice = str2double(new_slice_str);
                if ~isnan(new_slice) && new_slice >= 1 && new_slice <= max_slice
                    current_slice = round(new_slice);
                else
                    fprintf('Invalid slice number. Keeping current slice.\n');
                end
            elseif strcmpi(user_input, 'r') || strcmpi(user_input, 'rotate')
                % Ask for rotation angle
                rot_str = input('Enter rotation angle (0, 90, 180, or 270 degrees) [0]: ', 's');
                if isempty(rot_str)
                    current_rotation = 0;
                else
                    new_rot = str2double(rot_str);
                    if ~isnan(new_rot) && ismember(new_rot, [0, 90, 180, 270])
                        current_rotation = round(new_rot);
                    else
                        fprintf('Invalid rotation angle. Must be 0, 90, 180, or 270. Keeping current rotation.\n');
                    end
                end
            elseif strcmpi(user_input, 'q') || strcmpi(user_input, 'quit')
                error('User cancelled slice selection.');
            else
                % Try to parse as number
                new_slice = str2double(user_input);
                if ~isnan(new_slice) && new_slice >= 1 && new_slice <= max_slice
                    current_slice = round(new_slice);
                else
                    fprintf('Invalid input. Please try again.\n');
                end
            end
            
            close(preview_fig);
        end
    end
    
    fprintf('\n===============================================================\n');
    fprintf('Slice selection complete:\n');
    fprintf('  Coronal:    slice %d, rotation %d°\n', slice_numbers(1), rotation_angles(1));
    fprintf('  Sagittal:   slice %d, rotation %d°\n', slice_numbers(2), rotation_angles(2));
    fprintf('  Transversal: slice %d, rotation %d°\n', slice_numbers(3), rotation_angles(3));
    fprintf('===============================================================\n\n');
    
    % ========================================================================
    % Load brain mask from first timepoint
    % ========================================================================
    fprintf('Loading brain mask from first timepoint...\n');
    first_timepoint_path = fullfile(data_folder, timepoint_folders{1});
    brain_mask = load_brain_mask(first_timepoint_path, vol_size);
    fprintf('Brain mask loaded. Voxel count: %d\n', sum(brain_mask(:)));
    
    % ========================================================================
    % Load all time point data
    % ========================================================================
    fprintf('Loading data from all time points...\n');
    
    all_R1 = cell(numel(timepoint_folders), 1);
    all_R2s = cell(numel(timepoint_folders), 1);
    all_MTsat = cell(numel(timepoint_folders), 1);
    all_A = cell(numel(timepoint_folders), 1);
    
    for t = 1:numel(timepoint_folders)
        timepoint_path = fullfile(data_folder, timepoint_folders{t});
        fprintf('  Loading time point %d/%d: %s\n', t, numel(timepoint_folders), timepoint_folders{t});
        
        [all_R1{t}, all_R2s{t}, all_MTsat{t}, ~] = load_MPM_volumes(timepoint_path);
        
        % Load A map
        A_vol = load_A_map(timepoint_path);
        all_A{t} = A_vol;
        
        % Apply brain mask
        all_R1{t} = all_R1{t} .* double(brain_mask);
        all_R2s{t} = all_R2s{t} .* double(brain_mask);
        all_MTsat{t} = all_MTsat{t} .* double(brain_mask);
        all_A{t} = all_A{t} .* double(brain_mask);
    end
    
    fprintf('Data loading complete.\n\n');
    
    % ========================================================================
    % Create video
    % ========================================================================
    fprintf('Creating video...\n');
    
    % Colormap limits
    clim_R1 = [0.1, 5];
    clim_R2s = [10, 60];
    clim_MTsat = [0.1, 2.5];  % Increased range
    
    all_clim = {clim_R1; clim_R2s; clim_MTsat; clim_A};
    % LaTeX format: R1 → R$_1$ [1/s], R2s_OLS → R$_2^*$ [1/s], MTsat → MT$_{sat}$ [p.u.], A → A [a.u.]
    contrast_names = {'R$_1$ [1/s]', 'R$_2^*$ [1/s]', 'MT$_{sat}$ [p.u.]', 'A [a.u.]'};
    view_names = {'Coronal', 'Sagittal', 'Transversal'};
    
    % Prepare video writer
    if ~exist(output_path, 'dir')
        mkdir(output_path);
    end
    
    % Get brain name from folder path
    [~, brain_name] = fileparts(brain_folder);
    
    video_filename = fullfile(output_path, sprintf('%s_%s_%s_three_views_video.avi', ...
        brain_name, datestr(now, 'yymmdd_HHMMSS'), folder_type));
    v = VideoWriter(video_filename, 'Motion JPEG AVI');
    v.FrameRate = 1 / pause_duration;  % Set frame rate based on pause duration
    open(v);
    
    try
        % Create figure with 2x8 layout:
        % Row 1: R1-coronal, R1-sagittal, R2s-coronal, R2s-sagittal, MTsat-coronal, MTsat-sagittal, A-coronal, A-sagittal
        % Row 2: R1-transversal, empty, R2s-transversal, empty, MTsat-transversal, empty, A-transversal, empty (with colorbars)
        % Use figure settings consistent with other figures
        % Reduced width to make subplots tighter without reducing their size
        % Balance between compactness and readability - enough space to avoid merging
        fig = figure('Position', [100, 100, 2400, 800], 'Color', 'white', 'Visible', 'on');
        set(fig, get_default_figure_settings());
        
        % Loop through time points
        for t_idx = 1:numel(timepoint_folders)
            fprintf('  Processing time point %d/%d: %s\n', t_idx, numel(timepoint_folders), timepoint_folders{t_idx});
            
            % Get volumes for this time point
            R1_vol = all_R1{t_idx};
            R2s_vol = all_R2s{t_idx};
            MTsat_vol = all_MTsat{t_idx};
            A_vol = all_A{t_idx};
            volumes = {R1_vol; R2s_vol; MTsat_vol; A_vol};
            
            % Get tissue type and time information
            fixative_type = timepoint_info(t_idx).fixative;
            time_value = timepoint_info(t_idx).time;
            
            % Generate title string with tissue type and time information
            if strcmpi(fixative_type, 'In-Situ')
                time_str = '';  % No time to report for in situ
                tissue_str = 'In situ';
            elseif strcmpi(fixative_type, 'PFA')
                if ~isnan(time_value)
                    time_str = sprintf('fixation time = %.1f days', time_value);
                else
                    time_str = 'fixation time = unknown';
                end
                tissue_str = 'PFA';
            elseif strcmpi(fixative_type, 'PBS')
                if ~isnan(time_value) && ~isempty(last_pfa_time) && ~isnan(last_pfa_time)
                    hydration_time = time_value - last_pfa_time;
                    time_str = sprintf('hydration time = %.1f days since last PFA time - total fixation time = %.1f days', ...
                        hydration_time, last_pfa_time);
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
            
            % Clear previous plots
            clf(fig);
            t = tiledlayout(fig, 2, 8);
            t.TileSpacing = 'none';  % No spacing between tiles for maximum compactness
            t.Padding = 'none';  % No padding for maximum compactness
            t.TileIndexing = 'rowmajor';
            
            % Reduce spacing further by adjusting padding values
            % This helps reduce space between subplots - minimal margins
            t.OuterPosition = [0 0.07 1 0.88];  % Minimal margins: 7% at bottom, 5% at top for title
            
            % Row 1: R1-coronal, R1-sagittal, R2s-coronal, R2s-sagittal, MTsat-coronal, MTsat-sagittal, A-coronal, A-sagittal
            % Row 2: R1-transversal, empty, R2s-transversal, empty, MTsat-transversal, empty, A-transversal, empty (with colorbars)
            
            for contrast_idx = 1:4  % R1, R2s, MTsat, A
                vol = volumes{contrast_idx};
                
                % Coronal view - Row 1
                ax1 = nexttile(t);
                img = extract_slice_from_volume(vol, slice_numbers(1), 'coronal', vol_size);
                mask_slice = extract_slice_from_volume(double(brain_mask), slice_numbers(1), 'coronal', vol_size);
                img = img .* double(mask_slice > 0.5);
                if rotation_angles(1) ~= 0
                    img = rot90(img, rotation_angles(1) / 90);
                end
                imagesc(ax1, img, all_clim{contrast_idx});
                colormap(ax1, 'gray');
                set(ax1, 'XTick', [], 'YTick', [], 'XColor', 'none', 'YColor', 'none', 'Box', 'off');
                axis(ax1, 'image');
                if contrast_idx == 1
                    title(ax1, 'R$_1$ [1/s] - Coronal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                elseif contrast_idx == 2
                    title(ax1, 'R$_2^*$ [1/s] - Coronal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                elseif contrast_idx == 3
                    title(ax1, 'MT$_{sat}$ [p.u.] - Coronal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                else
                    title(ax1, 'A [a.u.] - Coronal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                end
                
                % Sagittal view - Row 1
                ax2 = nexttile(t);
                img = extract_slice_from_volume(vol, slice_numbers(2), 'sagittal', vol_size);
                mask_slice = extract_slice_from_volume(double(brain_mask), slice_numbers(2), 'sagittal', vol_size);
                img = img .* double(mask_slice > 0.5);
                if rotation_angles(2) ~= 0
                    img = rot90(img, rotation_angles(2) / 90);
                end
                imagesc(ax2, img, all_clim{contrast_idx});
                colormap(ax2, 'gray');
                set(ax2, 'XTick', [], 'YTick', [], 'XColor', 'none', 'YColor', 'none', 'Box', 'off');
                axis(ax2, 'image');
                if contrast_idx == 1
                    title(ax2, 'R$_1$ [1/s] - Sagittal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                elseif contrast_idx == 2
                    title(ax2, 'R$_2^*$ [1/s] - Sagittal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                elseif contrast_idx == 3
                    title(ax2, 'MT$_{sat}$ [p.u.] - Sagittal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                else
                    title(ax2, 'A [a.u.] - Sagittal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                end
            end
            
            % Row 2: Transversal views with colorbars
            % Place in columns 1, 3, 5, 7 (under coronal views) and leave 2, 4, 6, 8 empty
            % Tile indices: row 1 = 1-8, row 2 = 9-16
            % We want tiles 9, 11, 13, 15 (columns 1, 3, 5, 7 of row 2)
            for contrast_idx = 1:4  % R1, R2s, MTsat, A
                vol = volumes{contrast_idx};
                
                % Calculate tile index for row 2: 9, 11, 13, 15 (columns 1, 3, 5, 7)
                tile_idx = 9 + 2*(contrast_idx-1);  % 9, 11, 13, 15
                
                % Transversal view - Row 2, column corresponding to coronal view above
                ax3 = nexttile(t, tile_idx);
                img = extract_slice_from_volume(vol, slice_numbers(3), 'transversal', vol_size);
                mask_slice = extract_slice_from_volume(double(brain_mask), slice_numbers(3), 'transversal', vol_size);
                img = img .* double(mask_slice > 0.5);
                if rotation_angles(3) ~= 0
                    img = rot90(img, rotation_angles(3) / 90);
                end
                imagesc(ax3, img, all_clim{contrast_idx});
                colormap(ax3, 'gray');
                set(ax3, 'XTick', [], 'YTick', [], 'XColor', 'none', 'YColor', 'none', 'Box', 'off');
                axis(ax3, 'image');
                if contrast_idx == 1
                    title(ax3, 'R$_1$ [1/s] - Transversal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                elseif contrast_idx == 2
                    title(ax3, 'R$_2^*$ [1/s] - Transversal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                elseif contrast_idx == 3
                    title(ax3, 'MT$_{sat}$ [p.u.] - Transversal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                else
                    title(ax3, 'A [a.u.] - Transversal', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'latex');
                end
                
                % Add colorbar to transversal view (outside, on the right)
                c = colorbar(ax3, 'Location', 'eastoutside');
                c.Label.String = contrast_names{contrast_idx};
                c.Label.FontSize = 20;  % Increased font size
                c.Label.FontWeight = 'bold';
                c.Label.Interpreter = 'latex';  % Enable LaTeX for R2s$_{OLS}$
                c.TickLabelsMode = 'auto';
                c.FontSize = 16;  % Increased tick font size
                
            end
            
            % Create empty/invisible axes for columns 2, 4, 6, 8 in row 2 (tiles 10, 12, 14, 16)
            for empty_idx = 1:4
                empty_tile_idx = 10 + 2*(empty_idx-1);  % 10, 12, 14, 16
                ax_empty = nexttile(t, empty_tile_idx);
                axis(ax_empty, 'off');
                set(ax_empty, 'Visible', 'off', 'XTick', [], 'YTick', []);
            end
            
            % Add overall title with tissue type and time information
            if ~isempty(time_str)
                title_str = sprintf('%s - %s', tissue_str, time_str);
            else
                title_str = tissue_str;
            end
            
            % Use annotation for title to have better control over position
            % This avoids overlap issues with sgtitle
            % Positioned higher to leave more room for subplots
            annotation(fig, 'textbox', [0.1, 0.97, 0.8, 0.03], ...
                'String', title_str, ...
                'FontSize', 18, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center', ...
                'VerticalAlignment', 'middle', ...
                'EdgeColor', 'none', ...
                'BackgroundColor', 'none', ...
                'Interpreter', 'none');
            
            % Ensure figure is fully rendered before capture
            drawnow;
            
            % Capture frame - use full figure including titles and colorbars
            % Use 'gcf' to ensure we capture the entire figure
            frame = getframe(fig);
            writeVideo(v, frame);
            
            % Pause (handled by frame rate, but we can also add explicit pause)
            pause(pause_duration);
        end
        
        close(v);
        fprintf('\nVideo saved: %s\n', video_filename);
        fprintf('===============================================================\n');
        
    catch ME
        close(v);
        delete(video_filename);  % Delete incomplete video
        rethrow(ME);
    end
    
    close(fig);
end

function [R1_vol, R2s_vol, MTsat_vol, vol_size] = load_MPM_volumes(folder_path)
%LOAD_MPM_VOLUMES Load R1, R2s_OLS, and MTsat volumes from folder
    
    % Try different file patterns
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
    
    % Load volumes
    R1_info = niftiinfo(fullfile(R1_file.folder, R1_file.name));
    R1_vol = R1_info.MultiplicativeScaling * ...
             (double(niftiread(R1_info)) + R1_info.AdditiveOffset);
    
    R2s_info = niftiinfo(fullfile(R2s_file.folder, R2s_file.name));
    R2s_vol = R2s_info.MultiplicativeScaling * ...
              (double(niftiread(R2s_info)) + R2s_info.AdditiveOffset);
    
    MTsat_info = niftiinfo(fullfile(MTsat_file.folder, MTsat_file.name));
    MTsat_vol = MTsat_info.MultiplicativeScaling * ...
                (double(niftiread(MTsat_info)) + MTsat_info.AdditiveOffset);
    
    vol_size = size(R1_vol);
    
    % Verify all volumes have same size
    if ~isequal(size(R2s_vol), vol_size) || ~isequal(size(MTsat_vol), vol_size)
        error('Volume size mismatch in %s', folder_path);
    end
end

function A_vol = load_A_map(folder_path)
%LOAD_A_MAP Load A map volume from folder (looks for *bc_*A.nii* files)
    
    % Look for A map files with bc_ prefix
    A_files = dir(fullfile(folder_path, '*bc_*A.nii*'));
    
    if isempty(A_files)
        % Try alternative patterns
        A_files = dir(fullfile(folder_path, '*A.nii*'));
    end
    
    if isempty(A_files)
        error('Could not find A map file (*bc_*A.nii*) in %s', folder_path);
    end
    
    % Load A volume
    A_info = niftiinfo(fullfile(A_files(1).folder, A_files(1).name));
    A_vol = A_info.MultiplicativeScaling * ...
            (double(niftiread(A_info)) + A_info.AdditiveOffset);
end

function img = extract_slice_from_volume(vol, slice_num, view_type, vol_size)
%EXTRACT_SLICE_FROM_VOLUME Extract 2D slice from 3D volume based on view type
    
    switch lower(view_type)
        case 'coronal'
            if slice_num < 1 || slice_num > vol_size(2)
                error('Coronal slice number %d out of range (1-%d)', slice_num, vol_size(2));
            end
            img = squeeze(vol(:, slice_num, :));
            
        case 'sagittal'
            if slice_num < 1 || slice_num > vol_size(1)
                error('Sagittal slice number %d out of range (1-%d)', slice_num, vol_size(1));
            end
            img = squeeze(vol(slice_num, :, :));
            
        case 'transversal'
            if slice_num < 1 || slice_num > vol_size(3)
                error('Transversal slice number %d out of range (1-%d)', slice_num, vol_size(3));
            end
            img = squeeze(vol(:, :, slice_num));
            
        otherwise
            error('Unknown view type: %s', view_type);
    end
    
    % Ensure 2D
    if ndims(img) > 2
        img = img(:, :, 1);
    end
end

function brain_mask = load_brain_mask(timepoint_path, ref_size)
%LOAD_BRAIN_MASK Load brain mask from first timepoint
%   Tries to load from tissue_classes folder, or creates from c1, c2, c3, c4
    
    brain_mask = [];
    
    % First, try to find existing brain mask in tissue_classes folder
    tissue_class_folder = fullfile(timepoint_path, 'tissue_classes');
    
    if exist(tissue_class_folder, 'dir')
        % Look for brain mask files
        mask_files = dir(fullfile(tissue_class_folder, '*brain*mask*.nii*'));
        if isempty(mask_files)
            mask_files = dir(fullfile(tissue_class_folder, '*Brain*Mask*.nii*'));
        end
        
        if ~isempty(mask_files)
            mask_info = niftiinfo(fullfile(mask_files(1).folder, mask_files(1).name));
            brain_mask = mask_info.MultiplicativeScaling * ...
                        (double(niftiread(mask_info)) + mask_info.AdditiveOffset);
            brain_mask = brain_mask > 0.5;  % Binarize
            fprintf('  Loaded brain mask from: %s\n', mask_files(1).name);
        end
    end
    
    % If no mask found, create from tissue classes
    if isempty(brain_mask) || ~isequal(size(brain_mask), ref_size)
        fprintf('  Creating brain mask from tissue classes...\n');
        
        if exist(tissue_class_folder, 'dir')
            % Load c1, c2, c3
            c1_file = dir(fullfile(tissue_class_folder, 'c1*.nii*'));
            c2_file = dir(fullfile(tissue_class_folder, 'c2*.nii*'));
            c3_file = dir(fullfile(tissue_class_folder, 'c3*.nii*'));
            c4_file = dir(fullfile(tissue_class_folder, 'c4*.nii*'));
            
            if ~isempty(c1_file) && ~isempty(c2_file) && ~isempty(c3_file)
                c1_info = niftiinfo(fullfile(c1_file(1).folder, c1_file(1).name));
                c1_vol = c1_info.MultiplicativeScaling * ...
                         (double(niftiread(c1_info)) + c1_info.AdditiveOffset);
                
                c2_info = niftiinfo(fullfile(c2_file(1).folder, c2_file(1).name));
                c2_vol = c2_info.MultiplicativeScaling * ...
                         (double(niftiread(c2_info)) + c2_info.AdditiveOffset);
                
                c3_info = niftiinfo(fullfile(c3_file(1).folder, c3_file(1).name));
                c3_vol = c3_info.MultiplicativeScaling * ...
                         (double(niftiread(c3_info)) + c3_info.AdditiveOffset);
                
                % Sum c1, c2, c3
                sum_tissue = c1_vol + c2_vol + c3_vol;
                
                % If c4 exists, add it
                if ~isempty(c4_file)
                    c4_info = niftiinfo(fullfile(c4_file(1).folder, c4_file(1).name));
                    c4_vol = c4_info.MultiplicativeScaling * ...
                             (double(niftiread(c4_info)) + c4_info.AdditiveOffset);
                    
                    % Check for "OutsideAreasToRemove" or "c4 remove outside area" file
                    outside_remove_files = dir(fullfile(tissue_class_folder, '*Outside*Remove*.nii*'));
                    if isempty(outside_remove_files)
                        outside_remove_files = dir(fullfile(tissue_class_folder, '*remove*outside*.nii*'));
                    end
                    
                    if ~isempty(outside_remove_files)
                        outside_info = niftiinfo(fullfile(outside_remove_files(1).folder, outside_remove_files(1).name));
                        outside_vol = outside_info.MultiplicativeScaling * ...
                                      (double(niftiread(outside_info)) + outside_info.AdditiveOffset);
                        % Remove areas marked for removal from c4
                        c4_vol(outside_vol > 0.5) = 0;
                        fprintf('  Removed outside areas from c4\n');
                    end
                    
                    sum_tissue = sum_tissue + c4_vol;
                end
                
                % Create mask: threshold at 0.8
                brain_mask = sum_tissue > 0.8;
                
                % Clean up: keep only largest connected component
                CC = bwconncomp(brain_mask, 6);
                if CC.NumObjects > 0
                    numPixels = cellfun(@numel, CC.PixelIdxList);
                    [~, idx] = max(numPixels);
                    brain_mask_cleaned = zeros(size(brain_mask));
                    brain_mask_cleaned(CC.PixelIdxList{idx}) = 1;
                    brain_mask = brain_mask_cleaned;
                end
                
                if ~isempty(c4_file)
                    fprintf('  Created brain mask from c1+c2+c3+c4\n');
                else
                    fprintf('  Created brain mask from c1+c2+c3\n');
                end
            else
                error('Could not find c1, c2, c3 files in %s', tissue_class_folder);
            end
        else
            error('tissue_classes folder not found in %s', timepoint_path);
        end
    end
    
    % Ensure mask size matches reference size
    if ~isequal(size(brain_mask), ref_size)
        warning('Brain mask size (%s) does not match reference size (%s). Resizing mask...', ...
            mat2str(size(brain_mask)), mat2str(ref_size));
        brain_mask = imresize3(double(brain_mask), ref_size, 'nearest') > 0.5;
    end
    
    % Ensure logical type
    brain_mask = logical(brain_mask);
end
