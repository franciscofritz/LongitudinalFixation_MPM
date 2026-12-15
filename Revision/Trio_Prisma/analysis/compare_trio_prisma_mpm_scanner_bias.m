function results = compare_trio_prisma_mpm_scanner_bias(cfg)
%COMPARE_TRIO_PRISMA_MPM_SCANNER_BIAS Same-subject Trio vs Prisma MPM comparison.
%
%   Estimates scanner-related bias for qualitative in vivo vs ex vivo comparison.
%   Symmetric affine registration to a pairwise mean MTsat template; tissue masks
%   from SynthSeg on the mean registered MTsat (cGM, dGM, WM).
%
%   results = compare_trio_prisma_mpm_scanner_bias()
%   results = compare_trio_prisma_mpm_scanner_bias(cfg)
%
%   cfg fields (all optional):
%     .trio_dir, .prisma_dir, .out_dir
%     .synthseg_cmd (default 'mri_synthseg'; e.g. 'freesurfer --version=7.4.1 mri_synthseg')
%     .ants_registration_cmd (default 'antsRegistration')
%     .ants_apply_cmd (default 'antsApplyTransforms')
%     .command_runner (default 'auto'; uses unix() on Linux/macOS, system() on Windows)
%     .ants_affine_init (default '0'; ANTs -r init: 0=identity, 1=center-of-mass)
%     .tpm_threshold (default 0.5; binary SynthSeg tissue maps)
%     .max_voxels_per_violin (default 8000)
%     .prisma_date (default '2018-02-26'; filename filter for Prisma maps)
%     .overwrite (default false)
%     .debug_only (default false; checks inputs/tools without running processing)
%     .figure_only (default false; replot supplementary figure from saved MAT)
%
%   Requires ANTs and FreeSurfer mri_synthseg on PATH.
%   Writes stats CSV, voxel MAT, 2x2 violin PNG, and supplementary SVG to cfg.out_dir.

    if nargin < 1 || isempty(cfg)
        cfg = struct();
    end
    cfg = fill_default_cfg(cfg);

    addpath(cfg.code_dir);
    if cfg.figure_only
        results = plot_from_saved_results(cfg);
        return;
    end
    validate_environment(cfg);

    if ~exist(cfg.out_dir, 'dir')
        mkdir(cfg.out_dir);
    end

    contrasts = { ...
        'MTsat',  '*MTsat.nii*'; ...
        'R2star', '*R2s_OLS.nii*'; ...
        'R1',     '*R1.nii*'; ...
        'PD',     '*PD.nii*'};

    scans = repmat(struct('name', '', 'dir', '', 'work', '', 'mtsat', '', 'maps', struct()), 1, 2);
    scan_names = {'Trio', 'Prisma'};
    scan_dirs = {cfg.trio_dir, cfg.prisma_dir};
    for s = 1:2
        scans(s).name = scan_names{s};
        scans(s).dir = scan_dirs{s};
        scans(s).work = fullfile(cfg.out_dir, lower(scan_names{s}));
        if ~exist(scans(s).work, 'dir')
            mkdir(scans(s).work);
        end
        name_filter = '';
        if s == 2 && ~isempty(cfg.prisma_date)
            name_filter = cfg.prisma_date;
        end
        scans(s).mtsat = find_first_nii(scans(s).dir, contrasts{1, 2}, name_filter);
        for c = 1:size(contrasts, 1)
            cname = contrasts{c, 1};
            scans(s).maps.(matlab.lang.makeValidName(cname)) = ...
                find_first_nii(scans(s).dir, contrasts{c, 2}, name_filter);
        end
    end
    if cfg.debug_only
        fprintf('Debug-only validation passed. Inputs and external tools were found.\n');
        results = struct('cfg', cfg, 'scans', scans);
        return;
    end

    fprintf('=== SynthSeg brain masks (native MTsat) ===\n');
    synthseg_opts = struct( ...
        'synthseg_cmd', cfg.synthseg_cmd, ...
        'verbose', true, ...
        'is_exvivo', false, ...
        'ants_apply_cmd', cfg.ants_apply_cmd, ...
        'command_runner', cfg.command_runner);
    resample_opts = struct( ...
        'ants_apply_cmd', cfg.ants_apply_cmd, ...
        'command_runner', cfg.command_runner);
    for s = 1:2
        [scans(s).brain_mask, scans(s).seg] = run_or_reuse_synthseg( ...
            scans(s).mtsat, scans(s).work, synthseg_opts, cfg.overwrite);
        scans(s).masked_mtsat = apply_brain_mask_to_nii( ...
            scans(s).mtsat, scans(s).brain_mask, ...
            fullfile(scans(s).work, 'masked_MTsat.nii'), cfg.overwrite);
        for c = 1:size(contrasts, 1)
            cname = contrasts{c, 1};
            field = matlab.lang.makeValidName(cname);
            scans(s).masked_maps.(field) = apply_brain_mask_to_nii( ...
                scans(s).maps.(field), scans(s).brain_mask, ...
                fullfile(scans(s).work, ['masked_' cname '.nii']), cfg.overwrite);
        end
    end

    fprintf('=== Pairwise mean template (affine Prisma -> Trio init) ===\n');
    init_prefix = fullfile(cfg.out_dir, 'prisma_to_trio_init');
    prisma_in_trio = fullfile(cfg.out_dir, 'prisma_in_trio_init.nii.gz');
    if cfg.overwrite || ~isfile(prisma_in_trio)
        prisma_in_trio = run_ants_affine_registration( ...
            scans(2).mtsat, scans(1).mtsat, init_prefix, prisma_in_trio, cfg, ...
            'MovingMask', scans(2).brain_mask, 'FixedMask', scans(1).brain_mask);
    else
        prisma_in_trio = resolve_nifti_output_path(prisma_in_trio);
    end
    mean_template = compressed_nifti_path(fullfile(cfg.out_dir, 'mean_MTsat_template.nii'));
    if cfg.overwrite || ~isfile(mean_template)
        mean_template = write_mean_nii( ...
            {scans(1).mtsat, prisma_in_trio}, strip_gz_extension(mean_template));
    end
    mean_template = ensure_ants_nii(mean_template);

    fprintf('=== Symmetric affine registration to mean template ===\n');
    for s = 1:2
        prefix = fullfile(cfg.out_dir, [lower(scans(s).name) '_to_mean']);
        warped_mtsat = [prefix '_warped.nii.gz'];
        if cfg.overwrite || ~isfile(warped_mtsat)
            warped_mtsat = run_ants_affine_registration( ...
                scans(s).mtsat, mean_template, prefix, warped_mtsat, cfg, ...
                'MovingMask', scans(s).brain_mask);
        else
            warped_mtsat = resolve_nifti_output_path(warped_mtsat);
        end
        scans(s).aff_prefix = prefix;
        scans(s).mtsat_reg = warped_mtsat;
        for c = 1:size(contrasts, 1)
            cname = contrasts{c, 1};
            field = matlab.lang.makeValidName(cname);
            out_map = fullfile(scans(s).work, [cname '_in_mean_space.nii.gz']);
            if cfg.overwrite || ~isfile(out_map)
                out_map = apply_ants_affine_transform( ...
                    scans(s).masked_maps.(field), mean_template, ...
                    [prefix '0GenericAffine.mat'], out_map, 'Linear', cfg);
            else
                out_map = resolve_nifti_output_path(out_map);
            end
            scans(s).maps_reg.(field) = out_map;
        end
    end

    mean_reg_mtsat = compressed_nifti_path(fullfile(cfg.out_dir, 'mean_registered_MTsat.nii'));
    if cfg.overwrite || ~isfile(mean_reg_mtsat)
        mean_reg_mtsat = write_mean_nii({scans(1).mtsat_reg, scans(2).mtsat_reg}, strip_gz_extension(mean_reg_mtsat));
    end
    mean_reg_mtsat = ensure_ants_nii(mean_reg_mtsat);

    fprintf('=== SynthSeg tissue classes on mean registered MTsat ===\n');
    tc_dir = fullfile(cfg.out_dir, 'tissue_classes');
    seg_dir = fullfile(cfg.out_dir, 'mean_synthseg');
    if ~exist(seg_dir, 'dir')
        mkdir(seg_dir);
    end
    [~, mean_seg] = run_or_reuse_synthseg(mean_reg_mtsat, seg_dir, synthseg_opts, cfg.overwrite);
    write_or_reuse_tissue_classes(mean_seg, tc_dir, 'mean', mean_reg_mtsat, cfg.overwrite, resample_opts);
    tissue_masks = load_tissue_masks(tc_dir, cfg.tpm_threshold);

    fprintf('=== Tissue-wise statistics ===\n');
    tissue_names = {'cGM', 'dGM', 'WM'};
    [stats_table, voxel_data] = compute_tissue_statistics( ...
        scans, contrasts, tissue_masks, tissue_names);
    stats_table = add_symmetric_median_pct_diff(stats_table);

    stats_csv = fullfile(cfg.out_dir, 'trio_prisma_tissue_stats.csv');
    writetable(stats_table, stats_csv);
    save(fullfile(cfg.out_dir, 'trio_prisma_voxel_data.mat'), ...
        'voxel_data', 'stats_table', 'cfg', 'scans', 'tissue_masks', 'contrasts');

    fprintf('=== Violin figure ===\n');
    fig_path = fullfile(cfg.out_dir, 'trio_prisma_violin_2x2.png');
    plot_trio_prisma_violin_grid(voxel_data, contrasts, tissue_names, fig_path, cfg);

    fprintf('=== Supplementary figure (panels A+B) ===\n');
    supp_paths = plot_trio_prisma_supplementary_figure( ...
        scans, contrasts, tissue_masks, tissue_names, voxel_data, stats_table, cfg);

    results = struct();
    results.stats_table = stats_table;
    results.voxel_data = voxel_data;
    results.out_dir = cfg.out_dir;
    results.stats_csv = stats_csv;
    results.figure_png = fig_path;
    results.figure_svg = supp_paths.svg;

    fprintf('Done. Outputs in %s\n', cfg.out_dir);
