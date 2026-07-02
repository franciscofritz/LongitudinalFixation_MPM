function table_path = resolve_latest_wts_summary_table(analysis_folder)
%RESOLVE_LATEST_WTS_SUMMARY_TABLE Latest *_TableSummaryMPMs_wTS.mat by YYMMDD prefix.

    table_path = '';
    wts_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_wTS.mat'));
    if ~isempty(wts_files)
        latest_file = pick_latest_mat_by_filename_date(wts_files);
        table_path = fullfile(latest_file.folder, latest_file.name);
        return;
    end

    updated_files = dir(fullfile(analysis_folder, '*_TableSummaryMPMs_UPDATED_wTS.mat'));
    if ~isempty(updated_files)
        latest_file = pick_latest_mat_by_filename_date(updated_files);
        table_path = fullfile(latest_file.folder, latest_file.name);
        warning('resolve_latest_wts_summary_table:LegacyTable', ...
            'Using legacy %s; rerun Step 6 for integrated rV_SPM/rV_ANTs columns.', latest_file.name);
    end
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
