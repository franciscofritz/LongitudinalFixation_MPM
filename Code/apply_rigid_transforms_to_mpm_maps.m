function apply_rigid_transforms_to_mpm_maps(folder_list, folder_list_out, params)
%APPLY_TRANSFORM_TO_MPM_MAPS Apply rigid transformations to all MPM maps after creation
%
%   This function applies rigid body transformation matrices to ALL timepoints
%   after MPM creation (step 1) and before thresholding (step 3).
%   This ensures consistent orientation for all subsequent processing steps.
%   Transformed files are saved with 'tr_' prefix in the output folder.
%
%   Inputs:
%       folder_list - Cell array of input folders (from step 1, OriginalMPM/{timepoint}/)
%       folder_list_out - Cell array of output folders (TransformedMPM/{timepoint}/)
%       params - Structure containing:
%           .Matrix_Transformation - Transformation matrices (from brain_config or file)
%           .jobpath - Optional: path to SPM job file (default: 'apply_transform_job.m')
%           .force_identity - Optional: force first timepoint to use identity (default: false)

nrun = numel(folder_list);

if isfield(params, 'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'apply_transform_job.m'};
end

spm('defaults', 'FMRI');

% Load transformation matrices
if ~isfield(params, 'Matrix_Transformation')
    error('Transformation matrices not available, code stops here!');
else
    if ischar(params.Matrix_Transformation) || isstring(params.Matrix_Transformation)
        % Legacy: load from file
        load(params.Matrix_Transformation);
        if exist('Mat', 'var')
            Mat_input = Mat;
        elseif exist('mat', 'var')
            Mat_input = mat;
        else
            error('Wrong name of the cell variable in manual_transformation.mat');
        end
    elseif isnumeric(params.Matrix_Transformation) || iscell(params.Matrix_Transformation)
        % Direct cell array or numeric
        Mat_input = params.Matrix_Transformation;
    else
        error('Invalid Matrix_Transformation format');
    end
    
    % Handle size mismatches (can be n, n-1, or n+1 folders)
    if iscell(Mat_input)
        num_mats = length(Mat_input);
    else
        num_mats = size(Mat_input, 1);
    end
    
    num_folders = numel(folder_list);
    
    if num_mats == num_folders
        Mat_to_use = Mat_input;
    elseif num_mats == num_folders - 1
        % First folder uses identity, rest use provided matrices
        if iscell(Mat_input)
            Mat_to_use = [{eye(4)}; Mat_input(:)];
        else
            Mat_to_use = [{eye(4)}; num2cell(Mat_input, 2)];
        end
    elseif num_mats == num_folders + 1
        % Skip first matrix
        if iscell(Mat_input)
            Mat_to_use = Mat_input(2:end);
        else
            Mat_to_use = Mat_input(2:end, :);
        end
    else
        error('Transformation matrices (%d) must match number of folders (%d), or be %d-1 or %d+1', ...
            num_mats, num_folders, num_folders, num_folders);
    end
    
    % Ensure cell format for indexing
    if ~iscell(Mat_to_use) && isnumeric(Mat_to_use)
        Mat_to_use = num2cell(Mat_to_use, 2);
    end
    
    disp('. Transformation matrices loaded.');
end

if isfield(params, 'force_identity') && params.force_identity
    Mat_to_use{1} = eye(4);
end

% Process each timepoint
for indx_folder = 1:nrun
    [~, timepoint_folder] = fileparts(folder_list{indx_folder});
    disp(['. Applying rigid transformation to MPM maps from folder ' timepoint_folder]);
    
    % Create output folder for this timepoint
    if ~exist(folder_list_out{indx_folder}, 'dir')
        mkdir(folder_list_out{indx_folder});
    end
    
    % Check if Results folder exists (from step 1)
    results_folder = fullfile(folder_list{indx_folder}, 'Results');
    results_zip = fullfile(folder_list{indx_folder}, 'Results.zip');
    need_to_cleanup = false;
    
    if ~exist(results_folder, 'dir')
        % Try if Results.zip exists - need to unzip first
        if exist(results_zip, 'file')
            disp(['  Unzipping Results.zip for ' timepoint_folder]);
            unzip(results_zip, folder_list{indx_folder});
            need_to_cleanup = true;  % Clean up unzipped folder after
            
            % Check if Results folder was created after unzipping
            % (zip might contain Results/ subfolder, or files might be in timepoint folder directly)
            if ~exist(results_folder, 'dir')
                % Files might be in timepoint folder directly (not in Results subfolder)
                % Check timepoint folder for files
                disp(['  Results subfolder not found after unzipping. Checking timepoint folder directly...']);
                search_folder = folder_list{indx_folder};  % Search in timepoint folder directly
            else
                search_folder = results_folder;  % Use Results subfolder
            end
        else
            warning('Neither Results folder nor Results.zip found for %s. Skipping.', timepoint_folder);
            continue;
        end
    else
        search_folder = results_folder;  % Results folder already exists
    end
    
    % Look for original files to transform
    % Find all Lcpca* MPM files in search folder (check both .nii and .nii.gz)
    % IMPORTANT: Only process files directly in Results folder, NOT in subdirectories (like Supplementary)
    % Check for compressed files first (more common after unzipping)
    mpm_files_gz = dir(fullfile(search_folder, 'Lcpca*.nii.gz'));
    % Filter out files from subdirectories - only keep files directly in search_folder
    if ~isempty(mpm_files_gz)
        valid_indices = strcmp({mpm_files_gz.folder}', search_folder) | strcmp({mpm_files_gz.folder}', results_folder);
        mpm_files_gz = mpm_files_gz(valid_indices);
    end
    
    % Check for uncompressed files
    mpm_files_all = dir(fullfile(search_folder, 'Lcpca*.nii'));
    % Filter out files from subdirectories
    if ~isempty(mpm_files_all)
        valid_indices = strcmp({mpm_files_all.folder}', search_folder) | strcmp({mpm_files_all.folder}', results_folder);
        mpm_files_all = mpm_files_all(valid_indices);
    end
    % Filter out .gz files from uncompressed search
    if ~isempty(mpm_files_all)
        % Filter: keep only files that don't end with .gz
        mpm_files = mpm_files_all(~endsWith({mpm_files_all.name}, '.gz'));
    else
        mpm_files = [];
    end
    
    % Debug: list what we actually found if nothing was detected
    if isempty(mpm_files) && isempty(mpm_files_gz)
        % Try to see what files ARE in the search folder
        all_files = dir(search_folder);
        all_files = all_files(~ismember({all_files.name}, {'.', '..'}));
        if ~isempty(all_files)
            file_list = strjoin({all_files.name}, ', ');
            disp(['  Debug: Search folder (' search_folder ') contains: ' file_list]);
            % Also check subdirectories (for debugging only - Supplementary folder is not processed)
            subdirs = all_files([all_files.isdir]);
            if ~isempty(subdirs)
                disp(['  Debug: Subdirectories found: ' strjoin({subdirs.name}, ', ')]);
                % Note: Files in Supplementary subdirectory are not the main MPM files and won't be processed
                for subdir_idx = 1:min(3, numel(subdirs))
                    subdir_path = fullfile(search_folder, subdirs(subdir_idx).name);
                    subdir_files = dir(fullfile(subdir_path, 'Lcpca*.nii*'));
                    if ~isempty(subdir_files)
                        disp(['  Debug: Found ' num2str(numel(subdir_files)) ' Lcpca files in subdirectory ' subdirs(subdir_idx).name ' (not processed - only main Results folder files are transformed)']);
                    end
                end
            end
        else
            disp(['  Debug: Search folder (' search_folder ') is empty or does not exist']);
        end
    end
    
    % Check if output folder already has transformed files
    output_tr_files = dir(fullfile(folder_list_out{indx_folder}, 'tr_Lcpca*.nii*'));
    if ~isempty(output_tr_files)
        disp(['  Transformed files already exist in output folder for ' timepoint_folder '. Skipping transformation.']);
        if need_to_cleanup
            rmdir(results_folder, 's');
        end
        continue;
    end
    
    if isempty(mpm_files) && isempty(mpm_files_gz)
        warning('No MPM files found in Results folder for %s. Skipping.', timepoint_folder);
        if need_to_cleanup
            rmdir(results_folder, 's');
        end
        continue;
    end
    
    % Decompress .gz files if needed (to temporary location for transformation)
    temp_working_dir = fullfile(folder_list_out{indx_folder}, 'temp_transform');
    if ~isempty(mpm_files_gz)
        mkdir(temp_working_dir);
        for gz_idx = 1:numel(mpm_files_gz)
            gunzip(fullfile(mpm_files_gz(gz_idx).folder, mpm_files_gz(gz_idx).name), temp_working_dir);
        end
        % Re-scan for .nii files in temp directory
        mpm_files = dir(fullfile(temp_working_dir, 'Lcpca*.nii'));
        % Also check original folder
        mpm_files = [mpm_files; dir(fullfile(results_folder, 'Lcpca*.nii'))];
    end
    
    if isempty(mpm_files)
        warning('No MPM files found after decompression for %s. Skipping.', timepoint_folder);
        if exist(temp_working_dir, 'dir')
            rmdir(temp_working_dir, 's');
        end
        if need_to_cleanup
            rmdir(results_folder, 's');
        end
        continue;
    end
    
    disp(['  Found ' num2str(numel(mpm_files)) ' MPM files to transform']);
    
    % Copy files to output folder for transformation (SPM transforms in place)
    for file_idx = 1:numel(mpm_files)
        copyfile(fullfile(mpm_files(file_idx).folder, mpm_files(file_idx).name), ...
                 folder_list_out{indx_folder});
    end
    
    % Apply transformation to all MPM files in output folder
    output_mpm_files = dir(fullfile(folder_list_out{indx_folder}, 'Lcpca*.nii'));
    inputs = cell(2, 1);
    inputs{1, 1} = fullfile({output_mpm_files.folder}', {output_mpm_files.name}');
    inputs{2, 1} = Mat_to_use{indx_folder};
    
    % Load and fix job paths
    job_batch = load_and_fix_job_paths(jobfile{1});
    spm_jobman('run', job_batch, inputs{:});
    
    % Transformed files have 'tr_' prefix and are in output folder
    transformed_files = dir(fullfile(folder_list_out{indx_folder}, 'tr_Lcpca*.nii'));
    
    % Delete original (non-transformed) files from output folder
    for orig_idx = 1:numel(output_mpm_files)
        orig_file = fullfile(output_mpm_files(orig_idx).folder, output_mpm_files(orig_idx).name);
        if exist(orig_file, 'file')
            delete(orig_file);
        end
    end
    
    % Compress transformed files (standard practice after MPM creation)
    for tr_idx = 1:numel(transformed_files)
        gzip(fullfile(transformed_files(tr_idx).folder, transformed_files(tr_idx).name));
        delete(fullfile(transformed_files(tr_idx).folder, transformed_files(tr_idx).name));
    end
    
    % Clean up temporary working directory
    if exist(temp_working_dir, 'dir')
        rmdir(temp_working_dir, 's');
    end
    
    % Clean up unzipped Results folder if it was created
    if need_to_cleanup
        rmdir(results_folder, 's');
    end
    
    disp(['  Transformed ' num2str(numel(transformed_files)) ' MPM files (saved as tr_*.nii.gz in ' folder_list_out{indx_folder} ')']);
end

disp('. Rigid transformations applied to all MPM maps');

end
