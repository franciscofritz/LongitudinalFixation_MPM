function lastPbsTable = select_last_pbs_row_per_brain(subTable)

    brain_names = unique(subTable.Brain_Name, 'stable');
    lastPbsTable = table();

    for brain_indx = 1:numel(brain_names)
        brain_rows = subTable(subTable.Brain_Name == brain_names(brain_indx), :);
        brain_rows = sortrows(brain_rows, 'Time');
        lastPbsTable = [lastPbsTable; brain_rows(end, :)]; %#ok<AGROW>
    end
end
