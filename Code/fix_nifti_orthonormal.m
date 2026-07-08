function [fixed_path, was_fixed] = fix_nifti_orthonormal(filepath, out_path)
%FIX_NIFTI_ORTHONORMAL Fix non-orthonormal direction cosines in a NIfTI file.
% Algorithm matches repair_orthonomal_sform.sh (nibabel): orthonormalize
% D = M ./ spacing, then new M = R .* spacing.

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
        was_fixed = true;
        return;
    end

    disp(['fix_nifti_orthonormal: Correcting non-orthonormal sform in: ' filepath]);

    try
        if repair_via_sform_header(filepath, out_path)
            was_fixed = true;
            fixed_path = out_path;
            return;
        end

        disp('  Method: ANTs reslice (sform header unavailable)');
        was_fixed = fix_via_ants_reslice(filepath, out_path);
        if was_fixed
            fixed_path = out_path;
        end
    catch ME
        error('fix_nifti_orthonormal:RepairFailed', '%s', ME.message);
    end
end

function ok = repair_via_sform_header(filepath, out_path)
    ok = false;
    info = niftiinfo(filepath);
    raw = [];
    if isfield(info, 'Raw')
        raw = info.Raw;
    elseif isfield(info, 'raw')
        raw = info.raw;
    end
    if isempty(raw) || ~isfield(raw, 'srow_x')
        return;
    end

    M = [raw.srow_x(1:3); raw.srow_y(1:3); raw.srow_z(1:3)];
    t = [raw.srow_x(4); raw.srow_y(4); raw.srow_z(4)];
    spacing = double(info.PixelDimensions(1:3));
    if any(spacing <= 0)
        return;
    end

    D = M ./ spacing(:);
    R = orthogonalize_direction_cosines(D);
    newM = R .* spacing(:);

    raw.srow_x = [newM(1, :), t(1)];
    raw.srow_y = [newM(2, :), t(2)];
    raw.srow_z = [newM(3, :), t(3)];
    if isfield(raw, 'sform_code')
        raw.sform_code = max(int32(raw.sform_code), int32(1));
    else
        raw.sform_code = 1;
    end
    if isfield(raw, 'qform_code') && raw.qform_code > 0
        raw.qform_code = int32(raw.qform_code);
    else
        raw.qform_code = int32(0);
    end

    if isfield(info, 'Raw')
        info.Raw = raw;
    else
        info.raw = raw;
    end

    data = niftiread(info);
    out_plain = strip_gz_extension(out_path);
    niftiwrite(data, out_plain, info);
    finalize_output_file(out_plain, out_path);
    disp('  Method: header modification (direction cosines orthogonalized)');
    ok = true;
end

function R_orth = orthogonalize_direction_cosines(D)
    [U, ~, V] = svd(D);
    R_orth = U * V';
    if det(R_orth) * det(D) < 0
        U(:, end) = -U(:, end);
        R_orth = U * V';
    end
end

function out_plain = strip_gz_extension(out_path)
    out_plain = out_path;
    if endsWith(lower(out_path), '.gz')
        out_plain = out_path(1:end-3);
    end
end

function finalize_output_file(out_plain, out_path)
    if endsWith(lower(out_path), '.gz')
        gzip(out_plain);
        gz_created = [out_plain '.gz'];
        if exist(gz_created, 'file') && ~strcmp(gz_created, out_path)
            movefile(gz_created, out_path, 'f');
        end
        if exist(out_plain, 'file')
            delete(out_plain);
        end
    elseif ~strcmp(out_plain, out_path)
        movefile(out_plain, out_path, 'f');
    end
end

function ok = fix_via_ants_reslice(in_path, out_path)
    ok = false;
    td = tempname;
    if ~exist(td, 'dir')
        mkdir(td);
    end
    try
        info = niftiinfo(in_path);
        data = niftiread(info);
        sz = size(data);
        if numel(sz) < 3
            sz = [sz ones(1, 3 - numel(sz))];
        end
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
        finalize_output_file(tmp_out, out_path);
        ok = true;
    catch
        % ignore
    end
    if exist(td, 'dir')
        rmdir(td, 's');
    end
end

function create_diagonal_ref_nifti(ref_path, sz, pix)
    mat = diag([pix(1), pix(2), pix(3), 1]);
    mat(1:3, 4) = -pix(:) .* (sz(:) + 1) / 2;
    V = struct('fname', ref_path, 'dim', [sz 1 1 1], 'dt', [16 0], 'mat', mat, ...
        'pinfo', [1; 0; 0], 'descrip', 'orthonormal ref');
    V = spm_create_vol(V);
    spm_write_vol(V, zeros(sz, 'single'));
end
