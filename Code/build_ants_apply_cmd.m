function cmd = build_ants_apply_cmd(ref_image, interp, transform_args, inp, out_path)
%BUILD_ANTS_APPLY_CMD  Build antsApplyTransforms command (3D).
%
%   transform_args: cell of paths or bracket tokens '[affine.mat,1]' matching
%   get_inverse_transform_args / Step 4 apply order (reference-side first).

    transform_part = '';
    for k = 1:numel(transform_args)
        transform_part = sprintf('%s -t "%s"', transform_part, transform_args{k});
    end
    cmd = sprintf('antsApplyTransforms -d 3 -r "%s" -n %s%s -i "%s" -o "%s"', ...
        ref_image, interp, transform_part, inp, out_path);
end
