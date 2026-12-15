function tf = has_shrinkage_tpm_classes(tpm_folder)
%HAS_SHRINKAGE_TPM_CLASSES True when c1, c2, and c3 exist (cGM, WM, dGM).

    tf = false;
    if nargin < 1 || isempty(tpm_folder) || ~exist(tpm_folder, 'dir')
        return;
    end

    class_prefixes = {'c1', 'c2', 'c3'};
    for k = 1:numel(class_prefixes)
        files = dir(fullfile(tpm_folder, [class_prefixes{k} '*.nii*']));
        if isempty(files)
            return;
        end
    end
    tf = true;
end