end

function results = plot_from_saved_results(cfg)
    mat_path = fullfile(cfg.out_dir, 'trio_prisma_voxel_data.mat');
    if ~isfile(mat_path)
        error('figure_only requires %s', mat_path);
    end
    S = load(mat_path);
    S.scans = remap_scan_paths(S.scans, cfg);
    if isfield(S, 'cfg') && isstruct(S.cfg)
        saved_cfg = S.cfg;
        fn = {'max_voxels_per_violin', 'qual_slice_axis', 'qual_slice_index'};
        for k = 1:numel(fn)
            if isfield(saved_cfg, fn{k}) && ~isfield(cfg, fn{k})
                cfg.(fn{k}) = saved_cfg.(fn{k});
            end
        end
    end
    cfg = fill_default_cfg(cfg);
    contrasts = S.contrasts;
    tissue_names = {'cGM', 'dGM', 'WM'};
    stats_table = S.stats_table;
    if ~ismember('MedianPctDiff', stats_table.Properties.VariableNames)
        stats_table = add_symmetric_median_pct_diff(stats_table);
    end
    supp_paths = plot_trio_prisma_supplementary_figure( ...
        S.scans, contrasts, S.tissue_masks, tissue_names, S.voxel_data, stats_table, cfg);
    results = struct('figure_svg', supp_paths.svg, 'stats_table', stats_table);
    fprintf('Replotted supplementary figure: %s\n', supp_paths.svg);
