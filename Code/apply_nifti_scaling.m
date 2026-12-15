function vol = apply_nifti_scaling(nifti_info, raw_vol)
%APPLY_NIFTI_SCALING Apply NIfTI slope/intercept; treat slope 0 as 1.
%   Some SPM tissue-class NIfTIs store MultiplicativeScaling=0 while the
%   on-disk values are already calibrated (e.g. probabilities in [0,1]).

    if nargin < 2 || isempty(raw_vol)
        raw_vol = niftiread(nifti_info);
    end

    scale = nifti_info.MultiplicativeScaling;
    if isempty(scale) || ~isfinite(scale) || scale == 0
        scale = 1;
    end

    offset = nifti_info.AdditiveOffset;
    if isempty(offset) || ~isfinite(offset)
        offset = 0;
    end

    vol = scale * (double(raw_vol) + offset);
end
