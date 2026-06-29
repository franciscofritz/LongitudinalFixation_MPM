function build_tpms_from_synthseg_seg(seg_file, output_folder, basename_prefix)
%BUILD_TPMS_FROM_SYNTHSEG_SEG Write c1-c5 TPMs from an existing SynthSeg label map.
%
%   Shared by Step 4-N (TissueReg tissue_classes) and Step 5.5 fallback (B1).
%   Uses native SynthSeg grid (no reference_image_path), matching Step 4 today.

    if nargin < 3 || isempty(basename_prefix)
        basename_prefix = 'synthseg';
    end
    if isempty(seg_file) || ~exist(seg_file, 'file')
        error('build_tpms_from_synthseg_seg:MissingSegmentation', ...
            'SynthSeg segmentation file not found: %s', seg_file);
    end
    if ~exist(output_folder, 'dir')
        mkdir(output_folder);
    else
        rmdir(output_folder, 's');
        mkdir(output_folder);
    end

    synthseg_to_spm_tissue_classes(seg_file, output_folder, basename_prefix);
end
