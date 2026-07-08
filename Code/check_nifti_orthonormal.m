function is_ortho = check_nifti_orthonormal(filepath)
%CHECK_NIFTI_ORTHONORMAL Check if NIfTI direction cosines are orthonormal (ITK/ANTs).
% Uses the same metric as repair_orthonomal_sform.sh (nibabel).

    [~, is_ortho] = nifti_sform_direction_error(filepath, 1e-5);
end
