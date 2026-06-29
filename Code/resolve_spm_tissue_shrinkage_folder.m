function [folder_path, folder_name, yyymmdd] = resolve_spm_tissue_shrinkage_folder(brain_path, analysis_date)
%RESOLVE_SPM_TISSUE_SHRINKAGE_FOLDER Pick SPM TissueShrinkage output folder on disk.
%
%   Prefers [analysis_date]_TissueShrinkage when that folder exists; otherwise
%   uses the latest *_TissueShrinkage folder (same pattern as step 6 / TissueReg).

    folder_path = '';
    folder_name = '';
    yyymmdd = '';

    brain_abs = get_absolute_path(brain_path);
    if nargin >= 2 && ~isempty(analysis_date)
        dated_name = [char(analysis_date) '_TissueShrinkage'];
        dated_path = fullfile(brain_abs, dated_name);
        if exist(dated_path, 'dir')
            folder_path = dated_path;
            folder_name = dated_name;
            yyymmdd = char(analysis_date);
            return;
        end
    end

    [folder_name, yyymmdd] = get_latest_tissue_shrinkage_folder(brain_abs);
    if ~isempty(folder_name)
        folder_path = fullfile(brain_abs, folder_name);
    end
end
