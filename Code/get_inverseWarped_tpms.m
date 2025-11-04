function get_inverseWarped_tpms(folders_with_tpms, folders_with_warp, folders_subject_space, params)

for indx_folder = 2:numel(folders_with_tpms)
    if exist(fullfile(folders_with_tpms{indx_folder},'InverseWarped_TPMs'),'dir') && ...
            (numel(dir(fullfile(folders_with_tpms{indx_folder},'InverseWarped_TPMs'))) == (5 + isfield(params,'custom_brain_mask')))
        disp(['All inverseWarped TPMs in ' folders_with_tpms{indx_folder} ' exist. Skipping transformation...']);
        continue;
    else
        disp(['InverseWarped TPMs does not exist, is empty or incomplete in ' folders_with_tpms{indx_folder} '. Applying transformation...']);
            
        cGM_nii = dir(fullfile(folders_with_tpms{indx_folder},'c1*.nii'));
        mkdir(fullfile(cGM_nii.folder,'InverseWarped_TPMs'));
        
        wm_nii = dir(fullfile(folders_with_tpms{indx_folder},'c2*.nii'));
        dGM_nii = dir(fullfile(folders_with_tpms{indx_folder},'c3*.nii'));
        
        input_affine = dir(fullfile(folders_with_warp{indx_folder},'anLR_*0GenericAffine.mat'));
        input_inverse_warp = dir(fullfile(folders_with_warp{indx_folder},'anLR_*1InverseWarp.nii.gz'));
    
        mtsat_reference = dir(fullfile(folders_subject_space{indx_folder},'tr_masked*'));
                
        if isempty(mtsat_reference)
            mtsat_reference = dir(fullfile(folders_subject_space{indx_folder},'masked_th*MTsat.nii'));
        end
    
        reference_file = fullfile(mtsat_reference.folder,mtsat_reference.name);
    
        for tpm_indx = 1:(3 + isfield(params,'custom_brain_mask'))
            if tpm_indx == 1
                input_file = fullfile(cGM_nii.folder,cGM_nii.name);
                output_file = fullfile(cGM_nii.folder,'InverseWarped_TPMs',['inv_anLR_' cGM_nii.name]);
            elseif tpm_indx == 2
                input_file = fullfile(wm_nii.folder,wm_nii.name);
                output_file = fullfile(wm_nii.folder,'InverseWarped_TPMs',['inv_anLR_' wm_nii.name]);
            elseif tpm_indx == 3
                input_file = fullfile(dGM_nii.folder,dGM_nii.name);
                output_file = fullfile(dGM_nii.folder,'InverseWarped_TPMs',['inv_anLR_' dGM_nii.name]);
            else
                disp('Custom brain mask exists, then inverse transformation to subj. space is applied.')
                input_file = params.custom_brain_mask;
                [~, filename_brain] = fileparts(input_file);
                output_file = fullfile(dGM_nii.folder,'InverseWarped_TPMs',['inv_anLR_' filename_brain '.nii.gz']);
            end
    
            unix(['antsApplyTransforms -d 3 ' ...
                ' -r ' reference_file ...
                ' -n NearestNeighbor' ...                
                ' -t [' fullfile(input_affine.folder,input_affine.name) ', 1 ]' ...
                ' -t ' fullfile(input_inverse_warp.folder,input_inverse_warp.name) ...
                ' -i ' input_file ...
                ' -o ' output_file]);
        end
    end
end

end