function out_path = resolve_nifti_output_path(out_nii)
%RESOLVE_NIFTI_OUTPUT_PATH Find the NIfTI file ANTs or MATLAB actually wrote.
%
%   out_path = resolve_nifti_output_path(requested_path)
%
%   Returns '' if neither the requested path nor the paired .nii/.nii.gz exists.

    if nargin < 1 || isempty(out_nii)
        out_path = '';
        return;
    end

    candidates = {out_nii};
    if endsWith(out_nii, '.nii') && ~endsWith(out_nii, '.nii.gz')
        candidates{end + 1} = [out_nii '.gz']; %#ok<AGROW>
    elseif endsWith(out_nii, '.nii.gz')
        candidates{end + 1} = out_nii(1:end - 3); %#ok<AGROW>
    end

    out_path = '';
    for k = 1:numel(candidates)
        if isfile(candidates{k})
            out_path = candidates{k};
            return;
        end
    end
end
