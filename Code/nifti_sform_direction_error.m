function [err, is_ortho] = nifti_sform_direction_error(filepath, tol)
%NIFTI_SFORM_DIRECTION_ERROR Direction-cosine orthonormality error (nibabel/ITK).
% Matches repair_orthonomal_sform.sh: D = M ./ spacing, err = max|D'*D - I|.

    if nargin < 2
        tol = 1e-5;
    end
    err = inf;
    is_ortho = false;

    if ~exist(filepath, 'file')
        return;
    end

    try
        info = niftiinfo(filepath);
        raw = [];
        if isfield(info, 'Raw')
            raw = info.Raw;
        elseif isfield(info, 'raw')
            raw = info.raw;
        end

        if ~isempty(raw) && isfield(raw, 'sform_code') && raw.sform_code == 0
            err = 0;
            is_ortho = true;
            return;
        end

        [M, ~] = get_nifti_affine_3x3(filepath);
        if isempty(M)
            return;
        end

        spacing = double(info.PixelDimensions(1:3));
        if any(spacing <= 0) || any(~isfinite(M(:)))
            return;
        end

        D = M ./ spacing(:);
        err = max(abs(D' * D - eye(3)), [], 'all');
        is_ortho = err <= tol;
    catch
        err = inf;
        is_ortho = false;
    end
end
