function vol = read_nifti_volume(file_path)
%READ_NIFTI_VOLUME Load a NIfTI volume with scaling applied.

    if endsWith(file_path, '.gz')
        gunzip(file_path);
        file_path = erase(file_path, '.gz');
    end

    info = niftiinfo(file_path);
    
    if info.MultiplicativeScaling == 0
        vol = (double(niftiread(info)) + info.AdditiveOffset);
    else
        vol = info.MultiplicativeScaling * (double(niftiread(info)) + info.AdditiveOffset);
    end
end