end

function cfg = fill_default_cfg(cfg)
    this_file = mfilename('fullpath');
    analysis_dir = fileparts(this_file);
    revision_dir = fileparts(analysis_dir);
    repo_root = fileparts(fileparts(fileparts(analysis_dir)));

    defaults = struct();
    defaults.code_dir = fullfile(repo_root, 'Code');
    defaults.trio_dir = fullfile(analysis_dir, 'trio');
    defaults.prisma_dir = fullfile(analysis_dir, 'prisma', 'Results');
    defaults.out_dir = fullfile(analysis_dir, 'trio_prisma_comparison');
    defaults.synthseg_cmd = 'mri_synthseg';
    defaults.ants_registration_cmd = 'antsRegistration';
    defaults.ants_apply_cmd = 'antsApplyTransforms';
    defaults.command_runner = 'auto';
    defaults.ants_affine_init = '0';
    defaults.tpm_threshold = 0.5;
    defaults.max_voxels_per_violin = 8000;
    defaults.prisma_date = '2018-02-26';
    defaults.qual_slice_axis = 3;
    defaults.qual_slice_index = [];
    defaults.overwrite = false;
    defaults.debug_only = false;
    defaults.figure_only = false;

    fn = fieldnames(defaults);
    for k = 1:numel(fn)
        if ~isfield(cfg, fn{k}) || isempty(cfg.(fn{k}))
            cfg.(fn{k}) = defaults.(fn{k});
        end
    end
    cfg.revision_dir = revision_dir;
end

function validate_environment(cfg)
    required_dirs = {cfg.code_dir, cfg.trio_dir, cfg.prisma_dir};
    for k = 1:numel(required_dirs)
        if ~exist(required_dirs{k}, 'dir')
            error('Required directory not found: %s', required_dirs{k});
        end
    end

    required_functions = { ...
        'run_synthseg_for_brain_mask', ...
        'synthseg_to_spm_tissue_classes', ...
        'ants_reslice_to_reference', ...
        'decompress_nifti_gz', ...
        'resolve_nifti_output_path'};
    for k = 1:numel(required_functions)
        if exist(required_functions{k}, 'file') ~= 2
            error('Required MATLAB helper not found on path: %s', required_functions{k});
        end
    end

    required_commands = {cfg.ants_registration_cmd, cfg.ants_apply_cmd};
    for k = 1:numel(required_commands)
        assert_command_available(required_commands{k}, cfg, '-h');
    end

    assert_command_available(cfg.synthseg_cmd, cfg, '--help');
end

function assert_command_available(cmd, cfg, help_flag)
    base_cmd = command_executable_name(cmd);

    if use_unix_runner(cfg)
        path_probe = sprintf('command -v %s >/dev/null 2>&1', base_cmd);
    else
        path_probe = sprintf('where %s >nul 2>&1', base_cmd);
    end
    [status, ~] = run_external_command(path_probe, cfg);
    if status ~= 0
        error('Required command is not on PATH: %s (from %s)', base_cmd, cmd);
    end

    if nargin >= 3 && ~isempty(help_flag)
        [status, cmdout] = run_external_command(sprintf('%s %s', cmd, help_flag), cfg);
        if status ~= 0 && strcmp(help_flag, '--help')
            [status, cmdout] = run_external_command(sprintf('%s -h', cmd), cfg);
        end
        if status ~= 0
            error('Required command is not runnable from MATLAB: %s %s\n%s', ...
                cmd, help_flag, strtrim(cmdout));
        end
    end
end

function base_cmd = command_executable_name(cmd)
    cmd = strtrim(cmd);
    if isempty(cmd)
        error('Command string is empty.');
    end
    parts = strsplit(cmd);
    base_cmd = parts{1};
end

function tf = use_unix_runner(cfg)
    runner = lower(cfg.command_runner);
    if strcmp(runner, 'auto')
        tf = isunix;
    else
        tf = strcmp(runner, 'unix');
    end
end

function [status, cmdout] = run_external_command(cmd, cfg)
    runner = lower(cfg.command_runner);
    if strcmp(runner, 'auto')
        if isunix
            runner = 'unix';
        else
            runner = 'system';
        end
    end

    switch runner
        case 'unix'
            if ~isunix
                error('cfg.command_runner is set to unix, but MATLAB is not running on Unix/Linux/macOS.');
            end
            [status, cmdout] = unix(cmd);
        case 'system'
            [status, cmdout] = system(cmd);
        otherwise
            error('Unknown cfg.command_runner: %s. Use auto, unix, or system.', cfg.command_runner);
    end
end

function scans = remap_scan_paths(scans, cfg)
    scan_dirs = {cfg.trio_dir, cfg.prisma_dir};
    contrasts = { ...
        'MTsat',  '*MTsat.nii*'; ...
        'R2star', '*R2s_OLS.nii*'; ...
        'R1',     '*R1.nii*'; ...
        'PD',     '*PD.nii*'};
    reg_suffix = { ...
        'MTsat',  'MTsat_in_mean_space.nii*'; ...
        'R2star', 'R2star_in_mean_space.nii*'; ...
        'R1',     'R1_in_mean_space.nii*'; ...
        'PD',     'PD_in_mean_space.nii*'};
    for s = 1:numel(scans)
        scans(s).work = fullfile(cfg.out_dir, lower(scans(s).name));
        name_filter = '';
        if s == 2 && ~isempty(cfg.prisma_date)
            name_filter = cfg.prisma_date;
        end
        if ~isfield(scans(s), 'maps_reg') || isempty(fieldnames(scans(s).maps_reg))
            scans(s).maps_reg = struct();
        end
        for c = 1:size(reg_suffix, 1)
            field = matlab.lang.makeValidName(reg_suffix{c, 1});
            local_map = find_first_nii(scans(s).work, reg_suffix{c, 2});
            scans(s).maps_reg.(field) = local_map;
        end
        if ~isfield(scans(s), 'mtsat') || ~isfile(scans(s).mtsat)
            scans(s).mtsat = find_first_nii(scan_dirs{s}, contrasts{1, 2}, name_filter);
        end
    end
