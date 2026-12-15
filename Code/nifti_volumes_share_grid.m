function tf = nifti_volumes_share_grid(path_a, path_b)
%NIFTI_VOLUMES_SHARE_GRID  True when two NIfTIs share voxel grid and physical space.

    info_a = niftiinfo(path_a);
    info_b = niftiinfo(path_b);

    tf = isequal(info_a.ImageSize, info_b.ImageSize) ...
        && max(abs(info_a.PixelDimensions - info_b.PixelDimensions), [], 'all') < 1e-3 ...
        && max(abs(info_a.Transform.T(:) - info_b.Transform.T(:)), [], 'all') < 1e-2;
end
