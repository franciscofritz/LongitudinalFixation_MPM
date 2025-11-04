function apply_transform_optAnts(folder_list,output_path_prep,params)
    % output_path_prep is supposedly XXXXXX_optimizedAntsTemplate.
    % This folder is used to get all the cleaned_masked or masked MTsat
    % maps used for the optimized ANTs registration from 
    % https://github.com/CoBrALab/optimized_antsMultivariateTemplateConstruction.
    % If this .sh code can be executed in your server, then in this same
    % folder you will get the folder path: "output/final/transforms". In
    % this folder, you will get the transformation matrices and reference
    % volume.
    %
    % This code requires user input - either this is run to prepare the
    % data before running the bash or after this bash run.
    str = input('Running this function to prepare data before templateConstruction? (Y/N) [Y]:','s');
    
    if isempty(str) || strcmp(str,'Y') || strcmp(str,'y')
        if ~exist(output_path_prep,'dir')
            mkdir(output_path_prep);
        end

        dates_to_remove = get_dates_to_remove(string(params.brain_name));
    
        for indx_folder = 1:numel(folder_list)   
            [~, current_data_date] = fileparts(folder_list{indx_folder});
    
            if any(strcmp(current_data_date,dates_to_remove))
                continue;
            end
            
            found_MTsatMasked = dir(fullfile(folder_list{indx_folder},'cleaned_masked_tr_*MTsat.nii*'));
            
            if isempty(found_MTsatMasked)
                found_MTsatMasked = dir(fullfile(folder_list{indx_folder},'cleaned_masked_th_*MTsat.nii*'));
            end

            system(['cp ' fullfile(found_MTsatMasked.folder, found_MTsatMasked.name) ...
                    ' ' output_path_prep]);
        end

        %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
        % Add here the line command for the ./bash for the template
        %
        %
        %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    elseif strcmp(str,'N')
        path_transformations = fullfile(output_path_prep,'output/final/transforms');
        genericTransf_files = dir(fullfile(path_transformations,'*0Generic*.mat'));
        warpTransf_files = dir(fullfile(path_transformations,'*1Warp.nii.gz'));
    
        finalTarget_file = fullfile(output_path_prep,'output/final/average/template_sharpen.nii.gz');
    
        for folders_indx = 1:numel(folder_list)
            [~, timepoint_for_display] = fileparts(folder_list{folders_indx});
            disp(['. Processing data from timepoint ' timepoint_for_display]);

            output_folder = strrep(folder_list{folders_indx},...
                'tmp_preprocessing_folder/250515_ManualRegistration',params.output_folder);
    
            if exist(output_folder,'dir')
                rmdir(output_folder,'s');
            end
            mkdir(output_folder);
            
            % Get the files needed to transform
            bc_A_files = dir(fullfile(folder_list{folders_indx},'bc_*.nii*'));

            th_files = dir(fullfile(folder_list{folders_indx},'tr_th_*.nii*'));
            masked_files = dir(fullfile(folder_list{folders_indx},'masked_tr*.nii*'));
            cleaned_masked_file = dir(fullfile(folder_list{folders_indx},'cleaned_masked_tr*MTsat.nii*'));

            if isempty(th_files)
                disp('No previous alignment was done for this timepoint. Getting original data...');
                th_files = dir(fullfile(folder_list{folders_indx},'th_*.nii*'));
                masked_files = dir(fullfile(folder_list{folders_indx},'masked_th*.nii*'));
                cleaned_masked_file = dir(fullfile(folder_list{folders_indx},'cleaned_masked_th*MTsat.nii*'));
            end

            input_files = [bc_A_files; th_files; masked_files; cleaned_masked_file];

            filename_ref = strrep(cleaned_masked_file.name,'.nii.gz','');
            filename_ref = strrep(filename_ref,'.nii','');
            
            if folders_indx == 1 && ~strcmp(params.brain_name,'Brain5')
                disp('.. First timepoint. Registering to the template');
                ants_function = fullfile(pwd,'Code/antsRegistrationSyN.sh');

                system([ants_function ' -d 3 ' ...
                        ' -f ' finalTarget_file...
                        ' -m ' fullfile(cleaned_masked_file.folder, cleaned_masked_file.name)...
                        ' -t b ' ...
                        ' -o ' fullfile(output_folder,['optAntsLR_' filename_ref '_'])...
                        ' -n 16']);
    
                output_Affine = fullfile(output_folder,['optAntsLR_' filename_ref '_0GenericAffine.mat']);
                output_Warp = fullfile(output_folder,['optAntsLR_' filename_ref '_1Warp.nii.gz']);
            else
                disp('.. Applying transformation to MPM maps');
                % Get the correct transforms from the list.
                idx_gen = find(contains({genericTransf_files.name}, [filename_ref '_0Generic']));
                
                if isempty(idx_gen)
                    disp('.. Cleaned MTsat image not used for template. Checking for masked MTsat');
                    filename_ref = strrep(masked_files(2).name,'.nii.gz','');
                    filename_ref = strrep(filename_ref,'.nii','');
                    idx_gen = find(contains({genericTransf_files.name}, [filename_ref '_0Generic']));
                end
    
                idx_warp = find(contains({warpTransf_files.name}, [filename_ref '_1Warp']));

                if isempty(idx_gen)
                    disp('No files found - this timepoint was not used for template. Skipping...');
                    rmdir(output_folder,'s');
                    continue;
                end

                output_Affine = fullfile(genericTransf_files(idx_warp).folder,genericTransf_files(idx_warp).name);
                output_Warp = fullfile(warpTransf_files(idx_gen).folder,warpTransf_files(idx_gen).name);
            end

            disp(['.. Transforming MPMs from tmp_preprocessing_folder/250515_ManualRegistration/' timepoint_for_display]);
            for indx_mpm = 1:numel(input_files)
                system(['antsApplyTransforms -d 3 ' ...
                    ' -r ' finalTarget_file ...
                    ' -n BSpline' ...
                    ' -t ' output_Warp ...
                    ' -t ' output_Affine ...
                    ' -i ' fullfile(input_files(indx_mpm).folder,input_files(indx_mpm).name)...
                    ' -o ' fullfile(output_folder,['optAntsLR_' input_files(indx_mpm).name])]);

                if folders_indx == 1 && contains(input_files(indx_mpm).name,'MTsat') && ~contains(input_files(indx_mpm).name,'masked')
                    disp('.. Segmentation from nLR-first-time point MTsat will be performed for last analysis');
                    mkdir(fullfile(output_folder,'tissue_classes'));
                    system(['cp ' fullfile(output_folder, ['optAntsLR_' input_files(indx_mpm).name])...
                        ' ' fullfile(output_folder,'tissue_classes')]);
                    inputs{1, 1} = {fullfile(output_folder,'tissue_classes',['optAntsLR_' input_files(indx_mpm).name])}; % Segment: Volumes - cfg_files
                    spm('defaults', 'FMRI');
                    spm_jobman('run', params.jobpath_segmentation, inputs{:});
                    
                    segment_files = dir(fullfile(output_folder,'tissue_classes','*.nii'));
                    cellfun(@(c) gzip(c),fullfile({segment_files.folder}',{segment_files.name}'));
                    cellfun(@(c) delete(c),fullfile({segment_files.folder}',{segment_files.name}'));
                end
    
                if endsWith(['optAntsLR_' input_files(indx_mpm).name],'.nii')
                    gzip(fullfile(output_folder,['optAntsLR_' input_files(indx_mpm).name]));
                    delete(fullfile(output_folder,['optAntsLR_' input_files(indx_mpm).name]));
                end
            end
        end
    end 
end