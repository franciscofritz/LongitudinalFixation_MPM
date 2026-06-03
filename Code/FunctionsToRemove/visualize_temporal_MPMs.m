function visualize_temporal_MPMs(brain_folder, view_type, invivo_path, rotation_angle, invivo_view_type, output_path, slice_number)
%VISUALIZE_TEMPORAL_MPMS Create 3x6 figure showing temporal evolution of MPMs
%   Creates a figure with 3 rows (R1, R2s_OLS, MTsat) and 6 columns
%   (in vivo, in situ, PFA day 0, PFA day 30, PFA day 90, PBS)
%
%   In vivo maps are transformed from MNI space to subject space using
%   transformations from Results/InSitu2MNI/BrainX.
%   All volumes are masked using a brain mask created from the first timepoint
%   (in situ or first PFA) tissue classes.
%
%   INPUT:
%       brain_folder:    Path to brain folder (e.g., 'Brain1', 'Brain3')
%                        If empty, user will be prompted (default: 'Brain3')
%       view_type:       View orientation for ex vivo data - 'transverse', 'coronal', or 'sagittal'
%                        (default: 'transverse')
%       invivo_path:     Path to in vivo data folder (optional, default: 'Code/InVivo_3T')
%       rotation_angle:  In-plane rotation angle: 0, 90, 180, or 270 degrees (default: 0)
%       invivo_view_type: View orientation for in vivo data if different from ex vivo
%                        (default: same as view_type)
%       output_path:     Directory to save figure. If empty, figure is not saved (optional)
%       slice_number:    Slice number to display. If empty, user will be prompted to select iteratively (optional)
%
%   Example:
%       visualize_temporal_MPMs('Brain1', 'transverse')
%       visualize_temporal_MPMs('Brain1', 'transverse', [], 90)  % 90 degree rotation
%       visualize_temporal_MPMs('Brain1', 'transverse', [], 0, 'coronal', 'Results', 50)  % Slice 50

    % Set defaults and prompt user if needed
    if nargin < 1 || isempty(brain_folder)
        brain_folder = input('Enter brain folder name (default: Brain3): ', 's');
        if isempty(brain_folder)
            brain_folder = 'Brain3';
        end
    end
    
    if nargin < 2 || isempty(view_type)
        view_type = input('Enter view type - transverse/coronal/sagittal (default: transverse): ', 's');
        if isempty(view_type)
            view_type = 'transverse';
        end
    end
    
    if nargin < 4 || isempty(rotation_angle)
        rotation_angle = 0;
    end
    
    if nargin < 5 || isempty(invivo_view_type)
        invivo_view_type = view_type;
    end
    
    if nargin < 6
        output_path = [];
    end
    
    if nargin < 7
        slice_number = [];
    end
    
    view_type = lower(view_type);
    invivo_view_type = lower(invivo_view_type);
    
    if ~ismember(view_type, {'transverse', 'coronal', 'sagittal'})
        error('View type must be: transverse, coronal, or sagittal');
    end
    
    if ~ismember(invivo_view_type, {'transverse', 'coronal', 'sagittal'})
        error('In vivo view type must be: transverse, coronal, or sagittal');
    end
    
    if ~ismember(rotation_angle, [0, 90, 180, 270])
        error('Rotation angle must be: 0, 90, 180, or 270 degrees');
    end
    
    % Convert to full path if relative
    if ~contains(brain_folder, filesep)
        brain_folder = fullfile(pwd, brain_folder);
    end
    
    fprintf('===============================================================\n');
    fprintf('Visualizing temporal MPMs for: %s\n', brain_folder);
    fprintf('Ex vivo view: %s\n', view_type);
    fprintf('In vivo view: %s\n', invivo_view_type);
    fprintf('Rotation angle: %d degrees\n', rotation_angle);
    fprintf('Masks: Auto-detected (cleaned_masked MTsat for ex vivo, BrainMask_NoCSF.nii for in vivo)\n');
    fprintf('===============================================================\n');
    
    % ========================================================================
    % ONE-TIME CLEANUP: Remove .nii files if .nii.gz versions exist
    % (This can be removed after cleanup is complete)
    % ========================================================================
    fprintf('Checking for duplicate .nii/.nii.gz files (cleanup)...\n');
    
    % Check transformed output directory
    transformed_output_dir = fullfile(brain_folder, 'InVivo_Transformed');
    if exist(transformed_output_dir, 'dir')
        files_to_check = {'invivo_R1_transformed', 'invivo_R2s_transformed', 'invivo_MTsat_transformed'};
        for f = 1:numel(files_to_check)
            nii_file = fullfile(transformed_output_dir, [files_to_check{f} '.nii']);
            nii_gz_file = fullfile(transformed_output_dir, [files_to_check{f} '.nii.gz']);
            if exist(nii_file, 'file') && exist(nii_gz_file, 'file')
                fprintf('  Removing duplicate: %s (keeping .nii.gz version)\n', nii_file);
                delete(nii_file);
            end
        end
    end
    
    % Check tissue classes folder (will be checked later when we know the path)
    % This will be handled in the mask creation section
    
    % Check if brain folder exists
    if ~exist(brain_folder, 'dir')
        error('Brain folder not found: %s', brain_folder);
    end
    
    % Load timepoints and fixative information
    tp_file = fullfile(brain_folder, 'timepoints_brain.mat');
    if ~exist(tp_file, 'file')
        error('timepoints_brain.mat not found in %s', brain_folder);
    end
    S_tp = load(tp_file, 'days_hh');
    days_hh = S_tp.days_hh(:);
    
    fix_file = fullfile(brain_folder, 'TissueFixativeNames.mat');
    if ~exist(fix_file, 'file')
        error('TissueFixativeNames.mat not found in %s', brain_folder);
    end
    S_fix = load(fix_file, 'TissueFixative');
    TissueFixative = S_fix.TissueFixative(:);
    
    if numel(TissueFixative) ~= numel(days_hh)
        warning('Number of fixative labels does not match number of timepoints. Using minimum length.');
        n = min(numel(TissueFixative), numel(days_hh));
        TissueFixative = TissueFixative(1:n);
        days_hh = days_hh(1:n);
    end
    
    % Identify timepoints
    isPFA = strcmpi(string(TissueFixative), 'PFA');
    isPBS = strcmpi(string(TissueFixative), 'PBS');
    isInSitu = strcmpi(string(TissueFixative), 'In-Situ');
    
    % Find PFA timepoints closest to day 0, 30, and 90
    pfa_days = days_hh(isPFA);
    pfa_idx = find(isPFA);
    
    if isempty(pfa_days)
        error('No PFA timepoints found for this brain');
    end
    
    [~, idx_pfa0] = min(abs(pfa_days - 0));
    [~, idx_pfa30] = min(abs(pfa_days - 30));
    [~, idx_pfa90] = min(abs(pfa_days - 90));
    
    idx_pfa0_global = pfa_idx(idx_pfa0);
    idx_pfa30_global = pfa_idx(idx_pfa30);
    idx_pfa90_global = pfa_idx(idx_pfa90);
    
    % Find in situ (first one) and first PFA for mask creation
    if any(isInSitu)
        insitu_idx = find(isInSitu, 1, 'first');
    else
        warning('No In-Situ timepoint found. Using first timepoint as reference.');
        insitu_idx = 1;
    end
    
    % Find first PFA for mask creation (if in situ not available, use first PFA)
    if any(isPFA)
        pfa_days_for_mask = days_hh(isPFA);
        pfa_idx_for_mask = find(isPFA);
        [~, idx_first_pfa_for_mask] = min(abs(pfa_days_for_mask - 0));
        first_pfa_idx = pfa_idx_for_mask(idx_first_pfa_for_mask);
    else
        first_pfa_idx = [];
    end
    
    % Determine which timepoint to use for mask (prefer in situ, fallback to first PFA)
    if any(isInSitu)
        mask_timepoint_idx = insitu_idx;
        mask_timepoint_type = 'in situ';
    elseif ~isempty(first_pfa_idx)
        mask_timepoint_idx = first_pfa_idx;
        mask_timepoint_type = 'first PFA';
    else
        error('Cannot find in situ or first PFA timepoint for mask creation');
    end
    
    % Find PBS (last one)
    if any(isPBS)
        pbs_days = days_hh(isPBS);
        pbs_idx = find(isPBS);
        [~, idx_max_pbs] = max(pbs_days);
        pbs_idx_global = pbs_idx(idx_max_pbs);
    else
        error('No PBS timepoints found for this brain');
    end
    
    fprintf('Found timepoints:\n');
    fprintf('  In situ: day %.2f (index %d)\n', days_hh(insitu_idx), insitu_idx);
    fprintf('  PFA day 0: day %.2f (index %d)\n', days_hh(idx_pfa0_global), idx_pfa0_global);
    fprintf('  PFA day 30: day %.2f (index %d)\n', days_hh(idx_pfa30_global), idx_pfa30_global);
    fprintf('  PFA day 90: day %.2f (index %d)\n', days_hh(idx_pfa90_global), idx_pfa90_global);
    fprintf('  PBS: day %.2f (index %d)\n', days_hh(pbs_idx_global), pbs_idx_global);
    
    % Map timepoints to 250515_TissueReg date folders
    tissueReg_root = fullfile(brain_folder, '250515_TissueReg');
    if ~exist(tissueReg_root, 'dir')
        error('250515_TissueReg folder not found in %s', brain_folder);
    end
    
    % Get date folders
    d = dir(tissueReg_root);
    d = d([d.isdir]);
    d = d(~ismember({d.name}, {'.', '..'}));
    date_folders = sort({d.name}')';
    
    % Try to use TableTissue for accurate mapping
    analysis_folder = fullfile(brain_folder, '250515_Analysis');
    date_insitu = [];
    date_pfa0 = [];
    date_pfa30 = [];
    date_pfa90 = [];
    date_pbs = [];
    use_tabletissue = false;
    
    if exist(analysis_folder, 'dir')
        table_files_updated = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat'));
        table_files_regular = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_wTS.mat'));
        
        if ~isempty(table_files_updated)
            table_files = table_files_updated;
        elseif ~isempty(table_files_regular)
            table_files = table_files_regular;
        else
            table_files = [];
        end
        
        if ~isempty(table_files)
            [~, idx_latest] = max([table_files.datenum]);
            table_file = fullfile(table_files(idx_latest).folder, table_files(idx_latest).name);
            try
                load(table_file, 'TableTissue');
                fprintf('Using TableTissue for date folder mapping\n');
                
                % Use TableTissue to find folder names directly (like reference code)
                % Find in situ timepoint in table
                insitu_rows = TableTissue(strcmpi(string(TableTissue.Fixative), 'In-Situ'), :);
                if ~isempty(insitu_rows)
                    % Use first In-Situ if multiple
                    date_insitu = char(string(insitu_rows.FolderName(1)));
                else
                    % Fallback: use first folder from table
                    all_folders = unique(TableTissue.FolderName, 'stable');
                    date_insitu = char(string(all_folders(1)));
                end
                
                % Find PFA timepoints in table
                pfa_rows = TableTissue(strcmpi(string(TableTissue.Fixative), 'PFA'), :);
                if ~isempty(pfa_rows)
                    pfa_times = pfa_rows.Time;
                    [~, idx_pfa0_table] = min(abs(pfa_times - 0));
                    [~, idx_pfa30_table] = min(abs(pfa_times - 30));
                    [~, idx_pfa90_table] = min(abs(pfa_times - 90));
                    
                    date_pfa0 = char(string(pfa_rows.FolderName(idx_pfa0_table)));
                    date_pfa30 = char(string(pfa_rows.FolderName(idx_pfa30_table)));
                    date_pfa90 = char(string(pfa_rows.FolderName(idx_pfa90_table)));
                else
                    error('No PFA timepoints found in TableTissue');
                end
                
                % Find PBS timepoint in table (use the last one if multiple available)
                pbs_rows = TableTissue(strcmpi(string(TableTissue.Fixative), 'PBS'), :);
                if ~isempty(pbs_rows)
                    [~, idx_max_pbs_table] = max(pbs_rows.Time);
                    date_pbs = char(string(pbs_rows.FolderName(idx_max_pbs_table)));
                else
                    error('No PBS timepoints found in TableTissue');
                end
                
                % All dates found from TableTissue
                use_tabletissue = true;
            catch ME
                warning('Could not load or parse TableTissue: %s. Trying alternative method.', ME.message);
            end
        end
    end
    
    % Fallback to folder order if TableTissue mapping failed
    if ~use_tabletissue
        n_map = min(numel(days_hh), numel(date_folders));
        date_names = date_folders(1:n_map);
        fprintf('Using folder order for date mapping\n');
        
        % Get date folder names for our timepoints using index mapping
        if insitu_idx <= numel(date_names)
            date_insitu = char(date_names{insitu_idx});
        else
            error('In situ index out of range for date folders');
        end
        
        if idx_pfa0_global <= numel(date_names)
            date_pfa0 = char(date_names{idx_pfa0_global});
        else
            error('PFA day 0 index out of range for date folders');
        end
        
        if idx_pfa30_global <= numel(date_names)
            date_pfa30 = char(date_names{idx_pfa30_global});
        else
            error('PFA day 30 index out of range for date folders');
        end
        
        if idx_pfa90_global <= numel(date_names)
            date_pfa90 = char(date_names{idx_pfa90_global});
        else
            error('PFA day 90 index out of range for date folders');
        end
        
        if pbs_idx_global <= numel(date_names)
            date_pbs = char(date_names{pbs_idx_global});
        else
            error('PBS index out of range for date folders');
        end
    end
    
    % Find date folder for mask timepoint
    date_mask_timepoint = [];
    if use_tabletissue
        if strcmp(mask_timepoint_type, 'in situ')
            insitu_rows = TableTissue(strcmpi(string(TableTissue.Fixative), 'In-Situ'), :);
            if ~isempty(insitu_rows)
                date_mask_timepoint = char(string(insitu_rows.FolderName(1)));
            end
        else % first PFA
            pfa_rows = TableTissue(strcmpi(string(TableTissue.Fixative), 'PFA'), :);
            if ~isempty(pfa_rows)
                pfa_times = pfa_rows.Time;
                [~, idx_first_pfa_table] = min(abs(pfa_times - 0));
                date_mask_timepoint = char(string(pfa_rows.FolderName(idx_first_pfa_table)));
            end
        end
    else
        if mask_timepoint_idx <= numel(date_names)
            date_mask_timepoint = char(date_names{mask_timepoint_idx});
        end
    end
    
    if isempty(date_mask_timepoint)
        error('Could not determine date folder for mask timepoint');
    end
    
    % Load volumes - helper function to load as 3D
    fprintf('Loading volumes...\n');
    
    % Load ex vivo volumes (without masks for now - will apply common mask later)
    folder_insitu = fullfile(tissueReg_root, date_insitu);
    folder_pfa0 = fullfile(tissueReg_root, date_pfa0);
    folder_pfa30 = fullfile(tissueReg_root, date_pfa30);
    folder_pfa90 = fullfile(tissueReg_root, date_pfa90);
    folder_pbs = fullfile(tissueReg_root, date_pbs);
    
    % Load ex vivo volumes (masks are automatically applied in load_MPMs_3D, but we'll override with common mask)
    [R1_insitu, R2s_insitu, MTsat_insitu] = load_MPMs_3D(folder_insitu);
    [R1_pfa0, R2s_pfa0, MTsat_pfa0] = load_MPMs_3D(folder_pfa0);
    [R1_pfa30, R2s_pfa30, MTsat_pfa30] = load_MPMs_3D(folder_pfa30);
    [R1_pfa90, R2s_pfa90, MTsat_pfa90] = load_MPMs_3D(folder_pfa90);
    [R1_pbs, R2s_pbs, MTsat_pbs] = load_MPMs_3D(folder_pbs);
    
    % Get reference size from ex vivo volumes
    ref_size = size(R1_insitu);
    
    % ========================================================================
    % Create brain mask from first timepoint (in situ or first PFA)
    % ========================================================================
    fprintf('Creating brain mask from %s timepoint...\n', mask_timepoint_type);
    folder_mask_timepoint = fullfile(tissueReg_root, date_mask_timepoint);
    mask_folder_tissue = fullfile(folder_mask_timepoint, 'tissue_classes');
    
    if ~exist(mask_folder_tissue, 'dir')
        error('tissue_classes folder not found in %s', folder_mask_timepoint);
    end
    
    % Cleanup: Remove .nii files if .nii.gz versions exist in tissue_classes folder
    all_files = dir(fullfile(mask_folder_tissue, '*.nii*'));
    for f = 1:numel(all_files)
        [~, name, ext] = fileparts(all_files(f).name);
        if strcmpi(ext, '.nii') && ~contains(all_files(f).name, '.gz')
            % Check if .nii.gz version exists
            nii_gz_file = fullfile(mask_folder_tissue, [name '.gz']);
            if exist(nii_gz_file, 'file')
                fprintf('  Removing duplicate: %s (keeping .nii.gz version)\n', all_files(f).name);
                delete(fullfile(mask_folder_tissue, all_files(f).name));
            end
        end
    end
    
    % Load tissue classes c1, c2, c3
    c1_file = dir(fullfile(mask_folder_tissue, 'c1*.nii*'));
    c2_file = dir(fullfile(mask_folder_tissue, 'c2*.nii*'));
    c3_file = dir(fullfile(mask_folder_tissue, 'c3*.nii*'));
    
    if isempty(c1_file) || isempty(c2_file) || isempty(c3_file)
        error('c1*/c2*/c3* segmentation files not found in %s', mask_folder_tissue);
    end
    
    c1_vol = local_load_nifti(fullfile(c1_file(1).folder, c1_file(1).name));
    c2_vol = local_load_nifti(fullfile(c2_file(1).folder, c2_file(1).name));
    c3_vol = local_load_nifti(fullfile(c3_file(1).folder, c3_file(1).name));
    
    % Load AreasToClean masks for c1 and c2
    ac1_file = dir(fullfile(mask_folder_tissue, 'AreasToClean_c1*.nii*'));
    ac2_file = dir(fullfile(mask_folder_tissue, 'AreasToClean_c2*.nii*'));
    
    if ~isempty(ac1_file)
        ac1_vol = local_load_nifti(fullfile(ac1_file(1).folder, ac1_file(1).name));
    else
        ac1_vol = zeros(size(c1_vol));
    end
    
    if ~isempty(ac2_file)
        ac2_vol = local_load_nifti(fullfile(ac2_file(1).folder, ac2_file(1).name));
    else
        ac2_vol = zeros(size(c2_vol));
    end
    
    % Apply cleaning masks to c1 and c2 (remove areas to clean)
    thr_clean = 0.5;  % Threshold for cleaning mask
    clean1 = ac1_vol > thr_clean;
    clean2 = ac2_vol > thr_clean;
    
    c1_cleaned = c1_vol;
    c1_cleaned(clean1) = 0;  % Remove areas to clean from c1
    c2_cleaned = c2_vol;
    c2_cleaned(clean2) = 0;  % Remove areas to clean from c2
    
    % Create brain mask: sum cleaned c1, cleaned c2, and c3, then threshold at 0.8
    sum_tissue = c1_cleaned + c2_cleaned + c3_vol;
    brain_mask = sum_tissue > 0.8;
    
    % Ensure mask size matches reference size
    if ~isequal(size(brain_mask), ref_size)
        warning('Brain mask size does not match reference size. Resizing mask...');
        brain_mask = imresize3(double(brain_mask), ref_size, 'nearest') > 0.5;
    end
    
    fprintf('Brain mask created. Voxel count: %d\n', sum(brain_mask(:)));
    
    % ========================================================================
    % Transform in vivo MNI maps to subject space
    % ========================================================================
    [~, brain_name] = fileparts(brain_folder);
    R1_invivo = [];
    R2s_invivo = [];
    MTsat_invivo = [];
    
    % Default in vivo path
    if nargin < 3 || isempty(invivo_path)
        invivo_path = fullfile('Code', 'InVivo_3T');
    end
    
    % Check for transformation files
    transforms_dir = fullfile('Results', 'InSitu2MNI', brain_name);
    affine_file = dir(fullfile(transforms_dir, '*GenericAffine.mat'));
    inverse_warp_file = dir(fullfile(transforms_dir, '*1InverseWarp.nii*'));
    
    % Output directory for transformed images (persistent, not temporary)
    transformed_output_dir = fullfile(brain_folder, 'InVivo_Transformed');
    
    if exist(transforms_dir, 'dir') && ~isempty(affine_file) && ~isempty(inverse_warp_file)
        fprintf('Checking for transformed in vivo maps...\n');
        fprintf('  Output directory: %s\n', transformed_output_dir);
        
        % Define output file paths
        output_R1 = fullfile(transformed_output_dir, 'invivo_R1_transformed.nii.gz');
        output_R2s = fullfile(transformed_output_dir, 'invivo_R2s_transformed.nii.gz');
        output_MTsat = fullfile(transformed_output_dir, 'invivo_MTsat_transformed.nii.gz');
        
        % Check if transformed images already exist
        R1_exists = exist(output_R1, 'file');
        R2s_exists = exist(output_R2s, 'file');
        MTsat_exists = exist(output_MTsat, 'file');
        
        % Load existing transformed images if available
        if R1_exists
            fprintf('  Loading existing transformed R1: %s\n', output_R1);
            R1_info = niftiinfo(output_R1);
            R1_invivo = R1_info.MultiplicativeScaling * ...
                (double(niftiread(R1_info)) + R1_info.AdditiveOffset);
        end
        
        if R2s_exists
            fprintf('  Loading existing transformed R2s: %s\n', output_R2s);
            R2s_info = niftiinfo(output_R2s);
            R2s_invivo = R2s_info.MultiplicativeScaling * ...
                (double(niftiread(R2s_info)) + R2s_info.AdditiveOffset);
        end
        
        if MTsat_exists
            fprintf('  Loading existing transformed MTsat: %s\n', output_MTsat);
            MTsat_info = niftiinfo(output_MTsat);
            MTsat_invivo = MTsat_info.MultiplicativeScaling * ...
                (double(niftiread(MTsat_info)) + MTsat_info.AdditiveOffset);
        end
        
        % Transform images that don't exist yet
        if ~R1_exists || ~R2s_exists || (~MTsat_exists && exist(fullfile(invivo_path, 'mean_MTsat.nii'), 'file'))
            fprintf('Transforming in vivo maps from MNI to subject space...\n');
            fprintf('  Using transformations from: %s\n', transforms_dir);
            
            % Create output directory if it doesn't exist
            if ~exist(transformed_output_dir, 'dir')
                mkdir(transformed_output_dir);
            end
            
            % Reference image (first timepoint MTsat for size/orientation)
            ref_image_file = dir(fullfile(folder_mask_timepoint, 'optAntsLR_*MTsat.nii.gz'));
            if isempty(ref_image_file)
                ref_image_file = dir(fullfile(folder_mask_timepoint, 'optAntsLR_tr*MTsat.nii.gz'));
            end
            if isempty(ref_image_file)
                error('Reference image not found in %s', folder_mask_timepoint);
            end
            ref_image_path = fullfile(ref_image_file(1).folder, ref_image_file(1).name);
            
            % In vivo MNI maps
            invivo_R1_mni = fullfile(invivo_path, 'mean_R1.nii');
            invivo_R2s_mni = fullfile(invivo_path, 'mean_R2s.nii');
            invivo_MTsat_mni = fullfile(invivo_path, 'mean_MTsat.nii');
            
            if exist(invivo_R1_mni, 'file') && exist(invivo_R2s_mni, 'file')
                affine_path = fullfile(affine_file(1).folder, affine_file(1).name);
                inverse_warp_path = fullfile(inverse_warp_file(1).folder, inverse_warp_file(1).name);
                
                % Transform R1 if it doesn't exist
                if ~R1_exists
                    cmd_R1 = sprintf('antsApplyTransforms -d 3 -r %s -i %s -o %s -t [%s,1] -t %s -n BSpline', ...
                        ref_image_path, invivo_R1_mni, output_R1, affine_path, inverse_warp_path);
                    fprintf('  Transforming R1...\n');
                    [status, ~] = system(cmd_R1);
                    if status == 0 && exist(output_R1, 'file')
                        R1_info = niftiinfo(output_R1);
                        R1_invivo = R1_info.MultiplicativeScaling * ...
                            (double(niftiread(R1_info)) + R1_info.AdditiveOffset);
                        fprintf('  R1 transformation completed and saved.\n');
                    else
                        warning('Failed to transform R1. Command: %s', cmd_R1);
                    end
                end
                
                % Transform R2s if it doesn't exist
                if ~R2s_exists
                    cmd_R2s = sprintf('antsApplyTransforms -d 3 -r %s -i %s -o %s -t [%s,1] -t %s -n BSpline', ...
                        ref_image_path, invivo_R2s_mni, output_R2s, affine_path, inverse_warp_path);
                    fprintf('  Transforming R2s...\n');
                    [status, ~] = system(cmd_R2s);
                    if status == 0 && exist(output_R2s, 'file')
                        R2s_info = niftiinfo(output_R2s);
                        R2s_invivo = R2s_info.MultiplicativeScaling * ...
                            (double(niftiread(R2s_info)) + R2s_info.AdditiveOffset);
                        fprintf('  R2s transformation completed and saved.\n');
                    else
                        warning('Failed to transform R2s. Command: %s', cmd_R2s);
                    end
                end
                
                % Transform MTsat if available and doesn't exist
                if exist(invivo_MTsat_mni, 'file') && ~MTsat_exists
                    cmd_MTsat = sprintf('antsApplyTransforms -d 3 -r %s -i %s -o %s -t [%s,1] -t %s -n BSpline', ...
                        ref_image_path, invivo_MTsat_mni, output_MTsat, affine_path, inverse_warp_path);
                    fprintf('  Transforming MTsat...\n');
                    [status, ~] = system(cmd_MTsat);
                    if status == 0 && exist(output_MTsat, 'file')
                        MTsat_info = niftiinfo(output_MTsat);
                        MTsat_invivo = MTsat_info.MultiplicativeScaling * ...
                            (double(niftiread(MTsat_info)) + MTsat_info.AdditiveOffset);
                        fprintf('  MTsat transformation completed and saved.\n');
                    else
                        warning('Failed to transform MTsat. Command: %s', cmd_MTsat);
                    end
                end
            else
                warning('In vivo MNI maps not found. Expected: %s, %s', invivo_R1_mni, invivo_R2s_mni);
            end
        else
            fprintf('  All transformed images already exist. Skipping transformation.\n');
        end
    else
        warning('Transformation files not found in %s. Skipping in vivo transformation.', transforms_dir);
    end
    
    % If transformation failed or not available, create empty volumes
    if isempty(R1_invivo)
        R1_invivo = nan(ref_size);
        R2s_invivo = nan(ref_size);
        MTsat_invivo = nan(ref_size);
        fprintf('Note: In vivo data not available. Will show empty for first column.\n');
    end
    
    % ========================================================================
    % Apply common brain mask to ALL volumes
    % ========================================================================
    fprintf('Applying brain mask to all volumes...\n');
    
    % Apply mask to in vivo volumes
    if ~all(isnan(R1_invivo(:)))
        R1_invivo = R1_invivo .* brain_mask;
        R2s_invivo = R2s_invivo .* brain_mask;
        MTsat_invivo = MTsat_invivo .* brain_mask;
    end
    
    % Apply mask to ex vivo volumes (override any previous masking)
    R1_insitu = R1_insitu .* brain_mask;
    R2s_insitu = R2s_insitu .* brain_mask;
    MTsat_insitu = MTsat_insitu .* brain_mask;
    
    R1_pfa0 = R1_pfa0 .* brain_mask;
    R2s_pfa0 = R2s_pfa0 .* brain_mask;
    MTsat_pfa0 = MTsat_pfa0 .* brain_mask;
    
    R1_pfa30 = R1_pfa30 .* brain_mask;
    R2s_pfa30 = R2s_pfa30 .* brain_mask;
    MTsat_pfa30 = MTsat_pfa30 .* brain_mask;
    
    R1_pfa90 = R1_pfa90 .* brain_mask;
    R2s_pfa90 = R2s_pfa90 .* brain_mask;
    MTsat_pfa90 = MTsat_pfa90 .* brain_mask;
    
    R1_pbs = R1_pbs .* brain_mask;
    R2s_pbs = R2s_pbs .* brain_mask;
    MTsat_pbs = MTsat_pbs .* brain_mask;
    
    fprintf('Brain mask applied to all volumes.\n');
    
    % Create figure
    fig_handle = figure;
    set(fig_handle, get_default_figure_settings());
    plot_pos = [100 100 1800 1250];
    set(gcf, 'Position', plot_pos);
    
    % 3 rows (contrasts) x 6 columns (timepoints)
    % Colorbar shown on the last column (6th) - outside east
    t = tiledlayout(3, 6);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
    
    % Colormap ranges
    clim_R1 = [0, 5];
    clim_R2s = [10, 50];
    clim_MTsat = [0, 3];
    
    % ========================================================================
    % Slice selection interface
    % ========================================================================
    if isempty(slice_number)
        fprintf('\n===============================================================\n');
        fprintf('SLICE SELECTION INTERFACE\n');
        fprintf('===============================================================\n');
        fprintf('You will be shown preview images to select the best slice.\n');
        fprintf('View type: %s\n', view_type);
        fprintf('Volume size: %s\n', mat2str(ref_size));
        
        % Get maximum slice number for this view
        switch view_type
            case 'transverse'
                max_slice = ref_size(3);
            case 'coronal'
                max_slice = ref_size(2);
            case 'sagittal'
                max_slice = ref_size(1);
        end
        
        fprintf('Available slice range: 1 to %d\n', max_slice);
        fprintf('Starting with middle slice: %d\n', round(max_slice/2));
        
        current_slice = round(max_slice / 2);
        user_satisfied = false;
        
        while ~user_satisfied
            % Create preview figure
            preview_fig = figure('Position', [100, 100, 1200, 400], 'Name', 'Slice Preview');
            
            % Show preview for R1, R2s, MTsat from in situ
            preview_volumes = {R1_insitu, R2s_insitu, MTsat_insitu};
            preview_names = {'R1', 'R2s', 'MTsat'};
            preview_clim = {[0, 5], [10, 50], [0, 3]};
            
            for p = 1:3
                subplot(1, 3, p);
                vol = preview_volumes{p};
                img = extract_slice(vol, current_slice, view_type);
                
                % Apply rotation if specified
                if rotation_angle ~= 0
                    num_rotations = rotation_angle / 90;
                    img = rot90(img, num_rotations);
                end
                
                imagesc(img, preview_clim{p});
                colormap(gca, 'gray');
                axis off;
                title(sprintf('%s - Slice %d/%d', preview_names{p}, current_slice, max_slice), ...
                    'FontSize', 12, 'FontWeight', 'bold');
            end
            
            sgtitle(sprintf('Preview: %s view, Slice %d/%d (Rotation: %d°)', ...
                view_type, current_slice, max_slice, rotation_angle), ...
                'FontSize', 14, 'FontWeight', 'bold');
            
            % Prompt user
            fprintf('\nCurrent slice: %d/%d\n', current_slice, max_slice);
            fprintf('Options:\n');
            fprintf('  [Enter] or [y] - Use this slice and continue\n');
            fprintf('  [n] - Try different slice\n');
            fprintf('  [<number>] - Jump to specific slice number\n');
            fprintf('  [q] - Quit\n');
            
            user_input = input('Your choice: ', 's');
            
            if isempty(user_input) || strcmpi(user_input, 'y') || strcmpi(user_input, 'yes')
                user_satisfied = true;
                slice_number = current_slice;
                fprintf('Using slice %d\n', slice_number);
            elseif strcmpi(user_input, 'n') || strcmpi(user_input, 'no')
                % Ask for new slice number
                new_slice_str = input(sprintf('Enter new slice number (1-%d): ', max_slice), 's');
                new_slice = str2double(new_slice_str);
                if ~isnan(new_slice) && new_slice >= 1 && new_slice <= max_slice
                    current_slice = round(new_slice);
                else
                    fprintf('Invalid slice number. Keeping current slice.\n');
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
        
        fprintf('===============================================================\n\n');
    else
        % Validate slice number
        switch view_type
            case 'transverse'
                max_slice = ref_size(3);
            case 'coronal'
                max_slice = ref_size(2);
            case 'sagittal'
                max_slice = ref_size(1);
        end
        
        if slice_number < 1 || slice_number > max_slice
            error('Slice number %d is out of range (1-%d) for %s view', slice_number, max_slice, view_type);
        end
    end
    
    % Get slice indices based on view types (use selected slice number)
    slice_idx_exvivo = slice_number;
    slice_idx_invivo = slice_number;  % Use same slice for in vivo
    
    % Organize data: rows = contrasts, cols = timepoints (6 timepoints for 3x6 figure)
    % Timepoints: in vivo, in situ, PFA day 0, PFA day 30, PFA day 90, PBS
    % Row 1: R1
    R1_data = {R1_invivo, R1_insitu, R1_pfa0, R1_pfa30, R1_pfa90, R1_pbs};
    % Row 2: R2s
    R2s_data = {R2s_invivo, R2s_insitu, R2s_pfa0, R2s_pfa30, R2s_pfa90, R2s_pbs};
    % Row 3: MTsat
    MTsat_data = {MTsat_invivo, MTsat_insitu, MTsat_pfa0, MTsat_pfa30, MTsat_pfa90, MTsat_pbs};
    
    all_data = {R1_data; R2s_data; MTsat_data};
    all_clim = {clim_R1; clim_R2s; clim_MTsat};
    contrast_names = {'R1', 'R2s_OLS', 'MTsat'};
    timepoint_labels = {'In vivo', 'In situ', 'PFA day 0', 'PFA day 30', 'PFA day 90', 'PBS'};
    
    % Plot
    for row = 1:3  % contrasts
        for col = 1:6  % timepoints
            ax = nexttile(t);
            vol = all_data{row}{col};
            
            % Extract slice based on view (in vivo uses different view type)
            if col == 1  % In vivo
                img = extract_slice(vol, slice_idx_invivo, invivo_view_type);
            else  % Ex vivo timepoints
                img = extract_slice(vol, slice_idx_exvivo, view_type);
            end
            
            % Apply rotation if specified
            if rotation_angle ~= 0
                num_rotations = rotation_angle / 90;
                img = rot90(img, num_rotations);
            end
            
            % Handle NaN/invalid data (e.g., missing in vivo)
            if any(isnan(img(:)))
                img = zeros(size(img));
            end
            
            imagesc(img, all_clim{row});
            colormap(ax, 'gray');
            axis(ax, 'off');
            set(ax, 'YDir', 'normal');
            
            % Add labels on first row and first column
            if row == 1
                title(timepoint_labels{col}, 'FontSize', 18, 'FontWeight', 'bold');
            end
            
            if col == 1
                ylabel(contrast_names{row}, 'FontSize', 18, 'FontWeight', 'bold');
            end
            
            % Add colorbar on last column (6th) - outside east
            if col == 6
                cb = colorbar(ax, 'eastoutside');
                cb.Label.String = contrast_names{row};
                cb.Label.FontSize = 16;
                cb.Label.FontWeight = 'bold';
            end
        end
    end
    
    % Add overall title
    [~, brain_name] = fileparts(brain_folder);
    sgtitle(sprintf('%s - %s view', brain_name, view_type), 'FontSize', 20, 'FontWeight', 'bold');
    
    % Set font sizes for all axes (matching reference code style)
    set(findobj(fig_handle, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(fig_handle, 'Position', plot_pos);
    
    % Save figure if output path is provided
    if ~isempty(output_path) && exist(output_path, 'dir')
        filename = sprintf('%s_TemporalMPMs_%s_%s', datestr(today, 'yymmdd'), brain_name, view_type);
        if rotation_angle ~= 0
            filename = sprintf('%s_rot%d', filename, rotation_angle);
        end
        filename = [filename '.svg'];
        filepath = fullfile(output_path, filename);
        fprintf('Saving figure: %s\n', filename);
        print(fig_handle, filepath, '-dsvg');
    end
    
    fprintf('Figure created successfully!\n');
end

function [R1_vol, R2s_vol, MTsat_vol] = load_MPMs_3D(folder_path)
% Load MPM volumes as 3D arrays (not reshaped)
% Also loads cleaned_masked MTsat file and uses it as mask for R1 and R2s_OLS
    prefix_files = 'optAntsLR_th';
    mtsat_file = dir(fullfile(folder_path, [prefix_files '*MTsat.nii.gz']));
    
    if isempty(mtsat_file)
        prefix_files = 'optAntsLR_tr';
        mtsat_file = dir(fullfile(folder_path, [prefix_files '*MTsat.nii.gz']));
    end
    
    if isempty(mtsat_file)
        error('MTsat file not found in %s', folder_path);
    end
    
    r1_file = dir(fullfile(folder_path, [prefix_files '*R1.nii.gz']));
    r2s_file = dir(fullfile(folder_path, [prefix_files '*R2s_OLS.nii.gz']));
    
    if isempty(r1_file)
        error('R1 file not found in %s', folder_path);
    end
    if isempty(r2s_file)
        error('R2s_OLS file not found in %s', folder_path);
    end
    
    % Find cleaned_masked MTsat file for masking
    cleaned_masked_file = dir(fullfile(folder_path, '*cleaned_masked*MTsat*.nii*'));
    if isempty(cleaned_masked_file)
        warning('cleaned_masked MTsat file not found in %s. Proceeding without mask.', folder_path);
        brain_mask = [];
    else
        % Load cleaned_masked MTsat file and use as mask
        cleaned_masked_nii = niftiinfo(fullfile(cleaned_masked_file(1).folder, cleaned_masked_file(1).name));
        brain_mask = double(niftiread(cleaned_masked_nii));
        brain_mask = brain_mask > 0;  % Binarize mask
    end
    
    % Load volumes
    MTsat_vol_nii = niftiinfo(fullfile(mtsat_file.folder, mtsat_file.name));
    MTsat_vol = MTsat_vol_nii.MultiplicativeScaling * ...
              (double(niftiread(MTsat_vol_nii)) + MTsat_vol_nii.AdditiveOffset);
    
    R1_vol_nii = niftiinfo(fullfile(r1_file.folder, r1_file.name));
    R1_vol = R1_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(R1_vol_nii)) + R1_vol_nii.AdditiveOffset);
    
    R2s_vol_nii = niftiinfo(fullfile(r2s_file.folder, r2s_file.name));
    R2s_vol = R2s_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(R2s_vol_nii)) + R2s_vol_nii.AdditiveOffset);
    
    % Apply reasonable thresholds but keep as 3D
    MTsat_vol = MTsat_vol .* double(MTsat_vol > 0 & MTsat_vol < 5);
    R1_vol = R1_vol .* double(R1_vol > 0 & R1_vol < 10);
    R2s_vol = R2s_vol .* double(R2s_vol > 0 & R2s_vol < 100);
    
    % Apply mask to R1 and R2s_OLS if available
    if ~isempty(brain_mask)
        % Ensure mask size matches volume size
        if ~isequal(size(brain_mask), size(R1_vol))
            warning('Mask size does not match volume size in %s. Resizing mask...', folder_path);
            brain_mask = imresize3(brain_mask, size(R1_vol), 'nearest') > 0.5;
        end
        R1_vol = R1_vol .* brain_mask;
        R2s_vol = R2s_vol .* brain_mask;
    end
