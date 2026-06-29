function relative_volumes = get_TissueShrinkage(jacobian_folder, tpm_folder, tpm_threshold)
%GET_TISSUESHRINKAGE Mean Jacobian determinant per tissue class (dGM, cGM, WM).
%
%   RELATIVE_VOLUMES = get_TissueShrinkage(JACOBIAN_FOLDER, TPM_FOLDER, TPM_THRESHOLD)
%
%   Returns [dGM; cGM; WM] relative volumes from the Jacobian map masked by TPMs.
%   Jacobian files are searched for common SPM/ANTs naming patterns.

    if nargin < 3 || isempty(tpm_threshold)
        tpm_threshold = 0.5;
    end

    jac_file = find_jacobian_determinant_file(jacobian_folder);
    jac_vol = read_jacobian_volume(jac_file);

    cGM_vol = read_nifti_volume(find_tpm_file(tpm_folder, 'c1'));
    wm_vol = read_nifti_volume(find_tpm_file(tpm_folder, 'c2'));
    dGM_vol = read_nifti_volume(find_tpm_file(tpm_folder, 'c3'));

    jac_vol = reslice_volume_to_match_if_needed(jac_vol, jac_file, cGM_vol, find_tpm_file(tpm_folder, 'c1'));

    relative_volumes = [
        mean_jacobian_in_mask(jac_vol, dGM_vol, tpm_threshold);
        mean_jacobian_in_mask(jac_vol, cGM_vol, tpm_threshold);
        mean_jacobian_in_mask(jac_vol, wm_vol, tpm_threshold)];
end

function value = mean_jacobian_in_mask(jac_vol, tpm_vol, threshold)
    mask = tpm_vol(:) > threshold;
    if ~any(mask)
        error('get_TissueShrinkage:EmptyMask', 'No voxels above threshold %.2f.', threshold);
    end
    value = mean(jac_vol(mask), 'omitnan');
end

function vol = read_jacobian_volume(file_path)
    vol = read_nifti_volume(file_path);
    [~, name, ~] = fileparts(filepath_to_name(file_path));
    if contains(name, 'logJac', 'IgnoreCase', true)
        vol = exp(vol);
    end
end

function name = filepath_to_name(file_path)
    [~, name, ext] = fileparts(file_path);
    if strcmp(ext, '.gz')
        [~, name, ~] = fileparts(name);
    end
end

function jac_file = find_jacobian_determinant_file(folder)
    patterns = {
        'JacDet_CompositeToFirstPFA*.nii*'
        'JacDet_CompositeDefToFirstExVivo*.nii*'
        'j_JacDet*.nii*'
        'logJacDet*.nii*'};
    for k = 1:numel(patterns)
        files = dir(fullfile(folder, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            jac_file = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
    error('get_TissueShrinkage:JacobianNotFound', ...
        'No Jacobian determinant found in %s.', folder);
end

function tpm_file = find_tpm_file(folder, class_prefix)
    files = dir(fullfile(folder, [class_prefix '*.nii*']));
    files = files(~[files.isdir]);
    if isempty(files)
        error('get_TissueShrinkage:TpmNotFound', ...
            'No %s tissue class found in %s.', class_prefix, folder);
    end
    tpm_file = fullfile(files(1).folder, files(1).name);
end

function vol_out = reslice_volume_to_match_if_needed(vol_in, vol_in_path, vol_ref, vol_ref_path)
    if isequal(size(vol_in), size(vol_ref))
        vol_out = vol_in;
        return;
    end

    tmp_dir = fileparts(vol_in_path);
    tmp_jac = fullfile(tmp_dir, '_tmp_jac_reslice.nii');
    cmd = sprintf('antsApplyTransforms -d 3 -r "%s" -n Linear -i "%s" -o "%s"', ...
        vol_ref_path, vol_in_path, tmp_jac);
    [status, message] = system(cmd);
    if status ~= 0 || ~exist(tmp_jac, 'file')
        error('get_TissueShrinkage:ResliceFailed', ...
            'Failed to reslice Jacobian to TPM grid: %s', message);
    end
    vol_out = read_nifti_volume(tmp_jac);
    delete(tmp_jac);
end
