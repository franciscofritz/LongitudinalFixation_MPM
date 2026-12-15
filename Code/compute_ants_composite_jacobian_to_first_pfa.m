function compute_ants_composite_jacobian_to_first_pfa(folder_list, ants_prep_folder, shrinkage_paths, params)
%COMPUTE_ANTS_COMPOSITE_JACOBIAN_TO_FIRST_PFA Composite warp + JacDet per TP to first PFA.
%
%   For tissue shrinkage only. MPM registration may use in-situ as template;
%   shrinkage composites are always X -> template -> first PFA (not in-situ).
%   ComposeMultiTransform order (after -R): -i PFA_affine, PFA_InvWarp, TP_Warp, TP_Affine.
%   antsApplyTransforms uses a different -t order; see build_shrinkage_ants_apply_chain.

    brain_path = params.brain_path;
    brain_config = load_brain_config(brain_path);
    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);

    if ~exist(shrinkage_paths.ants_composite, 'dir')
        mkdir(shrinkage_paths.ants_composite);
    end

    log_fid = fopen(shrinkage_paths.transform_log, 'a');
    if log_fid < 0
        error('compute_ants_composite_jacobian_to_first_pfa:LogOpenFailed', ...
            'Could not open log file: %s', shrinkage_paths.transform_log);
    end
    cleanup_log = onCleanup(@() fclose(log_fid));

    fprintf(log_fid, '=== ANTs shrinkage composite Jacobians %s ===\n', datestr(now));
    if exist(fullfile(ants_prep_folder, 'insitu_to_template'), 'dir')
        fprintf(log_fid, 'Note: insitu_to_template present; shrinkage uses first-PFA inverse (not in-situ).\n');
    end

    opt_mtsat_paths = get_optimized_mtsat_inputs(ants_prep_folder);
    generic_files = dir(fullfile(ants_prep_folder, 'anLR_input*-0GenericAffine.mat'));
    warp_fwd_files = dir(fullfile(ants_prep_folder, 'anLR_input*-1Warp.nii*'));
    warp_fwd_files = warp_fwd_files(~contains({warp_fwd_files.name}, 'Inverse'));

    if isempty(generic_files) || isempty(warp_fwd_files)
        error('compute_ants_composite_jacobian_to_first_pfa:MissingTransforms', ...
            'No anLR_input transforms in %s.', ants_prep_folder);
    end

    first_pfa_folder = shrinkage_ctx.first_pfa_folder;
    ref_image = resolve_first_pfa_reference_image( ...
        ants_prep_folder, folder_list, first_pfa_folder, opt_mtsat_paths);
    [ref_image, ref_temp_dir] = decompress_nifti_gz(ref_image);
    if ~isempty(ref_temp_dir)
        cleanup_ref_temp = onCleanup(@() rmdir(ref_temp_dir, 's'));
    end
    fprintf(log_fid, 'Jacobian reference grid (-R / JacDet output): %s\n', ref_image);
    template_to_pfa = resolve_template_to_first_pfa_transforms( ...
        ants_prep_folder, first_pfa_folder, opt_mtsat_paths, generic_files, warp_fwd_files, log_fid);

    for tp_idx = 1:numel(shrinkage_ctx.timepoint_folders)
        tp_name = shrinkage_ctx.timepoint_folders{tp_idx};
        tp_out = fullfile(shrinkage_paths.ants_composite, tp_name);
        if exist(tp_out, 'dir')
            rmdir(tp_out, 's');
        end
        mkdir(tp_out);

        if strcmp(tp_name, first_pfa_folder)
            write_identity_jacobian(ref_image, tp_out, tp_name, log_fid);
            continue;
        end

        threshold_dir = find_timepoint_folder(folder_list, tp_name);
        if isempty(threshold_dir)
            warning('Skipping %s: ThresholdMPM folder not found.', tp_name);
            continue;
        end

        [~, cleaned] = collect_mpm_inputs(threshold_dir);
        opt_mtsat = find_optimized_mtsat_for_timepoint(opt_mtsat_paths, tp_name, cleaned);
        [tp_aff, tp_wrp] = find_timepoint_transforms(opt_mtsat, generic_files, warp_fwd_files);
        if isempty(tp_aff) || isempty(tp_wrp)
            warning('Skipping %s: ANTs transforms not found.', tp_name);
            continue;
        end

        composite_chain = build_shrinkage_transform_chain_to_first_pfa( ...
            template_to_pfa, tp_wrp, tp_aff);
        apply_chain = build_shrinkage_ants_apply_chain(template_to_pfa, tp_wrp, tp_aff);

        log_transform_chain(log_fid, tp_name, first_pfa_folder, composite_chain);

        composite_warp = fullfile(tp_out, ['CompositeWarpToFirstPFA_' tp_name '.nii.gz']);
        log_jac = fullfile(tp_out, ['logJacDet_CompositeToFirstPFA_' tp_name '.nii.gz']);
        linear_jac = fullfile(tp_out, ['JacDet_CompositeToFirstPFA_' tp_name '.nii.gz']);

        compose_and_compute_jacobian( ...
            ref_image, opt_mtsat, composite_chain, apply_chain, ...
            composite_warp, log_jac, linear_jac, log_fid);
    end

    disp(['. ANTs composite Jacobians written to ' shrinkage_paths.ants_composite]);
    disp(['. Transform chains logged to ' shrinkage_paths.transform_log]);
