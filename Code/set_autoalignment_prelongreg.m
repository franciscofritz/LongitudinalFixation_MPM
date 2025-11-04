function set_autoalignment_prelongreg(folder_list,folder_list_out,params)
% This function performs auto-alignment and segmentation of MTsat and A maps
% using preconfigured SPM12 batch jobs.

dates_to_remove = get_dates_to_remove(string(params.brain_name));

% Load SPM defaults
spm('defaults', 'FMRI');

for indx_folder = 1:numel(folder_list)
    if any(strcmp(dates_to_remove{1},params.timepoint_name{indx_folder}))
        continue;
    end

    try
        mpm_list = dir(fullfile(folder_list{indx_folder},'tr*nii.gz'));
        [~, mpm_files, ~] = fileparts({mpm_list.name}');

        for gzip_indx = 1:numel(mpm_files)
            gunzip(fullfile(mpm_list(gzip_indx).folder, ...
                            mpm_list(gzip_indx).name));
        end % The uncompressed filenames are already defined in mpm_files

        mtsat_ref_indx = contains(mpm_files,'MTsat')' & ~contains(mpm_files,'masked')';
        mtsat_ref = fullfile(mpm_list(mtsat_ref_indx).folder, ...
                             mpm_files(mtsat_ref_indx));
        
        other_mpms = fullfile({mpm_list.folder}', ...
                              mpm_files);

        % Create output dir
        if ~exist(folder_list_out{indx_folder},'dir')
            mkdir(folder_list_out{indx_folder});
        else
            rmdir(folder_list_out{indx_folder},'s');
            mkdir(folder_list_out{indx_folder});
        end

        % Run AutoAlign
        disp(['. Performing autoaling for timepoint ' params.timepoint_name{indx_folder}]);
        inputs = cell(4,1);
        inputs{1,1} = mtsat_ref;
        inputs{2,1} = folder_list_out(indx_folder);
        inputs{3,1} = other_mpms;
        inputs{4,1} = deblank('r');
        spm_jobman('run', params.autoalign_job, inputs{:});

        % Move and clean files before proceeding...
        reoriented_files = dir(fullfile(folder_list{indx_folder}, 'rtr*.nii'));
        arrayfun(@(f) movefile(fullfile(f.folder, f.name), ...
                               fullfile(folder_list_out{indx_folder}, f.name)),...
                               reoriented_files);

        nii_files = dir(fullfile(folder_list{indx_folder},'tr*.nii'));
        arrayfun(@(f) delete(fullfile(f.folder, f.name)), nii_files);

        % Run resampling
        disp(['. Performing resampling for timepoint ' params.timepoint_name{indx_folder}]);
        inputs = cell(1,1);
        mtsat_masked_indx = contains({reoriented_files.name}','masked')';
        mtsat_masked_resampled = fullfile(folder_list_out{indx_folder}, ...
                                          reoriented_files(mtsat_masked_indx).name);
        inputs{1,1} = {mtsat_masked_resampled};
        jobs = params.resampling_job;

        if (strcmp(params.brain_name,'Brain5') && indx_folder == 1) || ...
            (~strcmp(params.brain_name,'Brain5') && indx_folder == 2)
            A_indx = contains({reoriented_files.name}','bc')';
            inputs{1,2} = {fullfile(folder_list_out{indx_folder}, ...
                             reoriented_files(A_indx).name)};

            jobs = repmat(params.resampling_job,1,2);
        end

        spm_jobman('run', jobs, inputs{:});

        % Run Segmentation for resample data.
        if (strcmp(params.brain_name,'Brain5') && indx_folder == 1) || ...
            (~strcmp(params.brain_name,'Brain5') && indx_folder == 2)
            disp(['. Performing segmentation for timepoint ' params.timepoint_name{indx_folder}]);
            inputs = cell(3,1);
            resampled_Amap = dir(fullfile(folder_list_out{indx_folder},'**','rtr*bc*A*RESAMP.nii'));
            inputs{1,1} = {fullfile(resampled_Amap.folder,resampled_Amap.name)};
            inputs{2,1} = {resampled_Amap.folder};
    
            aligned_MTsat = dir(fullfile(folder_list_out{indx_folder},'**',...
                                         'rtr*MTsat*RESAMP.nii'));
            inputs{3,1} = {fullfile(aligned_MTsat.folder,aligned_MTsat.name)};
            spm_jobman('run', params.segmentation_job, inputs{:});

            resampled_segments = dir(fullfile(folder_list_out{indx_folder},'**','c*nii'));
            arrayfun(@(f) gzip(fullfile(f.folder, f.name)), resampled_segments);
            arrayfun(@(f) delete(fullfile(f.folder, f.name)), resampled_segments);
    
            segments_to_delete = dir(fullfile(folder_list_out{indx_folder},'**','rc*nii'));
            arrayfun(@(f) delete(fullfile(f.folder, f.name)), segments_to_delete);
        end

        realigned_mpm_list = dir(fullfile(folder_list_out{indx_folder},'rtr*nii'));

        % Compressing files for saving space... especially the ones that
        % are not used at all anymore.
        for gzip_indx = 1:numel(realigned_mpm_list)
            gzip(fullfile(realigned_mpm_list(gzip_indx).folder, ...
                          realigned_mpm_list(gzip_indx).name));
        end
        arrayfun(@(f) delete(fullfile(f.folder, f.name)), realigned_mpm_list);
    catch ME_inner
        fprintf('[WARNING] Error processing MTsat file in folder: %s\n', params.timepoint_name{indx_folder});
        fprintf('[ERROR] %s\n', ME_inner.message);
        continue;  % Go to next MTsat file
    end
end

end
