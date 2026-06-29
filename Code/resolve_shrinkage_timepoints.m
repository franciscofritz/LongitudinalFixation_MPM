function shrinkage_ctx = resolve_shrinkage_timepoints(brain_config)
%RESOLVE_SHRINKAGE_TIMEPOINTS Timepoints and reference for tissue-shrinkage analysis.
%
%   Shrinkage uses the first PFA fixation scan as reference (rV = 1).
%   In-situ timepoints are excluded from shrinkage tables and Jacobian outputs.

    shrinkage_ctx = struct();
    shrinkage_ctx.config_folder_names = cellstr(brain_config.folder_names(:));
    shrinkage_ctx.fixative_names = cellstr(brain_config.fixative(:));

    is_insitu = cellfun(@is_insitu_fixative_label, shrinkage_ctx.fixative_names);
    is_pfa = cellfun(@(s) contains(s, 'PFA', 'IgnoreCase', true), shrinkage_ctx.fixative_names);

    shrinkage_ctx.insitu_folder = '';
    if any(is_insitu)
        shrinkage_ctx.insitu_folder = shrinkage_ctx.config_folder_names{find(is_insitu, 1)};
    end

    shrinkage_ctx.first_pfa_folder = '';
    if any(is_pfa)
        shrinkage_ctx.first_pfa_folder = shrinkage_ctx.config_folder_names{find(is_pfa, 1)};
    else
        error('resolve_shrinkage_timepoints:NoPFA', ...
            'brain_config has no PFA fixative; first PFA is required for shrinkage.');
    end

    shrinkage_ctx.timepoint_folders = shrinkage_ctx.config_folder_names(~is_insitu);
    shrinkage_ctx.timepoint_fixatives = shrinkage_ctx.fixative_names(~is_insitu);
end

function tf = is_insitu_fixative_label(fixative_str)
    tf = contains(fixative_str, 'InSitu', 'IgnoreCase', true) || ...
         contains(fixative_str, 'In-Situ', 'IgnoreCase', true) || ...
         contains(fixative_str, 'In Situ', 'IgnoreCase', true);
end
