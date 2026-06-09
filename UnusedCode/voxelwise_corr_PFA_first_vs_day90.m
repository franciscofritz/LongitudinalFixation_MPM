function corr_results = voxelwise_corr_PFA_first_vs_day90(brain_folders, target_day, output_results, do_plot)
%VOXELWISE_CORR_PFA_FIRST_VS_DAY90
%   Compute voxel-wise whole-brain correlation between the first PFA timepoint
%   (day 0 in PFA) and a target PFA timepoint (default ~90 days) across multiple brains.
%
%   INPUT
%       brain_folders : cell array of full paths to brain folders (e.g. {'Brain1','Brain2',...})
%                       OR a single string path (for backward compatibility)
%                       Each folder should contain:
%                       - timepoints_brain.mat  (variable days_hh)
%                       - TissueFixativeNames.mat (variable TissueFixative)
%                       - 250515_TissueReg\<date>\ with registered MPMs
%       target_day    : (optional) target day in PFA (default: 90)
%       output_results: (optional) directory to save figures. If empty, figures are not saved.
%       do_plot       : (optional) logical, whether to generate figures. Default: true.
%
%   OUTPUT
%       corr_results : struct with orthogonal-regression stats for R1, R2*, and MTsat
%                      whole-brain and tissue-class-specific (dGM, cGM, WM) masks per specimen
%                      and across all brains.
%                      Structure: corr_results.per_brain(b).R1.dGM, .cGM, .WM, etc.
%
%   Example:
%       brain_list = {fullfile(pwd,'Brain1'), fullfile(pwd,'Brain2'), ...
%                     fullfile(pwd,'Brain3'), fullfile(pwd,'Brain5'), ...
%                     fullfile(pwd,'Brain6')};
%       corr_all = voxelwise_corr_PFA_first_vs_day90(brain_list, 90, fullfile(pwd,'Results'));
%       corr_all = voxelwise_corr_PFA_first_vs_day90(brain_list, 90, [], false);  % No plots

    if nargin < 2
        target_day = 90;
    end
    
    if nargin < 3
        output_results = [];
    end
    
    if nargin < 4
        do_plot = true;
    end

    fprintf('===============================================================\n');
    fprintf('Starting voxel-wise correlation analysis (ODR method)\n');
    fprintf('Target day: %d days in PFA\n', target_day);
    fprintf('===============================================================\n');

    % Convert single string to cell array for uniform processing
    if ischar(brain_folders) || isstring(brain_folders)
        brain_folders = {char(brain_folders)};
    end

    num_brains = numel(brain_folders);
    if num_brains == 0
        error('No brain folders provided.');
    end
    
    fprintf('Processing %d brain(s)...\n', num_brains);

    % ---------------------------------------------------------------------
    % Process each brain and collect all voxel data (whole-brain only)
    % ---------------------------------------------------------------------
    all_R1_first = cell(num_brains, 1);
    all_R1_target = cell(num_brains, 1);
    all_R2s_first = cell(num_brains, 1);
    all_R2s_target = cell(num_brains, 1);
    all_MTsat_first = cell(num_brains, 1);
    all_MTsat_target = cell(num_brains, 1);
    all_masks_all = cell(num_brains, 1);
    all_masks_c1 = cell(num_brains, 1);
    all_masks_c2 = cell(num_brains, 1);
    all_masks_c3 = cell(num_brains, 1);

    brain_names = cell(num_brains, 1);
    target_days_actual = zeros(num_brains, 1);

    for b = 1:num_brains
        brain_folder = brain_folders{b};
        [~, brain_names{b}] = fileparts(brain_folder);
        
        fprintf('  [%d/%d] Processing %s...\n', b, num_brains, brain_names{b});

        % Load timepoints and fixative information
        tp_file = fullfile(brain_folder,'timepoints_brain.mat');
        if ~exist(tp_file,"file")
            warning('timepoints_brain.mat not found in %s. Skipping.', brain_folder);
            continue;
        end
        S_tp = load(tp_file,'days_hh');
        days_hh = S_tp.days_hh(:);

        fix_file = fullfile(brain_folder,'TissueFixativeNames.mat');
        if ~exist(fix_file,"file")
            warning('TissueFixativeNames.mat not found in %s. Skipping.', brain_folder);
            continue;
        end
        S_fix = load(fix_file,'TissueFixative');
        TissueFixative = S_fix.TissueFixative(:);

        if numel(TissueFixative) ~= numel(days_hh)
            warning('Number of fixative labels does not match number of timepoints in %s. Using minimum length.', brain_folder);
            n = min(numel(TissueFixative),numel(days_hh));
            TissueFixative = TissueFixative(1:n);
            days_hh = days_hh(1:n);
        end

        % Identify first PFA timepoint and target PFA timepoint
        isPFA = strcmpi(string(TissueFixative),'PFA');
        if ~any(isPFA)
            warning('No PFA timepoints found for brain %s. Skipping.', brain_folder);
            continue;
        end

        pfa_days = days_hh(isPFA);
        pfa_idx  = find(isPFA);

        % First PFA timepoint (closest to day 0 among PFA measurements)
        [~,i0_local] = min(abs(pfa_days - 0));
        idx_firstPFA = pfa_idx(i0_local);

        % Target PFA timepoint (closest to target_day)
        [~,itarget_local] = min(abs(pfa_days - target_day));
        idx_targetPFA = pfa_idx(itarget_local);
        target_days_actual(b) = pfa_days(itarget_local);

        if idx_firstPFA == idx_targetPFA
            warning('First PFA and target PFA are the same timepoint for %s.', brain_folder);
        end

        % Map timepoints to 250515_TissueReg date folders
        tissueReg_root = fullfile(brain_folder,'250515_TissueReg');
        if ~exist(tissueReg_root,'dir')
            warning('Folder 250515_TissueReg not found in %s. Skipping.', brain_folder);
            continue;
        end

        d = dir(tissueReg_root);
        d = d([d.isdir]);
        d = d(~ismember({d.name},{'.','..'}));
        if isempty(d)
            warning('No date folders found in %s. Skipping.', brain_folder);
            continue;
        end

        date_names = sort({d.name}')';
        n_map = min(numel(date_names),numel(days_hh));
        date_names = date_names(1:n_map);
        days_hh = days_hh(1:n_map);
        isPFA = isPFA(1:n_map);

        % Recompute indices in case of truncation
        pfa_idx = find(isPFA);
        pfa_days = days_hh(isPFA);
        [~,i0_local] = min(abs(pfa_days - 0));
        idx_firstPFA = pfa_idx(i0_local);
        [~,itarget_local] = min(abs(pfa_days - target_day));
        idx_targetPFA = pfa_idx(itarget_local);

        date_firstPFA = date_names{idx_firstPFA};
        date_targetPFA = date_names{idx_targetPFA};

        folder_firstPFA = fullfile(tissueReg_root,date_firstPFA);
        folder_targetPFA = fullfile(tissueReg_root,date_targetPFA);

        if ~exist(folder_firstPFA,'dir') || ~exist(folder_targetPFA,'dir')
            warning('TissueReg folders missing for %s. Skipping.', brain_folder);
            continue;
        end

        % Load registered R1, R2*, and MTsat maps
        [MTsat_first, R1_first, R2s_first, ~] = load_anLR_MPMs_for_analysis(folder_firstPFA);
        [MTsat_target, R1_target, R2s_target, ~] = load_anLR_MPMs_for_analysis(folder_targetPFA);

        if numel(R1_first) ~= numel(R1_target) || numel(R2s_first) ~= numel(R2s_target) || ...
           numel(MTsat_first) ~= numel(MTsat_target)
            warning('Mismatch in voxel count for %s. Skipping.', brain_folder);
            continue;
        end

        % Load tissue classes from first folder (usually in situ)
        first_folder_insitu = fullfile(tissueReg_root,date_names{1},'tissue_classes');
        if ~exist(first_folder_insitu,'dir')
            warning('tissue_classes folder not found in %s. Skipping.', brain_folder);
            continue;
        end

        c1_file = dir(fullfile(first_folder_insitu,'c1*.nii*'));
        c2_file = dir(fullfile(first_folder_insitu,'c2*.nii*'));
        c3_file = dir(fullfile(first_folder_insitu,'c3*.nii*'));
        if isempty(c1_file) || isempty(c2_file) || isempty(c3_file)
            warning('c1*/c2*/c3* segmentation files not found in %s. Skipping.', brain_folder);
            continue;
        end

        c1_vol = local_load_nifti(fullfile(c1_file(1).folder,c1_file(1).name));
        c2_vol = local_load_nifti(fullfile(c2_file(1).folder,c2_file(1).name));
        c3_vol = local_load_nifti(fullfile(c3_file(1).folder,c3_file(1).name));

        % Optionally load AreasToClean masks
        ac1_file = dir(fullfile(first_folder_insitu,'AreasToClean_c1TPM*.nii*'));
        ac2_file = dir(fullfile(first_folder_insitu,'AreasToClean_c2TPM*.nii*'));
        if ~isempty(ac1_file)
            ac1_vol = local_load_nifti(fullfile(ac1_file(1).folder,ac1_file(1).name));
        else
            ac1_vol = zeros(size(c1_vol));
        end
        if ~isempty(ac2_file)
            ac2_vol = local_load_nifti(fullfile(ac2_file(1).folder,ac2_file(1).name));
        else
            ac2_vol = zeros(size(c2_vol));
        end

        % Flatten and create whole-brain mask (c1 + c2 + c3) with cleaning
        c1_vec = c1_vol(:); c2_vec = c2_vol(:); c3_vec = c3_vol(:);
        ac1_vec = ac1_vol(:); ac2_vec = ac2_vol(:);

        thr_tpm   = 0.8;
        thr_clean = 0.5;

        % First apply cleaning masks to c1 and c2
        clean1 = ac1_vec > thr_clean;
        clean2 = ac2_vec > thr_clean;
        
        c1_cleaned = c1_vec;
        c1_cleaned(clean1) = 0;  % Remove areas to clean from c1
        c2_cleaned = c2_vec;
        c2_cleaned(clean2) = 0;  % Remove areas to clean from c2
        
        % Create mask_all: sum TPMs first, then threshold
        sum_tpms = c1_cleaned + c2_cleaned + c3_vec;
        mask_all = sum_tpms > thr_tpm;
        
        % Create individual tissue masks: threshold each TPM individually
        mask_c1 = c1_cleaned > thr_tpm;
        mask_c2 = c2_cleaned > thr_tpm;
        mask_c3 = c3_vec > thr_tpm;

        % Ensure same number of voxels
        n_vox = numel(R1_first);
        if numel(mask_all) ~= n_vox
            warning('Segmentation and MPM maps size mismatch for %s. Skipping.', brain_folder);
            continue;
        end

        % Store data for this brain
        all_R1_first{b} = R1_first;
        all_R1_target{b} = R1_target;
        all_R2s_first{b} = R2s_first;
        all_R2s_target{b} = R2s_target;
        all_MTsat_first{b} = MTsat_first;
        all_MTsat_target{b} = MTsat_target;
        all_masks_all{b} = mask_all;
        all_masks_c1{b} = mask_c1;
        all_masks_c2{b} = mask_c2;
        all_masks_c3{b} = mask_c3;
    end

    % Remove empty cells (skipped brains)
    valid_brains = ~cellfun(@isempty, all_R1_first);
    if ~any(valid_brains)
        error('No valid brains found. Check folder paths and required files.');
    end

    all_R1_first = all_R1_first(valid_brains);
    all_R1_target = all_R1_target(valid_brains);
    all_R2s_first = all_R2s_first(valid_brains);
    all_R2s_target = all_R2s_target(valid_brains);
    all_MTsat_first = all_MTsat_first(valid_brains);
    all_MTsat_target = all_MTsat_target(valid_brains);
    all_masks_all = all_masks_all(valid_brains);
    all_masks_c1 = all_masks_c1(valid_brains);
    all_masks_c2 = all_masks_c2(valid_brains);
    all_masks_c3 = all_masks_c3(valid_brains);
    brain_names = brain_names(valid_brains);
    target_days_actual = target_days_actual(valid_brains);
    brain_folders_valid = brain_folders(valid_brains);

    % Filter to only Brain1, Brain3, Brain5, Brain6 (skip Brain2)
    brain_indices_to_keep = [];
    for b = 1:numel(brain_names)
        brain_name = brain_names{b};
        brain_folder_path = brain_folders_valid{b};
        % Match brain names (check both folder name and path, case-insensitive)
        if contains(brain_name, 'Brain1', 'IgnoreCase', true) || ...
           contains(brain_folder_path, 'Brain1', 'IgnoreCase', true) || ...
           contains(brain_name, 'Brain3', 'IgnoreCase', true) || ...
           contains(brain_folder_path, 'Brain3', 'IgnoreCase', true) || ...
           contains(brain_name, 'Brain5', 'IgnoreCase', true) || ...
           contains(brain_folder_path, 'Brain5', 'IgnoreCase', true) || ...
           contains(brain_name, 'Brain6', 'IgnoreCase', true) || ...
           contains(brain_folder_path, 'Brain6', 'IgnoreCase', true)
            brain_indices_to_keep = [brain_indices_to_keep, b];
        end
    end
    
    if isempty(brain_indices_to_keep)
        error('None of Brain1, Brain3, Brain5, Brain6 found in valid brains.');
    end
    
    % Keep only the selected brains
    all_R1_first = all_R1_first(brain_indices_to_keep);
    all_R1_target = all_R1_target(brain_indices_to_keep);
    all_R2s_first = all_R2s_first(brain_indices_to_keep);
    all_R2s_target = all_R2s_target(brain_indices_to_keep);
    all_MTsat_first = all_MTsat_first(brain_indices_to_keep);
    all_MTsat_target = all_MTsat_target(brain_indices_to_keep);
    all_masks_all = all_masks_all(brain_indices_to_keep);
    all_masks_c1 = all_masks_c1(brain_indices_to_keep);
    all_masks_c2 = all_masks_c2(brain_indices_to_keep);
    all_masks_c3 = all_masks_c3(brain_indices_to_keep);
    brain_names = brain_names(brain_indices_to_keep);
    target_days_actual = target_days_actual(brain_indices_to_keep);

    % ---------------------------------------------------------------------
    % Combine all brains' data and compute statistics across all brains
    % ---------------------------------------------------------------------
    fprintf('\nCombining data from all brains...\n');
    
    % Pre-allocate cell arrays for efficiency, then concatenate once
    R1_first_cells = cell(numel(all_R1_first), 1);
    R1_target_cells = cell(numel(all_R1_first), 1);
    R2s_first_cells = cell(numel(all_R1_first), 1);
    R2s_target_cells = cell(numel(all_R1_first), 1);
    MTsat_first_cells = cell(numel(all_R1_first), 1);
    MTsat_target_cells = cell(numel(all_R1_first), 1);
    mask_c1_cells = cell(numel(all_R1_first), 1);
    mask_c2_cells = cell(numel(all_R1_first), 1);
    mask_c3_cells = cell(numel(all_R1_first), 1);

    for b = 1:numel(all_R1_first)
        % Remove zero values from either volume
        valid_all = all_masks_all{b} & ~isnan(all_R1_first{b}) & ~isnan(all_R1_target{b}) ...
                   & isfinite(all_R1_first{b}) & isfinite(all_R1_target{b}) ...
                   & (all_R1_first{b} ~= 0) & (all_R1_target{b} ~= 0) ...
                   & (all_R2s_first{b} ~= 0) & (all_R2s_target{b} ~= 0) ...
                   & (all_MTsat_first{b} ~= 0) & (all_MTsat_target{b} ~= 0);

        R1_first_cells{b} = all_R1_first{b}(valid_all);
        R1_target_cells{b} = all_R1_target{b}(valid_all);
        R2s_first_cells{b} = all_R2s_first{b}(valid_all);
        R2s_target_cells{b} = all_R2s_target{b}(valid_all);
        MTsat_first_cells{b} = all_MTsat_first{b}(valid_all);
        MTsat_target_cells{b} = all_MTsat_target{b}(valid_all);
        
        % Store tissue masks with the same valid_all filter
        mask_c1_cells{b} = all_masks_c1{b}(valid_all);
        mask_c2_cells{b} = all_masks_c2{b}(valid_all);
        mask_c3_cells{b} = all_masks_c3{b}(valid_all);
    end

    % Concatenate once (more efficient than repeated concatenation)
    R1_first_all = vertcat(R1_first_cells{:});
    R1_target_all = vertcat(R1_target_cells{:});
    R2s_first_all = vertcat(R2s_first_cells{:});
    R2s_target_all = vertcat(R2s_target_cells{:});
    MTsat_first_all = vertcat(MTsat_first_cells{:});
    MTsat_target_all = vertcat(MTsat_target_cells{:});
    mask_c1_all = vertcat(mask_c1_cells{:});
    mask_c2_all = vertcat(mask_c2_cells{:});
    mask_c3_all = vertcat(mask_c3_cells{:});

    % Compute statistics across all brains combined
    fprintf('Computing orthogonal distance regression (ODR) statistics...\n');
    
    corr_results = struct();
    corr_results.info.brain_folders = brain_folders_valid(brain_indices_to_keep);
    corr_results.info.brain_names = brain_names; % already filtered above
    corr_results.info.target_day = target_day;
    corr_results.info.target_days_actual = target_days_actual; % already filtered above

    % R1/R2*/MTsat statistics across all brains (x=first PFA day 0, y=target day)
    fprintf('  Computing R₁ statistics across all brains (n=%d voxels)...\n', numel(R1_first_all));
    corr_results.R1.all = local_fit_and_stats(R1_first_all, R1_target_all);
    fprintf('  Computing R₂* statistics across all brains (n=%d voxels)...\n', numel(R2s_first_all));
    corr_results.R2s.all = local_fit_and_stats(R2s_first_all, R2s_target_all);
    fprintf('  Computing MT_{sat} statistics across all brains (n=%d voxels)...\n', numel(MTsat_first_all));
    corr_results.MTsat.all = local_fit_and_stats(MTsat_first_all, MTsat_target_all);

    % Per-brain whole-brain stats (using pre-extracted data)
    fprintf('Computing per-brain statistics...\n');
    corr_results.per_brain = struct();
    for b = 1:numel(all_R1_first)
        corr_results.per_brain(b).name = brain_names{b};
        fprintf('  %s: R₁ (n=%d), R₂* (n=%d), MT_{sat} (n=%d)...\n', brain_names{b}, ...
                numel(R1_first_cells{b}), numel(R2s_first_cells{b}), numel(MTsat_first_cells{b}));
        corr_results.per_brain(b).R1 = local_fit_and_stats(R1_first_cells{b}, R1_target_cells{b});
        corr_results.per_brain(b).R2s = local_fit_and_stats(R2s_first_cells{b}, R2s_target_cells{b});
        corr_results.per_brain(b).MTsat = local_fit_and_stats(MTsat_first_cells{b}, MTsat_target_cells{b});
    end

    % ---------------------------------------------------------------------
    % Generate scatter plots using scatter_kde
    % Figure 1: 3×4 (R₁, R₂*, and MT_{sat} for 4 individual brains)
    % Figure 2: 1×3 (R₁, R₂*, and MT_{sat} for all brains combined)
    % Axes: x = target day, y = first PFA (day 0)
    % ---------------------------------------------------------------------
    if do_plot
        fprintf('\nGenerating figures...\n');
    
    num_brains = numel(all_R1_first);
    
    % Figure 1: Individual brains (3 rows × 4 columns)
    fprintf('  Creating Figure 1: Individual brains (3×4 layout)...\n');
    fig_name1 = sprintf('Individual brains: R₁, R₂*, and MT_{sat} (first PFA vs ~%dd PFA)', target_day);
    [fig_handle1, t1, plot_pos1] = setup_figure_with_tiledlayout(3, 4, [100 100 1500 1875], fig_name1);
    
    % R1 row (row 1)
    for c = 1:num_brains
        ax = nexttile(t1);
        local_scatter_kde_plot(R1_first_cells{c}, R1_target_cells{c}, ...
                               corr_results.per_brain(c).R1, ...
                               sprintf('R₁ %s', brain_names{c}), target_day, ax, 'R1');
    end
    
    % R2* row (row 2)
    for c = 1:num_brains
        ax = nexttile(t1);
        local_scatter_kde_plot(R2s_first_cells{c}, R2s_target_cells{c}, ...
                               corr_results.per_brain(c).R2s, ...
                               sprintf('R₂* %s', brain_names{c}), target_day, ax, 'R2s');
    end
    
    % MTsat row (row 3)
    for c = 1:num_brains
        ax = nexttile(t1);
        local_scatter_kde_plot(MTsat_first_cells{c}, MTsat_target_cells{c}, ...
                               corr_results.per_brain(c).MTsat, ...
                               sprintf('MT_{sat} %s', brain_names{c}), target_day, ax, 'MTsat');
    end
    
    % Add colorbar for KDE (place south outside to avoid overlapping titles)
    cb1 = colorbar(ax, 'southoutside');
    cb1.Label.String = 'Probability density estimate';
    
    % Set font sizes and save figure 1
    set(findobj(fig_handle1, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(fig_handle1, 'Position', plot_pos1);
    
    if ~isempty(output_results) && exist(output_results, 'dir')
        name_file1 = sprintf('_VoxelwiseCorr_IndividualBrains_day%02d', target_day);
        fprintf('  Saving Figure 1: %s\n', [datestr(today, 'yymmdd') name_file1 '.svg']);
        print(fig_handle1, fullfile(output_results, [datestr(today, 'yymmdd') name_file1 '.svg']), '-dsvg');
    end
    
    % Figure 2: All brains combined (1 row × 3 columns)
    fprintf('  Creating Figure 2: All brains combined (1×3 layout)...\n');
    fig_name2 = sprintf('All brains combined: R₁, R₂*, and MT_{sat} (first PFA vs ~%dd PFA)', target_day);
    [fig_handle2, t2, plot_pos2] = setup_figure_with_tiledlayout(1, 3, [100 100 1800 600], fig_name2);
    
    % Prepare tissue masks for crosses (order: WM, cGM, dGM)
    tissue_masks_all = {mask_c2_all, mask_c1_all, mask_c3_all};
    tissue_labels = {'WM', 'cGM', 'dGM'};
    % High contrast colors: cyan, magenta, yellow
    tissue_colors = {[0, 1, 1], [1, 0, 1], [1, 1, 0]};
    
    ax = nexttile(t2);
    local_scatter_kde_plot(R1_first_all, R1_target_all, corr_results.R1.all, 'R₁ All brains', target_day, ax, 'R1', tissue_masks_all, tissue_labels, tissue_colors);
    
    ax2 = nexttile(t2);
    local_scatter_kde_plot(R2s_first_all, R2s_target_all, corr_results.R2s.all, 'R₂* All brains', target_day, ax2, 'R2s', tissue_masks_all, tissue_labels, tissue_colors);
    
    ax3 = nexttile(t2);
    local_scatter_kde_plot(MTsat_first_all, MTsat_target_all, corr_results.MTsat.all, 'MT_{sat} All brains', target_day, ax3, 'MTsat', tissue_masks_all, tissue_labels, tissue_colors);
    
    % Add colorbar for KDE (place south outside to avoid overlapping titles)
    cb2 = colorbar(ax3, 'southoutside');
    cb2.Label.String = 'Probability density estimate';
    
    % Set font sizes and save figure 2
    set(findobj(fig_handle2, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(fig_handle2, 'Position', plot_pos2);
    
    if ~isempty(output_results) && exist(output_results, 'dir')
        name_file2 = sprintf('_VoxelwiseCorr_AllBrains_day%02d', target_day);
        fprintf('  Saving Figure 2: %s\n', [datestr(today, 'yymmdd') name_file2 '.svg']);
        print(fig_handle2, fullfile(output_results, [datestr(today, 'yymmdd') name_file2 '.svg']), '-dsvg');
    end
    
    else
        fprintf('\nSkipping figure generation (do_plot = false).\n');
    end
    
    fprintf('\n===============================================================\n');
    fprintf('Analysis complete!\n');
    fprintf('===============================================================\n');
end

function corr_results = voxelwise_corr_PFA_first_vs_day30(brain_folders, output_results)
%VOXELWISE_CORR_PFA_FIRST_VS_DAY30
%   Wrapper function for day 30 analysis.
%   Same as voxelwise_corr_PFA_first_vs_day90 but with target_day=30.
%
%   INPUT
%       brain_folders : cell array of brain folder paths OR single string
%       output_results: (optional) directory to save figures. If empty, figures are not saved.
%       do_plot       : (optional) logical, whether to generate figures. Default: true.
%
%   OUTPUT
%       corr_results : struct with statistics and plots for day 30

    if nargin < 1
        error('brain_folders argument required.');
    end
    
    if nargin < 2
        output_results = [];
    end
    
    if nargin < 3
        do_plot = true;
    end
    
    corr_results = voxelwise_corr_PFA_first_vs_day90(brain_folders, 30, output_results, do_plot);
end

function vol = local_load_nifti(fname)
% Helper to load .nii or .nii.gz into a double volume.
    [folder,name,ext] = fileparts(fname);
    if strcmpi(ext,'.gz')
        gunzip(fname,folder);
        nii_path = fullfile(folder,name);
    else
        nii_path = fname;
    end
    info = niftiinfo(nii_path);
    vol  = double(niftiread(info));
end

function out = local_fit_and_stats(x, y)
%LOCAL_FIT_AND_STATS  Orthogonal Distance Regression (ODR) + correlation.
%   Uses Total Least Squares (TLS) / Orthogonal Distance Regression (ODR)
%   via Singular Value Decomposition (SVD) to estimate slope and offset.
%   This method minimizes the perpendicular distance from points to the
%   regression line, accounting for errors in both x and y variables.
%   Also computes Pearson correlation and significance.
%   Input: x, y are column vectors of data points.
%   Note: Removes all voxels where either x or y is zero.
%   Output: Includes 95% confidence intervals for slope and offset.

    out = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                 'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                 'slope_SE',NaN,'offset_SE',NaN);

    if isempty(x) || isempty(y) || numel(x) ~= numel(y)
        return;
    end

    % Remove NaN, Inf, and zero values from either volume
    valid = ~isnan(x) & ~isnan(y) & isfinite(x) & isfinite(y) ...
            & (x ~= 0) & (y ~= 0);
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

function local_scatter_kde_plot(x, y, stats, title_str, target_day, ax, contrast_type, tissue_masks, tissue_labels, tissue_colors)
%LOCAL_SCATTER_KDE_PLOT  Scatter plot using scatter_kde with regression line.
%   x = first PFA values (day 0) - x-axis
%   y = target day values (day 90) - y-axis
%   stats = regression statistics (computed as y = slope*x + offset)
%   title_str = title for subplot
%   target_day = target day number for axis label
%   ax = axes handle (optional, uses gca if not provided)
%   contrast_type = 'R1' or 'R2s' to determine axis labels and limits
%   tissue_masks = (optional) cell array of tissue masks for highest density crosses
%   tissue_labels = (optional) cell array of tissue labels (e.g., {'WM', 'cGM', 'dGM'})
%   tissue_colors = (optional) cell array of RGB colors for each tissue cross

    if nargin < 6 || isempty(ax)
        ax = gca;
    end
    
    if nargin < 7
        contrast_type = 'R1'; % default
    end
    
    if nargin < 8
        tissue_masks = {};
    end
    
    if nargin < 9
        tissue_labels = {};
    end
    
    if nargin < 10
        tissue_colors = {};
    end

    % Remove zero values from either volume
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
    if ~isempty(tissue_masks) && ~isempty(tissue_labels) && ~isempty(tissue_colors)
        for t_idx = 1:numel(tissue_masks)
            if ~isempty(tissue_masks{t_idx})
                % Extract tissue-specific values using the mask
                tissue_mask_vec = tissue_masks{t_idx}(valid_mask);
                x_tissue = x(tissue_mask_vec);
                y_tissue = y(tissue_mask_vec);
                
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

    % Set axis limits based on contrast type
    if strcmp(contrast_type, 'R1')
        lims = [0, 8];
    elseif strcmp(contrast_type, 'R2s')
        lims = [0, 80];
    else % MTsat
        lims = [0, 5];
    end
    
    % Identity line
    if ~any(isinf(lims)) && ~any(isnan(lims))
        plot(ax, lims, lims, 'k--', 'LineWidth', 1);
        xlim(ax, lims); ylim(ax, lims);

        % Regression line (y = slope*x + offset)
        if isfield(stats,'slope') && isfield(stats,'offset') && all(isfinite([stats.slope,stats.offset]))
            x_line = linspace(lims(1), lims(2), 100);
            y_line = stats.slope * x_line + stats.offset;
            plot(ax, x_line, y_line, 'r-', 'LineWidth', 1.5);
        end
    end

    % Title with statistics (3 lines: contrast/brain, m/b, r and n)
    if isfield(stats,'r') && isfield(stats,'n')
        title(ax, sprintf('%s\nm=%.3f, b=%.3f\nr=%.3f, n=%d',...
              title_str, stats.slope, stats.offset, stats.r, stats.n), ...
              'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    else
        title(ax, title_str, 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    end

    % Set axis labels with proper subscripts and contrast-specific labels
    if strcmp(contrast_type, 'R1')
        xlabel(ax, 'R_1 first PFA (day 0)', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, sprintf('R_1 ~%dd PFA', target_day), 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    elseif strcmp(contrast_type, 'R2s')
        xlabel(ax, 'R_2^* first PFA (day 0)', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, sprintf('R_2^* ~%dd PFA', target_day), 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    else % MTsat
        xlabel(ax, 'MT_{sat} first PFA (day 0)', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, sprintf('MT_{sat} ~%dd PFA', target_day), 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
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
