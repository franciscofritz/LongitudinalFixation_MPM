function compute_spm_longitudinal_shrinkage_to_first_fixation(folder_input,folder_output,params)

% This script runs across each time point and calculates the transformation
% from brain at timepoint N to the first fixation (PFA) timepoint. It combines
% the longitudinal transformation from timepoint N to brain-mid-point and the
% inverse from mid-point to first PFA. For the resulting composite deformation
% the jacobian determinant map is calculated.
%
% All logic (timepoints for analysis, in situ / PFA / PBS, ordering) is taken
% from brain_config.mat in BrainX/ (e.g. D:\LongitudinalFixation_Paper\Brain1\).
% params.brain_path must be the BrainX folder so brain_config.mat is loaded from
% fullfile(brain_path, 'brain_config.mat').
%
% Input: folder_input - LongReg folder. Resampled MTsat from autoalign_maps_before_spm_longitudinal_registration
%   are in timepoint/derivatives/RESAMP/cleaned*MTsat*RESAMP*.nii (or _desc-RESAMP.nii).
% Output: folder_output - Step 5 uses TissueShrinkage (path_names{8}). All outputs
%   are written as .nii then compressed to .nii.gz at the end.
%   - CompositeDefToFirstExVivo_* : Composite deformation from timepoint X to first PFA
%   - JacDet_CompositeDefToFirstExVivo_* : Jacobian determinant of that deformation
% Jacobians are from each fixation/hydration timepoint to the first fixation (PFA), not InSitu.
% S.Mohammadi 7.07.2025

spm('defaults', 'FMRI');

% Resampled MTsat from autoalign_maps_before_spm_longitudinal_registration: cleaned*MTsat*RESAMP*.nii
% in timepoint/derivatives/RESAMP/ (e.g. cleaned_masked_..._MTsat_desc-RESAMP.nii)
files_nii = dir(fullfile(folder_input,'**','cleaned*MTsat*RESAMP*.nii'));
files_nii = files_nii(~[files_nii.isdir]);
% Restrict to derivatives/RESAMP
resamp_mask = cellfun(@(f) contains(f, 'derivatives') && contains(f, 'RESAMP'), {files_nii.folder});
files_nii = files_nii(resamp_mask);
if isempty(files_nii)
    files_nii = dir(fullfile(folder_input,'**','cleaned*MTsat*.nii'));
    files_nii = files_nii(~[files_nii.isdir]);
    resamp_mask = cellfun(@(f) contains(f, 'derivatives') && contains(f, 'RESAMP'), {files_nii.folder});
    files_nii = files_nii(resamp_mask);
end
files_gz = dir(fullfile(folder_input,'**','cleaned*MTsat*RESAMP*.nii.gz'));
files_gz = files_gz(~[files_gz.isdir]);
resamp_mask_gz = cellfun(@(f) contains(f, 'derivatives') && contains(f, 'RESAMP'), {files_gz.folder});
files_gz = files_gz(resamp_mask_gz);
% Prefer .nii (SPM longreg expects .nii); add .nii.gz only when no .nii in same folder
files_to_deform = files_nii;
for g = 1:numel(files_gz)
    base_gz = erase(files_gz(g).name, '.gz');
    same_nii = dir(fullfile(files_gz(g).folder, base_gz));
    if isempty(same_nii)
        files_to_deform(end+1) = files_gz(g);
    end
end

if isempty(files_to_deform)
    error(['No resampled MTsat found in %s. Expected cleaned*MTsat*RESAMP*.nii in ' ...
        'timepoint/derivatives/RESAMP/. Run autoalign_maps_before_spm_longitudinal_registration first.'], folder_input);
end

% SPM longreg expects .nii; decompress any .nii.gz in place for the job
for k = 1:numel(files_to_deform)
    fpath = fullfile(files_to_deform(k).folder, files_to_deform(k).name);
    if endsWith(fpath, '.gz')
        gunzip(fpath);
        files_to_deform(k).name = erase(files_to_deform(k).name, '.gz');
    end
end

% Brain config MUST come from BrainX/brain_config.mat
if isfield(params, 'brain_path') && ~isempty(params.brain_path)
    brain_path = params.brain_path;
else
    % Fallback: folder_input = .../BrainX/tmp_preprocessing_folder/.../LongReg -> go up to BrainX
    temp_path = folder_input;
    for i = 1:2  % LongReg -> tmp_preprocessing_folder -> BrainX
        temp_path = fileparts(temp_path);
    end
    brain_path = temp_path;
end
config_file = fullfile(brain_path, 'brain_config.mat');
if ~exist(config_file, 'file')
    error('brain_config.mat not found at %s. It is required for timepoints and fixative (in situ/PFA/PBS).', config_file);
end

brain_config = load_brain_config(brain_path);

