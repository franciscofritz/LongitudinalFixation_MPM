function BrainMask_anLR_lBubbleRemoved = get_BubbleMasks(path_R2sE_maps, path_tmp_results, params)

cache_mat = fullfile(path_tmp_results, [datestr(today, 'yymmdd') '_BrainBubbleMasked_anLR.mat']);
if exist(cache_mat, 'file')
    disp('Bubble masked data exists. Loading BrainMask_anLR_lBubbleRemoved');
    load(cache_mat, 'BrainMask_anLR_lBubbleRemoved');
    return;
end

disp('Bubble masked data does not exists. Creating BrainMask_anLR_lBubbleRemoved');

if ~isfield(params, 'brain_mask_reference_nii') || isempty(params.brain_mask_reference_nii)
    error('get_BubbleMasks:MissingMaskReference', ...
        'params.brain_mask_reference_nii is required (anLR reference MPM path).');
end

BrainMask_anLR_lBubbleRemoved = [];
R2sE_anLR_nii = [];

for indx_folder = 1:numel(path_R2sE_maps)
    tp_name = params.folder_names{indx_folder};
    disp(['Detecting bubbles for measurement ' tp_name ' for nLR space']);

    r2s_map_path = resolve_anlr_r2s_for_bubble_mask(path_R2sE_maps{indx_folder});
    fprintf('  Using R2* map for bubble Otsu: %s\n', r2s_map_path);

    R2sE_anLR_nii = niftiinfo(r2s_map_path);
    R2sE_anLR_Vol = R2sE_anLR_nii.MultiplicativeScaling * ...
        (double(niftiread(R2sE_anLR_nii)) + R2sE_anLR_nii.AdditiveOffset);

    brain_mask_tp = align_brain_mask_to_r2s_volume( ...
        params.Brain_Mask, params.brain_mask_reference_nii, r2s_map_path, path_tmp_results);

    skip_otsu = is_reference_timepoint_for_bubble_mask(params, tp_name);
    if skip_otsu
        fprintf('  Skipping bubble Otsu for reference timepoint %s (no PFA bubbles expected).\n', tp_name);
        local_bubble_mask = brain_mask_tp;
    else
        local_bubble_mask = detect_local_bubble_mask(R2sE_anLR_Vol, brain_mask_tp, tp_name);
    end

    if isempty(BrainMask_anLR_lBubbleRemoved)
        BrainMask_anLR_lBubbleRemoved = zeros([size(R2sE_anLR_Vol), numel(path_R2sE_maps)]);
    end
    BrainMask_anLR_lBubbleRemoved(:,:,:,indx_folder) = local_bubble_mask;
end

R2sE_anLR_nii.PixelDimensions = [R2sE_anLR_nii.PixelDimensions, 1];
R2sE_anLR_nii.ImageSize = [R2sE_anLR_nii.ImageSize, numel(path_R2sE_maps)];
R2sE_anLR_nii.Datatype = 'double';
R2sE_anLR_nii.BitsPerPixel = 64;
niftiwrite(BrainMask_anLR_lBubbleRemoved, ...
    fullfile(path_tmp_results, [datestr(today, 'yymmdd') '_anLR_LocalMaskswoBubbles.nii']), ...
    R2sE_anLR_nii, 'Compressed', true);
save(cache_mat, 'BrainMask_anLR_lBubbleRemoved', '-v7.3');

end

function tf = is_reference_timepoint_for_bubble_mask(params, tp_name)
    tf = isfield(params, 'reference_timepoint_folder') && ...
        ~isempty(params.reference_timepoint_folder) && ...
        strcmp(tp_name, params.reference_timepoint_folder);
end

