function get_segments_and_AbiasCorrected(folder_list,folder_list_out,params)

nrun = numel(folder_list);

if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'get_AmapBiasCorrected_and_BrainMasked_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(10, nrun);
spm('defaults', 'FMRI');

prefix_data = 'Lcpca*';

[index_to_correct, matrix_to_transform] = check_timepoints_to_realign(folder_list,params);

for indx_folder = 1:nrun
%     if ~any(indx_folder == index_to_correct)
%         continue;
%     end

    [~, timepoint_folder] = fileparts(folder_list{indx_folder});

    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    else
        rmdir(folder_list_out{indx_folder},'s');
        mkdir(folder_list_out{indx_folder});
    end

    disp(['. Thresholding all MPMs from folder ' timepoint_folder]);
    % R1 thresholding
    R1_nii = dir(fullfile(folder_list{indx_folder},[prefix_data params.MPM_names{2} '*.nii']));
    system(['fslmaths ' fullfile(R1_nii.folder, R1_nii.name) ' -thr 0 -uthr 10 ' ...
        fullfile(folder_list_out{indx_folder}, ['th_' R1_nii.name])]);
    
    % R2s thresholding
    R2s_nii = dir(fullfile(folder_list{indx_folder},[prefix_data params.MPM_names{3} '*.nii']));
    system(['fslmaths ' fullfile(R2s_nii.folder, R2s_nii.name) ' -thr 0 -uthr 100 ' ...
        fullfile(folder_list_out{indx_folder}, ['th_' R2s_nii.name])]);
    
    % Error map thresholding
    ErrorR2s_nii = dir(fullfile(folder_list{indx_folder},[prefix_data params.MPM_names{5} '*.nii']));
    system(['fslmaths ' fullfile(ErrorR2s_nii.folder, ErrorR2s_nii.name) ' -thr 0 -uthr 10000 ' ...
        fullfile(folder_list_out{indx_folder}, ['th_' ErrorR2s_nii.name])]);
    
    % A map thresholding
    A_nii = dir(fullfile(folder_list{indx_folder},[prefix_data params.MPM_names{4} '*.nii']));
    system(['fslmaths ' fullfile(A_nii.folder, A_nii.name) ' -thr 0 -uthr 50000 ' ...
        fullfile(folder_list_out{indx_folder}, ['th_' A_nii.name])]);

    % MTsat thresholding
    MTsat_nii = dir(fullfile(folder_list{indx_folder},[prefix_data params.MPM_names{1} '*.nii']));
    system(['fslmaths ' fullfile(MTsat_nii.folder, MTsat_nii.name) ' -thr 0 -uthr 5 ' ...
        fullfile(folder_list_out{indx_folder}, ['th_' MTsat_nii.name])]);

    if any(indx_folder == index_to_correct)
        disp(['.. data from ' timepoint_folder ' must be re-aligned before masking.']);
        data_to_transform = dir(fullfile(folder_list_out{indx_folder},'th_*nii.gz'));
        list_of_files = fullfile({data_to_transform.folder}',{data_to_transform.name}');
        cellfun(@(c) gunzip(c), list_of_files);

        [folder_path, uncompressed_data_files] = fileparts(list_of_files);
        inputs_transf{1,1} = fullfile(folder_path,uncompressed_data_files);
        inputs_transf{2,1} = matrix_to_transform{indx_folder == index_to_correct};
        spm_jobman('run', params.jobpath_transform{1}, inputs_transf{:});

        cellfun(@(c) delete(c), inputs_transf{1,1});
        mtsat_transformed = dir(fullfile(folder_list_out{indx_folder},'tr_*MTsat.nii'));
        mtsat_for_masking = mtsat_transformed.name;
        a_transformed = dir(fullfile(folder_list_out{indx_folder},'tr_*A.nii'));
        a_for_unbiasing = a_transformed.name;
    else
        mtsat_compressed = dir(fullfile(folder_list_out{indx_folder},'th_*MTsat.nii.gz'));
        gunzip(fullfile(mtsat_compressed.folder,mtsat_compressed.name));
        [~, mtsat_for_masking] = fileparts(mtsat_compressed.name);

        a_compressed = dir(fullfile(folder_list_out{indx_folder},'th_*A.nii.gz'));
        gunzip(fullfile(a_compressed.folder,a_compressed.name));
        [~, a_for_unbiasing] = fileparts(a_compressed.name);
    end

    disp(['. Queueing MTsat and A maps from folder ' timepoint_folder ' before SPM batch.']);
    inputs{1, indx_folder} = {fullfile(folder_list_out{indx_folder},mtsat_for_masking)}; % Segment: Volumes - cfg_files
    inputs{2, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{3, indx_folder} = [{fullfile(folder_list_out{indx_folder},mtsat_for_masking)};...
                       {fullfile(folder_list_out{indx_folder},'brainMask_c1toc3.nii')}]; % Image Calculator: Input Images - cfg_files
    inputs{4, indx_folder} = ['masked_' mtsat_for_masking]; % Image Calculator: Output Filename - cfg_entry
    inputs{5, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{6, indx_folder} = [{fullfile(folder_list_out{indx_folder},a_for_unbiasing)};...
                       {fullfile(folder_list_out{indx_folder},'brainMask_c1toc3.nii')}]; % Image Calculator: Input Images - cfg_files
    inputs{7, indx_folder} = ['masked_' a_for_unbiasing]; % Image Calculator: Output Filename - cfg_entry
    inputs{8, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
    inputs{9, indx_folder} = ['bc_th_' a_for_unbiasing]; % Image Calculator: Output Filename - cfg_entry
    inputs{10, indx_folder} = folder_list_out(indx_folder); % Image Calculator: Output Directory - cfg_files
end

parfor indx_job = 1:nrun
    spm_jobman('run', jobs{indx_job}, inputs{:,indx_job});
end

for indx_job = 1:nrun
    [~, timepoint_folder] = fileparts(folder_list_out(indx_job));
    disp(['. Cleaning masked MTsat from folder ' timepoint_folder]);

    brain_mask_nii = niftiinfo(fullfile(folder_list_out{indx_job}, 'brainMask_c1toc3.nii'));
    brain_mask = brain_mask_nii.MultiplicativeScaling .* ...
                (double(niftiread(brain_mask_nii)) + brain_mask_nii.AdditiveOffset);
    CC = bwconncomp(brain_mask,6);
    brain_mask_cleaned = zeros(size(brain_mask));
    numPixels = cellfun(@numel, CC.PixelIdxList);
    [~,idx] = max(numPixels);
    brain_mask_cleaned(CC.PixelIdxList{idx}) = 1;
    brain_mask_nii.BitsPerPixel = 64;
    brain_mask_nii.Datatype = 'double';
    niftiwrite(brain_mask_cleaned,fullfile(folder_list_out{indx_job}, 'cleaned_brainMask_c1toc3.nii'),...
               brain_mask_nii,'Compressed',true);

    system(['fslmaths ' fullfile(folder_list_out{indx_job}, 'cleaned_brainMask_c1toc3.nii.gz') ...
            ' -mul ' fullfile(folder_list_out{indx_job},inputs{4, indx_job}) ' ' ...
            fullfile(folder_list_out{indx_job}, ['cleaned_' inputs{4, indx_job} '.gz'])]);

    tpm_full_path = dir(fullfile(folder_list_out{indx_job},'*.nii'));
    for gzip_indx = 1:numel(tpm_full_path)
        gzip(fullfile(tpm_full_path(gzip_indx).folder, ...
                      tpm_full_path(gzip_indx).name));
    end
    arrayfun(@(f) delete(fullfile(f.folder, f.name)), tpm_full_path);
end

end
