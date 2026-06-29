function files = find_inverse_transform_files(transform_dir, prefix)
%FIND_INVERSE_TRANSFORM_FILES  Locate ANTs warp and affine files in a folder.
%
%   files.inv_warp, files.affine, files.fwd_warp are '' when not found.

    if nargin < 2
        prefix = '';
    end

    files = struct('inv_warp', '', 'affine', '', 'fwd_warp', '');

    if isempty(prefix)
        inv_list = dir(fullfile(transform_dir, '*1InverseWarp.nii*'));
        fwd_list = dir(fullfile(transform_dir, '*1Warp.nii*'));
        aff_list = dir(fullfile(transform_dir, '*0GenericAffine.mat'));
    else
        inv_list = dir(fullfile(transform_dir, [prefix '*1InverseWarp.nii*']));
        fwd_list = dir(fullfile(transform_dir, [prefix '*1Warp.nii*']));
        aff_list = dir(fullfile(transform_dir, [prefix '*0GenericAffine.mat']));
    end
    fwd_list = fwd_list(~contains({fwd_list.name}, 'Inverse'));

    if ~isempty(inv_list)
        files.inv_warp = fullfile(inv_list(1).folder, inv_list(1).name);
    end
    if ~isempty(aff_list)
        files.affine = fullfile(aff_list(1).folder, aff_list(1).name);
    end
    if ~isempty(fwd_list)
        files.fwd_warp = fullfile(fwd_list(1).folder, fwd_list(1).name);
    end
end