end

function fpath = find_first_nii(folder, pattern, name_contains)
    listing = dir(fullfile(folder, pattern));
    listing = listing(~[listing.isdir]);
    if nargin >= 3 && ~isempty(name_contains)
        keep = contains({listing.name}, name_contains);
        listing = listing(keep);
    end
    if isempty(listing)
        if nargin >= 3 && ~isempty(name_contains)
            error('No file matching "%s" containing "%s" in %s', pattern, name_contains, folder);
        end
        error('No file matching "%s" in %s', pattern, folder);
    end
    [~, ord] = sort({listing.name});
    listing = listing(ord);
    fpath = fullfile(listing(1).folder, listing(1).name);
end

function [mask_file, seg_file] = run_or_reuse_synthseg(mtsat_file, output_folder, options, overwrite)
    mask_file = fullfile(output_folder, 'brainMask_synthseg.nii.gz');
    seg_file = fullfile(output_folder, 'synthseg_seg.nii.gz');
    if ~overwrite && isfile(mask_file) && isfile(seg_file)
        return;
    end

    delete_if_exists(fullfile(output_folder, 'brainMask_synthseg.nii'));
    delete_if_exists(mask_file);
    delete_if_exists(fullfile(output_folder, 'synthseg_seg.nii'));
    delete_if_exists(seg_file);
    [mask_file, seg_file] = run_synthseg_for_brain_mask(mtsat_file, output_folder, '', options);
end

function write_or_reuse_tissue_classes(seg_file, output_folder, basename_prefix, reference_image, overwrite, resample_opts)
    expected = { ...
        fullfile(output_folder, ['c1_' basename_prefix '.nii']), ...
        fullfile(output_folder, ['c2_' basename_prefix '.nii']), ...
        fullfile(output_folder, ['c3_' basename_prefix '.nii'])};
    if ~overwrite && all(cellfun(@isfile, expected))
        return;
    end

    if ~exist(output_folder, 'dir')
        mkdir(output_folder);
    end
    listing = dir(fullfile(output_folder, ['c*_' basename_prefix '.nii*']));
    for k = 1:numel(listing)
        delete(fullfile(listing(k).folder, listing(k).name));
    end
    if nargin < 6 || isempty(resample_opts)
        resample_opts = struct();
    end
    synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix, reference_image, resample_opts);
end

function out_nii = apply_brain_mask_to_nii(in_nii, mask_nii, out_nii, overwrite)
    out_nii = compressed_nifti_path(out_nii);
    if ~overwrite && isfile(out_nii)
        return;
    end
    vol = read_nii_scaled(in_nii);
    mask = read_nii_scaled(mask_nii) > 0;
    if ~isequal(size(vol), size(mask))
        error('Mask size mismatch for %s', in_nii);
    end
    vol(~mask) = 0;
    info = niftiinfo(in_nii);
    out_nii = write_compressed_nifti(single(vol), strip_gz_extension(out_nii), info);
end

function out_nii = write_compressed_nifti(data, out_nii, info)
    out_nii = strip_gz_extension(out_nii);
    delete_if_exists(out_nii);
    delete_if_exists(compressed_nifti_path(out_nii));
    info.Datatype = 'single';
    info.BitsPerPixel = 32;
    if isfield(info, 'AdditiveOffset')
        info = rmfield(info, 'AdditiveOffset');
    end
    if isfield(info, 'MultiplicativeScaling')
        info = rmfield(info, 'MultiplicativeScaling');
    end
    info = set_nifti_ants_header(info, data);
    niftiwrite(single(data), out_nii, info, 'Compressed', true);
    out_nii = compressed_nifti_path(out_nii);
end

function info = set_nifti_ants_header(info, data)
    finite = data(isfinite(data));
    if isempty(finite)
        cal_min = single(0);
        cal_max = single(0);
    else
        cal_min = single(min(finite(:)));
        cal_max = single(max(finite(:)));
    end
    if isfield(info, 'Raw')
        info.Raw.scl_slope = single(1);
        info.Raw.scl_inter = single(0);
        info.Raw.cal_min = cal_min;
        info.Raw.cal_max = cal_max;
    elseif isfield(info, 'raw')
        info.raw.scl_slope = single(1);
        info.raw.scl_inter = single(0);
        info.raw.cal_min = cal_min;
        info.raw.cal_max = cal_max;
    end
end

function delete_if_exists(fpath)
    if exist(fpath, 'file')
        delete(fpath);
    end
end

function fpath = compressed_nifti_path(fpath)
    if endsWith(fpath, '.nii') && ~endsWith(fpath, '.nii.gz')
        fpath = [fpath '.gz'];
    end
end

function fpath = strip_gz_extension(fpath)
    if endsWith(fpath, '.nii.gz')
        fpath = fpath(1:end - 3);
    end
end

