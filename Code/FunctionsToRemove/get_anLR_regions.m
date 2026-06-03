function get_anLR_regions(folder_list,folder_list_out,params)

% List of open inputs
% Coregister: Estimate & Reslice: Reference Image - cfg_files
% Coregister: Estimate & Reslice: Source Image - cfg_files
% Coregister: Estimate & Reslice: Other Images - cfg_files

nrun = numel(params.file_name); % enter the number of runs here
folder_list_out_cell = cell(nrun,numel(folder_list_out));

if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'get_anLR_regions.m'};
end

jobs = repmat(jobfile, 1, nrun);
spm('defaults', 'FMRI');

for indx_atlas_folders = 1:numel(folder_list_out)
    folder_list_out_cell(:,indx_atlas_folders) = fullfile(folder_list_out{indx_atlas_folders},params.file_name);
end

deformation_files = dir(fullfile(params.deformation_folder,'*','iy_anLR*nii'));

% Coregistration from atlas to brain
for indx_atlas = 1:numel(folder_list_out)
    if indx_atlas == 1
        Atlas_Images = cfg_getfile('FPList',folder_list{indx_atlas},['^JHU*.' '*.nii$']);
    else
        Atlas_Images = cfg_getfile('FPList',folder_list{indx_atlas},['^massp2021*.' '*.nii$']);
    end

    inputs = cell(4, nrun);
    
    for indx_folders = 1:nrun
        if ~exist(folder_list_out_cell{indx_folders,indx_atlas},'dir')
            mkdir(folder_list_out_cell{indx_folders,indx_atlas});
        else
            rmdir(folder_list_out_cell{indx_folders,indx_atlas},'s');
            mkdir(folder_list_out_cell{indx_folders,indx_atlas});
        end       
        
        inputs{1, indx_folders} = {fullfile(deformation_files(indx_folders).folder, deformation_files(indx_folders).name)}; % Deformation field
        inputs{2, indx_folders} = Atlas_Images; % Files to be deformed
        inputs{3, indx_folders} = folder_list_out_cell(indx_folders,indx_atlas); % Output folder
        inputs{4, indx_folders} = 'anLR_'; % Prefix of new images
    end
    
    parfor job_run = 1:nrun
        spm_jobman('run', jobs{job_run}, inputs{:,job_run});
    end

    for indx_folders = 1:nrun
        files_list = dir(fullfile(folder_list_out_cell{indx_folders,indx_atlas},'anLR_*.nii'));
        for indx_files = 1:numel(files_list)
            gzip(fullfile(files_list(indx_files).folder,files_list(indx_files).name));
            delete(fullfile(files_list(indx_files).folder,files_list(indx_files).name));
        end
    end
end

% Creation of the WM fibres to be used in paper: corpus callosum (3 + 4 + 5),
% cingulum (35 + 36), superior longitudinal fasciculus (slf, 41 + 42),
% superior fronto-occipital_fasciculus (sfof, 43 + 44), posterior thalamic
% radiation (29 + 30) and Uncinate_fasciculus (uf, 45 + 46).
fibre_names = {'cc';'cing';'slf';'sfof';'ptr';'uf'};
atlas_indx_fibres = {3:5; 35:36; 41:42; 43:44; 29:30; 45:46};

dGM_regions = {'gpe';'gpi';'rn';'sn';'stn';'ic';'pag';'amg';'cl';'ppn'};

