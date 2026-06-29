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

    tpm_ref_file = find_tpm_file(tpm_folder, 'c1');
    jac_vol = align_jacobian_volume_to_tpm_grid(jac_vol, jac_file, tpm_ref_file);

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

function vol_out = align_jacobian_volume_to_tpm_grid(vol_in, jac_path, tpm_ref_path)
    if nifti_volumes_share_grid(jac_path, tpm_ref_path)
        vol_out = vol_in;
        return;
    end

    error('get_TissueShrinkage:GridMismatch', ...
        ['Jacobian and TPM grids differ (%s vs %s). ', ...
         'Use method-specific TPM folders (tpms_ants_native / tpms_spm_resamp).'], ...
        jac_path, tpm_ref_path);
end
