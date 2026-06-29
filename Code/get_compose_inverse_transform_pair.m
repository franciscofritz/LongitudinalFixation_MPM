function chain = get_compose_inverse_transform_pair(transform_dir, prefix)
%GET_COMPOSE_INVERSE_TRANSFORM_PAIR  ComposeMultiTransform template->subject leg.
%
%   Order for ComposeMultiTransform: -i affine, then inverse warp.
%   Not interchangeable with get_inverse_transform_args (antsApplyTransforms).

    if nargin < 2
        prefix = '';
    end

    files = find_inverse_transform_files(transform_dir, prefix);
    chain = {};
    if ~isempty(files.inv_warp) && ~isempty(files.affine)
        chain = {
            struct('path', files.affine, 'inverse', true)
            files.inv_warp};
    end
end