for indx_folders = 1:nrun
    fibre_volumes = dir(fullfile(folder_list_out_cell{indx_folders,1},'anLR_JHU*labels-1_mm*.nii.gz'));

    for indx_fibres = 1:numel(fibre_volumes)
        num_str = regexp(fibre_volumes(indx_fibres).name, 'mm_(\d+)', 'tokens', 'once');
        
        if ~isempty(num_str)
            nums = str2double(num_str{1}); % Convert the matched number to a double
        else
            continue; % In case no number is found (error case)
        end

        fibre_name = fullfile(fibre_volumes(indx_fibres).folder, fibre_volumes(indx_fibres).name);
        fibre_4d_nii = niftiinfo(fibre_name);
        fibre_4D_vol(:,:,:,nums) = double(fibre_4d_nii.MultiplicativeScaling * ...
            (niftiread(fibre_4d_nii) + fibre_4d_nii.AdditiveOffset));
        if indx_fibres == numel(fibre_volumes)
            fibre_4d_nii.Datatype = 'double';
            fibre_4d_nii.BitsPerPixel = 64;
        end
    end

    Normalised_fibres = fibre_4D_vol./sum(fibre_4D_vol,4);
    
    for indx_group_fibres = 1:numel(atlas_indx_fibres)
        fibre_4d_nii.Filename = fullfile(folder_list_out_cell{indx_folders,1},['norm_anLR_JHU-ICBM-labels-1_mm_' fibre_names{indx_group_fibres} '.nii']);
        niftiwrite(squeeze(sum(Normalised_fibres(:,:,:,atlas_indx_fibres{indx_group_fibres}),4)),fibre_4d_nii.Filename,fibre_4d_nii,'Compressed',true);
    end
    
    for indx_fibres = 1:numel(fibre_volumes)
        fibre_4d_nii.Filename = fullfile(folder_list_out_cell{indx_folders,1},['norm_anLR_JHU-ICBM-labels-1_mm_' num2str(indx_fibres) '.nii']);
        niftiwrite(squeeze(Normalised_fibres(:,:,:,indx_fibres)),fibre_4d_nii.Filename,fibre_4d_nii,'Compressed',true);
    end
    
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % dGM regions
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    % Creation of the dGM regions to be used in paper
    dGM_avg_path = dir(fullfile(folder_list_out_cell{indx_folders,2},'anLR_massp*avg*.nii.gz'));
    dGM_sd_path = dir(fullfile(folder_list_out_cell{indx_folders,2},'anLR_massp*std*.nii.gz'));

    for indx_dGM = 1:numel(dGM_avg_path)
        dGM_name = fullfile(dGM_avg_path(indx_dGM).folder, dGM_avg_path(indx_dGM).name);
        deepGM_avg4d_nii = niftiinfo(dGM_name);
        dGM_avg4D_vol(:,:,:,indx_dGM) = double(deepGM_avg4d_nii.MultiplicativeScaling * ...
            (niftiread(deepGM_avg4d_nii) + deepGM_avg4d_nii.AdditiveOffset));
        dGM_name = fullfile(dGM_sd_path(indx_dGM).folder, dGM_sd_path(indx_dGM).name);
        deepGM_sd4d_nii = niftiinfo(dGM_name);
        dGM_sd4D_vol(:,:,:,indx_dGM) = double(deepGM_sd4d_nii.MultiplicativeScaling * ...
            (niftiread(deepGM_sd4d_nii) + deepGM_sd4d_nii.AdditiveOffset));

        if indx_dGM == numel(dGM_avg_path)
            deepGM_avg4d_nii.Datatype = 'double';
            deepGM_avg4d_nii.BitsPerPixel = 64;
            deepGM_sd4d_nii.Datatype = 'double';
            deepGM_sd4d_nii.BitsPerPixel = 64;
        end
    end

    Normalised_dGMavg = dGM_avg4D_vol./sum(dGM_avg4D_vol,4);
    % This is done by error propagation (see notes):
    Normalised_dGMsd = 1./sum(dGM_avg4D_vol,4) .* sqrt(dGM_sd4D_vol.^2 + Normalised_dGMavg.^2.*sum(dGM_sd4D_vol.^2,4));
    
    for indx_group_dGM = 1:numel(dGM_regions)
        indx_pair = find(contains({dGM_avg_path.name},['avg-' dGM_regions{indx_group_dGM}]));
        
        deepGM_avg4d_nii.Filename = fullfile(folder_list_out_cell{indx_folders,2},['norm_anLR_massp2021-subcortex-avg-' dGM_regions{indx_group_dGM} '_merged.nii']);
        niftiwrite(squeeze(sum(Normalised_dGMavg(:,:,:,indx_pair),4)),deepGM_avg4d_nii.Filename,deepGM_avg4d_nii,'Compressed',true);

        deepGM_sd4d_nii.Filename = fullfile(folder_list_out_cell{indx_folders,2},['norm_anLR_massp2021-subcortex-std-' dGM_regions{indx_group_dGM} '_merged.nii']);
        niftiwrite(squeeze(sum(Normalised_dGMsd(:,:,:,indx_pair),4)),deepGM_sd4d_nii.Filename,deepGM_sd4d_nii,'Compressed',true);
    end
    
    for indx_dGM = 1:numel(dGM_avg_path)
        [~,filename_dGM,~] = fileparts(dGM_avg_path(indx_dGM).name);
        deepGM_avg4d_nii.Filename = fullfile(folder_list_out_cell{indx_folders,2},['norm_' filename_dGM]);
        niftiwrite(squeeze(Normalised_dGMavg(:,:,:,indx_dGM)),deepGM_avg4d_nii.Filename,deepGM_avg4d_nii,'Compressed',true);
    
        [~,filename_dGM,~] = fileparts(dGM_sd_path(indx_dGM).name);
        deepGM_sd4d_nii.Filename = fullfile(folder_list_out_cell{indx_folders,2},['norm_' filename_dGM]);
        niftiwrite(squeeze(Normalised_dGMsd(:,:,:,indx_dGM)),deepGM_sd4d_nii.Filename,deepGM_sd4d_nii,'Compressed',true);
    end
end

end