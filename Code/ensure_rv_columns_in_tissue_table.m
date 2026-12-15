function TableTissue = ensure_rv_columns_in_tissue_table(TableTissue, table_path)
%ENSURE_RV_COLUMNS_IN_TISSUE_TABLE Add missing rV columns as NaN for legacy tables.
% TODO: remove after all brains rerun with Step 6 rV columns.

    if nargin < 2
        table_path = '';
    end

    n_rows = height(TableTissue);
    missing_columns = {};

    if ~ismember('rV_SPM', TableTissue.Properties.VariableNames)
        TableTissue.rV_SPM = NaN(n_rows, 1);
        missing_columns{end+1} = 'rV_SPM'; %#ok<AGROW>
    end

    if ~ismember('rV_ANTs', TableTissue.Properties.VariableNames)
        TableTissue.rV_ANTs = NaN(n_rows, 1);
        missing_columns{end+1} = 'rV_ANTs'; %#ok<AGROW>
    end

    if ~isempty(missing_columns)
        warning('ensure_rv_columns_in_tissue_table:LegacyColumns', ...
            ['Table %s is missing {%s}; filled with NaN. ', ...
             'Rerun Steps 5.5 and 6 to populate rV.'], ...
            table_path, strjoin(missing_columns, ', '));
    end
end
