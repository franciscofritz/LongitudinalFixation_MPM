function run_ants_nonLinearRegistration(folder_list,folder_list_out,params)

% Data preparation - the MTsat is "remasked" and copied to a
% different template folder and rigid-body transformed previous template
dates_to_remove = get_dates_to_remove(string(params.brain_name));
indx_data_transformed = apply_manual_alignment_for_ANTs_nonReg(folder_list,params);

for indx_folder = 1:numel(folder_list)   
    [~, current_data_date] = fileparts(folder_list{indx_folder});

    if any(strcmp(current_data_date,dates_to_remove))
        continue;
    end
    
    if ~exist(folder_list_out{indx_folder},'dir')
            mkdir(folder_list_out{indx_folder});
    end
    
    if any(indx_folder == indx_data_transformed)
        prefix_file = {'^tr_th.*'; '^tr_masked_th.*'; '^tr_bc_th.*'};
        mtmasked_clean = {'^tr_cleaned_masked_th.*'};
    else
        prefix_file = {'^th.*'; '^masked_th.*'; '^bc_th.*'};
        mtmasked_clean = {'^tr_masked_th.*'};
    end
    
    MTsat_Nii(indx_folder) = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[prefix_file{1} params.MPM_names{1} '.nii.*$']); 
    
    found_MTsatMasked = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[mtmasked_clean{1} params.MPM_names{1} '.nii.*$']);
    
    if isempty(found_MTsatMasked)
        MTsat_Nii_masked(indx_folder) = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[prefix_file{2} params.MPM_names{1} '.nii.*$']);  
    else   
        MTsat_Nii_masked(indx_folder) = found_MTsatMasked;  
    end    
    
    R1_Nii(indx_folder) = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[prefix_file{1} params.MPM_names{2} '.nii.gz$']); 
    R2s_Nii(indx_folder) = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[prefix_file{1} params.MPM_names{3} '.nii.gz$']); 
    A_Nii(indx_folder) = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[prefix_file{3} params.MPM_names{4} '.nii.*$']); 
    R2sError_Nii(indx_folder) = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),[prefix_file{1} params.MPM_names{5} '.nii.gz$']); 
    
    [~, outputImages{indx_folder}, ~] = fileparts(MTsat_Nii_masked{indx_folder});

    if ~exist(params.copydata_destination{indx_folder},'dir') && params.copydata
        mkdir(params.copydata_destination{indx_folder});
    end
end

fixedImages = repmat(MTsat_Nii_masked(1),numel(folder_list),1);
refList = [MTsat_Nii(1); R1_Nii(1); R2s_Nii(1); A_Nii(1); R2sError_Nii(1)];

ants_function = fullfile(pwd,'Code/antsRegistrationSyN.sh');

for indx_mpm = 1:6
    indx_folder = 1;
    if indx_mpm == 1
        unix(['cp ' MTsat_Nii_masked{1} ' ' fullfile(folder_list_out{indx_folder},['anLR_' outputImages{indx_folder} '.nii'])]);
    else
        if any(indx_mpm == [3,4,6])
            gunzip(refList{indx_mpm-1});
            [~ , output_mpm{indx_mpm-1}, ~] = fileparts(refList{indx_mpm-1});
            unix(['cp ' fullfile(folder_list{indx_folder},output_mpm{indx_mpm-1}) ' ' fullfile(folder_list_out{indx_folder},['anLR_' output_mpm{indx_mpm-1}])]);
            delete(fullfile(folder_list{indx_folder},output_mpm{indx_mpm-1}));
        else
            [~ , output_mpm{indx_mpm-1}, ~] = fileparts(refList{indx_mpm-1});
            unix(['cp ' refList{indx_mpm-1} ' ' fullfile(folder_list_out{indx_folder},['anLR_' output_mpm{indx_mpm-1} '.nii'])]);
        end
    end
end
    
for indx_folder = 2:numel(folder_list)
%     if any(indx_folder == [31,32])
%         unix([ants_function ' -d 3 ' ...
%             '-f ' fixedImages{indx_folder}...
%             ' -m ' MTsat_Nii_masked{indx_folder}...
%             ' -t b ' ...
%             ' -o ' fullfile(folder_list_out{indx_folder},['anLR_' outputImages{indx_folder}])...
%             ' -n 16']);
%         
%         gunzip(fullfile(folder_list_out{indx_folder},['anLR_' outputImages{indx_folder} 'Warped.nii.gz']));
%     end
    output_Affine = fullfile(folder_list_out{indx_folder},['anLR_' outputImages{indx_folder} '0GenericAffine.mat']);
    output_Warp = fullfile(folder_list_out{indx_folder},['anLR_' outputImages{indx_folder} '1Warp.nii.gz']);

    MPM_list = [MTsat_Nii(indx_folder); R1_Nii(indx_folder); R2s_Nii(indx_folder); A_Nii(indx_folder); R2sError_Nii(indx_folder)];

    parfor indx_mpm = 1:5
        [~ , output_mpm{indx_mpm}, ~] = fileparts(MPM_list{indx_mpm});
        unix(['antsApplyTransforms -d 3 ' ...
            ' -r ' refList{indx_mpm} ...
            ' -n BSpline' ...
            ' -t ' output_Warp ' -t ' output_Affine ...
            ' -i ' MPM_list{indx_mpm} ' -o ' fullfile(folder_list_out{indx_folder},['anLR_' output_mpm{indx_mpm} '.nii.gz'])]);
    end
end

end