function local_mask = detect_local_bubble_mask(r2s_vol, brain_mask_tp, tp_name)
    r2s_masked = r2s_vol .* brain_mask_tp;
    r2s_masked(isnan(r2s_masked)) = 0;

    positive_vals = r2s_masked(r2s_masked > 0);
    positive_vals = positive_vals(isfinite(positive_vals));
    if numel(positive_vals) < 10 || numel(unique(positive_vals)) < 3
        warning('get_BubbleMasks:InsufficientDataForOtsu', ...
            'Too few in-brain R2* samples for %s; using brain mask only (no bubble removal).', tp_name);
        local_mask = brain_mask_tp;
        return;
    end

    try
        classifier_limits = multithresh(r2s_masked, 2);
        classified = imquantize(r2s_masked, classifier_limits);
        local_mask = (classified < 3) .* brain_mask_tp;
    catch ME
        warning('get_BubbleMasks:OtsuFailed', ...
            'multithresh failed for %s (%s); using brain mask only.', tp_name, ME.message);
        local_mask = brain_mask_tp;
    end
end

function mask_vol = align_brain_mask_to_r2s_volume(brain_mask, mask_ref_nii, r2s_nii, tmp_dir)
    if isempty(brain_mask)
        error('get_BubbleMasks:EmptyBrainMask', 'Reference brain mask is empty.');
    end

    r2s_size = niftiinfo(r2s_nii).ImageSize(1:3);
    if isequal(size(brain_mask), r2s_size) && nifti_volumes_share_grid(mask_ref_nii, r2s_nii)
        mask_vol = double(brain_mask > 0);
        return;
    end

    if ~exist(tmp_dir, 'dir')
        mkdir(tmp_dir);
    end
    tmp_mask_src = fullfile(tmp_dir, '_bubble_brain_mask_src.nii');
    tmp_mask_out = fullfile(tmp_dir, '_bubble_brain_mask_on_r2s.nii');
    ref_info = niftiinfo(mask_ref_nii);
    ref_info.Datatype = 'double';
    ref_info.BitsPerPixel = 64;
    niftiwrite(double(brain_mask > 0), tmp_mask_src, ref_info);
    ants_reslice_to_reference(tmp_mask_src, r2s_nii, tmp_mask_out, 'NearestNeighbor');
    mask_vol = double(niftiread(tmp_mask_out)) > 0.5;
    if exist(tmp_mask_src, 'file')
        delete(tmp_mask_src);
    end
    if exist(tmp_mask_out, 'file')
        delete(tmp_mask_out);
    end
end

function r2s_path = resolve_anlr_r2s_for_bubble_mask(folder_path)
%RESOLVE_ANLR_R2S_FOR_BUBBLE_MASK R2* contrast for Otsu bubble detection in TissueReg.

    patterns = {
        'anLR*_ReEstimated_R2s_errorESTATICS*.nii'
        'anLR*_ReEstimated_R2s_errorESTATICS*.nii.gz'
        'optAntsLR*_ReEstimated_R2s_errorESTATICS*.nii'
        'optAntsLR*_ReEstimated_R2s_errorESTATICS*.nii.gz'
        'anLR*_ReEstimated_R2s*.nii'
        'anLR*_ReEstimated_R2s*.nii.gz'
        'optAntsLR*_ReEstimated_R2s*.nii'
        'optAntsLR*_ReEstimated_R2s*.nii.gz'
        'anLR_*R2s_OLS*.nii'
        'anLR_*R2s_OLS*.nii.gz'
        'optAntsLR_*R2s_OLS*.nii'
        'optAntsLR_*R2s_OLS*.nii.gz'
        'anLR_*R2s*.nii'
        'anLR_*R2s*.nii.gz'
        'optAntsLR_*R2s*.nii'
        'optAntsLR_*R2s*.nii.gz'};

    for pat_idx = 1:numel(patterns)
        files = dir(fullfile(folder_path, patterns{pat_idx}));
        files = files(~[files.isdir]);
        if isempty(files)
            continue;
        end
        candidate = fullfile(files(1).folder, files(1).name);
        if endsWith(candidate, '.gz')
            gunzip(candidate);
            candidate = erase(candidate, '.gz');
        end
        if exist(candidate, 'file')
            r2s_path = candidate;
            return;
        end
    end

    error('get_BubbleMasks:NoR2sMap', ...
        ['No bubble-detection R2* map in %s. Expected anLR_*R2s_OLS or ', ...
         'anLR_*ReEstimated_R2s_errorESTATICS after Step 4-N.'], folder_path);
end
