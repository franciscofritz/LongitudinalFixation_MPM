function rows = build_shrinkage_missing_rows(shrinkage_ctx, thresholds, roi_names)
%BUILD_SHRINKAGE_MISSING_ROWS NaN rV rows when a shrinkage method was not available.

    if isscalar(thresholds)
        thresholds = thresholds(:)';
    end

    rows = table('Size', [0, 4], ...
        'VariableTypes', {'string', 'string', 'double', 'double'}, ...
        'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});

    for tp_idx = 1:numel(shrinkage_ctx.timepoint_folders)
        tp_name = shrinkage_ctx.timepoint_folders{tp_idx};
        for threshold_idx = 1:numel(thresholds)
            threshold = thresholds(threshold_idx);
            for roi_idx = 1:numel(roi_names)
                new_row = table(string(roi_names{roi_idx}), string(tp_name), threshold, NaN, ...
                    'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});
                rows = [rows; new_row]; %#ok<AGROW>
            end
        end
    end
end
