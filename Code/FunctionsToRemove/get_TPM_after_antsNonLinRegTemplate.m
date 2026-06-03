function get_TPM_after_antsNonLinRegTemplate(folder_list,folder_out,params)

if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'get_TPM_after_antsNonLinReg_job.m'};
end

spm('defaults', 'FMRI');
jobs = repmat(jobfile, 1, numel(folder_list));
inputs = cell(2, numel(folder_list));

for indx_folder = 1:numel(folder_list)
    
    if ~exist(folder_out{indx_folder},'dir')
        mkdir(folder_out{indx_folder});
    end

    MTsat_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^anLR_th.*' params.MPM_names{1} '.nii.gz$']);  
    if ~isempty(MTsat_Nii)
        gunzip(MTsat_Nii);
        [~, filename_MTsat] = fileparts(MTsat_Nii{1});
    else
        MTsat_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^anLR_th.*' params.MPM_names{1} '.nii$']);
        gzip(MTsat_Nii{1});
        [~, filename_MTsat] = fileparts(MTsat_Nii{1});
        filename_MTsat = [filename_MTsat '.nii'];
    end

%     R1_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^anLR.*' params.MPM_names{2} '.*.nii.gz$']);  
%     if ~isempty(R1_Nii)
%         gunzip(R1_Nii);
%         [~, filename_R1] = fileparts(R1_Nii{1});
%     else
%         R1_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^anLR.*' params.MPM_names{2} '.*.nii$']);
%         gzip(R1_Nii{1});
%         [~, filename_R1] = fileparts(R1_Nii{1});
%         filename_R1 = [filename_R1 '.nii'];
%     end
    
    unix(['cp ' fullfile(folder_list{indx_folder},filename_MTsat) ' ' fullfile(folder_out{indx_folder},filename_MTsat)]);
%     unix(['cp ' fullfile(folder_list{indx_folder},filename_R1) ' ' fullfile(folder_out{indx_folder},filename_R1)]);
%     delete(fullfile(folder_list{indx_folder},filename_R1));
    delete(fullfile(folder_list{indx_folder},filename_MTsat));
    
    inputs{1, indx_folder} = {fullfile(folder_out{indx_folder},filename_MTsat)}; % Segment: Volumes - cfg_files
%     inputs{2, indx_folder} = {fullfile(folder_out{indx_folder},filename_R1)}; % Segment: Volumes - cfg_files
end

parfor job_indx = 1:numel(folder_list)
    spm_jobman('run', jobs{job_indx}, inputs{:,job_indx});
end

if params.copydata
    for indx_folder = 1:numel(folder_list)
        if indx_folder > 1
            copyfile(fullfile(folder_list{indx_folder},'anLR*MTsatWarped.nii'), folder_out{indx_folder});
        end
        copyfile(fullfile(folder_list{indx_folder},'anLR_bc*A.nii*'), folder_out{indx_folder});
        copyfile(fullfile(folder_list{indx_folder},'anLR*R1.nii*'), folder_out{indx_folder});
        copyfile(fullfile(folder_list{indx_folder},'anLR*R2s_OLS.nii*'), folder_out{indx_folder});
        copyfile(fullfile(folder_list{indx_folder},'anLR*errorESTATICS.nii*'), folder_out{indx_folder});
    end
end

end
