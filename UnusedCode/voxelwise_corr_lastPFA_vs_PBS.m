function corr_results = voxelwise_corr_lastPFA_vs_PBS(brain_folders, output_results, do_plot)
%VOXELWISE_CORR_LASTPFA_VS_PBS
%   Compute voxel-wise whole-brain correlation between the last PFA timepoint
%   and the PBS timepoint (approximately day 9 after last PFA, or any available)
%   across multiple brains.
%
%   INPUT
%       brain_folders : cell array of full paths to brain folders (e.g. {'Brain1','Brain2',...})
%                       OR a single string path (for backward compatibility)
%                       Each folder should contain:
%                       - timepoints_brain.mat  (variable days_hh)
%                       - TissueFixativeNames.mat (variable TissueFixative)
%                       - 250515_TissueReg\<date>\ with registered MPMs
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
%       corr_all = voxelwise_corr_lastPFA_vs_PBS(brain_list, fullfile(pwd,'Results'));
%       corr_all = voxelwise_corr_lastPFA_vs_PBS(brain_list, [], false);  % No plots

    if nargin < 2
        output_results = [];
    end
    if nargin < 3
        do_plot = true;
    end

    fprintf('===============================================================\n');
    fprintf('Starting voxel-wise correlation analysis (ODR method)\n');
    fprintf('Correlating: Last PFA vs PBS (day ~9 after last PFA)\n');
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
    all_R1_lastPFA = cell(num_brains, 1);
    all_R1_PBS = cell(num_brains, 1);
    all_R2s_lastPFA = cell(num_brains, 1);
    all_R2s_PBS = cell(num_brains, 1);
    all_MTsat_lastPFA = cell(num_brains, 1);
    all_MTsat_PBS = cell(num_brains, 1);
    all_masks_all = cell(num_brains, 1);
    all_masks_c1 = cell(num_brains, 1);
    all_masks_c2 = cell(num_brains, 1);
    all_masks_c3 = cell(num_brains, 1);

    brain_names = cell(num_brains, 1);
    lastPFA_days_actual = zeros(num_brains, 1);
    PBS_days_actual = zeros(num_brains, 1);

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

        % Identify last PFA timepoint and PBS timepoint
        isPFA = strcmpi(string(TissueFixative),'PFA');
        isPBS = strcmpi(string(TissueFixative),'PBS');
        
        if ~any(isPFA)
            warning('No PFA timepoints found for brain %s. Skipping.', brain_folder);
            continue;
        end
        if ~any(isPBS)
            warning('No PBS timepoints found for brain %s. Skipping.', brain_folder);
            continue;
        end

        % Find last PFA and PBS timepoints using days_hh
        pfa_days = days_hh(isPFA);
        pfa_idx  = find(isPFA);
        [~,imax_local] = max(pfa_days);
        idx_lastPFA = pfa_idx(imax_local);
        lastPFA_days_actual(b) = pfa_days(imax_local);
        
        pbs_days = days_hh(isPBS);
        pbs_idx  = find(isPBS);
        
        % Use the last PBS (maximum time) if multiple available
        [~,imax_pbs_local] = max(pbs_days);
        idx_PBS = pbs_idx(imax_pbs_local);
        PBS_days_actual(b) = pbs_days(imax_pbs_local);

        % Map timepoints to 250515_TissueReg date folders
        % Try to use TableTissue from 250515_Analysis for accurate mapping
        analysis_folder = fullfile(brain_folder,'250515_Analysis');
        table_files = [];
        date_lastPFA = [];
        date_PBS = [];
        
        if exist(analysis_folder,'dir')
            % Find the latest table file (prefer UPDATED_wTS if available)
            table_files_updated = dir(fullfile(analysis_folder,'*_TableSummaryMPMs_UPDATED_wTS.mat'));
            table_files_regular = dir(fullfile(analysis_folder,'*_TableSummaryMPMs_wTS.mat'));
            
            if ~isempty(table_files_updated)
                table_files = table_files_updated;
            elseif ~isempty(table_files_regular)
                table_files = table_files_regular;
            end
            
            if ~isempty(table_files)
                % Load the latest table
                [~,idx_latest] = max([table_files.datenum]);
                table_file = fullfile(table_files(idx_latest).folder, table_files(idx_latest).name);
                fprintf('Loading TableTissue from %s for %s\n', table_files(idx_latest).name, brain_folder);
                try
                    load(table_file,'TableTissue');
                    
                    % Find last PFA timepoint in table
                    pfa_rows = TableTissue(strcmpi(string(TableTissue.Fixative),'PFA'),:);
                    if ~isempty(pfa_rows)
                        [~,idx_max_pfa] = max(pfa_rows.Time);
                        date_lastPFA = string(pfa_rows.FolderName(idx_max_pfa));
                        fprintf('  Found last PFA: %s (day %.2f)\n', char(date_lastPFA), pfa_rows.Time(idx_max_pfa));
                    end
                    
                    % Find PBS timepoint (use the last one if multiple available)
                    pbs_rows = TableTissue(strcmpi(string(TableTissue.Fixative),'PBS'),:);
                    if ~isempty(pbs_rows)
                        [~,idx_max_pbs] = max(pbs_rows.Time);
                        date_PBS = string(pbs_rows.FolderName(idx_max_pbs));
                        fprintf('  Found PBS: %s (day %.2f, last PBS available)\n', ...
                                char(date_PBS), pbs_rows.Time(idx_max_pbs));
                    end
                catch ME
                    warning('Could not load or parse TableTissue from %s: %s. Trying alternative method.', ...
                            table_file, ME.message);
                end
            end
        end
        
        % Fallback: Compare 250515_OriginalMPM with 250515_TissueReg
        if isempty(date_lastPFA) || isempty(date_PBS)
            originalMPM_root = fullfile(brain_folder,'250515_OriginalMPM');
            tissueReg_root = fullfile(brain_folder,'250515_TissueReg');
            
            if ~exist(originalMPM_root,'dir') || ~exist(tissueReg_root,'dir')
                warning('Required folders (250515_OriginalMPM or 250515_TissueReg) not found in %s. Skipping.', brain_folder);
                continue;
            end
            
            % Get folders from OriginalMPM (should match days_hh order)
            d_orig = dir(originalMPM_root);
            d_orig = d_orig([d_orig.isdir]);
            d_orig = d_orig(~ismember({d_orig.name},{'.','..'}));
            orig_folders = sort({d_orig.name}')';
            
            % Get folders from TissueReg
            d_reg = dir(tissueReg_root);
            d_reg = d_reg([d_reg.isdir]);
            d_reg = d_reg(~ismember({d_reg.name},{'.','..'}));
            reg_folders = sort({d_reg.name}')';
            
            % Match folders between OriginalMPM and TissueReg
            % Find which OriginalMPM folders exist in TissueReg
            [~,idx_orig_in_reg] = ismember(orig_folders, reg_folders);
            valid_idx = idx_orig_in_reg > 0;
            
            if ~any(valid_idx)
                warning('No matching folders found between 250515_OriginalMPM and 250515_TissueReg in %s. Skipping.', brain_folder);
                continue;
            end
            
            % Map days_hh indices to valid folders
            % Only consider indices that have valid folder mappings
            n_valid = min(numel(days_hh), numel(orig_folders));
            valid_days = days_hh(1:n_valid);
            valid_isPFA = isPFA(1:n_valid);
            valid_isPBS = isPBS(1:n_valid);
            valid_orig_folders = orig_folders(1:n_valid);
            valid_reg_mapping = idx_orig_in_reg(1:n_valid);
            
            % Find last PFA among valid folders
            valid_pfa_idx = find(valid_isPFA & valid_reg_mapping > 0);
            if isempty(valid_pfa_idx)
                warning('No valid PFA timepoints found in mapped folders for %s. Skipping.', brain_folder);
                continue;
            end
            valid_pfa_days = valid_days(valid_pfa_idx);
            [~,imax_valid] = max(valid_pfa_days);
            idx_lastPFA_valid = valid_pfa_idx(imax_valid);
            date_lastPFA = reg_folders{valid_reg_mapping(idx_lastPFA_valid)};
            
            % Find PBS (use the last one if multiple available)
            valid_pbs_idx = find(valid_isPBS & valid_reg_mapping > 0);
            if isempty(valid_pbs_idx)
                warning('No valid PBS timepoints found in mapped folders for %s. Skipping.', brain_folder);
                continue;
            end
            valid_pbs_days = valid_days(valid_pbs_idx);
            [~,imax_pbs_valid] = max(valid_pbs_days);
            idx_PBS_valid = valid_pbs_idx(imax_pbs_valid);
            date_PBS = reg_folders{valid_reg_mapping(idx_PBS_valid)};
        end
        
        if isempty(date_lastPFA) || isempty(date_PBS)
            warning('Could not determine date folders for last PFA or PBS in %s. Skipping.', brain_folder);
            continue;
        end
        
        % Ensure date folder names are character arrays
        if isstring(date_lastPFA)
            date_lastPFA = char(date_lastPFA);
        end
        if isstring(date_PBS)
            date_PBS = char(date_PBS);
        end
        if iscell(date_lastPFA)
            date_lastPFA = date_lastPFA{1};
        end
        if iscell(date_PBS)
            date_PBS = date_PBS{1};
        end
        
        tissueReg_root = fullfile(brain_folder,'250515_TissueReg');
        folder_lastPFA = fullfile(tissueReg_root,date_lastPFA);
        folder_PBS = fullfile(tissueReg_root,date_PBS);

        if ~exist(folder_lastPFA,'dir') || ~exist(folder_PBS,'dir')
            warning('TissueReg folders missing for %s. Skipping.', brain_folder);
            continue;
        end

        % Get first folder (usually in situ) for tissue classes
        d_reg = dir(tissueReg_root);
        d_reg = d_reg([d_reg.isdir]);
        d_reg = d_reg(~ismember({d_reg.name},{'.','..'}));
        reg_folders = sort({d_reg.name}')';
        if isempty(reg_folders)
            warning('No date folders found in %s. Skipping.', brain_folder);
            continue;
        end
        first_folder_name = reg_folders{1};

        % Load registered R1, R2*, and MTsat maps
        fprintf('  Loading MPMs from last PFA folder: %s\n', date_lastPFA);
        [MTsat_lastPFA, R1_lastPFA, R2s_lastPFA, ~] = load_anLR_MPMs_for_analysis(folder_lastPFA);
        fprintf('  Loading MPMs from PBS folder: %s\n', date_PBS);
        [MTsat_PBS, R1_PBS, R2s_PBS, ~] = load_anLR_MPMs_for_analysis(folder_PBS);

        if numel(R1_lastPFA) ~= numel(R1_PBS) || numel(R2s_lastPFA) ~= numel(R2s_PBS) || ...
           numel(MTsat_lastPFA) ~= numel(MTsat_PBS)
            warning('Mismatch in voxel count for %s. Skipping.', brain_folder);
            continue;
        end

        % Load tissue classes from first folder (usually in situ)
        first_folder_insitu = fullfile(tissueReg_root,first_folder_name,'tissue_classes');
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

        fprintf('  Successfully loaded all volumes for %s\n', brain_names{b});
        fprintf('    R1_lastPFA: %d voxels\n', numel(R1_lastPFA));
        fprintf('    R1_PBS: %d voxels\n', numel(R1_PBS));
        fprintf('    Tissue classes loaded from: %s\n', first_folder_name);
        
        % Ensure same number of voxels
        n_vox = numel(R1_lastPFA);
        if numel(mask_all) ~= n_vox
            warning('Segmentation and MPM maps size mismatch for %s. Skipping.', brain_folder);
            continue;
        end

        % Store data for this brain
        all_R1_lastPFA{b} = R1_lastPFA;
        all_R1_PBS{b} = R1_PBS;
        all_R2s_lastPFA{b} = R2s_lastPFA;
        all_R2s_PBS{b} = R2s_PBS;
        all_MTsat_lastPFA{b} = MTsat_lastPFA;
        all_MTsat_PBS{b} = MTsat_PBS;
        all_masks_all{b} = mask_all;
        all_masks_c1{b} = mask_c1;
        all_masks_c2{b} = mask_c2;
        all_masks_c3{b} = mask_c3;
    end

    % Remove empty cells (skipped brains)
    valid_brains = ~cellfun(@isempty, all_R1_lastPFA);
    if ~any(valid_brains)
        error('No valid brains found. Check folder paths and required files.');
    end

    all_R1_lastPFA = all_R1_lastPFA(valid_brains);
    all_R1_PBS = all_R1_PBS(valid_brains);
    all_R2s_lastPFA = all_R2s_lastPFA(valid_brains);
    all_R2s_PBS = all_R2s_PBS(valid_brains);
    all_MTsat_lastPFA = all_MTsat_lastPFA(valid_brains);
    all_MTsat_PBS = all_MTsat_PBS(valid_brains);
    all_masks_all = all_masks_all(valid_brains);
    all_masks_c1 = all_masks_c1(valid_brains);
    all_masks_c2 = all_masks_c2(valid_brains);
    all_masks_c3 = all_masks_c3(valid_brains);
    brain_names = brain_names(valid_brains);
    lastPFA_days_actual = lastPFA_days_actual(valid_brains);
    PBS_days_actual = PBS_days_actual(valid_brains);
    brain_folders_valid = brain_folders(valid_brains);

    % Filter to only Brain1, Brain3, Brain5, Brain6 (skip Brain2 if needed)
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
        warning('None of Brain1, Brain3, Brain5, Brain6 found in valid brains. Using all valid brains.');
        brain_indices_to_keep = 1:numel(brain_names);
    end
    
    % Keep only the selected brains
    all_R1_lastPFA = all_R1_lastPFA(brain_indices_to_keep);
    all_R1_PBS = all_R1_PBS(brain_indices_to_keep);
    all_R2s_lastPFA = all_R2s_lastPFA(brain_indices_to_keep);
    all_R2s_PBS = all_R2s_PBS(brain_indices_to_keep);
    all_MTsat_lastPFA = all_MTsat_lastPFA(brain_indices_to_keep);
    all_MTsat_PBS = all_MTsat_PBS(brain_indices_to_keep);
    all_masks_all = all_masks_all(brain_indices_to_keep);
    all_masks_c1 = all_masks_c1(brain_indices_to_keep);
    all_masks_c2 = all_masks_c2(brain_indices_to_keep);
    all_masks_c3 = all_masks_c3(brain_indices_to_keep);
    brain_names = brain_names(brain_indices_to_keep);
    lastPFA_days_actual = lastPFA_days_actual(brain_indices_to_keep);
    PBS_days_actual = PBS_days_actual(brain_indices_to_keep);

    % ---------------------------------------------------------------------
    % Combine all brains' data and compute statistics across all brains
    % ---------------------------------------------------------------------
    fprintf('\nCombining data from all brains...\n');
    
    % Pre-allocate cell arrays for efficiency, then concatenate once
    R1_lastPFA_cells = cell(numel(all_R1_lastPFA), 1);
    R1_PBS_cells = cell(numel(all_R1_lastPFA), 1);
    R2s_lastPFA_cells = cell(numel(all_R1_lastPFA), 1);
    R2s_PBS_cells = cell(numel(all_R1_lastPFA), 1);
    MTsat_lastPFA_cells = cell(numel(all_R1_lastPFA), 1);
    MTsat_PBS_cells = cell(numel(all_R1_lastPFA), 1);
    mask_c1_cells = cell(numel(all_R1_lastPFA), 1);
    mask_c2_cells = cell(numel(all_R1_lastPFA), 1);
    mask_c3_cells = cell(numel(all_R1_lastPFA), 1);

    for b = 1:numel(all_R1_lastPFA)
        % Remove zero values from either volume
        valid_all = all_masks_all{b} & ~isnan(all_R1_lastPFA{b}) & ~isnan(all_R1_PBS{b}) ...
                   & isfinite(all_R1_lastPFA{b}) & isfinite(all_R1_PBS{b}) ...
                   & (all_R1_lastPFA{b} ~= 0) & (all_R1_PBS{b} ~= 0) ...
                   & (all_R2s_lastPFA{b} ~= 0) & (all_R2s_PBS{b} ~= 0) ...
                   & (all_MTsat_lastPFA{b} ~= 0) & (all_MTsat_PBS{b} ~= 0);

        R1_lastPFA_cells{b} = all_R1_lastPFA{b}(valid_all);
        R1_PBS_cells{b} = all_R1_PBS{b}(valid_all);
        R2s_lastPFA_cells{b} = all_R2s_lastPFA{b}(valid_all);
        R2s_PBS_cells{b} = all_R2s_PBS{b}(valid_all);
        MTsat_lastPFA_cells{b} = all_MTsat_lastPFA{b}(valid_all);
        MTsat_PBS_cells{b} = all_MTsat_PBS{b}(valid_all);
        
        % Store tissue masks with the same valid_all filter
        mask_c1_cells{b} = all_masks_c1{b}(valid_all);
        mask_c2_cells{b} = all_masks_c2{b}(valid_all);
        mask_c3_cells{b} = all_masks_c3{b}(valid_all);
    end

    % Concatenate once (more efficient than repeated concatenation)
    R1_lastPFA_all = vertcat(R1_lastPFA_cells{:});
    R1_PBS_all = vertcat(R1_PBS_cells{:});
    R2s_lastPFA_all = vertcat(R2s_lastPFA_cells{:});
    R2s_PBS_all = vertcat(R2s_PBS_cells{:});
    MTsat_lastPFA_all = vertcat(MTsat_lastPFA_cells{:});
    MTsat_PBS_all = vertcat(MTsat_PBS_cells{:});
    mask_c1_all = vertcat(mask_c1_cells{:});
    mask_c2_all = vertcat(mask_c2_cells{:});
    mask_c3_all = vertcat(mask_c3_cells{:});

    % Compute statistics across all brains combined
    fprintf('Computing orthogonal distance regression (ODR) statistics...\n');
    
    corr_results = struct();
    corr_results.info.brain_folders = brain_folders_valid(brain_indices_to_keep);
    corr_results.info.brain_names = brain_names; % already filtered above
    corr_results.info.lastPFA_days_actual = lastPFA_days_actual; % already filtered above
    corr_results.info.PBS_days_actual = PBS_days_actual; % already filtered above

    % R1/R2*/MTsat statistics across all brains (x=last PFA, y=PBS)
    fprintf('  Computing R₁ statistics across all brains (n=%d voxels)...\n', numel(R1_lastPFA_all));
    corr_results.R1.all = local_fit_and_stats(R1_lastPFA_all, R1_PBS_all);
    fprintf('  Computing R₂* statistics across all brains (n=%d voxels)...\n', numel(R2s_lastPFA_all));
    corr_results.R2s.all = local_fit_and_stats(R2s_lastPFA_all, R2s_PBS_all);
    fprintf('  Computing MT_{sat} statistics across all brains (n=%d voxels)...\n', numel(MTsat_lastPFA_all));
    corr_results.MTsat.all = local_fit_and_stats(MTsat_lastPFA_all, MTsat_PBS_all);

    % Per-brain whole-brain and tissue-class-specific stats
    fprintf('Computing per-brain statistics (whole-brain and tissue-class-specific)...\n');
    corr_results.per_brain = struct();
    tissue_classes = {'dGM', 'cGM', 'WM'};
    tissue_masks_per_brain = {mask_c3_cells, mask_c1_cells, mask_c2_cells};  % dGM=c3, cGM=c1, WM=c2
    
    for b = 1:numel(all_R1_lastPFA)
        corr_results.per_brain(b).name = brain_names{b};
        fprintf('  %s: Whole-brain R₁ (n=%d), R₂* (n=%d), MT_{sat} (n=%d)...\n', brain_names{b}, ...
                numel(R1_lastPFA_cells{b}), numel(R2s_lastPFA_cells{b}), numel(MTsat_lastPFA_cells{b}));
        
        % Whole-brain correlations
        corr_results.per_brain(b).R1 = local_fit_and_stats(R1_lastPFA_cells{b}, R1_PBS_cells{b});
        corr_results.per_brain(b).R2s = local_fit_and_stats(R2s_lastPFA_cells{b}, R2s_PBS_cells{b});
        corr_results.per_brain(b).MTsat = local_fit_and_stats(MTsat_lastPFA_cells{b}, MTsat_PBS_cells{b});
        
        % Tissue-class-specific correlations
        for t = 1:numel(tissue_classes)
            tissue = tissue_classes{t};
            tissue_mask = tissue_masks_per_brain{t}{b};
            
            % Extract tissue-specific voxels
            R1_tissue_x = R1_lastPFA_cells{b}(tissue_mask);
            R1_tissue_y = R1_PBS_cells{b}(tissue_mask);
            R2s_tissue_x = R2s_lastPFA_cells{b}(tissue_mask);
            R2s_tissue_y = R2s_PBS_cells{b}(tissue_mask);
            MTsat_tissue_x = MTsat_lastPFA_cells{b}(tissue_mask);
            MTsat_tissue_y = MTsat_PBS_cells{b}(tissue_mask);
            
            % Compute correlations
            if numel(R1_tissue_x) > 10  % Need sufficient voxels
                corr_results.per_brain(b).R1.(tissue) = local_fit_and_stats(R1_tissue_x, R1_tissue_y);
                fprintf('    R₁ %s: n=%d, r=%.3f\n', tissue, numel(R1_tissue_x), corr_results.per_brain(b).R1.(tissue).r);
            end
            if numel(R2s_tissue_x) > 10
                corr_results.per_brain(b).R2s.(tissue) = local_fit_and_stats(R2s_tissue_x, R2s_tissue_y);
                fprintf('    R₂* %s: n=%d, r=%.3f\n', tissue, numel(R2s_tissue_x), corr_results.per_brain(b).R2s.(tissue).r);
            end
            if numel(MTsat_tissue_x) > 10
                corr_results.per_brain(b).MTsat.(tissue) = local_fit_and_stats(MTsat_tissue_x, MTsat_tissue_y);
                fprintf('    MT_{sat} %s: n=%d, r=%.3f\n', tissue, numel(MTsat_tissue_x), corr_results.per_brain(b).MTsat.(tissue).r);
            end
        end
    end

    % ---------------------------------------------------------------------
    % Generate scatter plots using scatter_kde (if requested)
    % Figure 1: 3×4 (R₁, R₂*, and MT_{sat} for 4 individual brains)
    % Figure 2: 1×3 (R₁, R₂*, and MT_{sat} for all brains combined)
    % Axes: x = last PFA, y = PBS
    % ---------------------------------------------------------------------
    if do_plot
        fprintf('\nGenerating figures...\n');
    
    num_brains = numel(all_R1_lastPFA);
    
    % Figure 1: Individual brains (3 rows × 4 columns)
    fprintf('  Creating Figure 1: Individual brains (3×4 layout)...\n');
    fig_name1 = 'Individual brains: R₁, R₂*, and MT_{sat} (Last PFA vs PBS)';
    [fig_handle1, t1, plot_pos1] = setup_figure_with_tiledlayout(3, 4, [100 100 1500 1875], fig_name1);
    
    % R1 row (row 1)
    for c = 1:num_brains
        ax = nexttile(t1);
        local_scatter_kde_plot(R1_lastPFA_cells{c}, R1_PBS_cells{c}, ...
                               corr_results.per_brain(c).R1, ...
                               sprintf('R₁ %s', brain_names{c}), 0, ax, 'R1');
    end
    
    % R2* row (row 2)
    for c = 1:num_brains
        ax = nexttile(t1);
        local_scatter_kde_plot(R2s_lastPFA_cells{c}, R2s_PBS_cells{c}, ...
                               corr_results.per_brain(c).R2s, ...
                               sprintf('R₂* %s', brain_names{c}), 0, ax, 'R2s');
    end
    
    % MTsat row (row 3)
    for c = 1:num_brains
        ax = nexttile(t1);
        local_scatter_kde_plot(MTsat_lastPFA_cells{c}, MTsat_PBS_cells{c}, ...
                               corr_results.per_brain(c).MTsat, ...
                               sprintf('MT_{sat} %s', brain_names{c}), 0, ax, 'MTsat');
    end
    
    % Add colorbar for KDE (place south outside to avoid overlapping titles)
    cb1 = colorbar(ax, 'southoutside');
    cb1.Label.String = 'Probability density estimate';
    
    % Set font sizes and save figure 1
    set(findobj(fig_handle1, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(fig_handle1, 'Position', plot_pos1);
    
    if ~isempty(output_results) && exist(output_results, 'dir')
        name_file1 = '_VoxelwiseCorr_IndividualBrains_LastPFA_vs_PBS';
        fprintf('  Saving Figure 1: %s\n', [datestr(today, 'yymmdd') name_file1 '.svg']);
        print(fig_handle1, fullfile(output_results, [datestr(today, 'yymmdd') name_file1 '.svg']), '-dsvg');
    end
    
    % Figure 2: All brains combined (1 row × 3 columns)
    fprintf('  Creating Figure 2: All brains combined (1×3 layout)...\n');
    fig_name2 = 'All brains combined: R₁, R₂*, and MT_{sat} (Last PFA vs PBS)';
    [fig_handle2, t2, plot_pos2] = setup_figure_with_tiledlayout(1, 3, [100 100 1800 600], fig_name2);
    
    % Prepare tissue masks for crosses (order: WM, cGM, dGM)
    tissue_masks_all = {mask_c2_all, mask_c1_all, mask_c3_all};
    tissue_labels = {'WM', 'cGM', 'dGM'};
    % High contrast colors: cyan, magenta, yellow
    tissue_colors = {[0, 1, 1], [1, 0, 1], [1, 1, 0]};
    
    ax = nexttile(t2);
    local_scatter_kde_plot(R1_lastPFA_all, R1_PBS_all, corr_results.R1.all, 'R₁ All brains', 0, ax, 'R1', tissue_masks_all, tissue_labels, tissue_colors);
    
    ax2 = nexttile(t2);
    local_scatter_kde_plot(R2s_lastPFA_all, R2s_PBS_all, corr_results.R2s.all, 'R₂* All brains', 0, ax2, 'R2s', tissue_masks_all, tissue_labels, tissue_colors);
    
    ax3 = nexttile(t2);
    local_scatter_kde_plot(MTsat_lastPFA_all, MTsat_PBS_all, corr_results.MTsat.all, 'MT_{sat} All brains', 0, ax3, 'MTsat', tissue_masks_all, tissue_labels, tissue_colors);
    
    % Add colorbar for KDE (place south outside to avoid overlapping titles)
    cb2 = colorbar(ax3, 'southoutside');
    cb2.Label.String = 'Probability density estimate';
    
    % Set font sizes and save figure 2
    set(findobj(fig_handle2, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(fig_handle2, 'Position', plot_pos2);
    
    if ~isempty(output_results) && exist(output_results, 'dir')
        name_file2 = '_VoxelwiseCorr_AllBrains_LastPFA_vs_PBS';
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
%   x = last PFA values - x-axis
%   y = PBS values - y-axis
%   stats = regression statistics (computed as y = slope*x + offset)
%   title_str = title for subplot
%   target_day = target day number for axis label (not used here, kept for compatibility)
%   ax = axes handle (optional, uses gca if not provided)
%   contrast_type = 'R1', 'R2s', or 'MTsat' to determine axis labels and limits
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
        xlabel(ax, 'R_1 Last PFA', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, 'R_1 PBS', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    elseif strcmp(contrast_type, 'R2s')
        xlabel(ax, 'R_2^* Last PFA', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, 'R_2^* PBS', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    else % MTsat
        xlabel(ax, 'MT_{sat} Last PFA', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex'); 
        ylabel(ax, 'MT_{sat} PBS', 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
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

