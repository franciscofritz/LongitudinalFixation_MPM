function chain = get_compose_inverse_transform_pair(transform_dir, prefix)
%GET_COMPOSE_INVERSE_TRANSFORM_PAIR  ComposeMultiTransform chain for inverse maps.

    if nargin < 2
        prefix = '';
    end

    files = find_inverse_transform_files(transform_dir, prefix);
    chain = {};
    if ~isempty(files.inv_warp) && ~isempty(files.affine)
        chain = {
            files.inv_warp
            struct('path', files.affine, 'inverse', true)};
    end
end
