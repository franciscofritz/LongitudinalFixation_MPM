function corr_results = apply_y_deformations_and_correlate_invivo(brain_folders, invivo_path, registered_data_path, output_dir, do_plot)
%APPLY_Y_DEFORMATIONS_AND_CORRELATE_INVIVO
%   Correlate already-registered ex vivo data (from register_first_insitu_to_mni.sh)
%   with in vivo 3T data. Computes mean across all registered specimens and
%   performs whole-brain correlation using orthogonal distance regression.
%
%   INPUT
%       brain_folders      : cell array of full paths to brain folders
%                           (e.g. {'Brain1','Brain2','Brain3','Brain6'})
%       invivo_path        : path to Code/InVivo_3T folder containing mean_R1.nii,
%                           mean_R2s.nii, mean_MTsat.nii
%       registered_data_path : path to Results/InSitu2MNI folder containing
%                           registered images from register_first_insitu_to_mni.sh
%       output_dir         : (optional) directory to save results
%       do_plot           : (optional) logical, whether to generate figures. Default: true.
%
%   OUTPUT
%       corr_results : struct with correlation statistics between ex vivo
%                      (mean across specimens and per-brain) and in vivo data
%                      Structure includes:
%                      - R1, R2s, MTsat: whole-brain correlations (mean ex vivo)
%                      - per_brain: per-brain correlations with tissue-class-specific
%                      - tissue_classes: tissue-class-specific correlations (mean ex vivo)
%
%   Example:
%       brain_list = {fullfile(pwd,'Brain1'), fullfile(pwd,'Brain2'), ...
%                     fullfile(pwd,'Brain3'), fullfile(pwd,'Brain6')};
%       invivo = fullfile(pwd,'Code','InVivo_3T');
%       registered = fullfile(pwd,'Results','InSitu2MNI');
%       results = apply_y_deformations_and_correlate_invivo(brain_list, invivo, registered);
%       results = apply_y_deformations_and_correlate_invivo(brain_list, invivo, registered, [], false);  % No plots

    if nargin < 4
        output_dir = fullfile(pwd,'Results','ExVivo2MNI_Correlations');
    end
    
    if nargin < 5
        do_plot = true;
    end
    
    fprintf('============================================================\n');
    fprintf('CORRELATE REGISTERED EX VIVO WITH IN VIVO DATA\n');
    fprintf('============================================================\n');
    
    if ~exist(output_dir,'dir')
        fprintf('[1/6] Creating output directory: %s\n', output_dir);
        mkdir(output_dir);
    else
        fprintf('[1/6] Output directory exists: %s\n', output_dir);
    end

    % Convert single string to cell array
    if ischar(brain_folders) || isstring(brain_folders)
        brain_folders = {char(brain_folders)};
    end

    % Load in vivo reference images
    fprintf('[2/6] Loading in vivo reference images...\n');
    invivo_R1_file = fullfile(invivo_path,'mean_R1.nii');
    invivo_R2s_file = fullfile(invivo_path,'mean_R2s.nii');
    invivo_MTsat_file = fullfile(invivo_path,'mean_MTsat.nii');
    
    if ~exist(invivo_R1_file,'file')
        error('In vivo R1 file not found: %s', invivo_R1_file);
    end
    if ~exist(invivo_R2s_file,'file')
        error('In vivo R2s file not found: %s', invivo_R2s_file);
    end
    if ~exist(invivo_MTsat_file,'file')
        warning('In vivo MTsat file not found: %s. Will skip MTsat correlation.', invivo_MTsat_file);
        invivo_MTsat_file = '';
    end
    
    fprintf('  Loading: %s\n', invivo_R1_file);
    invivo_R1_info = niftiinfo(invivo_R1_file);
    invivo_R1 = invivo_R1_info.MultiplicativeScaling * ...
        (double(niftiread(invivo_R1_info)) + invivo_R1_info.AdditiveOffset);
    
    fprintf('  Loading: %s\n', invivo_R2s_file);
    invivo_R2s_info = niftiinfo(invivo_R2s_file);
    invivo_R2s = invivo_R2s_info.MultiplicativeScaling * ...
        (double(niftiread(invivo_R2s_info)) + invivo_R2s_info.AdditiveOffset);
    
    if ~isempty(invivo_MTsat_file)
        fprintf('  Loading: %s\n', invivo_MTsat_file);
        invivo_MTsat_info = niftiinfo(invivo_MTsat_file);
        invivo_MTsat = invivo_MTsat_info.MultiplicativeScaling * ...
            (double(niftiread(invivo_MTsat_info)) + invivo_MTsat_info.AdditiveOffset);
    else
        invivo_MTsat = [];
        invivo_MTsat_info = [];
    end
    
    fprintf('  In vivo images loaded. Size: %s\n', mat2str(size(invivo_R1)));
    
    % Load brain mask for in vivo data
    fprintf('[3/6] Loading brain masks...\n');
    invivo_mask_file = fullfile(invivo_path,'Segmentation','BrainMask_NoCSF.nii');
    if exist(invivo_mask_file,'file')
        fprintf('  Loading in vivo mask: %s\n', invivo_mask_file);
        mask_info = niftiinfo(invivo_mask_file);
        invivo_mask = double(niftiread(mask_info)) > 0.5;
        if ~isequal(size(invivo_mask), size(invivo_R1))
            invivo_mask = imresize3(invivo_mask, size(invivo_R1), 'nearest');
        end
    else
        warning('In vivo mask not found. Creating mask from non-zero voxels.');
        invivo_mask = (invivo_R1 > 0) & (invivo_R2s > 0) & ...
                     isfinite(invivo_R1) & isfinite(invivo_R2s);
        if ~isempty(invivo_MTsat)
            invivo_mask = invivo_mask & (invivo_MTsat > 0) & isfinite(invivo_MTsat);
        end
    end
    
    % Load and apply cerebellum removal mask
    cerebellum_mask_file = fullfile(invivo_path,'ToRemove_CerebellumInMNI.nii.gz');
    cerebellum_mask = [];
    has_cerebellum_mask = false;
    if exist(cerebellum_mask_file,'file')
        fprintf('  Loading cerebellum removal mask: %s\n', cerebellum_mask_file);
        [folder,name,ext] = fileparts(cerebellum_mask_file);
        if strcmpi(ext,'.gz')
            gunzip(cerebellum_mask_file,folder);
            nii_path = fullfile(folder,name);
        else
            nii_path = cerebellum_mask_file;
        end
        cerebellum_info = niftiinfo(nii_path);
        cerebellum_mask = double(niftiread(cerebellum_info)) > 0.5;
        if ~isequal(size(cerebellum_mask), size(invivo_R1))
            cerebellum_mask = imresize3(cerebellum_mask, size(invivo_R1), 'nearest');
        end
        % Remove cerebellum from brain mask
        invivo_mask = invivo_mask & ~cerebellum_mask;
        has_cerebellum_mask = true;
        fprintf('  Applied cerebellum removal mask. Remaining voxels: %d\n', sum(invivo_mask(:)));
    else
        warning('Cerebellum removal mask not found: %s. Proceeding without cerebellum removal.', cerebellum_mask_file);
    end
    
    % Load registered ex vivo images
    fprintf('[4/6] Loading registered ex vivo images...\n');
    num_brains = numel(brain_folders);
    all_exvivo_R1_vol = cell(num_brains, 1);
    all_exvivo_R2s_vol = cell(num_brains, 1);
    all_exvivo_MTsat_vol = cell(num_brains, 1);
    brain_names = cell(num_brains, 1);
    valid_brains = false(num_brains, 1);
    
    for b = 1:num_brains
        brain_folder = brain_folders{b};
        [~, brain_names{b}] = fileparts(brain_folder);
        
        fprintf('  Processing %s...\n', brain_names{b});
        
        % Find registered images in Results/InSitu2MNI/<BrainX>/
        brain_reg_dir = fullfile(registered_data_path, brain_names{b});
        if ~exist(brain_reg_dir,'dir')
            warning('Registered data folder not found: %s. Skipping.', brain_reg_dir);
            continue;
        end
        
        % Find files matching pattern: <date>_MNI_*.nii.gz
        r1_files = dir(fullfile(brain_reg_dir,'*_MNI_R1.nii.gz'));
        r2s_files = dir(fullfile(brain_reg_dir,'*_MNI_R2s_OLS.nii.gz'));
        mtsat_files = dir(fullfile(brain_reg_dir,'*_MNI_MTsat.nii.gz'));
        
        if isempty(r1_files) || isempty(r2s_files)
            warning('Registered R1 or R2* files not found for %s. Skipping.', brain_names{b});
            continue;
        end
        
        % Use the first file found (should only be one per brain)
        r1_file = fullfile(r1_files(1).folder, r1_files(1).name);
        r2s_file = fullfile(r2s_files(1).folder, r2s_files(1).name);
        
        fprintf('    Loading: %s\n', r1_files(1).name);
        r1_info = niftiinfo(r1_file);
        r1_vol = r1_info.MultiplicativeScaling * ...
            (double(niftiread(r1_info)) + r1_info.AdditiveOffset);
        
        fprintf('    Loading: %s\n', r2s_files(1).name);
        r2s_info = niftiinfo(r2s_file);
        r2s_vol = r2s_info.MultiplicativeScaling * ...
            (double(niftiread(r2s_info)) + r2s_info.AdditiveOffset);
        
        % Resample to match in vivo space if dimensions differ
        if ~isequal(size(r1_vol), size(invivo_R1))
            fprintf('    Resampling to match in vivo space...\n');
            r1_vol = imresize3(r1_vol, size(invivo_R1), 'linear');
            r2s_vol = imresize3(r2s_vol, size(invivo_R1), 'linear');
        end
        
        all_exvivo_R1_vol{b} = r1_vol;
        all_exvivo_R2s_vol{b} = r2s_vol;
        
        % Load MTsat if available
        if ~isempty(mtsat_files)
            mtsat_file = fullfile(mtsat_files(1).folder, mtsat_files(1).name);
            fprintf('    Loading: %s\n', mtsat_files(1).name);
            mtsat_info = niftiinfo(mtsat_file);
            mtsat_vol = mtsat_info.MultiplicativeScaling * ...
                (double(niftiread(mtsat_info)) + mtsat_info.AdditiveOffset);
            if ~isequal(size(mtsat_vol), size(invivo_R1))
                mtsat_vol = imresize3(mtsat_vol, size(invivo_R1), 'linear');
            end
            all_exvivo_MTsat_vol{b} = mtsat_vol;
        else
            all_exvivo_MTsat_vol{b} = [];
        end
        
        valid_brains(b) = true;
    end
    
    % Remove invalid brains
    all_exvivo_R1_vol = all_exvivo_R1_vol(valid_brains);
    all_exvivo_R2s_vol = all_exvivo_R2s_vol(valid_brains);
    all_exvivo_MTsat_vol = all_exvivo_MTsat_vol(valid_brains);
    brain_names = brain_names(valid_brains);
    valid_brain_indices = find(valid_brains);  % Store original indices for tissue class loading
    
    if isempty(all_exvivo_R1_vol)
        error('No valid registered ex vivo data found. Check registered_data_path.');
    end
    
    fprintf('  Loaded data from %d brain(s): %s\n', numel(all_exvivo_R1_vol), strjoin(brain_names, ', '));
    
    % Compute mean ex vivo maps across all specimens
    fprintf('[5/6] Computing mean ex vivo maps and correlations...\n');
    fprintf('  Computing mean across specimens...\n');
    
    num_valid = numel(all_exvivo_R1_vol);
    mean_exvivo_R1 = zeros(size(invivo_R1));
    mean_exvivo_R2s = zeros(size(invivo_R2s));
    mean_exvivo_MTsat = [];
    if ~isempty(invivo_MTsat) && any(~cellfun(@isempty, all_exvivo_MTsat_vol))
        mean_exvivo_MTsat = zeros(size(invivo_MTsat));
    end
    
    count_R1 = zeros(size(invivo_R1));
    count_R2s = zeros(size(invivo_R2s));
    count_MTsat = [];
    if ~isempty(mean_exvivo_MTsat)
        count_MTsat = zeros(size(invivo_MTsat));
    end
    
    for b = 1:num_valid
        valid_R1 = isfinite(all_exvivo_R1_vol{b}) & (all_exvivo_R1_vol{b} > 0);
        valid_R2s = isfinite(all_exvivo_R2s_vol{b}) & (all_exvivo_R2s_vol{b} > 0);
        
        mean_exvivo_R1(valid_R1) = mean_exvivo_R1(valid_R1) + all_exvivo_R1_vol{b}(valid_R1);
        mean_exvivo_R2s(valid_R2s) = mean_exvivo_R2s(valid_R2s) + all_exvivo_R2s_vol{b}(valid_R2s);
        
        count_R1(valid_R1) = count_R1(valid_R1) + 1;
        count_R2s(valid_R2s) = count_R2s(valid_R2s) + 1;
        
        if ~isempty(all_exvivo_MTsat_vol{b})
            valid_MTsat = isfinite(all_exvivo_MTsat_vol{b}) & (all_exvivo_MTsat_vol{b} > 0);
            mean_exvivo_MTsat(valid_MTsat) = mean_exvivo_MTsat(valid_MTsat) + all_exvivo_MTsat_vol{b}(valid_MTsat);
            count_MTsat(valid_MTsat) = count_MTsat(valid_MTsat) + 1;
        end
    end
    
    mean_exvivo_R1(count_R1 > 0) = mean_exvivo_R1(count_R1 > 0) ./ count_R1(count_R1 > 0);
    mean_exvivo_R2s(count_R2s > 0) = mean_exvivo_R2s(count_R2s > 0) ./ count_R2s(count_R2s > 0);
    mean_exvivo_R1(count_R1 == 0) = NaN;
    mean_exvivo_R2s(count_R2s == 0) = NaN;
    
    if ~isempty(mean_exvivo_MTsat)
        mean_exvivo_MTsat(count_MTsat > 0) = mean_exvivo_MTsat(count_MTsat > 0) ./ count_MTsat(count_MTsat > 0);
        mean_exvivo_MTsat(count_MTsat == 0) = NaN;
    end
    
    % Use template mask for both in vivo and ex vivo data
    fprintf('  Applying template mask to both datasets...\n');
    
    % Ensure mask is same size as images (should already be, but check)
    if ~isequal(size(invivo_mask), size(invivo_R1))
        invivo_mask = imresize3(invivo_mask, size(invivo_R1), 'nearest');
    end
    
    % Apply template mask to both datasets
    invivo_R1_masked = invivo_R1;
    invivo_R1_masked(~invivo_mask) = NaN;
    
    invivo_R2s_masked = invivo_R2s;
    invivo_R2s_masked(~invivo_mask) = NaN;
    
    if ~isempty(invivo_MTsat)
        invivo_MTsat_masked = invivo_MTsat;
        invivo_MTsat_masked(~invivo_mask) = NaN;
    else
        invivo_MTsat_masked = [];
    end
    
    mean_exvivo_R1_masked = mean_exvivo_R1;
    mean_exvivo_R1_masked(~invivo_mask) = NaN;
    
    mean_exvivo_R2s_masked = mean_exvivo_R2s;
    mean_exvivo_R2s_masked(~invivo_mask) = NaN;
    
    if ~isempty(mean_exvivo_MTsat)
        mean_exvivo_MTsat_masked = mean_exvivo_MTsat;
        mean_exvivo_MTsat_masked(~invivo_mask) = NaN;
    else
        mean_exvivo_MTsat_masked = [];
    end
    
    % Flatten data for correlation
    fprintf('  Computing correlations...\n');
    invivo_R1_vec = invivo_R1_masked(:);
    invivo_R2s_vec = invivo_R2s_masked(:);
    if ~isempty(invivo_MTsat_masked)
        invivo_MTsat_vec = invivo_MTsat_masked(:);
    else
        invivo_MTsat_vec = [];
    end
    
    mean_exvivo_R1_vec = mean_exvivo_R1_masked(:);
    mean_exvivo_R2s_vec = mean_exvivo_R2s_masked(:);
    if ~isempty(mean_exvivo_MTsat_masked)
        mean_exvivo_MTsat_vec = mean_exvivo_MTsat_masked(:);
    else
        mean_exvivo_MTsat_vec = [];
    end
    
    mask_vec = invivo_mask(:);
    
    % Compute correlations using ODR
    corr_results = struct();
    corr_results.info.brain_names = brain_names;
    corr_results.info.invivo_path = invivo_path;
    corr_results.info.registered_data_path = registered_data_path;
    corr_results.info.output_dir = output_dir;
    corr_results.info.n_specimens = num_valid;
    
    % R1 correlation
    valid_R1 = mask_vec & isfinite(mean_exvivo_R1_vec) & isfinite(invivo_R1_vec);
    if sum(valid_R1) > 100
        stats_R1 = local_fit_and_stats(invivo_R1_vec(valid_R1), mean_exvivo_R1_vec(valid_R1));
        corr_results.R1 = stats_R1;
        fprintf('\nR1 Correlation (whole brain):\n');
        fprintf('  Slope: %.4f (SE=%.4f, 95%% CI: [%.4f, %.4f]), Offset: %.4f (SE=%.4f, 95%% CI: [%.4f, %.4f])\n', ...
            stats_R1.slope, stats_R1.slope_SE, stats_R1.slope_CI(1), stats_R1.slope_CI(2), ...
            stats_R1.offset, stats_R1.offset_SE, stats_R1.offset_CI(1), stats_R1.offset_CI(2));
        fprintf('  r=%.4f, p=%.2e, n=%d\n', stats_R1.r, stats_R1.p, stats_R1.n);
    else
        warning('Too few valid voxels for R1 correlation.');
        corr_results.R1 = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                                 'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                                 'slope_SE',NaN,'offset_SE',NaN);
    end
    
    % R2* correlation
    valid_R2s = mask_vec & isfinite(mean_exvivo_R2s_vec) & isfinite(invivo_R2s_vec);
    if sum(valid_R2s) > 100
        stats_R2s = local_fit_and_stats(invivo_R2s_vec(valid_R2s), mean_exvivo_R2s_vec(valid_R2s));
        corr_results.R2s = stats_R2s;
        fprintf('\nR2* Correlation (whole brain):\n');
        fprintf('  Slope: %.4f (SE=%.4f, 95%% CI: [%.4f, %.4f]), Offset: %.4f (SE=%.4f, 95%% CI: [%.4f, %.4f])\n', ...
            stats_R2s.slope, stats_R2s.slope_SE, stats_R2s.slope_CI(1), stats_R2s.slope_CI(2), ...
            stats_R2s.offset, stats_R2s.offset_SE, stats_R2s.offset_CI(1), stats_R2s.offset_CI(2));
        fprintf('  r=%.4f, p=%.2e, n=%d\n', stats_R2s.r, stats_R2s.p, stats_R2s.n);
    else
        warning('Too few valid voxels for R2* correlation.');
        corr_results.R2s = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                                  'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                                  'slope_SE',NaN,'offset_SE',NaN);
    end
    
    % MTsat correlation (if available)
    if ~isempty(mean_exvivo_MTsat_vec) && ~isempty(invivo_MTsat_vec)
        valid_MTsat = mask_vec & isfinite(mean_exvivo_MTsat_vec) & isfinite(invivo_MTsat_vec);
        if sum(valid_MTsat) > 100
            stats_MTsat = local_fit_and_stats(invivo_MTsat_vec(valid_MTsat), mean_exvivo_MTsat_vec(valid_MTsat));
            corr_results.MTsat = stats_MTsat;
            fprintf('\nMTsat Correlation (whole brain):\n');
            fprintf('  Slope: %.4f (SE=%.4f, 95%% CI: [%.4f, %.4f]), Offset: %.4f (SE=%.4f, 95%% CI: [%.4f, %.4f])\n', ...
                stats_MTsat.slope, stats_MTsat.slope_SE, stats_MTsat.slope_CI(1), stats_MTsat.slope_CI(2), ...
                stats_MTsat.offset, stats_MTsat.offset_SE, stats_MTsat.offset_CI(1), stats_MTsat.offset_CI(2));
            fprintf('  r=%.4f, p=%.2e, n=%d\n', stats_MTsat.r, stats_MTsat.p, stats_MTsat.n);
        else
            warning('Too few valid voxels for MTsat correlation.');
            corr_results.MTsat = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                                       'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                                       'slope_SE',NaN,'offset_SE',NaN);
        end
    end
    
    % Store mean maps in results
    corr_results.mean_maps.exvivo_R1 = mean_exvivo_R1;
    corr_results.mean_maps.exvivo_R2s = mean_exvivo_R2s;
    corr_results.mean_maps.invivo_R1 = invivo_R1;
    corr_results.mean_maps.invivo_R2s = invivo_R2s;
    corr_results.mean_maps.brain_mask = invivo_mask;  % Template mask used for correlation
    if ~isempty(mean_exvivo_MTsat)
        corr_results.mean_maps.exvivo_MTsat = mean_exvivo_MTsat;
        corr_results.mean_maps.invivo_MTsat = invivo_MTsat;
    end
    
    % ---------------------------------------------------------------------
    % Create comparison figure (if requested)
    % ---------------------------------------------------------------------
    if do_plot
        fprintf('\nCreating comparison figure...\n');
        fig = figure('Position', [100, 100, 1400, 800], 'Color', 'w');
    
    % Get middle slice indices
    mid_sag = round(size(invivo_R1, 1) / 2);
    mid_cor = round(size(invivo_R1, 2) / 2);
    
    % Determine number of rows based on available contrasts
    n_contrasts = 2;  % R1 and R2*
    if ~isempty(mean_exvivo_MTsat)
        n_contrasts = 3;  % R1, R2*, and MTsat
    end
    
    % R1 maps
    subplot(n_contrasts, 4, 1);
    img = rot90(squeeze(invivo_R1(mid_sag, :, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('In Vivo R_1 (Sagittal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    clim_R1 = [0, prctile(invivo_R1(isfinite(invivo_R1) & invivo_R1 > 0), 99)];
    caxis(clim_R1);
    
    subplot(n_contrasts, 4, 2);
    img = rot90(squeeze(mean_exvivo_R1(mid_sag, :, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('Mean In Situ R_1 (Sagittal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    caxis(clim_R1);
    
    subplot(n_contrasts, 4, 3);
    img = rot90(squeeze(invivo_R1(:, mid_cor, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('In Vivo R_1 (Coronal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    caxis(clim_R1);
    
    subplot(n_contrasts, 4, 4);
    img = rot90(squeeze(mean_exvivo_R1(:, mid_cor, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('Mean In Situ R_1 (Coronal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    caxis(clim_R1);
    
    % R2* maps
    subplot(n_contrasts, 4, 5);
    img = rot90(squeeze(invivo_R2s(mid_sag, :, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('In Vivo R_2^* (Sagittal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    clim_R2s = [0, prctile(invivo_R2s(isfinite(invivo_R2s) & invivo_R2s > 0), 99)];
    caxis(clim_R2s);
    
    subplot(n_contrasts, 4, 6);
    img = rot90(squeeze(mean_exvivo_R2s(mid_sag, :, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('Mean In Situ R_2^* (Sagittal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    caxis(clim_R2s);
    
    subplot(n_contrasts, 4, 7);
    img = rot90(squeeze(invivo_R2s(:, mid_cor, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('In Vivo R_2^* (Coronal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    caxis(clim_R2s);
    
    subplot(n_contrasts, 4, 8);
    img = rot90(squeeze(mean_exvivo_R2s(:, mid_cor, :)), 1);  % Rotate 90° counterclockwise
    imagesc(img); axis image; axis off;
    title('Mean In Situ R_2^* (Coronal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
    colormap(gca, 'gray'); colorbar;
    caxis(clim_R2s);
    
    % MTsat maps (if available)
    if ~isempty(mean_exvivo_MTsat)
        subplot(n_contrasts, 4, 9);
        img = rot90(squeeze(invivo_MTsat(mid_sag, :, :)), 1);  % Rotate 90° counterclockwise
        imagesc(img); axis image; axis off;
        title('In Vivo MT_{sat} (Sagittal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
        colormap(gca, 'gray'); colorbar;
        clim_MTsat = [0, prctile(invivo_MTsat(isfinite(invivo_MTsat) & invivo_MTsat > 0), 99)];
        caxis(clim_MTsat);
        
        subplot(n_contrasts, 4, 10);
        img = rot90(squeeze(mean_exvivo_MTsat(mid_sag, :, :)), 1);  % Rotate 90° counterclockwise
        imagesc(img); axis image; axis off;
        title('Mean In Situ MT_{sat} (Sagittal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
        colormap(gca, 'gray'); colorbar;
        caxis(clim_MTsat);
        
        subplot(n_contrasts, 4, 11);
        img = rot90(squeeze(invivo_MTsat(:, mid_cor, :)), 1);  % Rotate 90° counterclockwise
        imagesc(img); axis image; axis off;
        title('In Vivo MT_{sat} (Coronal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
        colormap(gca, 'gray'); colorbar;
        caxis(clim_MTsat);
        
        subplot(n_contrasts, 4, 12);
        img = rot90(squeeze(mean_exvivo_MTsat(:, mid_cor, :)), 1);  % Rotate 90° counterclockwise
        imagesc(img); axis image; axis off;
        title('Mean In Situ MT_{sat} (Coronal)', 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'tex');
        colormap(gca, 'gray'); colorbar;
        caxis(clim_MTsat);
    end
    
        sgtitle('Comparison: In Vivo vs Mean Ex Vivo (MNI Space, Whole Brain)', ...
            'FontSize', 14, 'FontWeight', 'bold');
        
        % Save figure
        fig_file = fullfile(output_dir, 'mean_maps_comparison.svg');
        print(fig, fig_file, '-dsvg');
        fprintf('  Figure saved to: %s\n', fig_file);
    end  % End of first figure (mean maps)
    
    % Create correlation scatter plots (in vivo vs ex vivo) - only if do_plot
    if do_plot && exist('mask_cGM', 'var') && exist('mask_WM', 'var') && exist('mask_dGM', 'var')
        fprintf('\nCreating correlation plots...\n');
    
    % Determine number of contrasts for correlation plots
    n_corr_contrasts = 2;  % R1 and R2*
    if ~isempty(mean_exvivo_MTsat_vec) && ~isempty(invivo_MTsat_vec) && sum(valid_MTsat) > 100
        n_corr_contrasts = 3;  % R1, R2*, and MTsat
    end
    
    % Load tissue class probability maps and create tissue-specific correlations
    fprintf('\n[6/6] Loading in vivo tissue class probability maps...\n');
    
    % Default threshold for TPM to binary mask conversion
    tpm_threshold = 0.8;
    
    % Load in vivo TPMs from Segmentation folder
    segmentation_dir = fullfile(invivo_path, 'Segmentation');
    c1_file = fullfile(segmentation_dir, 'c1mean_MTsat_brain_masked.nii');  % cGM
    c2_file = fullfile(segmentation_dir, 'c2mean_MTsat_brain_masked.nii');  % WM
    c3_file = fullfile(segmentation_dir, 'c3mean_MTsat_brain_masked.nii');  % dGM
    
    if ~exist(c1_file, 'file') || ~exist(c2_file, 'file') || ~exist(c3_file, 'file')
        warning('In vivo tissue class TPM files not found in %s. Skipping tissue-specific correlations.', segmentation_dir);
        corr_results.tissue_classes = [];
    else
        fprintf('  Loading: c1mean_MTsat_brain_masked.nii (cGM)\n');
        c1_info = niftiinfo(c1_file);
        c1_tpm = c1_info.MultiplicativeScaling * ...
            (double(niftiread(c1_info)) + c1_info.AdditiveOffset);
        
        fprintf('  Loading: c2mean_MTsat_brain_masked.nii (WM)\n');
        c2_info = niftiinfo(c2_file);
        c2_tpm = c2_info.MultiplicativeScaling * ...
            (double(niftiread(c2_info)) + c2_info.AdditiveOffset);
        
        fprintf('  Loading: c3mean_MTsat_brain_masked.nii (dGM)\n');
        c3_info = niftiinfo(c3_file);
        c3_tpm = c3_info.MultiplicativeScaling * ...
            (double(niftiread(c3_info)) + c3_info.AdditiveOffset);
        
        % Resample to match in vivo space if dimensions differ
        if ~isequal(size(c1_tpm), size(invivo_R1))
            fprintf('  Resampling TPMs to match in vivo space...\n');
            c1_tpm = imresize3(c1_tpm, size(invivo_R1), 'linear');
            c2_tpm = imresize3(c2_tpm, size(invivo_R1), 'linear');
            c3_tpm = imresize3(c3_tpm, size(invivo_R1), 'linear');
        end
        
        % Apply cerebellum removal mask to TPMs if available
        if has_cerebellum_mask && ~isempty(cerebellum_mask)
            if ~isequal(size(cerebellum_mask), size(invivo_R1))
                cerebellum_mask = imresize3(cerebellum_mask, size(invivo_R1), 'nearest');
            end
            fprintf('  Removing cerebellum from TPMs...\n');
            c1_tpm(cerebellum_mask) = 0;
            c2_tpm(cerebellum_mask) = 0;
            c3_tpm(cerebellum_mask) = 0;
        end
        
        % Create tissue-specific binary masks using threshold
        fprintf('  Creating binary masks with threshold %.2f...\n', tpm_threshold);
        mask_cGM = (c1_tpm > tpm_threshold) & invivo_mask;
        mask_WM = (c2_tpm > tpm_threshold) & invivo_mask;
        mask_dGM = (c3_tpm > tpm_threshold) & invivo_mask;
        
        fprintf('  Voxel counts: cGM=%d, WM=%d, dGM=%d\n', ...
            sum(mask_cGM(:)), sum(mask_WM(:)), sum(mask_dGM(:)));
        
        % Compute tissue-specific correlations
        fprintf('\nComputing tissue-specific correlations...\n');
        
        % R1 correlations per tissue
        valid_R1_cGM = mask_cGM(:) & isfinite(mean_exvivo_R1_vec) & isfinite(invivo_R1_vec);
        valid_R1_WM = mask_WM(:) & isfinite(mean_exvivo_R1_vec) & isfinite(invivo_R1_vec);
        valid_R1_dGM = mask_dGM(:) & isfinite(mean_exvivo_R1_vec) & isfinite(invivo_R1_vec);
        
        stats_R1_cGM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                              'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                              'slope_SE',NaN,'offset_SE',NaN);
        stats_R1_WM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                             'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                             'slope_SE',NaN,'offset_SE',NaN);
        stats_R1_dGM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                              'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                              'slope_SE',NaN,'offset_SE',NaN);
        
        if sum(valid_R1_cGM) > 50
            stats_R1_cGM = local_fit_and_stats(invivo_R1_vec(valid_R1_cGM), mean_exvivo_R1_vec(valid_R1_cGM));
            fprintf('R1 cGM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                stats_R1_cGM.r, stats_R1_cGM.p, stats_R1_cGM.n, stats_R1_cGM.slope_SE, stats_R1_cGM.offset_SE);
        end
        if sum(valid_R1_WM) > 50
            stats_R1_WM = local_fit_and_stats(invivo_R1_vec(valid_R1_WM), mean_exvivo_R1_vec(valid_R1_WM));
            fprintf('R1 WM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                stats_R1_WM.r, stats_R1_WM.p, stats_R1_WM.n, stats_R1_WM.slope_SE, stats_R1_WM.offset_SE);
        end
        if sum(valid_R1_dGM) > 50
            stats_R1_dGM = local_fit_and_stats(invivo_R1_vec(valid_R1_dGM), mean_exvivo_R1_vec(valid_R1_dGM));
            fprintf('R1 dGM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                stats_R1_dGM.r, stats_R1_dGM.p, stats_R1_dGM.n, stats_R1_dGM.slope_SE, stats_R1_dGM.offset_SE);
        end
        
        % R2* correlations per tissue
        valid_R2s_cGM = mask_cGM(:) & isfinite(mean_exvivo_R2s_vec) & isfinite(invivo_R2s_vec);
        valid_R2s_WM = mask_WM(:) & isfinite(mean_exvivo_R2s_vec) & isfinite(invivo_R2s_vec);
        valid_R2s_dGM = mask_dGM(:) & isfinite(mean_exvivo_R2s_vec) & isfinite(invivo_R2s_vec);
        
        stats_R2s_cGM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                               'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                               'slope_SE',NaN,'offset_SE',NaN);
        stats_R2s_WM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                              'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                              'slope_SE',NaN,'offset_SE',NaN);
        stats_R2s_dGM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                               'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                               'slope_SE',NaN,'offset_SE',NaN);
        
        if sum(valid_R2s_cGM) > 50
            stats_R2s_cGM = local_fit_and_stats(invivo_R2s_vec(valid_R2s_cGM), mean_exvivo_R2s_vec(valid_R2s_cGM));
            fprintf('R2* cGM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                stats_R2s_cGM.r, stats_R2s_cGM.p, stats_R2s_cGM.n, stats_R2s_cGM.slope_SE, stats_R2s_cGM.offset_SE);
        end
        if sum(valid_R2s_WM) > 50
            stats_R2s_WM = local_fit_and_stats(invivo_R2s_vec(valid_R2s_WM), mean_exvivo_R2s_vec(valid_R2s_WM));
            fprintf('R2* WM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                stats_R2s_WM.r, stats_R2s_WM.p, stats_R2s_WM.n, stats_R2s_WM.slope_SE, stats_R2s_WM.offset_SE);
        end
        if sum(valid_R2s_dGM) > 50
            stats_R2s_dGM = local_fit_and_stats(invivo_R2s_vec(valid_R2s_dGM), mean_exvivo_R2s_vec(valid_R2s_dGM));
            fprintf('R2* dGM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                stats_R2s_dGM.r, stats_R2s_dGM.p, stats_R2s_dGM.n, stats_R2s_dGM.slope_SE, stats_R2s_dGM.offset_SE);
        end
        
        % MTsat correlations per tissue (if available)
        stats_MTsat_cGM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                                'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                                'slope_SE',NaN,'offset_SE',NaN);
        stats_MTsat_WM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                               'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                               'slope_SE',NaN,'offset_SE',NaN);
        stats_MTsat_dGM = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                                'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                                'slope_SE',NaN,'offset_SE',NaN);
        
        if ~isempty(mean_exvivo_MTsat_vec) && ~isempty(invivo_MTsat_vec)
            valid_MTsat_cGM = mask_cGM(:) & isfinite(mean_exvivo_MTsat_vec) & isfinite(invivo_MTsat_vec);
            valid_MTsat_WM = mask_WM(:) & isfinite(mean_exvivo_MTsat_vec) & isfinite(invivo_MTsat_vec);
            valid_MTsat_dGM = mask_dGM(:) & isfinite(mean_exvivo_MTsat_vec) & isfinite(invivo_MTsat_vec);
            
            if sum(valid_MTsat_cGM) > 50
                stats_MTsat_cGM = local_fit_and_stats(invivo_MTsat_vec(valid_MTsat_cGM), mean_exvivo_MTsat_vec(valid_MTsat_cGM));
                fprintf('MTsat cGM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                    stats_MTsat_cGM.r, stats_MTsat_cGM.p, stats_MTsat_cGM.n, stats_MTsat_cGM.slope_SE, stats_MTsat_cGM.offset_SE);
            end
            if sum(valid_MTsat_WM) > 50
                stats_MTsat_WM = local_fit_and_stats(invivo_MTsat_vec(valid_MTsat_WM), mean_exvivo_MTsat_vec(valid_MTsat_WM));
                fprintf('MTsat WM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                    stats_MTsat_WM.r, stats_MTsat_WM.p, stats_MTsat_WM.n, stats_MTsat_WM.slope_SE, stats_MTsat_WM.offset_SE);
            end
            if sum(valid_MTsat_dGM) > 50
                stats_MTsat_dGM = local_fit_and_stats(invivo_MTsat_vec(valid_MTsat_dGM), mean_exvivo_MTsat_vec(valid_MTsat_dGM));
                fprintf('MTsat dGM: r=%.4f, p=%.2e, n=%d, Slope SE=%.4f, Offset SE=%.4f\n', ...
                    stats_MTsat_dGM.r, stats_MTsat_dGM.p, stats_MTsat_dGM.n, stats_MTsat_dGM.slope_SE, stats_MTsat_dGM.offset_SE);
            end
        end
        
        % Store tissue-specific results (mean ex vivo)
        corr_results.tissue_classes.R1.cGM = stats_R1_cGM;
        corr_results.tissue_classes.R1.WM = stats_R1_WM;
        corr_results.tissue_classes.R1.dGM = stats_R1_dGM;
        corr_results.tissue_classes.R2s.cGM = stats_R2s_cGM;
        corr_results.tissue_classes.R2s.WM = stats_R2s_WM;
        corr_results.tissue_classes.R2s.dGM = stats_R2s_dGM;
        if ~isempty(mean_exvivo_MTsat)
            corr_results.tissue_classes.MTsat.cGM = stats_MTsat_cGM;
            corr_results.tissue_classes.MTsat.WM = stats_MTsat_WM;
            corr_results.tissue_classes.MTsat.dGM = stats_MTsat_dGM;
        end
    end
    
    % ---------------------------------------------------------------------
    % Per-brain correlations (each brain's ex vivo vs in vivo)
    % ---------------------------------------------------------------------
    fprintf('\n[7/7] Computing per-brain correlations (whole-brain and tissue-class-specific)...\n');
    corr_results.per_brain = struct();
    tissue_classes = {'dGM', 'cGM', 'WM'};
    
    % Load tissue masks if available (for per-brain tissue-class-specific correlations)
    has_tissue_masks = false;
    mask_cGM_vec = [];
    mask_WM_vec = [];
    mask_dGM_vec = [];
    if exist('mask_cGM', 'var') && exist('mask_WM', 'var') && exist('mask_dGM', 'var')
        has_tissue_masks = true;
        mask_cGM_vec = mask_cGM(:);
        mask_WM_vec = mask_WM(:);
        mask_dGM_vec = mask_dGM(:);
    end
    
    for b = 1:num_valid
        brain_name = brain_names{b};
        fprintf('  Processing %s...\n', brain_name);
        
        % Apply mask to this brain's ex vivo data
        exvivo_R1_b = all_exvivo_R1_vol{b};
        exvivo_R2s_b = all_exvivo_R2s_vol{b};
        exvivo_MTsat_b = [];
        if ~isempty(all_exvivo_MTsat_vol{b})
            exvivo_MTsat_b = all_exvivo_MTsat_vol{b};
        end
        
        % Resample if needed
        if ~isequal(size(exvivo_R1_b), size(invivo_R1))
            exvivo_R1_b = imresize3(exvivo_R1_b, size(invivo_R1), 'linear');
            exvivo_R2s_b = imresize3(exvivo_R2s_b, size(invivo_R1), 'linear');
            if ~isempty(exvivo_MTsat_b)
                exvivo_MTsat_b = imresize3(exvivo_MTsat_b, size(invivo_R1), 'linear');
            end
        end
        
        % Apply mask
        exvivo_R1_b(~invivo_mask) = NaN;
        exvivo_R2s_b(~invivo_mask) = NaN;
        if ~isempty(exvivo_MTsat_b)
            exvivo_MTsat_b(~invivo_mask) = NaN;
        end
        
        % Flatten
        exvivo_R1_vec_b = exvivo_R1_b(:);
        exvivo_R2s_vec_b = exvivo_R2s_b(:);
        if ~isempty(exvivo_MTsat_b)
            exvivo_MTsat_vec_b = exvivo_MTsat_b(:);
        else
            exvivo_MTsat_vec_b = [];
        end
        
        % Initialize per-brain structure
        corr_results.per_brain(b).name = brain_name;
        
        % Whole-brain correlations per brain
        valid_R1_b = mask_vec & isfinite(exvivo_R1_vec_b) & isfinite(invivo_R1_vec) & (exvivo_R1_vec_b > 0) & (invivo_R1_vec > 0);
        if sum(valid_R1_b) > 100
            corr_results.per_brain(b).R1 = local_fit_and_stats(invivo_R1_vec(valid_R1_b), exvivo_R1_vec_b(valid_R1_b));
            fprintf('    R₁ whole-brain: r=%.3f, n=%d\n', corr_results.per_brain(b).R1.r, corr_results.per_brain(b).R1.n);
        end
        
        valid_R2s_b = mask_vec & isfinite(exvivo_R2s_vec_b) & isfinite(invivo_R2s_vec) & (exvivo_R2s_vec_b > 0) & (invivo_R2s_vec > 0);
        if sum(valid_R2s_b) > 100
            corr_results.per_brain(b).R2s = local_fit_and_stats(invivo_R2s_vec(valid_R2s_b), exvivo_R2s_vec_b(valid_R2s_b));
            fprintf('    R₂* whole-brain: r=%.3f, n=%d\n', corr_results.per_brain(b).R2s.r, corr_results.per_brain(b).R2s.n);
        end
        
        if ~isempty(exvivo_MTsat_vec_b)
            valid_MTsat_b = mask_vec & isfinite(exvivo_MTsat_vec_b) & isfinite(invivo_MTsat_vec) & (exvivo_MTsat_vec_b > 0) & (invivo_MTsat_vec > 0);
            if sum(valid_MTsat_b) > 100
                corr_results.per_brain(b).MTsat = local_fit_and_stats(invivo_MTsat_vec(valid_MTsat_b), exvivo_MTsat_vec_b(valid_MTsat_b));
                fprintf('    MT_{sat} whole-brain: r=%.3f, n=%d\n', corr_results.per_brain(b).MTsat.r, corr_results.per_brain(b).MTsat.n);
            end
        end
        
        % Tissue-class-specific correlations per brain
        if has_tissue_masks
            for t = 1:numel(tissue_classes)
                tissue = tissue_classes{t};
                switch tissue
                    case 'cGM'
                        tissue_mask_vec = mask_cGM_vec;
                    case 'WM'
                        tissue_mask_vec = mask_WM_vec;
                    case 'dGM'
                        tissue_mask_vec = mask_dGM_vec;
                end
                
                % R1 tissue-specific
                valid_R1_tissue = valid_R1_b & tissue_mask_vec;
                if sum(valid_R1_tissue) > 50
                    corr_results.per_brain(b).R1.(tissue) = local_fit_and_stats(invivo_R1_vec(valid_R1_tissue), exvivo_R1_vec_b(valid_R1_tissue));
                    fprintf('      R₁ %s: r=%.3f, n=%d\n', tissue, corr_results.per_brain(b).R1.(tissue).r, corr_results.per_brain(b).R1.(tissue).n);
                end
                
                % R2* tissue-specific
                valid_R2s_tissue = valid_R2s_b & tissue_mask_vec;
                if sum(valid_R2s_tissue) > 50
                    corr_results.per_brain(b).R2s.(tissue) = local_fit_and_stats(invivo_R2s_vec(valid_R2s_tissue), exvivo_R2s_vec_b(valid_R2s_tissue));
                    fprintf('      R₂* %s: r=%.3f, n=%d\n', tissue, corr_results.per_brain(b).R2s.(tissue).r, corr_results.per_brain(b).R2s.(tissue).n);
                end
                
                % MTsat tissue-specific
                if ~isempty(exvivo_MTsat_vec_b)
                    valid_MTsat_tissue = valid_MTsat_b & tissue_mask_vec;
                    if sum(valid_MTsat_tissue) > 50
                        corr_results.per_brain(b).MTsat.(tissue) = local_fit_and_stats(invivo_MTsat_vec(valid_MTsat_tissue), exvivo_MTsat_vec_b(valid_MTsat_tissue));
                        fprintf('      MT_{sat} %s: r=%.3f, n=%d\n', tissue, corr_results.per_brain(b).MTsat.(tissue).r, corr_results.per_brain(b).MTsat.(tissue).n);
                    end
                end
            end
        end
    end
    
    % -------------------------------------------------------------------------
    % Create figures (if requested)
    % -------------------------------------------------------------------------
    if do_plot
        % Create comparison figure
        fprintf('\nCreating comparison figure...\n');
        
        % Prepare tissue masks for crosses (order: WM, cGM, dGM)
        tissue_masks_3d = {mask_WM, mask_cGM, mask_dGM};
        tissue_labels = {'WM', 'cGM', 'dGM'};
        % High contrast colors: cyan, magenta, yellow
        tissue_colors = {[0, 1, 1], [1, 0, 1], [1, 1, 0]};
        
        % Determine number of contrasts for correlation plots
        n_corr_contrasts = 2;  % R1 and R2*
        if ~isempty(mean_exvivo_MTsat_vec) && ~isempty(invivo_MTsat_vec) && sum(valid_MTsat) > 100
            n_corr_contrasts = 3;  % R1, R2*, and MTsat
        end
        
        % Create correlation figure
        fig_name_corr = 'In Vivo vs In Situ Correlation (MNI Space, Whole Brain)';
        [fig_corr, t_corr, plot_pos_corr] = setup_figure_with_tiledlayout(1, n_corr_contrasts, [100 100 1200 600], fig_name_corr);
        
        % R1 correlation plot
        ax_R1 = nexttile(t_corr);
        % Convert 3D tissue masks to vectors matching valid_R1
        tissue_masks_R1 = cell(size(tissue_masks_3d));
        for t_idx = 1:numel(tissue_masks_3d)
            tissue_masks_R1{t_idx} = tissue_masks_3d{t_idx}(:);
        end
        local_scatter_kde_plot_corr(invivo_R1_vec(valid_R1), mean_exvivo_R1_vec(valid_R1), ...
                                    stats_R1, 'R_1', ax_R1, 'R1', tissue_masks_R1, tissue_labels, tissue_colors, valid_R1);
        
        % R2* correlation plot
        ax_R2s = nexttile(t_corr);
        % Convert 3D tissue masks to vectors matching valid_R2s
        tissue_masks_R2s = cell(size(tissue_masks_3d));
        for t_idx = 1:numel(tissue_masks_3d)
            tissue_masks_R2s{t_idx} = tissue_masks_3d{t_idx}(:);
        end
        local_scatter_kde_plot_corr(invivo_R2s_vec(valid_R2s), mean_exvivo_R2s_vec(valid_R2s), ...
                                    stats_R2s, 'R_2^*', ax_R2s, 'R2s', tissue_masks_R2s, tissue_labels, tissue_colors, valid_R2s);
        
        % MTsat correlation plot (if available)
        if n_corr_contrasts == 3
            ax_MTsat = nexttile(t_corr);
            % Convert 3D tissue masks to vectors matching valid_MTsat
            tissue_masks_MTsat = cell(size(tissue_masks_3d));
            for t_idx = 1:numel(tissue_masks_3d)
                tissue_masks_MTsat{t_idx} = tissue_masks_3d{t_idx}(:);
            end
            local_scatter_kde_plot_corr(invivo_MTsat_vec(valid_MTsat), mean_exvivo_MTsat_vec(valid_MTsat), ...
                                        stats_MTsat, 'MT_{sat}', ax_MTsat, 'MTsat', tissue_masks_MTsat, tissue_labels, tissue_colors, valid_MTsat);
            % Add colorbar for KDE (place south outside)
            cb_corr = colorbar(ax_MTsat, 'southoutside');
        else
            % Add colorbar for KDE (place south outside)
            cb_corr = colorbar(ax_R2s, 'southoutside');
        end
        cb_corr.Label.String = 'Probability density estimate';
        
        % Set font sizes
        set(findobj(fig_corr, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
        set(fig_corr, 'Position', plot_pos_corr);
        
        % Save correlation figure
        fig_corr_file = fullfile(output_dir, 'correlation_scatter_plots.svg');
        print(fig_corr, fig_corr_file, '-dsvg');
        fprintf('  Correlation plots saved to: %s\n', fig_corr_file);
        end  % End of tissue classes block
    else
        fprintf('\nSkipping figure generation (do_plot = false).\n');
    end
    
    % -------------------------------------------------------------------------
    % Create tissue-specific correlation figure (if requested and tissue masks available)
    % -------------------------------------------------------------------------
    if do_plot && exist('mask_cGM', 'var') && exist('mask_WM', 'var') && exist('mask_dGM', 'var')
        fprintf('\nCreating tissue-specific correlation plots...\n');
        
        % Determine number of contrasts
        n_tissue_contrasts = 2;  % R1 and R2*
        if ~isempty(mean_exvivo_MTsat_vec) && ~isempty(invivo_MTsat_vec)
            n_tissue_contrasts = 3;  % R1, R2*, and MTsat
        end
        
        % Create figure with 3 columns (cGM, WM, dGM) per contrast
        fig_name_tissue = 'In Vivo vs In Situ Correlation by Tissue Class (MNI Space)';
        [fig_tissue, t_tissue, plot_pos_tissue] = setup_figure_with_tiledlayout(n_tissue_contrasts, 3, [100 100 1800 1200], fig_name_tissue);
        
        % R1 correlations by tissue
        ax_R1_cGM = nexttile(t_tissue);
        local_scatter_kde_plot_corr(invivo_R1_vec(valid_R1_cGM), mean_exvivo_R1_vec(valid_R1_cGM), ...
                                    stats_R1_cGM, 'R_1 (cGM)', ax_R1_cGM, 'R1');
        
        ax_R1_WM = nexttile(t_tissue);
        local_scatter_kde_plot_corr(invivo_R1_vec(valid_R1_WM), mean_exvivo_R1_vec(valid_R1_WM), ...
                                    stats_R1_WM, 'R_1 (WM)', ax_R1_WM, 'R1');
        
        ax_R1_dGM = nexttile(t_tissue);
        local_scatter_kde_plot_corr(invivo_R1_vec(valid_R1_dGM), mean_exvivo_R1_vec(valid_R1_dGM), ...
                                    stats_R1_dGM, 'R_1 (dGM)', ax_R1_dGM, 'R1');
        
        % R2* correlations by tissue
        ax_R2s_cGM = nexttile(t_tissue);
        local_scatter_kde_plot_corr(invivo_R2s_vec(valid_R2s_cGM), mean_exvivo_R2s_vec(valid_R2s_cGM), ...
                                     stats_R2s_cGM, 'R_2^* (cGM)', ax_R2s_cGM, 'R2s');
        
        ax_R2s_WM = nexttile(t_tissue);
        local_scatter_kde_plot_corr(invivo_R2s_vec(valid_R2s_WM), mean_exvivo_R2s_vec(valid_R2s_WM), ...
                                     stats_R2s_WM, 'R_2^* (WM)', ax_R2s_WM, 'R2s');
        
        ax_R2s_dGM = nexttile(t_tissue);
        local_scatter_kde_plot_corr(invivo_R2s_vec(valid_R2s_dGM), mean_exvivo_R2s_vec(valid_R2s_dGM), ...
                                     stats_R2s_dGM, 'R_2^* (dGM)', ax_R2s_dGM, 'R2s');
        
        % MTsat correlations by tissue (if available)
        if n_tissue_contrasts == 3
            ax_MTsat_cGM = nexttile(t_tissue);
            local_scatter_kde_plot_corr(invivo_MTsat_vec(valid_MTsat_cGM), mean_exvivo_MTsat_vec(valid_MTsat_cGM), ...
                                        stats_MTsat_cGM, 'MT_{sat} (cGM)', ax_MTsat_cGM, 'MTsat');
            
            ax_MTsat_WM = nexttile(t_tissue);
            local_scatter_kde_plot_corr(invivo_MTsat_vec(valid_MTsat_WM), mean_exvivo_MTsat_vec(valid_MTsat_WM), ...
                                        stats_MTsat_WM, 'MT_{sat} (WM)', ax_MTsat_WM, 'MTsat');
            
            ax_MTsat_dGM = nexttile(t_tissue);
            local_scatter_kde_plot_corr(invivo_MTsat_vec(valid_MTsat_dGM), mean_exvivo_MTsat_vec(valid_MTsat_dGM), ...
                                        stats_MTsat_dGM, 'MT_{sat} (dGM)', ax_MTsat_dGM, 'MTsat');
            
            % Add colorbar for KDE (place south outside on last subplot)
            cb_tissue = colorbar(ax_MTsat_dGM, 'southoutside');
        else
            % Add colorbar for KDE (place south outside on last subplot)
            cb_tissue = colorbar(ax_R2s_dGM, 'southoutside');
        end
        cb_tissue.Label.String = 'Probability density estimate';
        
        % Set font sizes
        set(findobj(fig_tissue, 'type', 'axes'), 'FontSize', 18, 'FontWeight', 'bold');
        set(fig_tissue, 'Position', plot_pos_tissue);
        
        % Save tissue-specific correlation figure
        fig_tissue_file = fullfile(output_dir, 'correlation_scatter_plots_tissue_classes.svg');
        print(fig_tissue, fig_tissue_file, '-dsvg');
        fprintf('  Tissue-specific correlation plots saved to: %s\n', fig_tissue_file);
    end
    
    % Save mean maps
    fprintf('  Saving mean ex vivo maps...\n');
    mean_R1_file = fullfile(output_dir, 'mean_exvivo_R1_MNI.nii');
    mean_R2s_file = fullfile(output_dir, 'mean_exvivo_R2s_MNI.nii');
    
    % Cast data to single precision
    mean_R1_data = cast(mean_exvivo_R1, 'single');
    mean_R2s_data = cast(mean_exvivo_R2s, 'single');
    
    % Write files using SPM (more flexible with headers)
    vol_R1 = spm_vol(invivo_R1_file);
    vol_R1.fname = mean_R1_file;
    vol_R1.dt = [spm_type('float32') 0];  % single precision
    spm_write_vol(vol_R1, mean_R1_data);
    
    vol_R2s = spm_vol(invivo_R2s_file);
    vol_R2s.fname = mean_R2s_file;
    vol_R2s.dt = [spm_type('float32') 0];  % single precision
    spm_write_vol(vol_R2s, mean_R2s_data);
    
    fprintf('    Saved: %s\n', mean_R1_file);
    fprintf('    Saved: %s\n', mean_R2s_file);
    
    if ~isempty(mean_exvivo_MTsat)
        mean_MTsat_file = fullfile(output_dir, 'mean_exvivo_MTsat_MNI.nii');
        mean_MTsat_data = cast(mean_exvivo_MTsat, 'single');
        vol_MTsat = spm_vol(invivo_MTsat_file);
        vol_MTsat.fname = mean_MTsat_file;
        vol_MTsat.dt = [spm_type('float32') 0];
        spm_write_vol(vol_MTsat, mean_MTsat_data);
        fprintf('    Saved: %s\n', mean_MTsat_file);
    end
    
    % Save results
    fprintf('\nSaving results...\n');
    results_file = fullfile(output_dir, 'correlation_results.mat');
    save(results_file, 'corr_results');
    fprintf('Results saved to: %s\n', results_file);
    
    if ~do_plot
        fprintf('\nNote: Figures were not generated (do_plot = false).\n');
    end
    
    fprintf('\n============================================================\n');
    fprintf('ANALYSIS COMPLETE\n');
    fprintf('============================================================\n');
end

function out = local_fit_and_stats(x, y)
%LOCAL_FIT_AND_STATS  Orthogonal Distance Regression (ODR) + correlation.
%   Uses Total Least Squares (TLS) / Orthogonal Distance Regression (ODR)
%   via Singular Value Decomposition (SVD) to estimate slope and offset.
%   This method minimizes the perpendicular distance from points to the
%   regression line, accounting for errors in both x and y variables.
%   Also computes Pearson correlation and significance.
%   Input: x, y are column vectors of data points.
%   Output: Includes 95% confidence intervals for slope and offset.

    out = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                 'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                 'slope_SE',NaN,'offset_SE',NaN);

    if isempty(x) || isempty(y) || numel(x) ~= numel(y)
        return;
    end

    valid = ~isnan(x) & ~isnan(y) & isfinite(x) & isfinite(y);
    if ~any(valid)
        return;
    end

    x = x(valid);
    y = y(valid);
    n = numel(x);

    % Center data
    mx = mean(x);
    my = mean(y);
    X = [x-mx, y-my];

    % Total least squares via SVD
    [~,~,V] = svd(X,0);
    v = V(:,end);
    % Line in centered coordinates: v1*(Xc) + v2*(Yc) = 0
    % Convert to y = a*x + b form
    if abs(v(2)) < eps
        a = Inf;
        b = NaN;
        out.slope = a;
        out.offset = b;
        return;
    else
        a = -v(1)/v(2);
        b = my - a*mx;
    end

    % Pearson correlation and p-value
    C = corrcoef(x,y);
    r = C(1,2);
    if n > 2 && ~isnan(r)
        t_stat = r*sqrt((n-2)/(1-r^2));
        out.p = 2 * (1 - tcdf(abs(t_stat), n-2));
    else
        out.p = NaN;
    end

    % Calculate perpendicular residuals (orthogonal distances to the line)
    % Distance from point (x_i, y_i) to line y = a*x + b
    % Perpendicular distance = |a*x_i - y_i + b| / sqrt(a^2 + 1)
    y_pred = a * x + b;
    perp_distances = abs(a*x - y + b) / sqrt(a^2 + 1);
    
    % Estimate residual variance (mean squared perpendicular distance)
    % Degrees of freedom: n - 2 (for 2 parameters: slope and offset)
    if n > 2
        residual_variance = sum(perp_distances.^2) / (n - 2);
        residual_std = sqrt(residual_variance);
    else
        residual_std = NaN;
    end

    % Calculate standard errors for slope and offset
    % For ODR, we use the design matrix approach with proper scaling
    if n > 2 && isfinite(a) && isfinite(residual_std) && ~isnan(residual_std)
        % Design matrix: [x, ones(n,1)]
        D = [x, ones(n,1)];
        
        % For ODR, we need to account for errors in both x and y
        % Approximate covariance matrix using the residual variance
        % and the inverse of the design matrix
        try
            % Covariance matrix of parameters
            % For ODR, we use a modified approach that accounts for errors in both variables
            % The covariance is approximately: sigma^2 * inv(D'*D) with adjustment
            DtD = D' * D;
            if cond(DtD) < 1e12  % Check for numerical stability
                cov_params = residual_variance * inv(DtD);
                
                % Standard errors (square root of diagonal)
                se_slope = sqrt(cov_params(1,1));
                se_offset = sqrt(cov_params(2,2));
                
                % 95% confidence intervals using t-distribution (n-2 degrees of freedom)
                t_critical = tinv(0.975, n-2);  % 97.5th percentile for 95% CI
                
                slope_CI = [a - t_critical * se_slope, a + t_critical * se_slope];
                offset_CI = [b - t_critical * se_offset, b + t_critical * se_offset];
                
                out.slope_SE = se_slope;
                out.offset_SE = se_offset;
                out.slope_CI = slope_CI;
                out.offset_CI = offset_CI;
            else
                % Numerical instability
                out.slope_SE = NaN;
                out.offset_SE = NaN;
                out.slope_CI = [NaN NaN];
                out.offset_CI = [NaN NaN];
            end
        catch
            % If calculation fails, set to NaN
            out.slope_SE = NaN;
            out.offset_SE = NaN;
            out.slope_CI = [NaN NaN];
            out.offset_CI = [NaN NaN];
        end
    else
        out.slope_SE = NaN;
        out.offset_SE = NaN;
        out.slope_CI = [NaN NaN];
        out.offset_CI = [NaN NaN];
    end

    out.slope  = a;
    out.offset = b;
    out.r      = r;
    out.n      = n;
end

function local_scatter_kde_plot_corr(x, y, stats, title_str, ax, contrast_type, tissue_masks, tissue_labels, tissue_colors, valid_indices)
%LOCAL_SCATTER_KDE_PLOT_CORR  Scatter plot using scatter_kde with regression line.
%   x = in vivo values (x-axis) - already filtered to valid voxels
%   y = ex vivo values (y-axis) - already filtered to valid voxels
%   stats = regression statistics (computed as y = slope*x + offset)
%   title_str = title for subplot
%   ax = axes handle
%   contrast_type = 'R1', 'R2s', or 'MTsat' to determine axis labels and limits
%   tissue_masks = (optional) cell array of flattened tissue masks (vectors) for highest density crosses
%   tissue_labels = (optional) cell array of tissue labels (e.g., {'WM', 'cGM', 'dGM'})
%   tissue_colors = (optional) cell array of RGB colors for each tissue cross
%   valid_indices = (optional) logical vector indicating which voxels are valid (same size as original data)

    if nargin < 5 || isempty(ax)
        ax = gca;
    end
    
    if nargin < 6
        contrast_type = 'R1'; % default
    end
    
    if nargin < 7
        tissue_masks = {};
    end
    
    if nargin < 8
        tissue_labels = {};
    end
    
    if nargin < 9
        tissue_colors = {};
    end
    
    if nargin < 10
        valid_indices = [];
    end

    % Remove zero values and invalid data
    valid_mask = (x ~= 0) & (y ~= 0) & ~isnan(x) & ~isnan(y) & isfinite(x) & isfinite(y);
    x = x(valid_mask);
    y = y(valid_mask);

    if isempty(x) || isempty(y)
        text(ax, 0.5, 0.5, 'No valid voxels', 'HorizontalAlignment', 'center');
        axis(ax, 'off');
        return;
    end

    % Subsample for plotting if too many points (scatter_kde can be slow)
    max_plot_points = 50000; % reasonable limit for scatter_kde
    if numel(x) > max_plot_points
        idx = randperm(numel(x), max_plot_points);
        x_plot = x(idx);
        y_plot = y(idx);
    else
        x_plot = x;
        y_plot = y;
    end

    % Use scatter_kde for density visualization
    axes(ax);
    scatter_kde(x_plot, y_plot, 'filled', 'MarkerSize', 20);
    hold(ax, 'on');
    
    % Add tissue-specific crosses if masks provided
    if ~isempty(tissue_masks) && ~isempty(tissue_labels) && ~isempty(tissue_colors) && ~isempty(valid_indices)
        % tissue_masks are already flattened vectors (from the calling function)
        % valid_indices is the logical vector that was used to filter x and y before this function
        % We need to: 1) apply valid_indices to tissue masks, 2) then apply valid_mask to get final subset
        for t_idx = 1:numel(tissue_masks)
            if ~isempty(tissue_masks{t_idx}) && numel(tissue_masks{t_idx}) == numel(valid_indices)
                % First, apply the original valid_indices filter (to match how x and y were filtered)
                tissue_mask_filtered = tissue_masks{t_idx}(valid_indices);
                
                % Then, apply the additional valid_mask filter (removes zeros, NaN, Inf)
                tissue_mask_final = tissue_mask_filtered(valid_mask);
                
                % Extract tissue-specific values from the already-filtered x and y
                x_tissue = x(tissue_mask_final);
                y_tissue = y(tissue_mask_final);
                
                if numel(x_tissue) > 10  % Need sufficient points
                    % Compute highest density estimate for this tissue
                    [x_peak, y_peak] = local_compute_highest_density(x_tissue, y_tissue);
                    
                    % Plot cross with high contrast color
                    if ~isnan(x_peak) && ~isnan(y_peak)
                        plot(ax, x_peak, y_peak, 'x', 'Color', tissue_colors{t_idx}, ...
                            'MarkerSize', 20, 'LineWidth', 4, 'DisplayName', tissue_labels{t_idx});
                    end
                end
            end
        end
    end

    % Set axis limits based on contrast type (x and y independently)
    if strcmp(contrast_type, 'R1')
        xlims = [0, 2];
        ylims = [0, 2];
    elseif strcmp(contrast_type, 'R2s')
        xlims = [0, 50];
        ylims = [0, 50];
    else % MTsat
        xlims = [0, 3];
        ylims = [0, 3];
    end
    
    % Identity line
    if ~any(isinf([xlims, ylims])) && ~any(isnan([xlims, ylims]))
        % Use the maximum range for identity line
        lims_max = [min([xlims(1), ylims(1)]), max([xlims(2), ylims(2)])];
        plot(ax, lims_max, lims_max, 'k--', 'LineWidth', 1);
        % Set x and y limits independently
        xlim(ax, xlims); 
        ylim(ax, ylims);

        % Regression line (y = slope*x + offset)
        if isfield(stats,'slope') && isfield(stats,'offset') && all(isfinite([stats.slope,stats.offset]))
            x_line = linspace(xlims(1), xlims(2), 100);
            y_line = stats.slope * x_line + stats.offset;
            plot(ax, x_line, y_line, 'r-', 'LineWidth', 1.5);
        end
    end

    % Title with statistics (3 lines: contrast, m/b, r and n)
    if isfield(stats,'r') && isfield(stats,'n')
        title(ax, sprintf('%s\nm=%.3f, b=%.3f\nr=%.3f, n=%d',...
              title_str, stats.slope, stats.offset, stats.r, stats.n), ...
              'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    else
        title(ax, title_str, 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    end

    % Set axis labels with proper subscripts
    if strcmp(contrast_type, 'R1')
        xlabel(ax, 'R_1 In Vivo [s^{-1}]', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, 'R_1 In Situ [s^{-1}]', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    elseif strcmp(contrast_type, 'R2s')
        xlabel(ax, 'R_2^* In Vivo [s^{-1}]', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, 'R_2^* In Situ [s^{-1}]', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    else % MTsat
        xlabel(ax, 'MT_{sat} In Vivo [p.u.]', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, 'MT_{sat} In Situ [p.u.]', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    end
    axis(ax, 'square');
    grid(ax, 'minor');
    box(ax, 'off');
    hold(ax, 'off');
end

function [x_peak, y_peak] = local_compute_highest_density(x, y)
%LOCAL_COMPUTE_HIGHEST_DENSITY  Compute highest density point using 2D histogram.
%   x, y = data points (column vectors)
%   Returns the center of the bin with the highest count

    x_peak = NaN;
    y_peak = NaN;
    
    if isempty(x) || isempty(y) || numel(x) ~= numel(y)
        return;
    end
    
    % Remove NaN and Inf
    valid = isfinite(x) & isfinite(y);
    x = x(valid);
    y = y(valid);
    
    if numel(x) < 10
        return;
    end
    
    % Create 2D histogram with adaptive binning
    n_bins = min(50, ceil(sqrt(numel(x))));  % Adaptive number of bins
    
    try
        % Create 2D histogram
        [N, Xedges, Yedges] = histcounts2(x, y, n_bins, n_bins);
        
        % Find bin with maximum count
        [~, max_idx] = max(N(:));
        [row_idx, col_idx] = ind2sub(size(N), max_idx);
        
        % Get center of the bin
        x_peak = (Xedges(col_idx) + Xedges(col_idx + 1)) / 2;
        y_peak = (Yedges(row_idx) + Yedges(row_idx + 1)) / 2;
    catch
        % If histogram fails, use median as fallback
        x_peak = median(x);
        y_peak = median(y);
    end
end
