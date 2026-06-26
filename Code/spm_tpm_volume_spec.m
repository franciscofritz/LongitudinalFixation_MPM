function spec = spm_tpm_volume_spec(paths, volume_index)
%SPM_TPM_VOLUME_SPEC SPM tissue prior path for batch jobs: {'.../TPM.nii,N'}.
    paths = resolve_job_paths(paths);
    validate_job_asset_paths(paths, 'spm_tpm', true);
    spec = {[paths.spm_tpm ',' num2str(volume_index)]};
end

function paths = resolve_job_paths(paths)
    if nargin < 1 || isempty(paths)
        paths = ensure_job_paths();
    end
end
