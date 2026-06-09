function [ok_list, fail_list] = verify_nifti_orthonormal_in_folder(folder_path, pattern)
%VERIFY_NIFTI_ORTHONORMAL_IN_FOLDER Check which NIfTI files in a folder have orthonormal direction cosines.
% ITK/ANTs (antsMultivariateTemplateConstruction2, modelbuild) require orthonormal
% direction cosines. Non-orthonormal headers typically originate from:
%   - Step 1 (hMRI MPM creation): SPM/hMRI outputs
%   - Step 2 (apply_transform): rigid transforms can produce non-orthonormal if
%     the transformation matrix or input orientation is not strictly orthogonal
%   - Step 3 (threshold_mask_and_bias_correct_mpm_maps): preserves orientation from input
%
%   [OK_LIST, FAIL_LIST] = verify_nifti_orthonormal_in_folder(FOLDER_PATH)
%   Checks all .nii and .nii.gz in the folder (non-recursive).
%
%   [OK_LIST, FAIL_LIST] = verify_nifti_orthonormal_in_folder(FOLDER_PATH, PATTERN)
%   Uses PATTERN (e.g. 'cleaned_masked*MTsat*.nii*') to filter files.
%
%   Example: verify_nifti_orthonormal_in_folder('Brain1/tmp/.../ThresholdMPM/180420', 'cleaned*.nii*')

    if nargin < 2
        pattern = '*.nii*';
    end
    files = dir(fullfile(folder_path, pattern));
    files = files(~[files.isdir]);
    ok_list = {};
    fail_list = {};
    for i = 1:numel(files)
        fp = fullfile(files(i).folder, files(i).name);
        if check_nifti_orthonormal(fp)
            ok_list{end+1} = files(i).name;
        else
            fail_list{end+1} = files(i).name;
        end
    end
    fprintf('Orthonormal: %d\n', numel(ok_list));
    fprintf('Non-orthonormal (will fail ITK/ANTs): %d\n', numel(fail_list));
    if ~isempty(fail_list)
        fprintf('  Files: %s\n', strjoin(fail_list, ', '));
    end
end
