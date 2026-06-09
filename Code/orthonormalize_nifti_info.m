function info_out = orthonormalize_nifti_info(info, filepath)
%ORTHONORMALIZE_NIFTI_INFO Return copy of info with orthonormal sform (when possible).
%   INFO_OUT = orthonormalize_nifti_info(INFO, FILEPATH)
%   Gets affine from info or FILEPATH, orthogonalizes 3x3 rotation, writes back into
%   info (Raw.srow_* or Transform.T). If neither Raw nor Transform present, returns info unchanged.
%   Use before niftiwrite so masked/cleaned MTsat and mask files get orthonormal headers for ANTs/ITK.
    info_out = info;
    [R, t] = get_affine_from_nifti_info(info, filepath);
    if isempty(R)
        return;
    end
    R_orth = orthogonalize_3x3(R);
    raw = [];
    if isfield(info_out, 'Raw'), raw = info_out.Raw; elseif isfield(info_out, 'raw'), raw = info_out.raw; end
    if ~isempty(raw) && isfield(raw, 'srow_x')
        raw.srow_x = [R_orth(1,:), t(1)];
        raw.srow_y = [R_orth(2,:), t(2)];
        raw.srow_z = [R_orth(3,:), t(3)];
        if isfield(raw, 'qform_code'), raw.qform_code = 0; end
        raw.sform_code = 1;
        if isfield(info_out, 'Raw'), info_out.Raw = raw; else info_out.raw = raw; end
        return;
    end
    if isfield(info_out, 'Transform') && isfield(info_out.Transform, 'T')
        T = info_out.Transform.T;
        if isnumeric(T) && isequal(size(T), [4 4])
            info_out.Transform.T(1:3, 1:3) = R_orth;
            info_out.Transform.T(1:3, 4) = t;
        end
    end
end

function R_orth = orthogonalize_3x3(R)
    [U, ~, V] = svd(R);
    R_orth = U * V';
    if det(R_orth) < 0
        V(:, 3) = -V(:, 3);
        R_orth = U * V';
    end
end
