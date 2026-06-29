function [input_files, cleaned] = collect_mpm_inputs(fp)
%COLLECT_MPM_INPUTS  Gather MPM map files from a ThresholdMPM timepoint folder.

    bc_A = dir(fullfile(fp, 'bc_*A*.nii*'));
    th_tr = dir(fullfile(fp, 'tr_th_*.*.nii*'));
    masked = dir(fullfile(fp, 'masked_tr*.nii*'));
    cleaned = dir(fullfile(fp, 'cleaned_masked_tr*MTsat.nii*'));
    if isempty(th_tr)
        th_tr = dir(fullfile(fp, 'th_*.nii*'));
        masked = dir(fullfile(fp, 'masked_th*.nii*'));
        cleaned = dir(fullfile(fp, 'cleaned_masked_th*MTsat.nii*'));
    end
    if isempty(cleaned)
        cleaned = dir(fullfile(fp, 'cleaned_*MTsat.nii*'));
    end
    input_files = [bc_A; th_tr; masked; cleaned];
end
