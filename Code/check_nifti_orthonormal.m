function is_ortho = check_nifti_orthonormal(filepath)
%CHECK_NIFTI_ORTHONORMAL Check if a NIfTI file has orthonormal direction cosines.
% ITK/ANTs requires orthonormal direction cosines; non-orthonormal headers cause:
%   ITK ERROR: ITK only supports orthonormal direction cosines. No orthonormal definition found!
%
%   IS_ORTHO = check_nifti_orthonormal(FILEPATH)
%   Returns true if the 3x3 rotation part of the sform/qform is orthonormal,
%   false otherwise. Tol = 1e-4 for R'*R vs eye(3).

    if ~exist(filepath, 'file')
        is_ortho = false;
        return;
    end
    [R, ~] = get_nifti_affine_3x3(filepath);
    if isempty(R)
        is_ortho = false;
        return;
    end
    tol = 1e-4;
    err = max(abs(R' * R - eye(3)), [], 'all');
    is_ortho = err < tol;
end