function out_nii = ensure_ants_nii(in_nii, is_mask)
    if nargin < 2
        is_mask = false;
    end
    out_nii = in_nii;
    vol = read_nii_volume(in_nii);
    if is_mask
        vol = vol > 0;
    end
    if nnz(isfinite(vol) & vol ~= 0) == 0
        error('Image has no non-zero finite voxels (ANTs cannot register): %s', in_nii);
    end
    info = niftiinfo(in_nii);
    if nifti_needs_ants_header_fix(info)
        out_path = fullfile(fileparts(in_nii), [ants_repaired_basename(in_nii) '.nii']);
        out_nii = write_compressed_nifti(single(vol), out_path, info);
        if ~isfile(out_nii)
            error('Failed to write ANTs-compatible NIfTI: %s', out_path);
        end
        repaired_vol = read_nii_volume(out_nii);
        if nnz(isfinite(repaired_vol) & repaired_vol ~= 0) == 0
            error('Repaired NIfTI is empty: %s', out_nii);
        end
    end
end

function tf = nifti_needs_ants_header_fix(info)
    tf = false;
    if isfield(info, 'Raw') && isfield(info.Raw, 'scl_slope')
        tf = info.Raw.scl_slope == 0;
    elseif isfield(info, 'raw') && isfield(info.raw, 'scl_slope')
        tf = info.raw.scl_slope == 0;
    end
end

function name = basename_nii(fpath)
    [~, name, ext] = fileparts(fpath);
    if strcmpi(ext, '.gz')
        [~, name] = fileparts(name);
    end
end

function name = ants_repaired_basename(fpath)
    name = basename_nii(fpath);
    if ~startsWith(name, 'ants_')
        name = ['ants_' name];
    end
end

function warped_out = run_ants_affine_registration(moving, fixed, out_prefix, warped_out, cfg, varargin)
    p = inputParser;
    addParameter(p, 'MovingMask', '', @(x) ischar(x) || isstring(x));
    addParameter(p, 'FixedMask', '', @(x) ischar(x) || isstring(x));
    parse(p, varargin{:});
    moving_mask = char(p.Results.MovingMask);
    fixed_mask = char(p.Results.FixedMask);

    moving = ensure_ants_nii(moving);
    fixed = ensure_ants_nii(fixed);
    if ~isempty(moving_mask)
        moving_mask = ensure_ants_nii(moving_mask, true);
    end
    if ~isempty(fixed_mask)
        fixed_mask = ensure_ants_nii(fixed_mask, true);
    end

    attempts = { ...
        struct('init', cfg.ants_affine_init, 'metric', 'MI', 'use_masks', true), ...
        struct('init', cfg.ants_affine_init, 'metric', 'MI', 'use_masks', false), ...
        struct('init', '0', 'metric', 'MeanSquares', 'use_masks', true)};
    if ~strcmp(cfg.ants_affine_init, '1')
        attempts{end + 1} = struct('init', '1', 'metric', 'MI', 'use_masks', true); %#ok<AGROW>
    end

    last_msg = '';
    st = 1;
    for k = 1:numel(attempts)
        attempt = attempts{k};
        clear_ants_registration_outputs(out_prefix);
        if ~attempt.use_masks
            use_moving_mask = '';
            use_fixed_mask = '';
        else
            use_moving_mask = moving_mask;
            use_fixed_mask = fixed_mask;
        end
        mask_suffix = build_ants_mask_arg(use_fixed_mask, use_moving_mask);
        metric_str = ants_metric_string(attempt.metric, fixed, moving);
        cmd = sprintf([cfg.ants_registration_cmd ' -d 3 -o "[%s,1]" ' ...
            '-r "[%s,%s,%s]" -t "Affine[1]" ' ...
            '-m "%s" ' ...
            '-c "[1000x500x250x100,1e-6,10]" -s "4x2x1x0" -f "8x4x2x1" -z 1%s'], ...
            out_prefix, fixed, moving, attempt.init, metric_str, mask_suffix);
        if k > 1
            mask_label = ', masked';
            if isempty(mask_suffix)
                mask_label = ', unmasked';
            end
            fprintf('  Retrying antsRegistration (%s init, %s%s)...\n', ...
                attempt.init, attempt.metric, mask_label);
        end
        [st, msg] = run_external_command(cmd, cfg);
        if st == 0
            break;
        end
        last_msg = strtrim(msg);
    end
    if st ~= 0
        error('antsRegistration failed (status %d): %s', st, last_msg);
    end
    aff = [out_prefix '0GenericAffine.mat'];
    if ~isfile(aff)
        error('Expected affine transform not found: %s', aff);
    end
    warped_out = apply_ants_affine_transform(moving, fixed, aff, warped_out, 'Linear', cfg);
    vol = read_nii_volume(warped_out);
    if nnz(isfinite(vol) & vol ~= 0) == 0
        error('antsRegistration produced an empty warped image: %s', warped_out);
    end
end

function clear_ants_registration_outputs(out_prefix)
    delete_if_exists([out_prefix '0GenericAffine.mat']);
    delete_if_exists([out_prefix '1Warp.nii.gz']);
    delete_if_exists([out_prefix '1InverseWarp.nii.gz']);
    delete_if_exists([out_prefix 'Warped.nii.gz']);
end

function metric_str = ants_metric_string(metric, fixed, moving)
    switch metric
        case 'MI'
            metric_str = sprintf('MI[%s,%s,32,Regular,0.25]', fixed, moving);
        case 'MeanSquares'
            metric_str = sprintf('MeanSquares[%s,%s,1]', fixed, moving);
        otherwise
            error('Unknown ANTs metric: %s', metric);
    end
end