end

function ref_image = resolve_first_pfa_reference_image(ants_prep_folder, folder_list, first_pfa_folder, opt_mtsat_paths)
    opt_mtsat = find_optimized_mtsat_for_timepoint(opt_mtsat_paths, first_pfa_folder, []);
    if ~isempty(opt_mtsat) && exist(opt_mtsat, 'file')
        ref_image = opt_mtsat;
        return;
    end

    threshold_dir = find_timepoint_folder(folder_list, first_pfa_folder);
    if ~isempty(threshold_dir)
        ref_image = find_first_mtsat_in_folder(threshold_dir);
        if ~isempty(ref_image)
            return;
        end
    end

    error('compute_ants_composite_jacobian_to_first_pfa:MissingReferenceImage', ...
        'Could not resolve first-PFA reference MTsat for %s.', first_pfa_folder);
end

function template_to_pfa = resolve_template_to_first_pfa_transforms( ...
        ants_prep_folder, first_pfa_folder, opt_mtsat_paths, generic_files, warp_fwd_files, log_fid)

    pfa_mtsat = find_optimized_mtsat_for_timepoint(opt_mtsat_paths, first_pfa_folder, []);
    [pfa_aff, pfa_wrp] = find_timepoint_transforms(pfa_mtsat, generic_files, warp_fwd_files);

    if isempty(pfa_aff) || isempty(pfa_wrp)
        template_to_pfa = get_compose_inverse_transform_pair(ants_prep_folder, 'anLR_input0000');
        fprintf(log_fid, 'Template->firstPFA: using anLR_input0000 inverse (fallback).\n');
    else
        pfa_inv_wrp = find_inverse_warp_pair(pfa_wrp);
        template_to_pfa = {
            struct('path', pfa_aff, 'inverse', true)
            pfa_inv_wrp};
        fprintf(log_fid, 'Template->firstPFA: inverse of PFA transforms for folder %s.\n', first_pfa_folder);
        fprintf(log_fid, '  (not using insitu_to_template even if present)\n');
    end

    if isempty(template_to_pfa)
        error('compute_ants_composite_jacobian_to_first_pfa:MissingTemplateToPfa', ...
            'Could not resolve template -> first PFA transforms in %s.', ants_prep_folder);
    end
end

function log_transform_chain(log_fid, tp_name, first_pfa_folder, chain)
    fprintf(log_fid, 'Timepoint %s -> first PFA %s:\n', tp_name, first_pfa_folder);
    fprintf(log_fid, '  ComposeMultiTransform order (after -R):\n');
    for k = 1:numel(chain)
        fprintf(log_fid, '  %d: %s\n', k, format_compose_chain_entry(chain{k}));
    end
    fprintf(log_fid, '\n');
    fprintf('  [Shrinkage ANTs] %s transform chain (%d steps) logged.\n', tp_name, numel(chain));
