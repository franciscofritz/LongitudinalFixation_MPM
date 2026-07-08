function [TableTissue, table_path] = load_tissue_summary_table_for_analysis(analysis_folder)
%LOAD_TISSUE_SUMMARY_TABLE_FOR_ANALYSIS Load wTS table with legacy rV column handling.

    TableTissue = table();
    table_path = select_tissue_summary_table_path(analysis_folder);
    if isempty(table_path)
        return;
    end

    fprintf('Using table: %s\n', table_path);
    TableTissue = read_table_tissue(table_path);
    TableTissue = ensure_rv_columns_in_tissue_table(TableTissue, table_path);
end

function TableTissue = read_table_tissue(table_path)
    table_data = load(table_path, 'TableTissue');
    TableTissue = table_data.TableTissue;
end
