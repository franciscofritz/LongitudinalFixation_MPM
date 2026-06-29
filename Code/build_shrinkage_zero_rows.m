function rows = build_shrinkage_zero_rows(shrinkage_ctx, threshold, roi_names)
%BUILD_SHRINKAGE_ZERO_ROWS All-zero rV rows when a shrinkage method was not run.

    rows = table('Size', [0, 4], ...
        'VariableTypes', {'string', 'string', 'double', 'double'}, ...
        'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});

    for tp_idx = 1:numel(shrinkage_ctx.timepoint_folders)
        tp_name = shrinkage_ctx.timepoint_folders{tp_idx};
        for roi_idx = 1:numel(roi_names)
            new_row = table(string(roi_names{roi_idx}), string(tp_name), threshold, 0, ...
                'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});
            rows = [rows; new_row]; %#ok<AGROW>
        end
    end
end