% Fixative and folder_names from brain_config (canonical analysis list)
if isfield(brain_config, 'fixative') && ~isempty(brain_config.fixative)
    fixative_names = brain_config.fixative;
    if ~iscell(fixative_names)
        fixative_names = cellstr(fixative_names);
    end
else
    warning('brain_config.mat has no fixative. InSitu will not be excluded.');
    fixative_names = {};
end
if isfield(brain_config, 'folder_names') && ~isempty(brain_config.folder_names)
    config_folder_names = brain_config.folder_names;
    if ~iscell(config_folder_names)
        config_folder_names = cellstr(config_folder_names);
    end
else
    warning('brain_config.mat has no folder_names. Timepoint matching may fail.');
    config_folder_names = {};
end

% Match files to timepoints and identify InSitu
% Extract timepoint folder names: .../LongReg/timepoint/derivatives/RESAMP/file.nii -> timepoint is two levels up
timepoint_names_from_files = cell(numel(files_to_deform), 1);
for i = 1:numel(files_to_deform)
    file_folder = files_to_deform(i).folder;
    if contains(file_folder, 'derivatives') || contains(file_folder, 'RESAMP')
        timepoint_path = fileparts(fileparts(file_folder));
    else
        timepoint_path = file_folder;
    end
    [~, timepoint_names_from_files{i}, ~] = fileparts(timepoint_path);
end

% Find InSitu timepoints by matching folder names to brain_config
insitu_indices = false(numel(files_to_deform), 1);
if ~isempty(fixative_names) && ~isempty(config_folder_names)
    for i = 1:numel(files_to_deform)
        % Find matching folder in brain_config
        folder_match = strcmp(config_folder_names, timepoint_names_from_files{i});
        if any(folder_match)
            folder_idx = find(folder_match, 1);
            % Check if fixative is InSitu or In-Situ
            if folder_idx <= numel(fixative_names)
                fixative_str = fixative_names{folder_idx};
                if contains(fixative_str, 'InSitu', 'IgnoreCase', true) || ...
                   contains(fixative_str, 'In-Situ', 'IgnoreCase', true) || ...
                   contains(fixative_str, 'In Situ', 'IgnoreCase', true)
                    insitu_indices(i) = true;
                end
            end
        end
    end
end

% Remove InSitu timepoints
if any(insitu_indices)
    files_to_deform(insitu_indices) = [];
    timepoint_names_from_files(insitu_indices) = [];
    num_removed = sum(insitu_indices);
    fprintf('. Removed %d InSitu timepoint(s) based on brain_config.mat. Remaining: %d timepoint(s).\n', num_removed, numel(files_to_deform));
else
    disp('. No InSitu timepoints found in brain_config.mat or already excluded.');
end

% Sort remaining files so index 1 is the first fixation (PFA) timepoint.
% Use brain_config.folder_names order: among non-InSitu, first PFA in config order = reference.
if ~isempty(config_folder_names) && ~isempty(fixative_names)
    is_pfa = cellfun(@(s) contains(s, 'PFA', 'IgnoreCase', true), fixative_names);
    if any(is_pfa)
        pfa_indices = find(is_pfa);
        first_pfa_config_idx = pfa_indices(1);
        first_pfa_folder = config_folder_names{first_pfa_config_idx};
        match_first = strcmp(timepoint_names_from_files, first_pfa_folder);
        if any(match_first)
            order = [find(match_first); find(~match_first)];
            timepoint_names_from_files = timepoint_names_from_files(order);
            files_to_deform = files_to_deform(order);
        else
            [timepoint_names_from_files, sort_idx] = sort(timepoint_names_from_files);
            files_to_deform = files_to_deform(sort_idx);
        end
    else
        [timepoint_names_from_files, sort_idx] = sort(timepoint_names_from_files);
        files_to_deform = files_to_deform(sort_idx);
    end
else
    [timepoint_names_from_files, sort_idx] = sort(timepoint_names_from_files);
    files_to_deform = files_to_deform(sort_idx);
end

% Update params.timepoint_name to match remaining files
% This is needed for later processing steps
if isfield(params, 'timepoint_name')
    % Match remaining timepoint_names_from_files to params.timepoint_name
    remaining_timepoints = cell(numel(timepoint_names_from_files), 1);
    for i = 1:numel(timepoint_names_from_files)
        match_idx = find(strcmp(params.timepoint_name, timepoint_names_from_files{i}), 1);
        if ~isempty(match_idx)
            remaining_timepoints{i} = params.timepoint_name{match_idx};
        else
            remaining_timepoints{i} = timepoint_names_from_files{i};
        end
    end
    params.timepoint_name = remaining_timepoints;
else
    params.timepoint_name = timepoint_names_from_files;
end

