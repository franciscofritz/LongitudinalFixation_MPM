function slice_views = get_bubble_masking_slice_view_by_brain()
%GET_BUBBLE_MASKING_SLICE_VIEW_BY_BRAIN Locked illustrative planes (S12 / bubble QC).
%   Brain1: map(:,round(end/2),:)
%   Brain2: map(:,round(end/2)+10,:)
%   Brain3: map(:,round(end/2)+20,:)
%   Brain5: rot90(map(:,:,round(end/2)-25))
%   Brain6: rot90(map(:,:,round(end/2)+15))
%
%   SliceDim: 1=sagittal (vol(i,:,:)), 2=coronal (vol(:,j,:)), 3=transversal (vol(:,:,k)).
%   Brain4 is intentionally unsupported.

    slice_views = struct();
    slice_views.Brain1 = slice_view_spec(2, 0, false);
    slice_views.Brain2 = slice_view_spec(2, 10, false);
    slice_views.Brain3 = slice_view_spec(2, 20, false);
    slice_views.Brain5 = slice_view_spec(3, -25, true);
    slice_views.Brain6 = slice_view_spec(3, 15, true);
end

function spec = slice_view_spec(slice_dim, mid_offset, apply_rot90)
    spec = struct( ...
        'SliceDim', slice_dim, ...
        'MidOffset', mid_offset, ...
        'ApplyRot90', logical(apply_rot90));
end
