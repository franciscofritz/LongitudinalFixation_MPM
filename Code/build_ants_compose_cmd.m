function cmd = build_ants_compose_cmd(ref_image, output_warp, transform_chain)
%BUILD_ANTS_COMPOSE_CMD  Build ANTs ComposeMultiTransform command (3D).
%
%   transform_chain: ComposeMultiTransform order after -R (see
%   build_shrinkage_transform_chain_to_first_pfa). Supports bracket tokens
%   '[affine.mat,1]' and struct(..., 'inverse', true) for -i affines.
%   ref_image must be an uncompressed .nii path (use decompress_nifti_gz first).

    parts = {
        'ComposeMultiTransform'
        '3'
        quote_path(output_warp)
        '-R'
        quote_path(ref_image)};

    for k = 1:numel(transform_chain)
        entry = transform_chain{k};
        if isstruct(entry)
            if isfield(entry, 'inverse') && entry.inverse
                parts{end+1} = '-i'; %#ok<AGROW>
            end
            parts{end+1} = quote_path(entry.path); %#ok<AGROW>
            continue;
        end

        [use_inverse, path] = parse_ants_apply_bracket_token(char(entry));
        if use_inverse
            parts{end+1} = '-i'; %#ok<AGROW>
        end
        parts{end+1} = quote_path(path); %#ok<AGROW>
    end

    cmd = strjoin(parts, ' ');
end

function [use_inverse, path] = parse_ants_apply_bracket_token(token)
    use_inverse = false;
    path = token;
    match = regexp(token, '^\[(.+),(\d+)\]$', 'tokens', 'once');
    if isempty(match)
        return;
    end
    path = match{1};
    use_inverse = strcmp(match{2}, '0');
end

function q = quote_path(p)
    q = sprintf('"%s"', p);
end
