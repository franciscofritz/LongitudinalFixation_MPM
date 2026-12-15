function validate_job_asset_paths(paths, varargin)
%VALIDATE_JOB_ASSET_PATHS Fail fast with centralized diagnostics for job asset paths.
%
%   Name-value options:
%     'spm_tpm'         (false) - require paths.spm_tpm file
%     'exvivo'          (false) - require paths.tpm_exvivo_folder directory
%     'canonical_files' ({})    - require each listed canonical NIfTI file
%     'exvivo_files'    ({})    - require each listed ex-vivo TPM NIfTI file

    if nargin < 1 || isempty(paths)
        paths = paths_config();
    end
    opts = parse_validate_options(varargin);

    if opts.spm_tpm && ~exist(paths.spm_tpm, 'file')
        error('job_asset_paths:MissingSpmTpm', ...
            ['SPM tissue prior not found: %s\nResolved from paths.spm_path: %s'], ...
            paths.spm_tpm, paths.spm_path);
    end

    if opts.exvivo && ~exist(paths.tpm_exvivo_folder, 'dir')
        error('job_asset_paths:MissingExVivoTpmFolder', ...
            ['Ex-vivo TPM folder not found: %s\nExpected under paths.code_folder: %s'], ...
            paths.tpm_exvivo_folder, paths.code_folder);
    end

    for i = 1:numel(opts.canonical_files)
        file_path = opts.canonical_files{i};
        if ~exist(file_path, 'file')
            error('job_asset_paths:MissingCanonicalTemplate', ...
                ['SPM canonical template not found: %s\nResolved from paths.spm_canonical: %s'], ...
                file_path, paths.spm_canonical);
        end
    end

    for i = 1:numel(opts.exvivo_files)
        file_path = opts.exvivo_files{i};
        if ~exist(file_path, 'file')
            error('job_asset_paths:MissingExVivoTpm', ...
                ['Ex-vivo TPM not found: %s\nExpected under paths.tpm_exvivo_folder: %s'], ...
                file_path, paths.tpm_exvivo_folder);
        end
    end
end

function opts = parse_validate_options(args)
    opts.spm_tpm = false;
    opts.exvivo = false;
    opts.canonical_files = {};
    opts.exvivo_files = {};
    if isempty(args)
        return;
    end
    for k = 1:2:numel(args)
        name = args{k};
        value = args{k + 1};
        switch lower(name)
            case 'spm_tpm'
                opts.spm_tpm = logical(value);
            case 'exvivo'
                opts.exvivo = logical(value);
            case 'canonical_files'
                opts.canonical_files = cellstr(value(:));
            case 'exvivo_files'
                opts.exvivo_files = cellstr(value(:));
            otherwise
                error('job_asset_paths:UnknownOption', 'Unknown option: %s', name);
        end
    end
end