function suffix = build_ants_mask_arg(fixed_mask, moving_mask)
    if isempty(fixed_mask) && isempty(moving_mask)
        suffix = '';
        return;
    end
    if isempty(fixed_mask)
        fixed_token = 'NULL';
    else
        fixed_token = fixed_mask;
    end
    if isempty(moving_mask)
        moving_token = 'NULL';
    else
        moving_token = moving_mask;
    end
    suffix = sprintf(' -x "[%s,%s"]', fixed_token, moving_token);
end

function out_nii = apply_ants_affine_transform(in_nii, ref_nii, aff_mat, out_nii, interp, cfg)
    in_nii = ensure_ants_nii(in_nii);
    ref_nii = ensure_ants_nii(ref_nii);
    cmd = sprintf('%s -d 3 -r "%s" -i "%s" -o "%s" -t "%s" -n %s', ...
        cfg.ants_apply_cmd, ref_nii, in_nii, out_nii, aff_mat, interp);
    [st, msg] = run_external_command(cmd, cfg);
    if st ~= 0
        error('antsApplyTransforms failed (status %d): %s', st, strtrim(msg));
    end
    resolved = resolve_nifti_output_path(out_nii);
    if isempty(resolved)
        error('antsApplyTransforms did not create output: %s', out_nii);
    end
    out_nii = resolved;
    vol = read_nii_volume(out_nii);
    if nnz(isfinite(vol) & vol ~= 0) == 0
        error('antsApplyTransforms produced an empty image: %s', out_nii);
    end
end

function out_nii = write_mean_nii(inputs, out_nii)
    acc = [];
    info = [];
    for k = 1:numel(inputs)
        v = read_nii_volume(inputs{k});
        if isempty(acc)
            acc = v;
            info = niftiinfo(inputs{k});
        else
            if ~isequal(size(acc), size(v))
                error('Cannot average images with different sizes: %s', inputs{k});
            end
            acc = acc + v;
        end
    end
    mean_vol = single(acc / numel(inputs));
    if nnz(isfinite(mean_vol) & mean_vol ~= 0) == 0
        error('Mean image is empty after averaging: %s', out_nii);
    end
    out_nii = write_compressed_nifti(mean_vol, out_nii, info);
end

function tissue_masks = load_tissue_masks(tc_dir, threshold)
    tissue_masks = struct();
    map_fields = {'cGM', 'WM', 'dGM'};
    prefixes = {'c1', 'c2', 'c3'};
    for k = 1:numel(map_fields)
        listing = dir(fullfile(tc_dir, [prefixes{k} '*.nii*']));
        if isempty(listing)
            error('Missing %s tissue map in %s', map_fields{k}, tc_dir);
        end
        vol = read_nii_scaled(fullfile(listing(1).folder, listing(1).name));
        tissue_masks.(map_fields{k}) = vol >= threshold;
    end
end

function [stats_table, voxel_data] = compute_tissue_statistics( ...
        scans, contrasts, tissue_masks, tissue_names)

  rows = {};
  voxel_data = struct();

  for c = 1:size(contrasts, 1)
      cname = contrasts{c, 1};
      field = matlab.lang.makeValidName(cname);
      for s = 1:numel(scans)
          vol = read_nii_scaled(scans(s).maps_reg.(field));
          for t = 1:numel(tissue_names)
              tname = tissue_names{t};
              mask = tissue_masks.(tname);
              vals = vol(mask);
              vals = vals(isfinite(vals) & vals > 0);
              key = sprintf('%s_%s_%s', scans(s).name, cname, tname);
              voxel_data.(matlab.lang.makeValidName(key)) = vals;
              [median_value, std_value, p25_value, p75_value] = summarize_values(vals);
              rows(end + 1, :) = {scans(s).name, cname, tname, ...
                  median_value, std_value, p25_value, p75_value, numel(vals)}; %#ok<AGROW>
          end
      end
  end

    stats_table = cell2table(rows, 'VariableNames', ...
      {'Scanner', 'Contrast', 'Tissue', 'Median', 'Std', 'P25', 'P75', 'N_voxels'});
end

function stats_table = add_symmetric_median_pct_diff(stats_table)
    contrasts = unique(stats_table.Contrast, 'stable');
    tissues = unique(stats_table.Tissue, 'stable');
    summary_rows = {};
    for c = 1:numel(contrasts)
        for t = 1:numel(tissues)
            mask = strcmp(stats_table.Contrast, contrasts{c}) & ...
                strcmp(stats_table.Tissue, tissues{t});
            trio_med = stats_table.Median(strcmp(stats_table.Scanner, 'Trio') & mask);
            prisma_med = stats_table.Median(strcmp(stats_table.Scanner, 'Prisma') & mask);
            pct_val = NaN;
            if numel(trio_med) == 1 && numel(prisma_med) == 1 && ...
                    isfinite(trio_med) && isfinite(prisma_med)
                denom = mean([trio_med, prisma_med]);
                if denom ~= 0
                    pct_val = 100 * (prisma_med - trio_med) / denom;
                end
            end
            summary_rows(end + 1, :) = {contrasts{c}, tissues{t}, pct_val}; %#ok<AGROW>
        end
    end
    summary = cell2table(summary_rows, ...
        'VariableNames', {'Contrast', 'Tissue', 'MedianPctDiff'});
    stats_table = outerjoin(stats_table, summary, ...
        'Keys', {'Contrast', 'Tissue'}, 'MergeKeys', true);
end

