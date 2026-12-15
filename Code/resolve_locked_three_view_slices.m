function [slice_numbers, rotation_angles, locked_view_name] = ...
        resolve_locked_three_view_slices(brain_name, vol_size)
%RESOLVE_LOCKED_THREE_VIEW_SLICES Bubble-locked plane + mid-slice companions.
%   Returns coronal/sagittal/transversal slice indices and rotation angles
%   (degrees). The bubble-masking plane uses MidOffset and ApplyRot90; the
%   other two views use round(end/2) with no rotation.

    brain_name = char(string(brain_name));
    slice_views = get_bubble_masking_slice_view_by_brain();
    if ~isfield(slice_views, brain_name)
        error('resolve_locked_three_view_slices:UnsupportedBrain', ...
            ['No bubble-masking slice spec for "%s". Supported: Brain1, ', ...
             'Brain2, Brain3, Brain5, Brain6.'], brain_name);
    end

    if numel(vol_size) < 3
        error('resolve_locked_three_view_slices:BadVolSize', ...
            'vol_size must have at least 3 elements.');
    end

    % Order: coronal (dim 2), sagittal (dim 1), transversal (dim 3)
    slice_numbers = [ ...
        round(vol_size(2) / 2), ...
        round(vol_size(1) / 2), ...
        round(vol_size(3) / 2)];
    rotation_angles = [0, 0, 0];

    spec = slice_views.(brain_name);
    locked_slice = round(vol_size(spec.SliceDim) / 2) + spec.MidOffset;
    if locked_slice < 1 || locked_slice > vol_size(spec.SliceDim)
        error('resolve_locked_three_view_slices:SliceOutOfRange', ...
            '%s locked slice %d is outside 1..%d (SliceDim=%d, MidOffset=%d).', ...
            brain_name, locked_slice, vol_size(spec.SliceDim), ...
            spec.SliceDim, spec.MidOffset);
    end

    rot_deg = 0;
    if spec.ApplyRot90
        rot_deg = 90;
    end

    switch spec.SliceDim
        case 1
            slice_numbers(2) = locked_slice;
            rotation_angles(2) = rot_deg;
            locked_view_name = 'sagittal';
        case 2
            slice_numbers(1) = locked_slice;
            rotation_angles(1) = rot_deg;
            locked_view_name = 'coronal';
        case 3
            slice_numbers(3) = locked_slice;
            rotation_angles(3) = rot_deg;
            locked_view_name = 'transversal';
        otherwise
            error('resolve_locked_three_view_slices:BadSliceDim', ...
                'SliceDim must be 1, 2, or 3 (got %d).', spec.SliceDim);
    end
end
