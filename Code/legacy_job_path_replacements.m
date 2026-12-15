function pairs = legacy_job_path_replacements(paths)
%LEGACY_JOB_PATH_REPLACEMENTS Map old hardcoded job paths to paths_config values.
    if nargin < 1 || isempty(paths)
        paths = paths_config();
    end

    pairs = {
        '/home/lagos/Documents/MATLAB/spm12', paths.spm_path
        '/home/lagos/matlab/spm12', paths.spm_path
        '/home/lagos/Documents/MATLAB/spm12/toolbox/hMRI-toolbox/config/local/hmri_b1_local_exvivo_defaults.m', paths.hmri_b1_config
        '/home/lagos/Documents/MATLAB/spm12/tpm/TPM.nii', paths.spm_tpm
        '/home/lagos/matlab/spm12/tpm/TPM.nii', paths.spm_tpm
        '/home/lagos/Documents/MATLAB/spm12/canonical', paths.spm_canonical
        '/home/lagos/matlab/spm12/canonical', paths.spm_canonical
        '/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo', paths.tpm_exvivo_folder
    };
end
