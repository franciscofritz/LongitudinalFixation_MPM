function [MapTissue, Brain_Mask] = get_common_tissueClasses(input_folder_list,params)

    for list_indx = 1:numel(input_folder_list)
        cortGM_list = dir(fullfile(input_folder_list{list_indx},'c1*.nii'));
        wm_list = dir(fullfile(input_folder_list{list_indx},'c2*.nii'));
        deepGM_list = dir(fullfile(input_folder_list{list_indx},'c3*.nii'));
        csf_list = dir(fullfile(input_folder_list{list_indx},'c5*.nii'));

        cortGM_vol_nii = niftiinfo(fullfile(cortGM_list.folder,cortGM_list.name));
        wm_vol_nii =  niftiinfo(fullfile(wm_list.folder,wm_list.name));
        deepGM_vol_nii =  niftiinfo(fullfile(deepGM_list.folder,deepGM_list.name));
        csf_vol_nii =  niftiinfo(fullfile(csf_list.folder,csf_list.name));

        cortGM_vol = cortGM_vol_nii.MultiplicativeScaling * ...
            (double(niftiread(cortGM_vol_nii)) + cortGM_vol_nii.AdditiveOffset);
        wm_vol = wm_vol_nii.MultiplicativeScaling * ...
            (double(niftiread(wm_vol_nii)) + wm_vol_nii.AdditiveOffset);
        deepGM_vol = deepGM_vol_nii.MultiplicativeScaling * ...
            (double(niftiread(deepGM_vol_nii)) + deepGM_vol_nii.AdditiveOffset);
        csf_vol = csf_vol_nii.MultiplicativeScaling * ...
            (double(niftiread(csf_vol_nii)) + csf_vol_nii.AdditiveOffset);
        
        if list_indx == 1
            MapTissue = ones([size(cortGM_vol),4,5]);
        end

        for thr_indx = 1:5
            MapTissue(:,:,:,1,thr_indx) = MapTissue(:,:,:,1,thr_indx) & (deepGM_vol > 0.4 + 0.1*thr_indx);
            MapTissue(:,:,:,2,thr_indx) = MapTissue(:,:,:,2,thr_indx) & (cortGM_vol > 0.4 + 0.1*thr_indx);
            MapTissue(:,:,:,3,thr_indx) = MapTissue(:,:,:,3,thr_indx) & (wm_vol > 0.4 + 0.1*thr_indx);
            MapTissue(:,:,:,4,thr_indx) = MapTissue(:,:,:,4,thr_indx) & (csf_vol > 0.4 + 0.1*thr_indx);
        end
    end
    
    if isfield(params,'custom_brain_mask')
        disp("Custom brain detected and loaded.")
        brain_custom_nii = niftiinfo(params.custom_brain_mask);
        Brain_custom = double(brain_custom_nii.MultiplicativeScaling * ...
            (niftiread(brain_custom_nii) + brain_custom_nii.AdditiveOffset));
        Brain_Mask = Brain_custom == 1;
    else
        Brain_Mask = logical(sum(squeeze(MapTissue(:,:,:,:,1)),4) > 0);
    end
end