function paths = plot_trio_prisma_supplementary_figure( ...
        scans, contrasts, tissue_masks, tissue_names, voxel_data, stats_table, cfg)
    trio_color = [0.20 0.45 0.75];
    prisma_color = [0.85 0.33 0.10];
    violin_width = 0.18;
    tissue_offsets = [-0.12, 0.12];

    fig = figure('Color', 'w', 'Position', [50 50 1500 900], 'Visible', 'off');
    outer = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    qual_grid = tiledlayout(outer, size(contrasts, 1), 3, 'TileSpacing', 'none', 'Padding', 'compact');
    qual_grid.Layout.Tile = 1;
    plot_qualitative_maps(qual_grid, scans, contrasts, tissue_masks, cfg);
    title(qual_grid, 'A  Registered MPM maps (mean-template space)', ...
        'FontWeight', 'normal', 'HorizontalAlignment', 'left');

    violin_grid = tiledlayout(outer, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    violin_grid.Layout.Tile = 2;
    plot_violin_panel_with_annotations(violin_grid, voxel_data, stats_table, ...
        contrasts, tissue_names, cfg, trio_color, prisma_color, violin_width, tissue_offsets);
    title(violin_grid, 'B  Tissue-wise distributions and symmetric median difference', ...
        'FontWeight', 'normal', 'HorizontalAlignment', 'left');

    sgtitle(fig, 'Same-subject Siemens Trio vs Prisma MPM scanner-platform check');

    paths = struct();
    paths.svg = fullfile(cfg.out_dir, 'trio_prisma_supplementary_S4.svg');
    paths.png = fullfile(cfg.out_dir, 'trio_prisma_supplementary_S4.png');
    exportgraphics(fig, paths.svg, 'ContentType', 'vector');
    exportgraphics(fig, paths.png, 'Resolution', 300);
    close(fig);
end

function plot_qualitative_maps(grid, scans, contrasts, tissue_masks, cfg)
    n_contrasts = size(contrasts, 1);
    brain_mask = tissue_masks.cGM | tissue_masks.dGM | tissue_masks.WM;
    slice_idx = cfg.qual_slice_index;
    if isempty(slice_idx)
        slice_idx = pick_brain_slice(brain_mask, cfg.qual_slice_axis);
    end

    col_titles = {'Trio', 'Prisma', 'Prisma - Trio'};
    for c = 1:n_contrasts
        field = matlab.lang.makeValidName(contrasts{c, 1});
        trio_vol = read_nii_scaled(scans(1).maps_reg.(field));
        prisma_vol = read_nii_scaled(scans(2).maps_reg.(field));
        diff_vol = prisma_vol - trio_vol;
        trio_slice = extract_slice(trio_vol, cfg.qual_slice_axis, slice_idx);
        prisma_slice = extract_slice(prisma_vol, cfg.qual_slice_axis, slice_idx);
        diff_slice = extract_slice(diff_vol, cfg.qual_slice_axis, slice_idx);
        mask_slice = extract_slice(brain_mask, cfg.qual_slice_axis, slice_idx);
        trio_slice(~mask_slice) = nan;
        prisma_slice(~mask_slice) = nan;
        diff_slice(~mask_slice) = nan;
        pair_vals = [trio_slice(isfinite(trio_slice)); prisma_slice(isfinite(prisma_slice))];
        if isempty(pair_vals)
            clim = [0 1];
        else
            lo = prctile(pair_vals, 2);
            hi = prctile(pair_vals, 98);
            if lo == hi
                hi = lo + eps;
            end
            clim = [lo hi];
        end

        for k = 1:3
            ax = nexttile(grid, (c - 1) * 3 + k);
            if k == 3
                dmax = max(abs(diff_slice(:)), [], 'omitnan');
                if isempty(dmax) || dmax == 0
                    dmax = 1;
                end
                imagesc(ax, diff_slice, [-dmax dmax]);
                colormap(ax, bluewhitered());
            else
                if k == 1
                    img = trio_slice;
                else
                    img = prisma_slice;
                end
                imagesc(ax, img, clim);
                colormap(ax, gray);
            end
            axis(ax, 'image', 'off');
            if c == 1
                title(ax, col_titles{k}, 'FontSize', 10, 'FontWeight', 'normal');
            end
            if k == 1
                ylabel(ax, contrasts{c, 1}, 'FontSize', 10, 'FontWeight', 'normal');
            end
        end
    end
end

function plot_violin_panel_with_annotations(grid, voxel_data, stats_table, ...
        contrasts, tissue_names, cfg, trio_color, prisma_color, violin_width, tissue_offsets)
    for c = 1:size(contrasts, 1)
        cname = contrasts{c, 1};
        sub_ax = nexttile(grid);
        hold(sub_ax, 'on');
        legend_handles = gobjects(1, 2);
        x_ticks = 1:numel(tissue_names);
        for ti = 1:numel(tissue_names)
            tname = tissue_names{ti};
            for s = 1:2
                scan_name = {'Trio', 'Prisma'};
                key = matlab.lang.makeValidName(sprintf('%s_%s_%s', scan_name{s}, cname, tname));
                vals = voxel_data.(key);
                if numel(vals) > cfg.max_voxels_per_violin
                    vals = vals(randperm(numel(vals), cfg.max_voxels_per_violin));
                end
                x_center = x_ticks(ti) + tissue_offsets(s);
                col = trio_color;
                if s == 2
                    col = prisma_color;
                end
                h = plot_violin_at(sub_ax, vals, x_center, col, violin_width);
                if ti == 1
                    legend_handles(s) = h;
                end
            end
            pct_mask = strcmp(stats_table.Contrast, cname) & strcmp(stats_table.Tissue, tname);
            if any(pct_mask)
                pct_val = stats_table.MedianPctDiff(find(pct_mask, 1));
                if isfinite(pct_val)
                    yl = ylim(sub_ax);
                    text(sub_ax, x_ticks(ti), yl(2) - 0.03 * range(yl), ...
                        sprintf('\\Delta_{med}=%+.1f%%', pct_val), ...
                        'HorizontalAlignment', 'center', 'FontSize', 8, 'Color', [0.2 0.2 0.2]);
                end
            end
        end
        xlim(sub_ax, [0.4, numel(tissue_names) + 0.6]);
        set(sub_ax, 'XTick', x_ticks, 'XTickLabel', tissue_names);
        title(sub_ax, cname, 'FontWeight', 'normal');
        grid(sub_ax, 'on');
        if c == 1
            legend(sub_ax, legend_handles, {'Trio', 'Prisma'}, 'Location', 'northwest');
        end
        if mod(c, 2) == 1
            ylabel(sub_ax, 'Map value');
        end
    end
end

function slice_idx = pick_brain_slice(mask, axis_dim)
    switch axis_dim
        case 1
            counts = squeeze(sum(sum(mask, 2), 3));
        case 2
            counts = squeeze(sum(sum(mask, 1), 3));
        otherwise
            counts = squeeze(sum(sum(mask, 1), 2));
    end
    [~, slice_idx] = max(counts);
end

function slice = extract_slice(vol, axis_dim, slice_idx)
    switch axis_dim
        case 1
            slice = squeeze(vol(slice_idx, :, :))';
        case 2
            slice = squeeze(vol(:, slice_idx, :))';
        otherwise
            slice = squeeze(vol(:, :, slice_idx))';
    end
end

function cmap = bluewhitered()
    n = 256;
    half = floor(n / 2);
    r = [linspace(0, 1, half), ones(1, n - half)];
    g = [linspace(0, 1, half), linspace(1, 0, n - half)];
    b = [ones(1, half), linspace(1, 0, n - half)];
    cmap = [r(:), g(:), b(:)];
end

function plot_trio_prisma_violin_grid(voxel_data, contrasts, tissue_names, out_png, cfg)
    trio_color = [0.20 0.45 0.75];
    prisma_color = [0.85 0.33 0.10];
    violin_width = 0.18;
    tissue_offsets = [-0.12, 0.12];

    fig = figure('Color', 'w', 'Position', [100 100 1200 900], 'Visible', 'off');
    t = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    for c = 1:size(contrasts, 1)
        cname = contrasts{c, 1};
        ax = nexttile(t);
        hold(ax, 'on');
        legend_handles = gobjects(1, 2);
        x_ticks = 1:numel(tissue_names);

        for ti = 1:numel(tissue_names)
            tname = tissue_names{ti};
            for s = 1:2
                scan_name = {'Trio', 'Prisma'};
                key = matlab.lang.makeValidName(sprintf('%s_%s_%s', scan_name{s}, cname, tname));
                vals = voxel_data.(key);
                if numel(vals) > cfg.max_voxels_per_violin
                    vals = vals(randperm(numel(vals), cfg.max_voxels_per_violin));
                end
                x_center = x_ticks(ti) + tissue_offsets(s);
                col = trio_color;
                if s == 2
                    col = prisma_color;
                end
                h = plot_violin_at(ax, vals, x_center, col, violin_width);
                if ti == 1
                    legend_handles(s) = h;
                end
            end
        end

        xlim(ax, [0.4, numel(tissue_names) + 0.6]);
        set(ax, 'XTick', x_ticks, 'XTickLabel', tissue_names);
        title(ax, cname, 'FontWeight', 'normal');
        grid(ax, 'on');
        if c == 1
            legend(ax, legend_handles, {'Trio', 'Prisma'}, 'Location', 'best');
        end
        if mod(c, 2) == 1
            ylabel(ax, 'Map value');
        end
    end

    sgtitle(fig, 'Same-subject Trio vs Prisma MPM (mean-template space)');
    exportgraphics(fig, out_png, 'Resolution', 200);
    close(fig);
end

function h = plot_violin_at(ax, vals, x_center, color, violin_width)
    vals = vals(isfinite(vals));
    if isempty(vals)
        h = plot(ax, nan, nan, 's', 'Color', color, 'MarkerFaceColor', color);
        return;
    end
    if isscalar(vals) || isscalar(unique(vals))
        h = plot(ax, x_center, vals(1), 'o', 'Color', color, ...
            'MarkerFaceColor', color, 'MarkerSize', 5);
        return;
    end
    [density, y_values] = ksdensity(vals);
    density = density ./ max(density) .* violin_width;
    patch(ax, [x_center - density, fliplr(x_center + density)], ...
        [y_values, fliplr(y_values)], color, ...
        'EdgeColor', 'none', 'FaceAlpha', 0.45);
    plot(ax, [x_center x_center], prctile(vals, [25 75]), 'k-', 'LineWidth', 1.5);
    plot(ax, x_center, median(vals), 'ko', 'MarkerFaceColor', 'w', 'MarkerSize', 4);
    h = plot(ax, nan, nan, 's', 'Color', color, 'MarkerFaceColor', color);
end

function [median_value, std_value, p25_value, p75_value] = summarize_values(vals)
    if isempty(vals)
        median_value = NaN;
        std_value = NaN;
        p25_value = NaN;
        p75_value = NaN;
        return;
    end
    median_value = median(vals);
    std_value = std(vals, 0);
    pct = prctile(vals, [25 75]);
    p25_value = pct(1);
    p75_value = pct(2);
end

function vol = read_nii_scaled(fpath)
    vol = read_nii_volume(fpath);
end

function vol = read_nii_volume(fpath)
    info = niftiinfo(fpath);
    raw = double(niftiread(info));
    off = 0;
    scl = 1;
    if isfield(info, 'AdditiveOffset')
        off = info.AdditiveOffset;
    end
    if isfield(info, 'MultiplicativeScaling') && info.MultiplicativeScaling ~= 0
        scl = info.MultiplicativeScaling;
    end
    vol = scl * (raw + off);
end
