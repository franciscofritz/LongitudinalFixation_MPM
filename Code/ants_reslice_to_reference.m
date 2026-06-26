function out_path = ants_reslice_to_reference(moving_nii, reference_nii, out_nii, interp, cmd_opts)
%ANTS_RESLICE_TO_REFERENCE Resample moving NIfTI onto the reference image grid.
%
%   Uses antsApplyTransforms with the reference image as the output space
%   (identity reslice). Same pattern as load_TPMs_for_analysis.
%
%   out_path = ants_reslice_to_reference(moving, reference, output, interp)
%   out_path = ants_reslice_to_reference(..., cmd_opts)
%
%   cmd_opts fields (optional):
%     .ants_apply_cmd   (default 'antsApplyTransforms')
%     .command_runner   (default 'auto')

    if nargin < 4 || isempty(interp)
        interp = 'Linear';
    end
    if nargin < 5 || isempty(cmd_opts)
        cmd_opts = struct();
    end
    if ~isfield(cmd_opts, 'ants_apply_cmd') || isempty(cmd_opts.ants_apply_cmd)
        cmd_opts.ants_apply_cmd = 'antsApplyTransforms';
    end
    if ~isfield(cmd_opts, 'command_runner') || isempty(cmd_opts.command_runner)
        cmd_opts.command_runner = 'auto';
    end

    if ~exist(moving_nii, 'file')
        error('Moving image not found: %s', moving_nii);
    end
    if ~exist(reference_nii, 'file')
        error('Reference image not found: %s', reference_nii);
    end
    if isempty(out_nii)
        error('Output path is required.');
    end

    out_dir = fileparts(out_nii);
    if ~isempty(out_dir) && ~exist(out_dir, 'dir')
        mkdir(out_dir);
    end
    if exist(out_nii, 'file')
        delete(out_nii);
    end

    cmd = sprintf('%s -d 3 -r "%s" -i "%s" -o "%s" -n %s', ...
        cmd_opts.ants_apply_cmd, reference_nii, moving_nii, out_nii, interp);
    [status, msg] = run_external_command(cmd, cmd_opts);
    if status ~= 0
        error('antsApplyTransforms reslice failed (status %d): %s', status, strtrim(msg));
    end
    out_path = resolve_nifti_output_path(out_nii);
    if isempty(out_path)
        error('antsApplyTransforms did not create output: %s', out_nii);
    end
end

function [status, cmdout] = run_external_command(cmd, cmd_opts)
    runner = lower(cmd_opts.command_runner);
    if strcmp(runner, 'auto')
        if isunix
            runner = 'unix';
        else
            runner = 'system';
        end
    end
    switch runner
        case 'unix'
            [status, cmdout] = unix(cmd);
        case 'system'
            [status, cmdout] = system(cmd);
        otherwise
            error('Unknown command_runner: %s', cmd_opts.command_runner);
    end
end
