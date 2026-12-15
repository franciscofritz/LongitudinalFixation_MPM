function [timepoint_names, raw_timepoint_paths, skipped_timepoints] = resolve_pipeline_timepoints(brain_path, brain_config, pipeline_options, step_context)
%RESOLVE_PIPELINE_TIMEPOINTS Ordered timepoint list for preprocessing.
%
%   Catalog priority:
%     Step 6: brain_config.folder_names (merged Nii_MPM + TissueReg names)
%     Otherwise:
%       1. Nii_MPM subfolders (when present)
%       2. brain_config.folder_names
%
%   For the first requested step, keep only timepoints whose step input
%   folder exists. Missing entries are returned in skipped_timepoints.

    steps_to_run = step_context.steps_to_run;
    step_folder_names = step_context.step_folder_names;
    preprocessing_work_dir = step_context.preprocessing_work_dir;
    brain_output_dir = step_context.brain_output_dir;

    nii_mpm_root = fullfile(brain_path, 'Nii_MPM');
    first_step = min(steps_to_run);
    catalog_names = get_timepoint_catalog(nii_mpm_root, brain_config, first_step);

    if ~isempty(pipeline_options.analyse_only)
        keep = ismember(catalog_names, pipeline_options.analyse_only);
        catalog_names = catalog_names(keep);
    end

    input_parent = get_first_step_input_parent(first_step, nii_mpm_root, ...
        preprocessing_work_dir, brain_output_dir, step_folder_names);

    [timepoint_names, skipped_timepoints] = filter_timepoints_to_existing(catalog_names, input_parent);

    if ~isempty(skipped_timepoints)
        fprintf('Skipping %d timepoint(s) without input under %s:\n', ...
            numel(skipped_timepoints), input_parent);
        for idx = 1:numel(skipped_timepoints)
            fprintf('  - %s\n', skipped_timepoints{idx});
        end
    end

    raw_timepoint_paths = build_nii_mpm_paths(nii_mpm_root, timepoint_names);
end

function catalog_names = get_timepoint_catalog(nii_mpm_root, brain_config, first_step)
    if nargin >= 3 && (first_step == 6 || is_tissue_shrinkage_step(first_step))
        if isfield(brain_config, 'folder_names') && ~isempty(brain_config.folder_names)
            catalog_names = cellstr(brain_config.folder_names(:));
            return;
        end
    end

    if exist(nii_mpm_root, 'dir')
        catalog_names = list_subdirectory_names(nii_mpm_root);
        return;
    end

    if isfield(brain_config, 'folder_names') && ~isempty(brain_config.folder_names)
        catalog_names = cellstr(brain_config.folder_names(:));
        fprintf('Nii_MPM not found; using %d timepoint(s) from brain_config.folder_names.\n', ...
            numel(catalog_names));
        return;
    end

    catalog_names = {};
end

function input_parent = get_first_step_input_parent(first_step, nii_mpm_root, preprocessing_work_dir, brain_output_dir, step_folder_names)
    if is_tissue_shrinkage_step(first_step)
        analysis_date = '';
        if numel(step_folder_names) >= 8
            folder_tag = step_folder_names{8};
            if contains(folder_tag, '_')
                analysis_date = extractBefore(folder_tag, '_');
            end
        end
        [spm_shrinkage_root, ~, ~] = resolve_spm_tissue_shrinkage_folder(brain_output_dir, analysis_date);
        threshold_root = fullfile(preprocessing_work_dir, step_folder_names{4});
        if ~isempty(spm_shrinkage_root) && exist(spm_shrinkage_root, 'dir')
            input_parent = spm_shrinkage_root;
        else
            input_parent = threshold_root;
        end
        return;
    end

    switch first_step
        case 0
            input_parent = nii_mpm_root;
        case 1
            denoised_root = fullfile(brain_output_dir, step_folder_names{1});
            if exist(denoised_root, 'dir')
                input_parent = denoised_root;
            else
                input_parent = nii_mpm_root;
            end
        case 2
            input_parent = fullfile(brain_output_dir, step_folder_names{2});
        case 3
            transformed_root = fullfile(preprocessing_work_dir, step_folder_names{3});
            if exist(transformed_root, 'dir')
                input_parent = transformed_root;
            else
                input_parent = fullfile(brain_output_dir, step_folder_names{2});
            end
        case {4, 5}
            input_parent = fullfile(preprocessing_work_dir, step_folder_names{4});
        case 6
            [tissue_reg_folder, ~] = get_latest_tissue_reg_folder(brain_output_dir);
            if isempty(tissue_reg_folder)
                input_parent = '';
            else
                input_parent = fullfile(brain_output_dir, tissue_reg_folder);
            end
        otherwise
            error('resolve_pipeline_timepoints:UnknownStep', ...
                'Unknown pipeline step: %g', first_step);
    end
end

function [existing_names, skipped_names] = filter_timepoints_to_existing(catalog_names, input_parent)
    existing_names = {};
    skipped_names = {};

    if isempty(catalog_names)
        return;
    end

    on_disk_names = list_subdirectory_names(input_parent);

    for idx = 1:numel(catalog_names)
        if ismember(catalog_names{idx}, on_disk_names)
            existing_names{end+1} = catalog_names{idx}; %#ok<AGROW>
        else
            skipped_names{end+1} = catalog_names{idx}; %#ok<AGROW>
        end
    end

    existing_names = existing_names(:);
    skipped_names = skipped_names(:);
end

function raw_timepoint_paths = build_nii_mpm_paths(nii_mpm_root, timepoint_names)
    raw_timepoint_paths = {};
    if ~exist(nii_mpm_root, 'dir')
        return;
    end

    for idx = 1:numel(timepoint_names)
        tp_path = fullfile(nii_mpm_root, timepoint_names{idx});
        if exist(tp_path, 'dir')
            raw_timepoint_paths{end+1} = tp_path; %#ok<AGROW>
        end
    end
end
