function [MTsat_vol, R1_vol, R2s_vol] = load_subSpace_MPMs_for_analysis(folder_path,MPM_names)
    prefix_images = '^tr_.*';
    MTsat_subspace_nii = cfg_getfile('FPList',folder_path,[prefix_images MPM_names{1} '.*.nii.*$']); 
    
    if isempty(MTsat_subspace_nii)
        prefix_images = '^th_.*';
        MTsat_subspace_nii = cfg_getfile('FPList',folder_path,[prefix_images MPM_names{1} '.*.nii.*$']); 
    end
    
    R1_subspace_nii = cfg_getfile('FPList',folder_path,[prefix_images MPM_names{2} '.nii.*$']); 
    R2s_subspace_nii = cfg_getfile('FPList',folder_path,[prefix_images MPM_names{3} '.*.nii.*$']); 
    
    MTsat_vol_nii = niftiinfo(fullfile(MTsat_subspace_nii{1}));
    MTsat_vol = MTsat_vol_nii.MultiplicativeScaling * ...
              (double(niftiread(MTsat_vol_nii)) + MTsat_vol_nii.AdditiveOffset);
    
    R1_vol_nii = niftiinfo(fullfile(R1_subspace_nii{1})); 
    R1_vol = R1_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(R1_vol_nii)) + R1_vol_nii.AdditiveOffset);
    
    R2s_vol_nii = niftiinfo(fullfile(R2s_subspace_nii{1}));
    R2s_vol = R2s_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(R2s_vol_nii)) + R2s_vol_nii.AdditiveOffset);

    MTsat_vol = reshape(MTsat_vol .* double(MTsat_vol > 0 & MTsat_vol < 5),[numel(MTsat_vol),1]); 
    R1_vol = reshape(R1_vol .* double(R1_vol > 0 & R1_vol < 10),[numel(R1_vol),1]);
    R2s_vol = reshape(R2s_vol .* double(R2s_vol > 0 & R2s_vol < 100),[numel(R2s_vol),1]);
end