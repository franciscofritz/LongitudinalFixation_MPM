function estimate_and_apply_coregistration(folder_list,folder_list_out,params)

% List of open inputs
% Coregister: Estimate & Reslice: Reference Image - cfg_files
% Coregister: Estimate & Reslice: Source Image - cfg_files
% Coregister: Estimate & Reslice: Other Images - cfg_files
nrun = numel(folder_list); % enter the number of runs here
if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'estimate_and_apply_coregistration_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(3, nrun);
spm('defaults', 'FMRI');

for indx_folders = 1:nrun
    if ~exist(folder_list_out{indx_folders},'dir')
        mkdir(folder_list_out{indx_folders});
    end
    
    if indx_folders == 1        
        Ref_Image = cfg_getfile('FPList',fullfile(folder_list{indx_folders}),['^masked_.*' params.MPM_names{1} '.*.nii$']); 
    end 
    
    MTsat_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folders}),['^trth_.*' params.MPM_names{1} '.*.nii$']); 
    R1_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folders}),['^trth_.*' params.MPM_names{2} '.nii$']); 
    R2s_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folders}),['^trth_.*' params.MPM_names{3} '.*.nii$']); 
    A_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folders}),['^trth_.*' params.MPM_names{4} '.nii$']); 
    R2sE_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folders}),['^trth_.*' params.MPM_names{5} '.nii$']); 
    
    inputs{1, indx_folders} = Ref_Image; % Coregister: Estimate & Reslice: Reference Image - cfg_files
    inputs{2, indx_folders} = MTsat_nii; % Coregister: Estimate & Reslice: Source Image - cfg_files
    inputs{3, indx_folders} = [R1_nii;R2s_nii;A_nii;R2sE_nii]; % Coregister: Estimate & Reslice: Other Images - cfg_fileend
end

parfor indx_run = 1:nrun
    spm_jobman('run', jobs{indx_run}, inputs{:,indx_run});
end
        
if params.copydata
    for indx_folders = 1:nrun
        if ~exist(params.copydata_destination{indx_folders},'dir')
            mkdir(params.copydata_destination{indx_folders});
        end
        
        copyfile(char(fullfile(folder_list{indx_folders},'r*')), params.copydata_destination{indx_folders});
        
        if indx_folders == 1
            copyfile(char(fullfile(folder_list{indx_folders},'masked*')), params.copydata_destination{indx_folders});
            if params.delete_data
                delete (char(fullfile(folder_list{indx_folders},'masked*')));
            end
        end

        if params.delete_data
            delete (char(fullfile(folder_list{indx_folders},'rtr*')));
            delete (char(fullfile(folder_list{indx_folders},'trth*')));
        end
    end
end

end