function percent_vol_change = get_TissueShrinkage(input_folder_combJac,input_folder_segments)

cGM_path = dir(fullfile(input_folder_segments,'c1*.nii'));
WM_path = dir(fullfile(input_folder_segments,'c2*.nii'));
dGM_path = dir(fullfile(input_folder_segments,'c3*.nii'));

cGM_nii = niftiinfo(fullfile(cGM_path.folder,cGM_path.name));
cGM_vol = cGM_nii.MultiplicativeScaling * ...
          (double(niftiread(cGM_nii)) + cGM_nii.AdditiveOffset);

wm_nii = niftiinfo(fullfile(WM_path.folder,WM_path.name));
wm_vol = wm_nii.MultiplicativeScaling * ...
          (double(niftiread(wm_nii)) + wm_nii.AdditiveOffset);

dGM_nii = niftiinfo(fullfile(dGM_path.folder,dGM_path.name));
dGM_vol = dGM_nii.MultiplicativeScaling * ...
          (double(niftiread(dGM_nii)) + dGM_nii.AdditiveOffset);
    
combinedJac_path = dir(fullfile(input_folder_combJac,'j_JacDet*nii'));
combJac_nii = niftiinfo(fullfile(combinedJac_path.folder,combinedJac_path.name));
combJac_vol = combJac_nii.MultiplicativeScaling * ...
          (double(niftiread(combJac_nii)) + combJac_nii.AdditiveOffset);

cGM_shrink = mean(combJac_vol(cGM_vol(:) > 0.8));
wm_shrink = mean(combJac_vol(wm_vol(:) > 0.8));
dGM_shrink = mean(combJac_vol(dGM_vol(:) > 0.8));

percent_vol_change = [dGM_shrink; cGM_shrink; wm_shrink];

end