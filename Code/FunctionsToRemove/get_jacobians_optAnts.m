function [mean_rel, mean_full] = get_jacobians_optAnts(input_folder_list,path_prep,threshold,params)
    
    path_jacobians = fullfile(path_prep,'output/dbm/jacobian/');
    fullJacobian_files = dir(fullfile(path_jacobians,'full/smooth/*.nii.gz'));

    cGM_file = dir(fullfile(path_prep,'output/final/masks/c1*.nii'));
    dGM_file = dir(fullfile(path_prep,'output/final/masks/c3*.nii'));
    wm_file = dir(fullfile(path_prep,'output/final/masks/c2*.nii'));

    cGM_tpm = reload_volume(fullfile(cGM_file.folder, cGM_file.name));
    if exist(fullfile(cGM_file.folder,'AreasToClean_c1TPM.nii.gz'),'file')
        disp('... ... ... Clean mask for C1 TPM loaded (for tissue shrinkage)...');
        maskToClean = reload_volume(fullfile(cGM_file.folder,'AreasToClean_c1TPM.nii.gz'));
        cGM_tpm = cGM_tpm .* ~maskToClean;
    end

    dGM_tpm = reload_volume(fullfile(dGM_file.folder, dGM_file.name));
    wm_tpm = reload_volume(fullfile(wm_file.folder, wm_file.name));
    if exist(fullfile(wm_file.folder,'AreasToClean_c2TPM.nii.gz'),'file')
        disp('... ... ... Clean mask for C2 TPM loaded (for tissue shrinkage)...');
        maskToClean = reload_volume(fullfile(wm_file.folder,'AreasToClean_c2TPM.nii.gz'));
        wm_tpm = wm_tpm .* ~maskToClean;
    end

    for folders_indx = 1:numel(input_folder_list)
        [~, timepoint_for_display] = fileparts(input_folder_list{folders_indx});
        disp(['. Processing data from timepoint ' timepoint_for_display]);

        if folders_indx == 1 && ~strcmp(params.brain_name,'Brain5')
            disp(['. As in situ timepoint, no calculation is performed on ' timepoint_for_display ' data']);
            mean_rel(folders_indx,:) = ones(1,3);
            mean_full(folders_indx,:) = zeros(1,3);
            continue;
        end

        % ---- build regex for this timepoint
        timepoint_for_file = strrep(timepoint_for_display,'_is','');
        timepoint_for_file = strrep(timepoint_for_display,'_ve','');
        patt = ['_s' timepoint_for_file '-'];   % e.g.  _s03_

        % ---- same for FULL
        full_idx = ~cellfun(@isempty, regexp({fullJacobian_files.name}, patt,'once'));
        full_paths = fullfile({fullJacobian_files(full_idx).folder}, ...
                              {fullJacobian_files(full_idx).name});
        
        if numel(full_paths)>1 && contains(timepoint_for_display,'_ve')
            full_paths = full_paths(end);
        end

        % ---- read  take first element (the rule you stated)
        log_full = reload_volume(full_paths{1});

        % ---- log jacobian before ROI-mean
        mean_full(folders_indx,:) = exp([mean(log_full(dGM_tpm(:) > threshold),'omitnan'),...
                                         mean(log_full(cGM_tpm(:) > threshold),'omitnan'),...
                                         mean(log_full(wm_tpm(:) > threshold),'omitnan')]);

        if (folders_indx == 2 && ~strcmp(params.brain_name,'Brain5')) || ...
           (folders_indx == 1 && strcmp(params.brain_name,'Brain5'))
            reference_jacobian = log_full;
        end

        log_ratio = log_full - reference_jacobian;
        log_ratio((log_ratio(:,:,:) < -1) | (log_ratio(:,:,:) > 1)) = NaN;

        mean_rel(folders_indx,:) = exp([mean(log_ratio(dGM_tpm(:) > threshold),'omitnan'),...
                                        mean(log_ratio(cGM_tpm(:) > threshold),'omitnan'),...
                                        mean(log_ratio(wm_tpm(:) > threshold),'omitnan')]);
        % store / log / whatever
        fprintf('mean full = %.5f \n',mean_full(folders_indx,:));
        fprintf('mean relative = %.5f \n',mean_rel(folders_indx,:));
    end

end 
