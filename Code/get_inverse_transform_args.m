function args = get_inverse_transform_args(transform_dir, prefix)
%GET_INVERSE_TRANSFORM_ARGS  antsApplyTransforms tokens for inverse registration.

    if nargin < 2
        prefix = '';
    end

    files = find_inverse_transform_files(transform_dir, prefix);
    args = {};
    if ~isempty(files.inv_warp) && ~isempty(files.affine)
        args = {sprintf('[%s,1]', files.affine), files.inv_warp};
    elseif ~isempty(files.inv_warp)
        args = {files.inv_warp};
    elseif ~isempty(files.fwd_warp) && ~isempty(files.affine)
        args = {sprintf('[%s,1]', files.affine), sprintf('[%s,1]', files.fwd_warp)};
    end
end
