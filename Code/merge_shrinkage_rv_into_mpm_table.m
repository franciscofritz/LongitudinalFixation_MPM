function mpm_table = merge_shrinkage_rv_into_mpm_table(mpm_table, shrinkage_table_path, rv_column)
%MERGE_SHRINKAGE_RV_INTO_MPM_TABLE Join rV by FolderName, ROI, and Threshold.

    if isempty(shrinkage_table_path) || ~exist(shrinkage_table_path, 'file')
        return;
    end
    if ~ismember(rv_column, mpm_table.Properties.VariableNames)
        mpm_table.(rv_column) = NaN(height(mpm_table), 1);
    end

    shrink_data = load(shrinkage_table_path, 'TableTissue');
    shrink_table = shrink_data.TableTissue;
    if ~ismember(rv_column, shrink_table.Properties.VariableNames)
        warning('merge_shrinkage_rv_into_mpm_table:MissingColumn', ...
            'Shrinkage table %s has no column %s.', shrinkage_table_path, rv_column);
        return;
    end

    shrink_keys = shrinkage_table_join_keys(shrink_table);
    mpm_keys = shrinkage_table_join_keys(mpm_table);
    [matched_rows, matched_locations] = ismember(mpm_keys, shrink_keys);

    is_csf = mpm_table.ROI == "CSF" | strcmp(mpm_table.ROI, 'CSF');
    assign_mask = matched_rows & ~is_csf;
    mpm_table.(rv_column)(assign_mask) = shrink_table.(rv_column)(matched_locations(assign_mask));
end

function keys = shrinkage_table_join_keys(tbl)
    keys = string(tbl.FolderName) + "_" + string(tbl.ROI) + "_" + string(tbl.Threshold);
end
