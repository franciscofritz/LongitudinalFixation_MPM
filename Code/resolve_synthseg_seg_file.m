function seg_file = resolve_synthseg_seg_file(threshold_timepoint_dir)
%RESOLVE_SYNTHSEG_SEG_FILE Locate step-3 synthseg_seg in a ThresholdMPM folder.

    seg_file = '';
    if nargin < 1 || isempty(threshold_timepoint_dir) || ~exist(threshold_timepoint_dir, 'dir')
        return;
    end

    candidates = {
        fullfile(threshold_timepoint_dir, 'synthseg_seg.nii')
        fullfile(threshold_timepoint_dir, 'synthseg_seg.nii.gz')};
    for k = 1:numel(candidates)
        if exist(candidates{k}, 'file')
            seg_file = candidates{k};
            return;
        end
    end
end
