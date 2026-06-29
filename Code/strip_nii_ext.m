function base = strip_nii_ext(name)
%STRIP_NII_EXT  Remove .nii or .nii.gz suffix from a filename.

    base = strrep(name, '.nii.gz', '');
    base = strrep(base, '.nii', '');
end
