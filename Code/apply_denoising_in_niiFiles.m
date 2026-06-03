function apply_denoising_in_niiFiles(folder_list,folder_list_out,params)

nrun = numel(folder_list);
if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'apply_denoising_in_niiFiles_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(4, nrun);
spm('defaults', 'FMRI');

for indx_folder = 1:numel(folder_list)
    % #region agent log
    debug_log('apply_denoising_in_niiFiles.m:14', 'Finding input files', struct('folder_idx', indx_folder, 'folder_path', folder_list{indx_folder}), 'A', 'run1');
    % #endregion
    mtwFiles = dir(fullfile(folder_list{indx_folder},'mfc*kMT*/*nii'));
    pdwFiles = dir(fullfile(folder_list{indx_folder},'mfc*kPD*/*nii'));
    t1wFiles = dir(fullfile(folder_list{indx_folder},'mfc*kT1*/*nii'));
    % #region agent log
    debug_log('apply_denoising_in_niiFiles.m:17', 'Files found', struct('mtw_count', numel(mtwFiles), 'pdw_count', numel(pdwFiles), 't1w_count', numel(t1wFiles)), 'A', 'run1');
    % #endregion

    [~, t1w_folder] = fileparts(t1wFiles(1).folder);
    [~, pdw_folder] = fileparts(pdwFiles(1).folder);
    [~, mtw_folder] = fileparts(mtwFiles(1).folder);

    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder},t1w_folder);
        mkdir(folder_list_out{indx_folder},pdw_folder);
        mkdir(folder_list_out{indx_folder},mtw_folder);
    end

    inputs{1, indx_folder} = folder_list_out(indx_folder); % Denoising: Output directory - cfg_files
    inputs{2, indx_folder} = fullfile({pdwFiles.folder}',{pdwFiles.name}'); % Denoising: Magnitude input - cfg_files
    inputs{3, indx_folder} = fullfile({t1wFiles.folder}',{t1wFiles.name}'); % Denoising: Magnitude input - cfg_files
    inputs{4, indx_folder} = fullfile({mtwFiles.folder}',{mtwFiles.name}'); % Denoising: Magnitude input - cfg_files
end

parfor indx_job = 1:nrun
    spm_jobman('run', jobs{indx_job}, inputs{:,indx_job});

    % pdw images
    [pdw_path, pdw_files] = fileparts(inputs{2, indx_job});
    pdw_expectedDenoisedNiiFiles = cellfun(@(x) ['LcpcaDenoised_' x '.nii'],pdw_files,'UniformOutput',false);
    pdw_expectedDenoisedJsonFiles = cellfun(@(x) ['LcpcaDenoised_' x '.json'],pdw_files,'UniformOutput',false);
    [~, pdw_folder] = fileparts(pdw_path{1});

    [t1w_path, t1w_files] = fileparts(inputs{3, indx_job});
    t1w_expectedDenoisedNiiFiles = cellfun(@(x) ['LcpcaDenoised_' x '.nii'],t1w_files,'UniformOutput',false);
    t1w_expectedDenoisedJsonFiles = cellfun(@(x) ['LcpcaDenoised_' x '.json'],t1w_files,'UniformOutput',false);
    [~, t1w_folder] = fileparts(t1w_path{1});

    [mtw_path, mtw_files] = fileparts(inputs{4, indx_job});
    mtw_expectedDenoisedNiiFiles = cellfun(@(x) ['LcpcaDenoised_' x '.nii'],mtw_files,'UniformOutput',false);
    mtw_expectedDenoisedJsonFiles = cellfun(@(x) ['LcpcaDenoised_' x '.json'],mtw_files,'UniformOutput',false);
    [~, mtw_folder] = fileparts(mtw_path{1});
    
    for indx_files = 1:numel(pdw_expectedDenoisedNiiFiles)
        movefile(fullfile(folder_list_out{indx_job},'Results',pdw_expectedDenoisedNiiFiles{indx_files}),...
            fullfile(folder_list_out{indx_job},pdw_folder,pdw_expectedDenoisedNiiFiles{indx_files}));
        movefile(fullfile(folder_list_out{indx_job},'Results',pdw_expectedDenoisedJsonFiles{indx_files}),...
            fullfile(folder_list_out{indx_job},pdw_folder,pdw_expectedDenoisedJsonFiles{indx_files}));
        
        movefile(fullfile(folder_list_out{indx_job},'Results',t1w_expectedDenoisedNiiFiles{indx_files}),...
            fullfile(folder_list_out{indx_job},t1w_folder,t1w_expectedDenoisedNiiFiles{indx_files}))
        movefile(fullfile(folder_list_out{indx_job},'Results',t1w_expectedDenoisedJsonFiles{indx_files}),...
            fullfile(folder_list_out{indx_job},t1w_folder,t1w_expectedDenoisedJsonFiles{indx_files}))

        if indx_files <= numel(mtw_expectedDenoisedNiiFiles)
            movefile(fullfile(folder_list_out{indx_job},'Results',mtw_expectedDenoisedNiiFiles{indx_files}),...
                fullfile(folder_list_out{indx_job},mtw_folder,mtw_expectedDenoisedNiiFiles{indx_files}));
            movefile(fullfile(folder_list_out{indx_job},'Results',mtw_expectedDenoisedJsonFiles{indx_files}),...
                fullfile(folder_list_out{indx_job},mtw_folder,mtw_expectedDenoisedJsonFiles{indx_files}));
        end
    end
    
    rmdir(fullfile(folder_list_out{indx_job},'Results'),'s');
end

disp('. Denoised performed and results sorted in the corresponding folder for the next step(s)');

end