end

function compose_and_compute_jacobian( ...
        ref_image, moving_image, compose_chain, apply_chain, ...
        composite_warp, log_jac, linear_jac, log_fid)
    verify_out = strrep(composite_warp, 'CompositeWarpToFirstPFA_', 'verify_apply_MTsat_');
    apply_cmd = build_ants_apply_cmd(ref_image, 'Linear', apply_chain, moving_image, verify_out);
    fprintf(log_fid, 'antsApplyTransforms (Step 4 -t order, for MTsat warp check only): %s\n', apply_cmd);

    compose_cmd = build_ants_compose_cmd(ref_image, composite_warp, compose_chain);
    fprintf(log_fid, 'ComposeMultiTransform: %s\n', compose_cmd);
    [st_compose, msg_compose] = system(compose_cmd);
    if st_compose ~= 0
        error('compute_ants_composite_jacobian_to_first_pfa:ComposeFailed', ...
            'ComposeMultiTransform failed for %s: %s', composite_warp, msg_compose);
    end

    jac_cmd = sprintf('CreateJacobianDeterminantImage 3 "%s" "%s" 1 1', composite_warp, log_jac);
    fprintf(log_fid, 'CreateJacobianDeterminantImage: %s\n', jac_cmd);
    [st_jac, msg_jac] = system(jac_cmd);
    if st_jac ~= 0
        error('compute_ants_composite_jacobian_to_first_pfa:JacobianFailed', ...
            'CreateJacobianDeterminantImage failed: %s', msg_jac);
    end

    log_vol = read_nifti_volume(log_jac);
    linear_vol = exp(log_vol);
    write_nifti_like_reference(linear_vol, ref_image, linear_jac);
end

function write_identity_jacobian(ref_image, tp_out, tp_name, log_fid)
    fprintf(log_fid, 'Timepoint %s (first PFA): identity Jacobian (rV = 1).\n\n', tp_name);
    ref_vol = read_nifti_volume(ref_image);
    ones_vol = ones(size(ref_vol), 'single');
    out_path = fullfile(tp_out, ['JacDet_CompositeToFirstPFA_' tp_name '.nii.gz']);
    write_nifti_like_reference(ones_vol, ref_image, out_path);
end

function label = format_compose_chain_entry(entry)
    if isstruct(entry)
        if isfield(entry, 'inverse') && entry.inverse
            label = ['-i ' entry.path];
        else
            label = entry.path;
        end
        return;
    end
    label = char(entry);
end

function write_nifti_like_reference(volume, reference_nii, output_path)
    if endsWith(reference_nii, '.gz')
        reference_nii = erase(reference_nii, '.gz');
    end
    ref_info = niftiinfo(reference_nii);
    out_info = ref_info;
    out_info.Datatype = 'single';
    out_info.BitsPerPixel = 32;
    out_info.MultiplicativeScaling = 1;
    out_info.AdditiveOffset = 0;

    [out_folder, out_name, out_ext] = fileparts(output_path);
    if strcmp(out_ext, '.gz')
        [~, out_name, ~] = fileparts(out_name);
        out_ext = '.nii.gz';
    end
    tmp_nii = fullfile(out_folder, [out_name '.nii']);
    niftiwrite(single(volume), tmp_nii, out_info);
    if endsWith(output_path, '.gz')
        gzip(tmp_nii);
        delete(tmp_nii);
    end
end

function ref_image = find_first_mtsat_in_folder(folder)
    patterns = {'cleaned_masked_tr_*MTsat.nii*', 'cleaned_masked_th_*MTsat.nii*', 'cleaned_*MTsat.nii*'};
    ref_image = '';
    for k = 1:numel(patterns)
        files = dir(fullfile(folder, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            ref_image = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
end
