function result = compute_tissue_shrinkage_step(brain_path, preprocessing_work_dir, step_folder_names, timepoint_names, params)
%COMPUTE_TISSUE_SHRINKAGE_STEP Step 5.5 – SPM and ANTs tissue shrinkage tables + correlation.

    tpm_thresholds = tissue_tpm_thresholds();
    roi_names = {'dGM'; 'cGM'; 'WM'};

    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    [~, brain_name] = fileparts(brain_path);

    steps_to_run = [];
    if isfield(params, 'steps_to_execute') && ~isempty(params.steps_to_execute)
        steps_to_run = params.steps_to_execute(:)';
    end

    run_date = resolve_canonical_pipeline_run_date(brain_path, params);
    analysis_date_prefix = [run_date '_'];

    [spm_shrinkage_root, spm_shrinkage_name, ~] = ...
        resolve_spm_tissue_shrinkage_folder(brain_path, run_date);
    if isempty(spm_shrinkage_root)
        spm_shrinkage_root = fullfile(brain_path, step_folder_names{8});
    else
        fprintf('Step 5.5: Using SPM TissueShrinkage folder %s\n', spm_shrinkage_name);
    end

    shrinkage_paths = get_shrinkage_work_paths(preprocessing_work_dir, analysis_date_prefix);
    ensure_shrinkage_directories(shrinkage_paths);

    threshold_mpm_root = fullfile(preprocessing_work_dir, step_folder_names{4});
    longreg_root = fullfile(preprocessing_work_dir, step_folder_names{6});

    tpm_folder_ants = ensure_tpms_for_ants_shrinkage( ...
        threshold_mpm_root, shrinkage_paths.tpms_ants_native, brain_path, ...
        preprocessing_work_dir, analysis_date_prefix);
    tpm_folder_spm = ensure_tpms_for_spm_shrinkage( ...
        longreg_root, shrinkage_paths.tpms_spm_resamp, brain_path);

    compute_ants_rv = shrinkage_method_is_active( ...
        'ants', steps_to_run, shrinkage_paths.ants_composite, shrinkage_ctx);
    compute_spm_rv = shrinkage_method_is_active( ...
        'spm', steps_to_run, spm_shrinkage_root, shrinkage_ctx);

    result = struct();
    result.shrinkage_paths = shrinkage_paths;
    result.spm_table_path = '';
    result.ants_table_path = '';
    result.figure_paths = struct();

    if compute_spm_rv
        spm_rows = build_shrinkage_rows_all_thresholds( ...
            shrinkage_ctx, spm_shrinkage_root, tpm_folder_spm, tpm_thresholds, 'spm', roi_names);
        if isempty(spm_rows)
            warning('compute_tissue_shrinkage_step:NoSpmRows', ...
                'SPM shrinkage computation produced no rows; writing all-NaN rV_SPM.');
            spm_rows = build_shrinkage_missing_rows(shrinkage_ctx, tpm_thresholds, roi_names);
        end
    else
        fprintf('Step 5.5: SPM shrinkage not available; writing all-NaN rV_SPM.\n');
        spm_rows = build_shrinkage_missing_rows(shrinkage_ctx, tpm_thresholds, roi_names);
    end
    if ~isempty(spm_rows)
        result.spm_table_path = save_shrinkage_table( ...
            spm_rows, shrinkage_paths.tables, brain_name, 'rVSPM', run_date);
    end

    if compute_ants_rv
        ants_rows = build_shrinkage_rows_all_thresholds( ...
            shrinkage_ctx, shrinkage_paths.ants_composite, tpm_folder_ants, tpm_thresholds, 'ants', roi_names);
        if isempty(ants_rows)
            warning('compute_tissue_shrinkage_step:NoAntsRows', ...
                'ANTs shrinkage computation produced no rows; writing all-NaN rV_ANTs.');
            ants_rows = build_shrinkage_missing_rows(shrinkage_ctx, tpm_thresholds, roi_names);
        end
    else
        fprintf('Step 5.5: ANTs shrinkage not available; writing all-NaN rV_ANTs.\n');
        ants_rows = build_shrinkage_missing_rows(shrinkage_ctx, tpm_thresholds, roi_names);
    end
    if ~isempty(ants_rows)
        result.ants_table_path = save_shrinkage_table( ...
            ants_rows, shrinkage_paths.tables, brain_name, 'rVANTs', run_date);
    end

    if isempty(result.spm_table_path) && isempty(result.ants_table_path)
        error('compute_tissue_shrinkage_step:NoShrinkageData', ...
            'Neither SPM nor ANTs shrinkage tables could be written.');
    end

    if ~isempty(result.spm_table_path) && ~isempty(result.ants_table_path) && ...
            compute_spm_rv && compute_ants_rv
        result.figure_paths = plot_rv_method_correlation_figure( ...
            result.spm_table_path, result.ants_table_path, shrinkage_paths.figures, brain_name);
    end
