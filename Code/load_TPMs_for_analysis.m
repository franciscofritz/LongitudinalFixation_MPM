function [anLR_masks, BrainMask] = load_TPMs_for_analysis(input_folder_segments)

    cGM_nii = dir(fullfile(input_folder_segments,'c1*.nii.gz'));
    wm_nii = dir(fullfile(input_folder_segments,'c2*.nii.gz'));
    dGM_nii = dir(fullfile(input_folder_segments,'c3*.nii.gz'));
    sol_nii = dir(fullfile(input_folder_segments,'c5*.nii.gz'));

    dGM_vol_nii = niftiinfo(fullfile(dGM_nii.folder,dGM_nii.name));
    anLR_masks(:,:,:,1) = dGM_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(dGM_vol_nii)) + dGM_vol_nii.AdditiveOffset);
    cGM_vol_nii = niftiinfo(fullfile(cGM_nii.folder,cGM_nii.name));
    anLR_masks(:,:,:,2) = cGM_vol_nii.MultiplicativeScaling * ...
              (double(niftiread(cGM_vol_nii)) + cGM_vol_nii.AdditiveOffset);
    wm_vol_nii = niftiinfo(fullfile(wm_nii.folder,wm_nii.name)); 
    anLR_masks(:,:,:,3) = wm_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(wm_vol_nii)) + wm_vol_nii.AdditiveOffset);
    sol_vol_nii = niftiinfo(fullfile(sol_nii.folder,sol_nii.name));
    anLR_masks(:,:,:,4) = sol_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(sol_vol_nii)) + sol_vol_nii.AdditiveOffset);
    
    BrainMask = sum(anLR_masks,4) > 0.9;
end