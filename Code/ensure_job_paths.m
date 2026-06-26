function paths = ensure_job_paths()
%ENSURE_JOB_PATHS Return paths for SPM job files (caller workspace or paths_config).
%
%   Job .m files are executed via run() in the caller workspace. When paths
%   is already defined there (e.g. load_and_fix_job_paths), reuse it;
%   otherwise build paths from paths_config().

    if has_paths_in_workspace('caller')
        paths = evalin('caller', 'paths');
        if isempty(paths)
            paths = paths_config();
        end
        return;
    end

    paths = paths_config();
end

function found = has_paths_in_workspace(workspace_name)
    found = false;
    try
        found = logical(evalin(workspace_name, 'exist(''paths'', ''var'')'));
    catch
        found = false;
    end
end
