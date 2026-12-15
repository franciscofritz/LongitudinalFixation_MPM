function jac_files = find_spm_shrinkage_jacobian_files(timepoint_folder)
%FIND_SPM_SHRINKAGE_JACOBIAN_FILES Jacobian maps from SPM step 5 shrinkage outputs.

    patterns = {
        'JacDet_CompositeDefToFirstExVivo*.nii*'
        'j_JacDet*.nii*'
        'JacDet*.nii*'};
    jac_files = struct('name', {}, 'folder', {}, 'date', {}, 'bytes', {}, 'isdir', {}, 'datenum', {});
    for k = 1:numel(patterns)
        found = dir(fullfile(timepoint_folder, patterns{k}));
        found = found(~[found.isdir]);
        if ~isempty(found)
            jac_files = [jac_files; found]; %#ok<AGROW>
        end
    end
end
