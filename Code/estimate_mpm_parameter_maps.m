function estimate_mpm_parameter_maps(folder_list,folder_list_out,params)
% List of open inputs
% Create hMRI maps: Output directory - cfg_files
% Create hMRI maps: B1 input - cfg_files
% Create hMRI maps: B0 input - cfg_files
% Create hMRI maps: MT images - cfg_files
% Create hMRI maps: PD images - cfg_files
% Create hMRI maps: T1 images - cfg_files

% Get paths from configuration
paths = paths_config();

nrun = numel(folder_list);
if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'create_MPM_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(7, nrun);
spm('defaults', 'FMRI');

% FJv25: Denoising is mandatory, therefore the B0-B1 nii files are
% recovered from the original folder.
for indx_folder = 1:numel(folder_list)
    % #region agent log
    debug_log('estimate_mpm_parameter_maps.m:26', 'Finding MPM input files', struct('folder_idx', indx_folder, 'original_folder', params.originalNiiFolder{indx_folder}), 'C', 'run1');
    % #endregion
    B1dat = dir(fullfile(params.originalNiiFolder{indx_folder},'mfc_seste_b1map_v1e*','s*.nii'));
    B0dat = dir(fullfile(params.originalNiiFolder{indx_folder},'gre_field_map3mmfilterM_00*','s*.nii'));    
    mtwdat = dir(fullfile(folder_list{indx_folder},'mfc_3dflash_v1kMT*','Lcpca*.nii'));
    pdwdat = dir(fullfile(folder_list{indx_folder},'mfc_3dflash_v1kPD*','Lcpca*.nii'));
    t1wdat = dir(fullfile(folder_list{indx_folder},'mfc_3dflash_v1kT1*','Lcpca*.nii'));
    % #region agent log
    debug_log('estimate_mpm_parameter_maps.m:31', 'MPM files found', struct('B1_count', numel(B1dat), 'B0_count', numel(B0dat), 'mtw_count', numel(mtwdat), 'pdw_count', numel(pdwdat), 't1w_count', numel(t1wdat)), 'C', 'run1');
    % #endregion

    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    end

    if ~exist(params.copydata_destination{indx_folder},'dir') && params.copydata
        mkdir(params.copydata_destination{indx_folder});
    end

    inputs{1, indx_folder} = {paths.hmri_config}; % Configure toolbox: Customised - cfg_files
    inputs{2, indx_folder} = folder_list_out(indx_folder); % Create hMRI maps: Output directory - cfg_files
    inputs{3, indx_folder} = fullfile({B1dat.folder},{B1dat.name})'; % Create hMRI maps: B1 input - cfg_files
    inputs{4, indx_folder} = fullfile({B0dat.folder},{B0dat.name})'; % Create hMRI maps: B0 input - cfg_files
    inputs{5, indx_folder} = fullfile({mtwdat.folder},{mtwdat.name})'; % Create hMRI maps: MT images - cfg_files
    inputs{6, indx_folder} = fullfile({pdwdat.folder},{pdwdat.name})'; % Create hMRI maps: PD images - cfg_files
    inputs{7, indx_folder} = fullfile({t1wdat.folder},{t1wdat.name})'; % Create hMRI maps: T1 images - cfg_files
end

% Load and fix job paths once (same job file for all runs)
% Get the fixed batch structure
fixed_batch = load_and_fix_job_paths(jobs{1});

% Run jobs with fixed paths
parfor indx_job = 1:nrun
    spm_jobman('run', fixed_batch, inputs{:,indx_job});
end
% Somehow an overhead of the folders ocurrs due to the par-for, 
% the "for-loop" is performed again.

parfor indx_job = 1:nrun
    filelistResults = dir(fullfile(folder_list_out{indx_job},'Results','Lcpca*'));
    if exist(params.copydata_destination{indx_job},'dir')
        cellfun(@(s) copyfile(s,params.copydata_destination{indx_job}),...
            fullfile({filelistResults.folder}',{filelistResults.name}'));  
    end
    
    %-FJv22(02.05): Add here the new calculation of the R2* error map.
    if params.ReEstimateR2sError
        ErrorMaps = dir(fullfile(folder_list_out{indx_job},'Results','Supplementary','LcpcaDenoised*w_errorESTATICS.nii'));
        ErrorMaps = fullfile({ErrorMaps.folder}',{ErrorMaps.name}');
            
        error1_nii = niftiinfo(ErrorMaps{1});
        error1_img = error1_nii.MultiplicativeScaling .* (double(niftiread(error1_nii)) + error1_nii.AdditiveOffset);
        
        error2_nii = niftiinfo(ErrorMaps{2});
        error2_img = error2_nii.MultiplicativeScaling .* (double(niftiread(error2_nii)) + error2_nii.AdditiveOffset);
        
        error3_nii = niftiinfo(ErrorMaps{3});
        error3_img = error3_nii.MultiplicativeScaling .* (double(niftiread(error3_nii)) + error3_nii.AdditiveOffset);

        R2s_errorMap = sqrt((error1_img.^2 + error2_img.^2 + error3_img.^2)/3);
    
        [~, timepoint_folder] = fileparts(folder_list_out{indx_job});
        error1_nii.AdditiveOffset = 0;
        error1_nii.MultiplicativeScaling = 1;
        error1_nii.Datatype = 'double';
        error1_nii.BitsPerPixel = 64;
        error1_nii.Description = 'Error map for R2s contrast';
        niftiwrite(R2s_errorMap,fullfile(params.copydata_destination{indx_job},['LcpcaDenoised_s' timepoint_folder '_ReEstimated_R2s_errorESTATICS.nii']),error1_nii);
        niftiwrite(R2s_errorMap,fullfile(folder_list_out{indx_job},'Results',['LcpcaDenoised_s' timepoint_folder '_ReEstimated_R2s_errorESTATICS.nii']),error1_nii);
    end

    %Compress the entire folder and delete the uncompressed one to save
    %space
    zip(fullfile(folder_list_out{indx_job},'Results.zip'),fullfile(folder_list_out{indx_job},'Results'));
    rmdir(fullfile(folder_list_out{indx_job},'Results'),'s');
    disp(['.. Results folder for ' timepoint_folder ', copied, compressed and removed.']);
end
disp('. MPM maps created');

end
