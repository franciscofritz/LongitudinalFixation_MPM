function [fixed_path, was_fixed] = fix_nifti_orthonormal(filepath, out_path)
%FIX_NIFTI_ORTHONORMAL Fix non-orthonormal direction cosines in a NIfTI file.
% ITK/ANTs throws "ITK only supports orthonormal direction cosines" when the
% sform/qform 3x3 rotation matrix is not orthonormal (e.g. from hMRI, SPM, or
% rigid transforms). This orthogonalizes the rotation via polar decomposition.
%
%   [FIXED_PATH, WAS_FIXED] = fix_nifti_orthonormal(FILEPATH)
%   Fixes in place; FIXED_PATH = FILEPATH.
%
%   [FIXED_PATH, WAS_FIXED] = fix_nifti_orthonormal(FILEPATH, OUT_PATH)
%   Writes to OUT_PATH.
%
%   Returns WAS_FIXED = true if the file was modified, false if already orthonormal.

    if nargin < 2
        out_path = filepath;
    end
    fixed_path = out_path;
    was_fixed = false;

    if ~exist(filepath, 'file')
        warning('fix_nifti_orthonormal: File not found: %s', filepath);
        return;
    end
    if check_nifti_orthonormal(filepath)
        if ~strcmp(filepath, out_path)
            copyfile(filepath, out_path);
        end
        return;
    end

    disp(['fix_nifti_orthonormal: Correcting non-orthonormal sform in: ' filepath]);

    try
        info = niftiinfo(filepath);
        raw = [];
        if isfield(info, 'Raw'), raw = info.Raw; elseif isfield(info, 'raw'), raw = info.raw; end
        if ~isempty(raw) && isfield(raw, 'srow_x')
            R = [raw.srow_x(1:3); raw.srow_y(1:3); raw.srow_z(1:3)];
            t = [raw.srow_x(4); raw.srow_y(4); raw.srow_z(4)];
            R_orth = orthogonalize_3x3(R);
            raw.srow_x = [R_orth(1,:), t(1)];
            raw.srow_y = [R_orth(2,:), t(2)];
            raw.srow_z = [R_orth(3,:), t(3)];
            if isfield(raw, 'qform_code') && raw.qform_code > 0
                raw.qform_code = 0;
            end
            raw.sform_code = 1;
            if isfield(info, 'Raw'), info.Raw = raw; else info.raw = raw; end
            data = niftiread(info);
            out_plain = out_path;
            if endsWith(lower(out_path), '.gz')
                out_plain = strrep(out_path, '.gz', '');
                out_plain = strrep(out_plain, '.GZ', '');
            end
            niftiwrite(data, out_plain, info);
            disp(['  Method: header modification (srow_x/y/z orthogonalized)']);
        else
            disp(['  Method: ANTs reslice (info.Raw unavailable)']);
            was_fixed = fix_via_ants_reslice(filepath, out_path);
            if was_fixed
                fixed_path = out_path;
            end
            return;
        end
        if endsWith(lower(out_path), '.gz') && ~endsWith(lower(out_plain), '.gz')
            gzip(out_plain);
            gz_created = [out_plain '.gz'];
            if exist(gz_created, 'file') && ~strcmp(gz_created, out_path)
                movefile(gz_created, out_path, 'f');
            end
            if exist(out_plain, 'file'), delete(out_plain); end
        end
        was_fixed = true;
    catch ME
        warning('fix_nifti_orthonormal failed: %s', ME.message);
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

function ok = fix_via_ants_reslice(in_path, out_path)
% Fallback when info.Raw is unavailable: resample via antsApplyTransforms to a
% reference NIfTI with orthonormal (diagonal) sform.
    ok = false;
    td = tempname;
    if ~exist(td, 'dir'), mkdir(td); end
    try
        info = niftiinfo(in_path);
        data = niftiread(info);
        sz = size(data);
        if numel(sz) < 3, sz = [sz ones(1, 3-numel(sz))]; end
        pix = info.PixelDimensions(1:3);
        ref_path = fullfile(td, 'ref_orth.nii');
        create_diagonal_ref_nifti(ref_path, sz(1:3), pix);
        tmp_out = fullfile(td, 'resliced.nii');
        cmd = sprintf('antsApplyTransforms -d 3 -i "%s" -r "%s" -o "%s" -n Linear', ...
            in_path, ref_path, tmp_out);
        [st2, msg] = system(cmd);
        if st2 ~= 0
            warning('fix_nifti_orthonormal: antsApplyTransforms failed: %s', msg);
            return;
        end
        if endsWith(lower(out_path), '.gz')
            gzip(tmp_out);
            gz_path = [tmp_out '.gz'];
            if strcmp(out_path, in_path)
                movefile(gz_path, in_path, 'f');
            else
                movefile(gz_path, out_path, 'f');
            end
        else
            if strcmp(out_path, in_path)
                copyfile(tmp_out, in_path, 'f');
            else
                copyfile(tmp_out, out_path, 'f');
            end
        end
        ok = true;
    catch
        % ignore
    end
    if exist(td, 'dir'), rmdir(td, 's'); end
end

function create_diagonal_ref_nifti(ref_path, sz, pix)
    % Writes a minimal NIfTI with diagonal sform (orthonormal) using SPM.
    % mat: voxel-to-world, diagonal rotation (orthonormal), origin at center.
    mat = diag([pix(1), pix(2), pix(3), 1]);
    mat(1:3, 4) = -pix(:) .* (sz(:) + 1) / 2;
    V = struct('fname', ref_path, 'dim', [sz 1 1 1], 'dt', [16 0], 'mat', mat, ...
        'pinfo', [1; 0; 0], 'descrip', 'orthonormal ref');
    V = spm_create_vol(V);
    spm_write_vol(V, zeros(sz, 'single'));
end
