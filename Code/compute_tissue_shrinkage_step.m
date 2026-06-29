function result = compute_tissue_shrinkage_step(brain_path, preprocessing_work_dir, step_folder_names, timepoint_names, params)
%COMPUTE_TISSUE_SHRINKAGE_STEP Step 5.5 – SPM and ANTs tissue shrinkage tables + correlation.

    TPM_THRESHOLD = 0.5;
    ROI_NAMES = {'dGM'; 'cGM'; 'WM'};

    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    [~, brain_name] = fileparts(brain_path);

    analysis_date = '';
    if isfield(params, 'analysis_date') && ~isempty(params.analysis_date)
        analysis_date = params.analysis_date;
    end

    [spm_shrinkage_root, spm_shrinkage_name, shrinkage_yyymmdd] = ...
        resolve_spm_tissue_shrinkage_folder(brain_path, analysis_date);
    if isempty(spm_shrinkage_root)
        spm_shrinkage_root = fullfile(brain_path, step_folder_names{8});
    else
        fprintf('Step 5.5: Using SPM TissueShrinkage folder %s\n', spm_shrinkage_name);
    end

    analysis_date_prefix = '';
    if ~isempty(shrinkage_yyymmdd)
        analysis_date_prefix = [shrinkage_yyymmdd '_'];
    elseif ~isempty(analysis_date)
        analysis_date_prefix = [analysis_date '_'];
    end
    shrinkage_paths = get_shrinkage_work_paths(preprocessing_work_dir, analysis_date_prefix);
    ensure_shrinkage_directories(shrinkage_paths);

    threshold_mpm_root = fullfile(preprocessing_work_dir, step_folder_names{4});
    [tissue_reg_name, ~] = get_latest_tissue_reg_folder(brain_path);
    if isempty(tissue_reg_name)
        error('compute_tissue_shrinkage_step:MissingTissueReg', ...
            'No *_TissueReg folder found under %s. Run step 4-N first.', brain_path);
    end
    tissue_reg_root = fullfile(brain_path, tissue_reg_name);

    tpm_folder = ensure_first_pfa_tpms_for_shrinkage( ...
        threshold_mpm_root, shrinkage_paths.tpms_first_pfa, brain_path, tissue_reg_root, params);

    result = struct();
    result.shrinkage_paths = shrinkage_paths;
    result.spm_table_path = '';
    result.ants_table_path = '';
    result.figure_paths = struct();

    spm_rows = build_shrinkage_table_rows( ...
        shrinkage_ctx, spm_shrinkage_root, tpm_folder, TPM_THRESHOLD, 'spm', ROI_NAMES);
    if ~isempty(spm_rows)
        result.spm_table_path = save_shrinkage_table( ...
            spm_rows, shrinkage_paths.tables, brain_name, 'rVSPM');
    else
        warning('compute_tissue_shrinkage_step:NoSpmData', ...
            'SPM Jacobians not found under %s; rVSPM table skipped.', spm_shrinkage_root);
    end

    ants_rows = build_shrinkage_table_rows( ...
        shrinkage_ctx, shrinkage_paths.ants_composite, tpm_folder, TPM_THRESHOLD, 'ants', ROI_NAMES);
    if ~isempty(ants_rows)
        result.ants_table_path = save_shrinkage_table( ...
            ants_rows, shrinkage_paths.tables, brain_name, 'rVANTs');
    else
        warning('compute_tissue_shrinkage_step:NoAntsData', ...
            'ANTs Jacobians not found under %s; rVANTs table skipped.', shrinkage_paths.ants_composite);
    end

    if isempty(result.spm_table_path) && isempty(result.ants_table_path)
        error('compute_tissue_shrinkage_step:NoShrinkageData', ...
            'Neither SPM nor ANTs shrinkage data available.');
    end

    if ~isempty(result.spm_table_path) && ~isempty(result.ants_table_path)
        result.figure_paths = plot_rv_method_correlation_figure( ...
            result.spm_table_path, result.ants_table_path, shrinkage_paths.figures, brain_name);
    end
end

function ensure_shrinkage_directories(shrinkage_paths)
    dirs = {shrinkage_paths.root, shrinkage_paths.tpms_first_pfa, ...
            shrinkage_paths.ants_composite, shrinkage_paths.tables, shrinkage_paths.figures};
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

        if strcmp(tp_name, shrinkage_ctx.first_pfa_folder)
            rv_values(:) = 1;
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

function table_path = save_shrinkage_table(rows, tables_folder, brain_name, method_tag)
    if strcmp(method_tag, 'rVSPM')
        TableTissue = table(rows.ROI, rows.FolderName, rows.Threshold, rows.rV, ...
            'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV_SPM'});
    else
        TableTissue = table(rows.ROI, rows.FolderName, rows.Threshold, rows.rV, ...
            'VariableNames', {'ROI', 'FolderName', 'Threshold', 'rV_ANTs'});
    end
    table_path = fullfile(tables_folder, ...
        [datestr(today, 'yymmdd') '_' brain_name '_TableSummary_' method_tag '_wTS.mat']);
    save(table_path, 'TableTissue');
    fprintf('. Saved %s table: %s\n', method_tag, table_path);
end