end

function rows = build_shrinkage_rows_all_thresholds( ...
        shrinkage_ctx, jacobian_root, tpm_folder, thresholds, method, roi_names)
    rows = table('Size', [0, 4], ...
        'VariableTypes', {'string', 'string', 'double', 'double'}, ...
        'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});

    for threshold_idx = 1:numel(thresholds)
        threshold = thresholds(threshold_idx);
        threshold_rows = build_shrinkage_table_rows( ...
            shrinkage_ctx, jacobian_root, tpm_folder, threshold, method, roi_names);
        rows = [rows; threshold_rows]; %#ok<AGROW>
    end
end

function tf = shrinkage_method_is_active(method, steps_to_run, jacobian_root, shrinkage_ctx)
    if strcmp(method, 'ants')
        producing_step = 4;
    else
        producing_step = 5;
    end

    if any(steps_to_run == producing_step)
        tf = true;
        return;
    end

    if shrinkage_step_only_rerun(steps_to_run) && shrinkage_jacobians_exist(method, jacobian_root, shrinkage_ctx)
        tf = true;
        return;
    end

    tf = false;
end

function tf = shrinkage_step_only_rerun(steps_to_run)
    tf = any(is_tissue_shrinkage_step(steps_to_run)) && ...
        ~any(steps_to_run == 4) && ~any(steps_to_run == 5);
end

function tf = shrinkage_jacobians_exist(method, jacobian_root, shrinkage_ctx)
    tf = false;
    if isempty(jacobian_root) || ~exist(jacobian_root, 'dir')
        return;
    end
    for tp_idx = 1:numel(shrinkage_ctx.timepoint_folders)
        tp_name = shrinkage_ctx.timepoint_folders{tp_idx};
        jac_folder = fullfile(jacobian_root, tp_name);
        if ~exist(jac_folder, 'dir')
            continue;
        end
        if strcmp(method, 'ants')
            jac_files = dir(fullfile(jac_folder, 'JacDet_CompositeToFirstPFA*.nii*'));
        else
            jac_files = find_spm_shrinkage_jacobian_files(jac_folder);
        end
        if ~isempty(jac_files)
            tf = true;
            return;
        end
    end
end

function ensure_shrinkage_directories(shrinkage_paths)
    dirs = {shrinkage_paths.root, shrinkage_paths.tpms_ants_native, ...
            shrinkage_paths.tpms_spm_resamp, shrinkage_paths.ants_composite, ...
            shrinkage_paths.tables, shrinkage_paths.figures};
    for k = 1:numel(dirs)
        if ~exist(dirs{k}, 'dir')
            mkdir(dirs{k});
        end
    end
end

function rows = build_shrinkage_table_rows( ...
        shrinkage_ctx, jacobian_root, tpm_folder, threshold, method, roi_names)
    rows = table('Size', [0, 4], ...
        'VariableTypes', {'string', 'string', 'double', 'double'}, ...
        'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});

    for tp_idx = 1:numel(shrinkage_ctx.timepoint_folders)
        tp_name = shrinkage_ctx.timepoint_folders{tp_idx};
        jac_folder = fullfile(jacobian_root, tp_name);
        if ~exist(jac_folder, 'dir')
            warning('Missing Jacobian folder for %s (%s); skipping.', tp_name, method);
            continue;
        end

        try
            rv_values = get_TissueShrinkage(jac_folder, tpm_folder, threshold);
        catch ME
            warning('get_TissueShrinkage failed for %s (%s): %s', tp_name, method, ME.message);
            continue;
        end

        if numel(rv_values) ~= numel(roi_names)
            warning('build_shrinkage_table_rows:RvLengthMismatch', ...
                'Expected %d rV values for %s (%s), got %d.', ...
                numel(roi_names), tp_name, method, numel(rv_values));
            continue;
        end

        for roi_idx = 1:numel(roi_names)
            new_row = table(string(roi_names{roi_idx}), string(tp_name), threshold, rv_values(roi_idx), ...
                'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV'});
            rows = [rows; new_row]; %#ok<AGROW>
        end
    end
end

function table_path = save_shrinkage_table(rows, tables_folder, brain_name, method_tag, run_date)
    if strcmp(method_tag, 'rVSPM')
        TableTissue = table(rows.ROI, rows.FolderName, rows.Threshold, rows.rV, ...
            'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV_SPM'});
    else
        TableTissue = table(rows.ROI, rows.FolderName, rows.Threshold, rows.rV, ...
            'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV_ANTs'});
    end
    table_path = fullfile(tables_folder, ...
        [run_date '_' brain_name '_TableSummary_' method_tag '_wTS.mat']);
    save(table_path, 'TableTissue');
    fprintf('. Saved %s table: %s\n', method_tag, table_path);
end