disp('. Performing serial longitudinal registration for dataset.');
inputs = cell(2,1);
inputs{1,1} = fullfile({files_to_deform.folder}',{files_to_deform.name}');
inputs{2,1} = (1:numel(files_to_deform));
spm_jobman('run', params.batch_serial_longreg_job, inputs{:});

% Get deformation files created by serial longitudinal registration
% These are deformations from each timepoint to the mid-point
deform_files = dir(fullfile(folder_input,'**/y*RESAMP.nii'));

if isempty(deform_files)
    error('No y*RESAMP.nii deformation files found. Longitudinal registration may have failed.');
end

fullpath_output_folder = cell(numel(files_to_deform), 1);
first_pfa_deform = resolve_y_deform_for_resamp(deform_files, files_to_deform(1));
first_pfa_inv_def = fullfile(folder_output, params.timepoint_name{1}, ['y_i' first_pfa_deform.name]);

for tp_idx = 1:numel(files_to_deform)
    resamp_file = files_to_deform(tp_idx);
    deform_file = resolve_y_deform_for_resamp(deform_files, resamp_file);
    timepoint_folder = params.timepoint_name{tp_idx};

    fullpath_output_folder{tp_idx} = fullfile(folder_output, timepoint_folder);
    if ~exist(fullpath_output_folder{tp_idx}, 'dir')
        mkdir(fullpath_output_folder{tp_idx});
    else
        rmdir(fullpath_output_folder{tp_idx}, 's');
        mkdir(fullpath_output_folder{tp_idx});
    end

    disp(['. Applying deformation to 1.5 resampled data of folder ' timepoint_folder]);
    write_inputs = cell(3, 1);
    write_inputs{1, 1} = {fullfile(deform_file.folder, deform_file.name)};
    write_inputs{2, 1} = {fullfile(resamp_file.folder, resamp_file.name)};
    write_inputs{3, 1} = fullpath_output_folder(tp_idx);
    spm_jobman('run', params.write_deformation_job, write_inputs{:});

    if tp_idx == 1
        disp(['. Obtaining inverse deformation for first PFA timepoint: ' timepoint_folder]);
        inv_inputs = cell(4, 1);
        inv_inputs{1, 1} = {fullfile(deform_file.folder, deform_file.name)};
        inv_inputs{2, 1} = {fullfile(resamp_file.folder, resamp_file.name)};
        inv_inputs{3, 1} = ['i' deform_file.name];
        inv_inputs{4, 1} = fullpath_output_folder(tp_idx);
        spm_jobman('run', params.inverse_deformation_job, inv_inputs{:});
    end
end

for tp_idx = 1:numel(files_to_deform)
    deform_file = resolve_y_deform_for_resamp(deform_files, files_to_deform(tp_idx));
    [~, timepoint_folder] = fileparts(fullpath_output_folder{tp_idx});
    disp(['. Computing composite deformation and jacobian determinant for timepoint: ' timepoint_folder]);
    combine_inputs = cell(6, 1);
    combine_inputs{1, 1} = {fullfile(deform_file.folder, deform_file.name)};
    combine_inputs{2, 1} = {first_pfa_inv_def};
    combine_inputs{3, 1} = ['CompositeDefToFirstExVivo_' timepoint_folder];
    combine_inputs{4, 1} = fullpath_output_folder(tp_idx);
    combine_inputs{5, 1} = ['JacDet_CompositeDefToFirstExVivo_' timepoint_folder];
    combine_inputs{6, 1} = fullpath_output_folder(tp_idx);
    spm_jobman('run', params.combine_deformations_job, combine_inputs{:});
end

% Compress all output .nii to .nii.gz (TissueReg and subfolders)
disp('. Compressing outputs to .nii.gz...');
out_nii = dir(fullfile(folder_output,'**','*.nii'));
out_nii = out_nii(~[out_nii.isdir]);
for k = 1:numel(out_nii)
    p = fullfile(out_nii(k).folder, out_nii(k).name);
    if endsWith(p, '.nii') && ~endsWith(p, '.nii.gz')
        gzip(p);
        delete(p);
    end
end

disp('. Longitudinal registration complete. Jacobian determinants computed from each timepoint to first PFA timepoint. Outputs saved as .nii.gz.');

end

function deform_file = resolve_y_deform_for_resamp(deform_files, resamp_file)
%RESOLVE_Y_DEFORM_FOR_RESAMP  Match y_*RESAMP.nii to its cleaned*RESAMP source.

    resamp_base = strip_nii_ext(resamp_file.name);
    for k = 1:numel(deform_files)
        if contains(deform_files(k).name, resamp_base)
            deform_file = deform_files(k);
            return;
        end
    end
    error('compute_spm_longitudinal_shrinkage_to_first_fixation:MissingDeform', ...
        'No y*RESAMP deformation found for %s.', resamp_file.name);
end
