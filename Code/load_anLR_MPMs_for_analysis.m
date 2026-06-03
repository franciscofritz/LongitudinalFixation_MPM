function [MTsat_vol, R1_vol, R2s_vol, A_vol] = load_anLR_MPMs_for_analysis(folder_path)
    
    mtsat_file = first_matching_file(folder_path, {'anLR_*MTsat.nii.gz', 'optAntsLR_*MTsat.nii.gz'});
    r1_file = first_matching_file(folder_path, {'anLR_*R1.nii.gz', 'optAntsLR_*R1.nii.gz'});
    r2s_file = first_matching_file(folder_path, {'anLR_*R2s_OLS.nii.gz', 'optAntsLR_*R2s_OLS.nii.gz'});
    a_file = dir(fullfile(folder_path,'anLR_bc*A.nii.gz'));
    if isempty(a_file)
        a_file = dir(fullfile(folder_path,'optAntsLR_bc*A.nii.gz'));
    end

    MTsat_vol_nii = niftiinfo(fullfile(mtsat_file.folder,mtsat_file.name));
    MTsat_vol = MTsat_vol_nii.MultiplicativeScaling * ...
              (double(niftiread(MTsat_vol_nii)) + MTsat_vol_nii.AdditiveOffset);
    
    R1_vol_nii = niftiinfo(fullfile(r1_file.folder,r1_file.name)); 
    R1_vol = R1_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(R1_vol_nii)) + R1_vol_nii.AdditiveOffset);
    
    R2s_vol_nii = niftiinfo(fullfile(r2s_file.folder,r2s_file.name));
    R2s_vol = R2s_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(R2s_vol_nii)) + R2s_vol_nii.AdditiveOffset);

    A_vol_nii = niftiinfo(fullfile(a_file.folder,a_file.name));
    A_vol = A_vol_nii.MultiplicativeScaling * ...
             (double(niftiread(A_vol_nii)) + A_vol_nii.AdditiveOffset);

    MTsat_vol = reshape(MTsat_vol .* double(MTsat_vol > 0 & MTsat_vol < 5),[numel(MTsat_vol),1]); 
    R1_vol = reshape(R1_vol .* double(R1_vol > 0 & R1_vol < 10),[numel(R1_vol),1]);
    R2s_vol = reshape(R2s_vol .* double(R2s_vol > 0 & R2s_vol < 100),[numel(R2s_vol),1]);
    A_vol = reshape(A_vol .* double(A_vol > 0 & A_vol < 10000),[numel(A_vol),1]);
end

function file = first_matching_file(folder_path, patterns)
    file = [];
    for k = 1:numel(patterns)
        file = dir(fullfile(folder_path, patterns{k}));
        if ~isempty(file)
            file = file(1);
            return;
        end
    end
end