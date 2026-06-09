function view_thresholded_maps_in_SPM(brain_path, date_prefix)
%VIEW_THRESHOLDED_MAPS_IN_SPM Uncompress and prepare thresholded maps for SPM viewing
%
%   view_thresholded_maps_in_SPM(BRAIN_PATH, DATE_PREFIX)
%
%   Uncompresses cleaned_*.nii.gz and bc_*A*.nii.gz files from the 
%   ThresholdMPM folder and makes them ready for viewing in SPM.
%
%   Inputs:
%       brain_path: Path to the Brain folder (e.g., 'Brain1')
%       date_prefix: Date prefix for the folder (e.g., '260108' or empty to auto-detect)
%
%   Example:
%       view_thresholded_maps_in_SPM('Brain1', '260108');
%       view_thresholded_maps_in_SPM('Brain1', ''); % Auto-detect

if nargin < 2
    date_prefix = '';
end

% Construct path to tmp_preprocessing_folder
tmp_path = fullfile(brain_path, 'tmp_preprocessing_folder');

% If date_prefix not provided, find the most recent ThresholdMPM folder
if isempty(date_prefix)
    threshold_folders = dir(fullfile(tmp_path, '*_ThresholdMPM'));
    if isempty(threshold_folders)
        error('No ThresholdMPM folder found in %s', tmp_path);
    end
    % Get the most recent one (by modification date)
    [~, idx] = max([threshold_folders.datenum]);
    threshold_folder = fullfile(tmp_path, threshold_folders(idx).name);
    fprintf('Using folder: %s\n', threshold_folders(idx).name);
else
    threshold_folder = fullfile(tmp_path, [date_prefix '_ThresholdMPM']);
end

if ~exist(threshold_folder, 'dir')
    error('ThresholdMPM folder not found: %s', threshold_folder);
end

% Find all cleaned_*.nii.gz files
cleaned_files = dir(fullfile(threshold_folder, '**', 'cleaned_*.nii.gz'));
fprintf('\nFound %d cleaned_*.nii.gz files\n', length(cleaned_files));

% Find all bc_*A*.nii.gz files (bias-corrected A maps)
bc_a_files = dir(fullfile(threshold_folder, '**', 'bc_*A*.nii.gz'));
fprintf('Found %d bc_*A*.nii.gz files\n', length(bc_a_files));

% Combine all files
all_files = [cleaned_files; bc_a_files];

if isempty(all_files)
    fprintf('No files to uncompress.\n');
    return;
end

% Uncompress all files
fprintf('\nUncompressing files...\n');
uncompressed_files = {};
for i = 1:length(all_files)
    file_path = fullfile(all_files(i).folder, all_files(i).name);
    fprintf('  Uncompressing: %s\n', all_files(i).name);
    
    try
        gunzip(file_path);
        uncompressed_path = erase(file_path, '.gz');
        uncompressed_files{end+1} = uncompressed_path;
        % Optionally delete the .gz file to save space
        % delete(file_path);
    catch ME
        warning('Failed to uncompress %s: %s', file_path, ME.message);
    end
end

fprintf('\nUncompressed %d files successfully.\n', length(uncompressed_files));

% Display files in SPM Check Registration
if ~isempty(uncompressed_files) && exist('spm_check_registration', 'file')
    fprintf('\nOpening files in SPM Check Registration...\n');
    try
        spm_check_registration(uncompressed_files{:});
    catch ME
        warning('Could not open in SPM Check Registration: %s', ME.message);
        fprintf('Files are ready to view manually in SPM.\n');
    end
else
    fprintf('\nFiles are ready to view in SPM Check Registration.\n');
    fprintf('You can open them manually using: spm_check_registration\n');
end

% Clean up: Delete uncompressed .nii files after viewing (original .nii.gz files remain)
fprintf('\nCleaning up temporary .nii files...\n');
deleted_count = 0;
for i = 1:length(uncompressed_files)
    if exist(uncompressed_files{i}, 'file')
        try
            delete(uncompressed_files{i});
            deleted_count = deleted_count + 1;
            fprintf('  Deleted: %s\n', uncompressed_files{i});
        catch ME
            warning('Failed to delete %s: %s', uncompressed_files{i}, ME.message);
        end
    end
end
fprintf('Deleted %d temporary .nii files (original .nii.gz files preserved).\n', deleted_count);

fprintf('\nDone!\n');

end
