function output_paths = repair_nifti_sform_paths(input_paths, list_path)
%REPAIR_NIFTI_SFORM_PATHS Orthonormalize non-orthonormal NIfTI sform headers.
% Prefers repair_orthonomal_sform.sh (python3 + nibabel) when available;
% otherwise uses fix_nifti_orthonormal (MATLAB/SPM fallback).
%
%   OUTPUT_PATHS = repair_nifti_sform_paths(INPUT_PATHS)
%   OUTPUT_PATHS = repair_nifti_sform_paths(INPUT_PATHS, LIST_PATH)
%     LIST_PATH is updated in place (with timestamped backup) when provided.

    if nargin < 2
        list_path = '';
    end
    if ischar(input_paths)
        input_paths = {input_paths};
    end

    owns_temp_list = false;
    if isempty(list_path)
        list_path = fullfile(fileparts(input_paths{1}), ...
            ['tmp_header_repair_' datestr(now, 'yyyymmdd_HHMMSSFFF') '.txt']);
        write_path_list(list_path, input_paths);
        owns_temp_list = true;
    elseif ~exist(list_path, 'file')
        write_path_list(list_path, input_paths);
    end

    if python_header_repair_available()
        disp('repair_nifti_sform_paths: using repair_orthonomal_sform.sh (python3 + nibabel).');
        run_shell_header_repair(list_path);
    else
        disp(['repair_nifti_sform_paths: python3+nibabel unavailable; ' ...
            'using MATLAB fallback (install: pip install numpy nibabel).']);
        output_paths = repair_paths_via_matlab(input_paths);
        rewrite_path_list(list_path, output_paths);
    end

    output_paths = read_path_list(list_path, numel(input_paths));

    if owns_temp_list
        cleanup_temp_list(list_path);
    end
end

function output_paths = repair_paths_via_matlab(input_paths)
    output_paths = cell(size(input_paths));
    for k = 1:numel(input_paths)
        output_paths{k} = repair_single_path_matlab(input_paths{k});
    end
end

function out_path = repair_single_path_matlab(in_path)
    out_path = in_path;
    if isempty(in_path) || startsWith(strtrim(in_path), '#')
        return;
    end
    if contains(in_path, '_headerRepaired')
        return;
    end
    if ~exist(in_path, 'file')
        warning('repair_nifti_sform_paths:MissingFile', ...
            'File not found, keeping unchanged: %s', in_path);
        return;
    end
    if check_nifti_orthonormal(in_path)
        return;
    end

    repaired_path = header_repaired_output_path(in_path);
    if exist(repaired_path, 'file') && check_nifti_orthonormal(repaired_path)
        out_path = repaired_path;
        return;
    end

    disp(['repair_nifti_sform_paths: repairing ' in_path]);
    [err_before, ~] = nifti_sform_direction_error(in_path);
    [fixed_path, was_fixed] = fix_nifti_orthonormal(in_path, repaired_path);
    [err_after, is_ortho] = nifti_sform_direction_error(fixed_path);

    if ~exist(fixed_path, 'file') || ~was_fixed || ~is_ortho
        error('repair_nifti_sform_paths:RepairFailed', ...
            ['Header repair failed for %s (output %s). ' ...
            'Direction-cosine error before=%.3e after=%.3e.'], ...
            in_path, repaired_path, err_before, err_after);
    end
    out_path = fixed_path;
end

function tf = python_header_repair_available()
    persistent cached_available;
    if ~isempty(cached_available)
        tf = cached_available;
        return;
    end

    repair_script = fullfile(fileparts(mfilename('fullpath')), 'repair_orthonomal_sform.sh');
    if ~exist(repair_script, 'file')
        cached_available = false;
        tf = false;
        return;
    end

    if ispc
        null_redirect = '2>nul';
    else
        null_redirect = '2>/dev/null';
    end

    [st, ~] = system(['python3 -c "import numpy, nibabel" ' null_redirect]);
    if st ~= 0
        [st, ~] = system(['python -c "import numpy, nibabel" ' null_redirect]);
    end

    cached_available = (st == 0);
    tf = cached_available;
end

function run_shell_header_repair(list_path)
    repair_script = fullfile(fileparts(mfilename('fullpath')), 'repair_orthonomal_sform.sh');
    cmd = build_header_repair_cmd(repair_script, list_path);
    [st, msg] = system(cmd);
    if st ~= 0
        error('repair_nifti_sform_paths:ShellRepairFailed', ...
            'repair_orthonomal_sform.sh failed for %s: %s', list_path, strtrim(msg));
    end
end

function cmd = build_header_repair_cmd(repair_script, list_path)
    cmd = sprintf('tr -d ''\\r'' < "%s" | bash -s -- "%s"', repair_script, list_path);
end

function out_path = header_repaired_output_path(in_path)
    if endsWith(in_path, '_MTsat.nii.gz', 'IgnoreCase', true)
        out_path = [in_path(1:end-12) '_headerRepaired_MTsat.nii.gz'];
    elseif endsWith(in_path, '.nii.gz', 'IgnoreCase', true)
        out_path = [in_path(1:end-7) '_headerRepaired.nii.gz'];
    elseif endsWith(in_path, '_MTsat.nii', 'IgnoreCase', true)
        out_path = [in_path(1:end-8) '_headerRepaired_MTsat.nii'];
    elseif endsWith(in_path, '.nii', 'IgnoreCase', true)
        out_path = [in_path(1:end-4) '_headerRepaired.nii'];
    else
        out_path = [in_path '_headerRepaired'];
    end
end

function write_path_list(list_path, paths)
    fid = fopen(list_path, 'w');
    if fid < 0
        error('repair_nifti_sform_paths:ListWriteFailed', ...
            'Could not write list file: %s', list_path);
    end
    cleaner = onCleanup(@() fclose(fid));
    for k = 1:numel(paths)
        fprintf(fid, '%s\n', paths{k});
    end
end

function paths = read_path_list(list_path, expected_count)
    fid = fopen(list_path, 'r');
    if fid < 0
        error('repair_nifti_sform_paths:ListReadFailed', ...
            'Could not read list file: %s', list_path);
    end
    cleaner = onCleanup(@() fclose(fid));
    lines = textscan(fid, '%s', 'Delimiter', '\n', 'Whitespace', '');
    paths = lines{1};
    paths = paths(~cellfun(@(s) isempty(strtrim(s)), paths));
    if nargin >= 2 && ~isempty(expected_count) && numel(paths) ~= expected_count
        warning('repair_nifti_sform_paths:ListCountMismatch', ...
            'Expected %d paths in %s, read %d.', expected_count, list_path, numel(paths));
    end
end

function rewrite_path_list(list_path, output_paths)
    timestamp = datestr(now, 'yyyymmdd_HHMMSS');
    backup_path = [list_path '.bak_' timestamp];
    if exist(list_path, 'file')
        copyfile(list_path, backup_path);
    end
    write_path_list(list_path, output_paths);
    disp(['repair_nifti_sform_paths: updated ' list_path ' (backup: ' backup_path ')']);
end

function cleanup_temp_list(list_path)
    if exist(list_path, 'file')
        delete(list_path);
    end
    [folder, name, ext] = fileparts(list_path);
    backups = dir(fullfile(folder, [name ext '.bak_*']));
    for k = 1:numel(backups)
        delete(fullfile(backups(k).folder, backups(k).name));
    end
end
