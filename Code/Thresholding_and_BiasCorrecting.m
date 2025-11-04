function Thresholding_and_BiasCorrecting(folder_list,folder_list_out,params)

nrun = numel(folder_list);
if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'Thresholding_and_BiasCorrecting_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(24, nrun);
spm('defaults', 'FMRI');

for indx_folder = 1:nrun
    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    end
    
    % R1 thresholding
    R1_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{2} '.*.nii$']);
    [~, R1_filename] = fileparts(R1_nii);    
    
    inputs{1, indx_folder} = R1_nii; % Image Calculator: Input Images - cfg_files
    inputs{2, indx_folder} = ['th_' R1_filename]; % Image Calculator: Output Filename - cfg_entry
    inputs{3, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{4, indx_folder} = 'i1 .* (i1 > 0 & i1 < 10)'; % Image Calculator: Expression - cfg_entry
    
    % R2s thresholding
    R2s_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{3} '.*.nii$']);
    [~, R2s_filename] = fileparts(R2s_nii);  
    
    inputs{5, indx_folder} = R2s_nii; % Image Calculator: Input Images - cfg_files
    inputs{6, indx_folder} = ['th_' R2s_filename]; % Image Calculator: Output Filename - cfg_entry
    inputs{7, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{8, indx_folder} = 'i1 .* (i1 > 0 & i1 < 100)'; % Image Calculator: Expression - cfg_entry
    
    % Error map thresholding
    ErrorR2s_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{5} '.*.nii$']);
    [~, ErrorR2s_filename] = fileparts(ErrorR2s_nii);  
    
    inputs{9, indx_folder} = ErrorR2s_nii; % Image Calculator: Input Images - cfg_files
    inputs{10, indx_folder} = ['th_' ErrorR2s_filename]; % Image Calculator: Output Filename - cfg_entry
    inputs{11, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{12, indx_folder} = 'i1 .* (i1 > 0 & i1 < 10000)'; % Image Calculator: Expression - cfg_entry
    
    % A map thresholding
    A_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{4} '.*.nii$']);
    [~, A_filename] = fileparts(A_nii);  
    
    inputs{13, indx_folder} = A_nii; % Image Calculator: Input Images - cfg_files
    inputs{14, indx_folder} = ['th_' A_filename]; % Image Calculator: Output Filename - cfg_entry
    inputs{15, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{16, indx_folder} = 'i1 .* (i1 > 0 & i1 < 30000 & ~isnan(i1) & ~isinf(abs(i1)))'; % Image Calculator: Expression - cfg_entry
    
    % MTsat thresholding
    MTsat_nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^' params.prefix_data '.*' params.MPM_names{1} '.*.nii$']);
    [~, MTsat_filename] = fileparts(MTsat_nii);  
    
    inputs{17, indx_folder} = MTsat_nii; % Image Calculator: Input Images - cfg_files
    inputs{18, indx_folder} = ['th_' MTsat_filename]; % Image Calculator: Output Filename - cfg_entry
    inputs{19, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{20, indx_folder} = 'i1 .* (i1 > 0 & i1 < 5 & ~isnan(i1) & ~isinf(abs(i1)))'; % Image Calculator: Expression - cfg_entry
    
    % Output directory brain mask from MTsat
    inputs{21, indx_folder} = MTsat_nii;
    inputs{22, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    
    % Output directory brain-masked A map
    inputs{23, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    
    % Filename and output directory of the bias-field corrected A map
    inputs{24, indx_folder} = ['th_bf_' A_filename]; % Image Calculator: Output Filename - cfg_entry
    inputs{25, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
end

parfor indx_job = 1:nrun
    spm_jobman('run', jobs{indx_job}, inputs{:,indx_job});
end

for indx_folder = 2:nrun
    %Delete segments from the MTsat map.
    SegmentsVols = dir(fullfile(folder_list{indx_folder},'c*.nii'));
    SegmentsVols = fullfile({SegmentsVols.folder}',{SegmentsVols.name}');
    delete(SegmentsVols{:});
    %Delete segments from the A map.
    SegmentsVols = dir(fullfile(folder_list_out{indx_folder},'c*.nii'));
    SegmentsVols = fullfile({SegmentsVols.folder}',{SegmentsVols.name}');
    delete(SegmentsVols{:});
end

end
