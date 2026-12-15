function tf = should_skip_brain_for_mpm_video(brain_name)
%SHOULD_SKIP_BRAIN_FOR_MPM_VIDEO True for brains excluded from these videos.
%   Brain4 is skipped (warn + return at call sites).

    tf = strcmpi(char(string(brain_name)), 'Brain4');
end
