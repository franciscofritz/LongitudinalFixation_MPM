function table_path = select_tissue_summary_table_path(analysis_folder)
%SELECT_TISSUE_SUMMARY_TABLE_PATH Best wTS path (UPDATED fallback when wTS lacks rV_SPM).

    table_path = '';

    wts_path = pick_latest_table_path(analysis_folder, '*_TableSummaryMPMs_wTS.mat');
    if isempty(wts_path)
        table_path = pick_latest_table_path(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat');
        return;
    end

    wts_table = read_table_tissue(wts_path);
    if tissue_table_has_rv_spm(wts_table)
        table_path = wts_path;
        return;
    end

    updated_path = pick_latest_table_path(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat');
    if isempty(updated_path)
        table_path = wts_path;
        return;
    end

    updated_table = read_table_tissue(updated_path);
    if tissue_table_has_rv_spm(updated_table)
        warning('select_tissue_summary_table_path:UsingUpdatedFallback', ...
            ['Latest wTS table %s has no rV_SPM; using %s instead.'], ...
            wts_path, updated_path);
        table_path = updated_path;
    else
        table_path = wts_path;
    end
end

function table_path = pick_latest_table_path(analysis_folder, filename_pattern)
    table_path = '';
    file_list = dir(fullfile(analysis_folder, filename_pattern));
    if isempty(file_list)
        return;
    end
    latest_file = pick_latest_mat_by_filename_date(file_list);
    table_path = fullfile(latest_file.folder, latest_file.name);
end

function TableTissue = read_table_tissue(table_path)
    table_data = load(table_path, 'TableTissue');
    TableTissue = table_data.TableTissue;
end

function tf = tissue_table_has_rv_spm(TableTissue)
    tf = ismember('rV_SPM', TableTissue.Properties.VariableNames);
end

function latest_file = pick_latest_mat_by_filename_date(file_list)
    dates = zeros(1, numel(file_list));
    for k = 1:numel(file_list)
        dates(k) = parse_yyymmdd_from_wts_filename(file_list(k).name);
    end
    [~, idx] = max(dates);
    latest_file = file_list(idx);
end

function date_num = parse_yyymmdd_from_wts_filename(filename)
    date_num = 0;
    if numel(filename) >= 6 && all(isstrprop(filename(1:6), 'digit'))
        date_num = str2double(filename(1:6));
    end
end