end

function slice_idx = get_slice_index(vol_size, view_type)
% Get slice index (middle slice) based on view type
    view_type = lower(view_type);
    switch view_type
        case 'transverse'
            slice_idx = round(vol_size(3) / 2);
        case 'coronal'
            slice_idx = round(vol_size(2) / 2);
        case 'sagittal'
            slice_idx = round(vol_size(1) / 2);
        otherwise
            error('Unknown view type: %s', view_type);
    end
end

function img = extract_slice(vol, slice_idx, view_type)
% Extract 2D slice from 3D volume based on view type
    view_type = lower(view_type);
    switch view_type
        case 'transverse'
            img = vol(:, :, slice_idx);
        case 'coronal'
            img = squeeze(vol(:, slice_idx, :));
        case 'sagittal'
            img = squeeze(vol(slice_idx, :, :));
        otherwise
            error('Unknown view type: %s', view_type);
    end
end

function vol = local_load_nifti(fname)
% Helper to load .nii or .nii.gz into a double volume.
    [folder, name, ext] = fileparts(fname);
    if strcmpi(ext, '.gz')
        gunzip(fname, folder);
        nii_path = fullfile(folder, name);
    else
        nii_path = fname;
    end
    info = niftiinfo(nii_path);
    vol = double(niftiread(info));
end

