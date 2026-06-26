function [out_nii, temp_dir] = decompress_nifti_gz(nii_path)
%DECOMPRESS_NIFTI_GZ Return an uncompressed NIfTI path for tools that need .nii.
%
%   [out_nii, temp_dir] = decompress_nifti_gz(nii_path)
%
%   If nii_path ends with .gz, gunzip writes into a dedicated temp folder and
%   out_nii points at the resulting .nii file. temp_dir is nonempty and should
%   be removed by the caller when finished (rmdir(temp_dir, 's')).
%
%   If nii_path is already uncompressed, out_nii equals nii_path and temp_dir is ''.

    if nargin < 1 || isempty(nii_path)
        error('nii_path is required.');
    end
    if ~isfile(nii_path)
        error('NIfTI file not found: %s', nii_path);
    end

    if ~endsWith(nii_path, '.gz')
        out_nii = nii_path;
        temp_dir = '';
        return;
    end

    temp_dir = tempname;
    mkdir(temp_dir);
    gunzip(nii_path, temp_dir);
    [~, nii_name, ~] = fileparts(nii_path);
    out_nii = fullfile(temp_dir, nii_name);
    if ~isfile(out_nii)
        if exist(temp_dir, 'dir')
            rmdir(temp_dir, 's');
        end
        error('gunzip did not create expected file: %s', out_nii);
    end
end
