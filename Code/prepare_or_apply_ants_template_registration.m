function prepare_or_apply_ants_template_registration(folder_list, output_path_prep, params)
% Copy cleaned*MTsat from ThresholdMPM (excl. InSitu) to optimizedAntsTemplate,
% create input list for modelbuild, then (second run) apply ANTs transforms
% to all MPM data from ThresholdMPM and compute shrinkage composite Jacobians.
%
% Run TWICE:
%   (1) Y: Prepare – copy cleaned*MTsat (excl. InSitu) into output_path_prep,
%       create input_list.txt, print bash command to run modelbuild.sh.
%   (2) N: Apply – use ANTs output (anLR_input*-0GenericAffine.mat,
%       anLR_input*-1Warp.nii.gz) from output_path_prep to transform all MPM maps
%       into params.output_folder (TissueReg), then write composite Jacobians
%       to first PFA for tissue-shrinkage analysis (tmp_preprocessing_folder).
%
% Bash (run externally): modelbuild.sh --stages rigid,nlin --starting-target first
%
% InSitu / first fixation: from brain_config.mat (params.brain_path).
% Folder list = ThresholdMPM timepoint folders (path_names{4}).

    str = input('Prepare data for template (Y) or apply transforms after bash run (N)? (Y/N) [Y]: ','s');
    if isempty(str)
        str = 'Y';
    end
    setenv('ITK_NIFTI_SFORM_PERMISSIVE', '1');

    if strcmpi(str, 'Y')
        % ------ Run 1: Prepare files and input list for modelbuild / dbm ------
        if ~exist(output_path_prep, 'dir')
            mkdir(output_path_prep);
        end

        brain_path = '';
        if isfield(params, 'brain_path') && ~isempty(params.brain_path)
            brain_path = params.brain_path;
        else
            % Infer from folder_list: .../tmp_preprocessing_folder/.../ThresholdMPM/tp -> BrainX
            base = folder_list{1};
            for k = 1:3
                base = fileparts(base);
            end
            brain_path = base;
        end
        config_file = fullfile(brain_path, 'brain_config.mat');
        if ~exist(config_file, 'file')
            error('prepare_or_apply_ants_template_registration: brain_config.mat not found at %s.', config_file);
        end
        brain_config = load_brain_config(brain_path);
        fixative_names = brain_config.fixative;
        if ~iscell(fixative_names)
            fixative_names = cellstr(fixative_names);
        end
        config_folder_names = brain_config.folder_names;
        if ~iscell(config_folder_names)
            config_folder_names = cellstr(config_folder_names);
        end

        % Collect (folder_name, file_path) for cleaned*MTsat, exclude InSitu
        items = cell(0, 2);
        for i = 1:numel(folder_list)
            [~, tp_name] = fileparts(folder_list{i});
            match = strcmp(config_folder_names, tp_name);
            if any(match)
                idx = find(match, 1);
                if idx <= numel(fixative_names)
                    fx = fixative_names{idx};
                    if contains(fx, 'InSitu', 'IgnoreCase', true) || ...
                       contains(fx, 'In-Situ', 'IgnoreCase', true) || ...
                       contains(fx, 'In Situ', 'IgnoreCase', true)
                        continue;
                    end
                end
            end

            f = dir(fullfile(folder_list{i}, 'cleaned_masked_tr_*MTsat.nii*'));
            if isempty(f)
                f = dir(fullfile(folder_list{i}, 'cleaned_masked_th_*MTsat.nii*'));
            end
            if isempty(f)
                f = dir(fullfile(folder_list{i}, 'cleaned_*MTsat.nii*'));
            end
            if isempty(f)
                warning('No cleaned*MTsat in %s, skipping.', tp_name);
                continue;
            end
            src = fullfile(f(1).folder, f(1).name);
            base = f(1).name;
            dest_name = [tp_name '_' base];
            dest = fullfile(output_path_prep, dest_name);
            copyfile(src, dest);
            % Orthonormality is ensured in step 3 (threshold_mask_and_bias_correct_mpm_maps / run_synthseg)
            items(end+1, :) = {tp_name, dest};
        end

        if isempty(items)
            error('prepare_or_apply_ants_template_registration: No cleaned*MTsat found (excl. InSitu). Check ThresholdMPM and brain_config.');
        end

        % Order: first fixation (first PFA) first for modelbuild --starting-target first
        is_pfa = cellfun(@(s) contains(s, 'PFA', 'IgnoreCase', true), fixative_names);
        if any(is_pfa)
            first_pfa = config_folder_names{find(is_pfa, 1)};
            idx_first = find(strcmp(items(:,1), first_pfa), 1);
            if ~isempty(idx_first)
                ord = [idx_first; setdiff((1:size(items,1))', idx_first)];
                items = items(ord, :);
            end
        end

        list_path = fullfile(output_path_prep, 'input_list.txt');
        fid = fopen(list_path, 'w');
        for k = 1:size(items, 1)
            fprintf(fid, '%s\n', items{k, 2});
        end
        fclose(fid);

        repair_script = fullfile(fileparts(mfilename('fullpath')), 'repair_orthonomal_sform.sh');
        if exist(repair_script, 'file')
            disp('. Repairing non-orthonormal sform headers in ANTs input_list.txt when needed...');
            cmd_repair = build_header_repair_cmd(repair_script, list_path);
            [st_repair, msg_repair] = system(cmd_repair);
            if st_repair ~= 0
                warning('prepare_or_apply_ants_template_registration:HeaderRepairFailed', ...
                    'Header repair failed for %s: %s', list_path, msg_repair);
            else
                fid = fopen(list_path, 'r');
                repaired_items = textscan(fid, '%s', 'Delimiter', '\n');
                fclose(fid);
                if ~isempty(repaired_items) && numel(repaired_items{1}) == size(items, 1)
                    items(:, 2) = repaired_items{1};
                end
            end
        else
            warning('prepare_or_apply_ants_template_registration:MissingHeaderRepairScript', ...
                'Header repair script not found: %s', repair_script);
        end

        % -------------------------------------------------------------------------
        % BASH TO RUN (externally; from CoBrALab optimized_antsMultivariateTemplateConstruction):
        %   modelbuild.sh --output-dir output --stages rigid,nlin --starting-target first input_list.txt
        % -------------------------------------------------------------------------
        fprintf('\n--- Bash command (run manually) ---\n');
        fprintf('Modelbuild: modelbuild.sh --output-dir output --stages rigid,nlin --starting-target first %s\n', list_path);
        fprintf('---------------------------------\n\n');
        return;
    end

    if ~strcmpi(str, 'N')
        return;
    end

    % ------ Run 2: Apply ANTs transforms to all MPM from ThresholdMPM ------
    % Current ANTs layout: output_path_prep contains the copied/repaired MTsat
    % inputs plus anLR_input*-0GenericAffine.mat and anLR_input*-1Warp.nii.gz.
    brain_path = '';
    if isfield(params, 'brain_path') && ~isempty(params.brain_path)
        brain_path = params.brain_path;
    else
        base = fileparts(fileparts(folder_list{1}));
        brain_path = base;
    end
    config_file = fullfile(brain_path, 'brain_config.mat');
    if ~exist(config_file, 'file')
        error('prepare_or_apply_ants_template_registration: brain_config.mat not found at %s.', config_file);
    end
    brain_config = load_brain_config(brain_path);
    fixative_names = brain_config.fixative;
    if ~iscell(fixative_names), fixative_names = cellstr(fixative_names); end
    config_folder_names = brain_config.folder_names;
    if ~iscell(config_folder_names), config_folder_names = cellstr(config_folder_names); end

    is_insitu = cellfun(@(s) contains(s, 'InSitu', 'IgnoreCase', true) || ...
        contains(s, 'In-Situ', 'IgnoreCase', true) || contains(s, 'In Situ', 'IgnoreCase', true), fixative_names);
    is_pfa = cellfun(@(s) contains(s, 'PFA', 'IgnoreCase', true), fixative_names);
    insitu_folder = '';
    first_fixation_folder = '';
    if any(is_insitu), insitu_folder = config_folder_names{find(is_insitu, 1)}; end
    if any(is_pfa), first_fixation_folder = config_folder_names{find(is_pfa, 1)}; end

    out_base = params.output_folder;
    if isempty(out_base)
        error('prepare_or_apply_ants_template_registration: params.output_folder (TissueReg path) is required.');
    end

    repair_script = fullfile(fileparts(mfilename('fullpath')), 'repair_orthonomal_sform.sh');
    opt_mtsat_paths = get_optimized_mtsat_inputs(output_path_prep);
    genericTransf_files = dir(fullfile(output_path_prep, 'anLR_input*-0GenericAffine.mat'));
    warpFwd_files = dir(fullfile(output_path_prep, 'anLR_input*-1Warp.nii*'));
    warpFwd_files = warpFwd_files(~contains({warpFwd_files.name}, 'Inverse'));
    if isempty(genericTransf_files) || isempty(warpFwd_files)
        error('prepare_or_apply_ants_template_registration: No anLR_input ANTs transforms found in %s.', output_path_prep);
    end

    [ref_folder, ref_image, ref_transform_args] = get_reference_for_apply( ...
        output_path_prep, brain_path, opt_mtsat_paths, insitu_folder, first_fixation_folder, genericTransf_files, warpFwd_files);
    if isempty(ref_image) || ~exist(ref_image, 'file')
        error('prepare_or_apply_ants_template_registration: Reference image not found for ANTs apply.');
    end
    if isempty(ref_transform_args)
        error('prepare_or_apply_ants_template_registration: Reference inverse transform not found.');
    end

    interp = 'BSpline';
    for fi = 1:numel(folder_list)
        fp = char(folder_list{fi});
        [~, tp_name] = fileparts(fp);
        disp(['. Processing timepoint ' tp_name]);

        out_dir = fullfile(out_base, tp_name);
        if exist(out_dir, 'dir')
            rmdir(out_dir, 's');
        end
        mkdir(out_dir);

        [input_files, cleaned] = collect_mpm_inputs(fp);
        if isempty(input_files)
            warning('No MPM inputs in %s, skipping.', tp_name);
            continue;
        end

        opt_mtsat = find_optimized_mtsat_for_timepoint(opt_mtsat_paths, tp_name, cleaned);
        is_reference_tp = strcmp(tp_name, ref_folder);
        if isempty(opt_mtsat) && ~is_reference_tp
            warning('No optimized-template MTsat input for %s, skipping.', tp_name);
            rmdir(out_dir, 's');
            continue;
        end

        if ~is_reference_tp
            [aff, wrp] = find_timepoint_transforms(opt_mtsat, genericTransf_files, warpFwd_files);
            if isempty(aff) || isempty(wrp)
                warning('No ANTs transforms for %s, skipping.', tp_name);
                rmdir(out_dir, 's');
                continue;
            end
        else
            aff = '';
            wrp = '';
        end

        mtsat_header_repaired = (~isempty(opt_mtsat) && contains(opt_mtsat, '_headerRepaired')) || ...
            contains(aff, '_headerRepaired') || contains(wrp, '_headerRepaired');
        temp_files = {};
        repair_list = {};
        prepared_inputs = repmat(struct('path', '', 'name', ''), numel(input_files), 1);

        for m = 1:numel(input_files)
            src = fullfile(input_files(m).folder, input_files(m).name);
            prepared_inputs(m).name = input_files(m).name;
            if is_mtsat_file(input_files(m).name) && ~isempty(opt_mtsat)
                prepared_inputs(m).path = opt_mtsat;
                prepared_inputs(m).name = get_file_name(opt_mtsat);
                continue;
            end

            tmp_name = ['tmp_apply_' tp_name '_' input_files(m).name];
            tmp_path = fullfile(output_path_prep, tmp_name);
            copyfile(src, tmp_path);
            temp_files{end+1} = tmp_path; %#ok<AGROW>
            prepared_inputs(m).path = tmp_path;
            if mtsat_header_repaired
                repair_list{end+1} = tmp_path; %#ok<AGROW>
            end
        end

        if ~isempty(repair_list)
            repaired_paths = repair_temp_inputs(repair_list, output_path_prep, repair_script);
            for m = 1:numel(prepared_inputs)
                idx_repaired = find(strcmp(repair_list, prepared_inputs(m).path), 1);
                if ~isempty(idx_repaired)
                    prepared_inputs(m).path = repaired_paths{idx_repaired};
                    temp_files{end+1} = repaired_paths{idx_repaired}; %#ok<AGROW>
                end
            end
        end

        for m = 1:numel(prepared_inputs)
            inp = prepared_inputs(m).path;
            out_name = ['anLR_' prepared_inputs(m).name];
            out_path = fullfile(out_dir, out_name);

            if is_reference_tp
                [ok, msg] = copyfile(inp, out_path);
                st = double(~ok);
                if st ~= 0
                    warning('Copy failed for %s: %s', prepared_inputs(m).name, msg);
                end
            else
                cmd = build_ants_apply_cmd(ref_image, interp, [ref_transform_args, {wrp}, {aff}], inp, out_path);
                [st, msg] = system(cmd);
                if st ~= 0
                    warning('antsApplyTransforms failed for %s: %s', prepared_inputs(m).name, msg);
                end
            end
        end

        cleanup_temp_files(temp_files);
    end

    tissue_seg_folder = first_fixation_folder;
    if isempty(tissue_seg_folder)
        tissue_seg_folder = ref_folder;
    end
    create_reference_tissue_classes(folder_list, out_base, tissue_seg_folder);

    if isfield(params, 'preprocessing_work_dir') && ~isempty(params.preprocessing_work_dir)
        analysis_date_prefix = '';
        if isfield(params, 'analysis_date') && ~isempty(params.analysis_date)
            analysis_date_prefix = [params.analysis_date '_'];
        end
        shrinkage_paths = get_shrinkage_work_paths(params.preprocessing_work_dir, analysis_date_prefix);
        disp('. Computing ANTs composite Jacobians to first PFA for tissue shrinkage...');
        compute_ants_composite_jacobian_to_first_pfa( ...
            folder_list, output_path_prep, shrinkage_paths, params);
    end
end

function create_reference_tissue_classes(folder_list, out_base, tissue_seg_folder)
    if isempty(tissue_seg_folder)
        warning('prepare_or_apply_ants_template_registration:MissingReferenceFolder', ...
            'Tissue segmentation folder is empty; tissue_classes were not written.');
        return;
    end

    threshold_ref_dir = find_timepoint_folder(folder_list, tissue_seg_folder);
    if isempty(threshold_ref_dir)
        warning('prepare_or_apply_ants_template_registration:MissingReferenceThresholdFolder', ...
            'ThresholdMPM folder not found for %s; tissue_classes were not written.', tissue_seg_folder);
        return;
    end

    seg_file = resolve_synthseg_seg_file(threshold_ref_dir);
    if isempty(seg_file)
        warning('prepare_or_apply_ants_template_registration:MissingSynthsegSegmentation', ...
            'No synthseg_seg found in %s. Run step 3 before step 4 N to write tissue_classes.', threshold_ref_dir);
        return;
    end

    ref_out_dir = fullfile(out_base, tissue_seg_folder);
    if ~exist(ref_out_dir, 'dir')
        warning('prepare_or_apply_ants_template_registration:MissingReferenceOutputFolder', ...
            'TissueReg output folder not found for %s: %s', tissue_seg_folder, ref_out_dir);
        return;
    end

    ref_mpm = first_matching_path(ref_out_dir, { ...
        'anLR_*MTsat.nii*', 'optAntsLR*MTsat*.nii*', ...
        'anLR_*R1.nii*', 'optAntsLR*R1*.nii*', ...
        'anLR_*R2s*.nii*', 'optAntsLR*R2s*.nii*'});
    if isempty(ref_mpm)
        warning('prepare_or_apply_ants_template_registration:MissingReferenceMPM', ...
            'No reference MPM found in %s; tissue_classes were not written.', ref_out_dir);
        return;
    end

    tissue_classes = fullfile(ref_out_dir, 'tissue_classes');
    basename_prefix = strip_nii_ext(get_file_name(ref_mpm));
    disp(['. Creating tissue_classes from step 3 SynthSeg segmentation for first PFA ' tissue_seg_folder '...']);
    build_tpms_from_synthseg_seg(seg_file, tissue_classes, basename_prefix);
end

function [ref_folder, ref_image, ref_transform_args] = get_reference_for_apply(output_path_prep, brain_path, opt_mtsat_paths, insitu_folder, first_fixation_folder, genericTransf_files, warpFwd_files)
    ref_folder = first_fixation_folder;
    ref_image = '';
    ref_transform_args = {};

    insitu_dir = fullfile(output_path_prep, 'insitu_to_template');
    if exist(insitu_dir, 'dir')
        if ~isempty(insitu_folder)
            ref_folder = insitu_folder;
        end
        ref_image = find_insitu_reference_image(brain_path, insitu_dir);
        if isempty(ref_image)
            error('prepare_or_apply_ants_template_registration:InsituReferenceNotFound', ...
                'Could not resolve an in-situ reference image from %s.', insitu_dir);
        end
        ref_transform_args = get_inverse_transform_args(insitu_dir, '');
        return;
    end

    if ~isempty(opt_mtsat_paths)
        ref_image = opt_mtsat_paths{1};
    end
    if isempty(ref_folder) && ~isempty(opt_mtsat_paths)
        ref_folder = infer_timepoint_from_optimized_name(get_file_name(opt_mtsat_paths{1}));
    end

    input0_aff = find_first_file(genericTransf_files, 'anLR_input0000');
    input0_wrp = find_first_file(warpFwd_files, 'anLR_input0000');
    input0_dir = output_path_prep;
    ref_transform_args = get_inverse_transform_args(input0_dir, 'anLR_input0000');
    if isempty(ref_transform_args) && ~isempty(input0_aff) && ~isempty(input0_wrp)
        ref_transform_args = {sprintf('[%s,1]', input0_aff), sprintf('[%s,1]', input0_wrp)};
    end
end

function ref_image = find_insitu_reference_image(brain_path, insitu_dir)
    ref_image = '';
    if exist(insitu_dir, 'dir')
        ref_image = first_matching_path(insitu_dir, { ...
            '*InverseWarped.nii*', ...
            '*Warped.nii*', ...
            '*MTsat.nii*'});
        if ~isempty(ref_image)
            return;
        end
    end
    candidates = [
        dir(fullfile(brain_path, 'tmp_preprocessing_folder', 'cleaned_masked_tr_*MTsat.nii*'));
        dir(fullfile(brain_path, 'tmp_preprocessing_folder', 'cleaned_masked_th_*MTsat.nii*'));
        dir(fullfile(brain_path, 'tmp_preprocessing_folder', 'cleaned_*MTsat.nii*'))];
    if ~isempty(candidates)
        ref_image = fullfile(candidates(1).folder, candidates(1).name);
    end
end

function repaired_paths = repair_temp_inputs(input_paths, output_path_prep, repair_script)
    repaired_paths = input_paths;
    if ~exist(repair_script, 'file')
        warning('prepare_or_apply_ants_template_registration:MissingHeaderRepairScript', ...
            'Header repair script not found: %s', repair_script);
        return;
    end
    list_path = fullfile(output_path_prep, ['tmp_apply_repair_' datestr(now, 'yyyymmdd_HHMMSSFFF') '.txt']);
    fid = fopen(list_path, 'w');
    for k = 1:numel(input_paths)
        fprintf(fid, '%s\n', input_paths{k});
    end
    fclose(fid);

    cmd = build_header_repair_cmd(repair_script, list_path);
    [st, msg] = system(cmd);
    if st ~= 0
        warning('prepare_or_apply_ants_template_registration:HeaderRepairFailed', ...
            'Header repair failed for temporary inputs: %s', msg);
        cleanup_temp_lists(list_path);
        return;
    end

    fid = fopen(list_path, 'r');
    repaired = textscan(fid, '%s', 'Delimiter', '\n');
    fclose(fid);
    if ~isempty(repaired) && numel(repaired{1}) == numel(input_paths)
        repaired_paths = repaired{1};
    end
    cleanup_temp_lists(list_path);
end

function cmd = build_ants_apply_cmd(ref_image, interp, transform_args, inp, out_path)
    transform_part = '';
    for k = 1:numel(transform_args)
        transform_part = sprintf('%s -t "%s"', transform_part, transform_args{k});
    end
    cmd = sprintf('antsApplyTransforms -d 3 -r "%s" -n %s%s -i "%s" -o "%s"', ...
        ref_image, interp, transform_part, inp, out_path);
end

function cmd = build_header_repair_cmd(repair_script, list_path)
    % Strip CR characters so the bash script runs on Linux even after Windows checkout.
    cmd = sprintf('tr -d ''\\r'' < "%s" | bash -s -- "%s"', repair_script, list_path);
end

function cleanup_temp_files(paths)
    for k = 1:numel(paths)
        if exist(paths{k}, 'file')
            delete(paths{k});
        end
    end
end

function cleanup_temp_lists(list_path)
    [folder, name, ext] = fileparts(list_path);
    files = dir(fullfile(folder, [name ext '*']));
    for k = 1:numel(files)
        delete(fullfile(files(k).folder, files(k).name));
    end
end

function tf = is_mtsat_file(name)
    tf = contains(name, 'MTsat') && contains(name, 'cleaned');
end

function file_path = find_first_file(files, pattern)
    file_path = '';
    if isempty(files)
        return;
    end
    idx = find(contains({files.name}, pattern), 1);
    if ~isempty(idx)
        file_path = fullfile(files(idx).folder, files(idx).name);
    end
end

function file_path = first_existing_file(candidates)
    file_path = '';
    for k = 1:numel(candidates)
        if exist(candidates{k}, 'file')
            file_path = candidates{k};
            return;
        end
    end
end

function file_path = first_matching_path(folder_path, patterns)
    file_path = '';
    for k = 1:numel(patterns)
        files = dir(fullfile(folder_path, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            file_path = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
end

function tp_name = infer_timepoint_from_optimized_name(name)
    idx = strfind(name, '_cleaned');
    if isempty(idx)
        tp_name = '';
    else
        tp_name = name(1:idx(1)-1);
    end
end
