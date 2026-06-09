function [R, t] = get_affine_from_nifti_info(info, filepath)
%GET_AFFINE_FROM_NIFTI_INFO Get 3x3 rotation R and 3x1 translation t from NIfTI info or file.
%   [R, t] = get_affine_from_nifti_info(INFO)
%   [R, t] = get_affine_from_nifti_info(INFO, FILEPATH)
%   Tries info.Raw.srow_*, then info.Transform.T, then get_nifti_affine_3x3(FILEPATH) if provided.
    R = [];
    t = [];
    raw = [];
    if isfield(info, 'Raw'), raw = info.Raw; elseif isfield(info, 'raw'), raw = info.raw; end
    if ~isempty(raw) && isfield(raw, 'srow_x')
        R = [raw.srow_x(1:3); raw.srow_y(1:3); raw.srow_z(1:3)];
        t = [raw.srow_x(4); raw.srow_y(4); raw.srow_z(4)];
        return;
    end
    if isfield(info, 'Transform') && isfield(info.Transform, 'T')
        T = info.Transform.T;
        if isnumeric(T) && isequal(size(T), [4 4])
            R = T(1:3, 1:3);
            t = T(1:3, 4);
            return;
        end
    end
    if nargin >= 2 && ~isempty(filepath) && exist(filepath, 'file')
        [R, t] = get_nifti_affine_3x3(filepath);
    end
end
