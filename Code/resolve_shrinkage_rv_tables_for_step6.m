function result = resolve_shrinkage_rv_tables_for_step6(preprocessing_work_dir, run_date)
%RESOLVE_SHRINKAGE_RV_TABLES_FOR_STEP6 Paths to Step 5.5 rV tables for the canonical run_date.
%
%   Only {run_date}_ShrinkageToFirstPFA is used (H1). Other-date folders are ignored.

    result = struct('spm_path', '', 'ants_path', '', 'status', 'ok');
    shrinkage_root = fullfile(preprocessing_work_dir, [run_date '_ShrinkageToFirstPFA']);

    if ~exist(shrinkage_root, 'dir')
        warn_stale_shrinkage_folders_ignored(preprocessing_work_dir, run_date);
        warning('resolve_shrinkage_rv_tables_for_step6:MissingFolder', ...
            'No %s_ShrinkageToFirstPFA folder; rV_SPM and rV_ANTs will be NaN.', run_date);
        result.status = 'missing_folder';
        return;
    end

    tables_dir = fullfile(shrinkage_root, 'tables');
    if ~exist(tables_dir, 'dir')
        warning('resolve_shrinkage_rv_tables_for_step6:IncompleteTables', ...
            '%s_ShrinkageToFirstPFA exists but tables/ is missing; rV columns will be NaN.', run_date);
        result.status = 'incomplete_tables';
        return;
    end

    spm_files = dir(fullfile(tables_dir, '*rVSPM*.mat'));
    ants_files = dir(fullfile(tables_dir, '*rVANTs*.mat'));

    if isempty(spm_files) && isempty(ants_files)
        warning('resolve_shrinkage_rv_tables_for_step6:IncompleteTables', ...
            '%s_ShrinkageToFirstPFA/tables/ has no rV tables; rV columns will be NaN.', run_date);
        result.status = 'incomplete_tables';
        return;
    end

    if ~isempty(spm_files)
        latest_spm = pick_latest_file_by_name_date(spm_files);
        result.spm_path = fullfile(latest_spm.folder, latest_spm.name);
    end
    if ~isempty(ants_files)
        latest_ants = pick_latest_file_by_name_date(ants_files);
        result.ants_path = fullfile(latest_ants.folder, latest_ants.name);
    end

    if isempty(result.spm_path) || isempty(result.ants_path)
        result.status = 'partial_methods';
        warning('resolve_shrinkage_rv_tables_for_step6:PartialMethods', ...
            'Only one rV method table found under %s; missing column(s) will be NaN.', tables_dir);
    end
end

function warn_stale_shrinkage_folders_ignored(preprocessing_work_dir, run_date)
    stale_folders = dir(fullfile(preprocessing_work_dir, '*_ShrinkageToFirstPFA'));
    stale_folders = stale_folders([stale_folders.isdir]);
    if isempty(stale_folders)
        return;
    end
    stale_names = {stale_folders.name};
    warning('resolve_shrinkage_rv_tables_for_step6:StaleFoldersIgnored', ...
        ['No %s_ShrinkageToFirstPFA folder. Existing shrinkage folder(s) [%s] ', ...
         'will not be used.'], run_date, strjoin(stale_names, ', '));
end

function latest_file = pick_latest_file_by_name_date(file_list)
    dates = zeros(1, numel(file_list));
    for k = 1:numel(file_list)
        dates(k) = parse_yyymmdd_from_filename(file_list(k).name);
    end
    [~, idx] = max(dates);
    latest_file = file_list(idx);
end

function date_num = parse_yyymmdd_from_filename(filename)
    date_num = 0;
    if numel(filename) >= 6 && all(isstrprop(filename(1:6), 'digit'))
        date_num = str2double(filename(1:6));
    end
end
