function Thresholding_and_BiasCorrecting_Reduced(folder_list,folder_list_out,params)

nrun = numel(folder_list);
if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'Thresholding_and_BiasCorrecting_Reduced_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(20, nrun);
spm('defaults', 'FMRI');

for indx_folder = 1:nrun
    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    end
   
    % R1 thresholding
    R1_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{2} '.*.nii$']);
    [~, R1_filename] = fileparts(R1_nii); 

    unix(['fslmaths ' R1_nii{1} ' -thr 0 -uthr 10 ' fullfile(folder_list_out(indx_folder), ['th_' R1_filename])]);
    
    % R2s thresholding
    R2s_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{3} '.*.nii$']);
    [~, R2s_filename] = fileparts(R2s_nii); 

    unix(['fslmaths ' R2s_nii{1} ' -thr 0 -uthr 100 ' fullfile(folder_list_out(indx_folder), ['th_' R2s_filename])]);
    
    % Error map thresholding
    ErrorR2s_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{5} '.*.nii$']);
    [~, ErrorR2s_filename] = fileparts(ErrorR2s_nii); 

    unix(['fslmaths ' ErrorR2s_nii{1} ' -thr 0 -uthr 10000 ' fullfile(folder_list_out(indx_folder), ['th_' ErrorR2s_filename])]);
    
    % A map thresholding
    A_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{4} '.*.nii$']);
    [~, A_filename] = fileparts(A_nii);

    % MTsat thresholding
    MTsat_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{1} '.*.nii$']);
    [~, MTsat_filename] = fileparts(MTsat_nii);  

    inputs{1, crun} = A_nii; % Image Calculator: Input Images - cfg_files
    inputs{2, crun} = (['th_' A_filename]); % Image Calculator: Output Filename - cfg_entry
    inputs{3, crun} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{4, crun} = MTsat_nii; % Image Calculator: Input Images - cfg_files
    inputs{5, crun} = (['th_' MTsat_filename]); % Image Calculator: Output Filename - cfg_entry
    inputs{6, crun} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{7, crun} = (['masked_th_' A_filename]); % Image Calculator: Output Filename - cfg_entry
    inputs{8, crun} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{9, crun} = (['masked_th_' MTsat_filename]); % Image Calculator: Output Filename - cfg_entry
    inputs{10, crun} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
end

parfor indx_job = 1:nrun
    spm_jobman('run', jobs{indx_job}, inputs{:,indx_job});
end

end
