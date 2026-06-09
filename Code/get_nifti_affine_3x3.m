function [R, t] = get_nifti_affine_3x3(filepath)
%GET_NIFTI_AFFINE_3X3 Extract 3x3 rotation and 3x1 translation from NIfTI sform.
    try
        info = niftiinfo(filepath);
        raw = [];
        if isfield(info, 'Raw'), raw = info.Raw; elseif isfield(info, 'raw'), raw = info.raw; end
        if ~isempty(raw) && isfield(raw, 'srow_x')
            Raw = raw;
            R = [Raw.srow_x(1:3); Raw.srow_y(1:3); Raw.srow_z(1:3)];
            t = [Raw.srow_x(4); Raw.srow_y(4); Raw.srow_z(4)];
        else
            R = []; t = [];
        end
    catch
        R = []; t = [];
    end
end
