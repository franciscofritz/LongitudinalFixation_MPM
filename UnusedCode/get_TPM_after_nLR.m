function get_TPM_after_nLR(folder_list,params)

if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'get_TPM_after_nLR_job.m'};
end

spm('defaults', 'FMRI');
jobs = repmat(jobfile, 1, numel(folder_list));
inputs = cell(1, numel(folder_list));

for indx_folder = 1:numel(folder_list)
    mtsat_masked = dir(fullfile(folder_list{indx_folder},'snLR*masked*nii'));

    if isempty(mtsat_masked) %then it means it is compressed.
        mtsat_masked = dir(fullfile(folder_list{indx_folder},'snLR*masked*nii.gz'));
        gunzip(fullfile(mtsat_masked.folder, mtsat_masked.name));
        delete(fullfile(mtsat_masked.folder, mtsat_masked.name));
        mtsat_masked = dir(fullfile(folder_list{indx_folder},'snLR*masked*nii'));
    end
    
    inputs{1, indx_folder} = {fullfile(mtsat_masked.folder, mtsat_masked.name)}; % Segment: Volumes - cfg_files
end

parfor indx_folder = 1:numel(folder_list)
    spm_jobman('run', jobs{indx_folder}, inputs{:,indx_folder});
    nii_to_compress = dir(fullfile(folder_list{indx_folder},'snLR*nii'));
    arrayfun(@(f) gzip(fullfile(f.folder, f.name)), nii_to_compress);
    arrayfun(@(f) delete(fullfile(f.folder, f.name)), nii_to_compress);
end

end
