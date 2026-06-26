function spec = exvivo_tpm_spec(paths, nii_filename)
%EXVIVO_TPM_SPEC Ex-vivo TPM path for batch jobs: {'.../TPM_ExVivo/file.nii,1'}.
    paths = resolve_job_paths(paths);
    [nii_file, volume_suffix] = parse_nii_volume_suffix(nii_filename);
    tpm_path = fullfile(paths.tpm_exvivo_folder, nii_file);
    validate_job_asset_paths(paths, 'exvivo', true, 'exvivo_files', {tpm_path});
    spec = {[tpm_path volume_suffix]};
end

function paths = resolve_job_paths(paths)
    if nargin < 1 || isempty(paths)
        paths = ensure_job_paths();
    end
end

function [nii_file, volume_suffix] = parse_nii_volume_suffix(nii_filename)
    volume_suffix = ',1';
    nii_file = nii_filename;
    comma_idx = strfind(nii_file, ',');
    if ~isempty(comma_idx)
        volume_suffix = nii_file(comma_idx(end):end);
        nii_file = nii_file(1:comma_idx(end) - 1);
    end
    if ~endsWith(nii_file, '.nii')
        nii_file = [nii_file '.nii'];
    end
end
