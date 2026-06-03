function BrainMask_anLR_lBubbleRemoved = get_BubbleMasks(path_R2sE_maps,path_tmp_results,params)

if exist(fullfile(path_tmp_results,[datestr(today,'yymmdd') '_BrainBubbleMasked_anLR.mat']),'file')
    disp('Bubble masked data exists. Loading BrainMask_anLR_lBubbleRemoved');
    load(fullfile(path_tmp_results,[datestr(today,'yymmdd') '_BrainBubbleMasked_anLR.mat']),'BrainMask_anLR_lBubbleRemoved');
else
    disp('Bubble masked data does not exists. Creating BrainMask_anLR_lBubbleRemoved and BrainMask_sub_lBubbleRemoved');
    
    for indx_folder = 1:numel(path_R2sE_maps)
        disp(['Detecting bubbles for measurement ' params.folder_names{indx_folder} ' for nLR space']);

        R2sE_anLR_file = dir(fullfile(path_R2sE_maps{indx_folder},'anLR*_ReEstimated_R2s.nii'));
        if isempty(R2sE_anLR_file)
            R2sE_anLR_file = dir(fullfile(path_R2sE_maps{indx_folder},'optAntsLR*_ReEstimated_R2s.nii'));
        end
        
        if isempty(R2sE_anLR_file)
            R2sE_anLR_file = dir(fullfile(path_R2sE_maps{indx_folder},'anLR*_ReEstimated_R2s*.nii.gz'));
            if isempty(R2sE_anLR_file)
                R2sE_anLR_file = dir(fullfile(path_R2sE_maps{indx_folder},'optAntsLR*_ReEstimated_R2s*.nii.gz'));
            end
            if ~isempty(R2sE_anLR_file)
                gunzip(fullfile(R2sE_anLR_file(1).folder,R2sE_anLR_file(1).name));
            end
            R2sE_anLR_file = dir(fullfile(path_R2sE_maps{indx_folder},'anLR*_ReEstimated_R2s*.nii'));
            if isempty(R2sE_anLR_file)
                R2sE_anLR_file = dir(fullfile(path_R2sE_maps{indx_folder},'optAntsLR*_ReEstimated_R2s*.nii'));
            end
        end

        R2sE_anLR_nii = niftiinfo(fullfile(R2sE_anLR_file(1).folder,R2sE_anLR_file(1).name));
        R2sE_anLR_Vol = R2sE_anLR_nii.MultiplicativeScaling * ...
            (double(niftiread(R2sE_anLR_nii)) + R2sE_anLR_nii.AdditiveOffset);
        %-FJv22(12.01): Otsu's approach
        R2sE_anLR_Vol_bmasked = R2sE_anLR_Vol .* params.Brain_Mask;
        % Check for nans
        R2sE_anLR_Vol_bmasked(isnan(R2sE_anLR_Vol_bmasked)) = 0;
        
        classifier_anLR_limits = multithresh(R2sE_anLR_Vol_bmasked,2);

        classified_R2sE_anLR_Vol_bmasked = imquantize(R2sE_anLR_Vol_bmasked,classifier_anLR_limits);

        BrainMask_anLR_lBubbleRemoved(:,:,:,indx_folder) = (classified_R2sE_anLR_Vol_bmasked < 3).*params.Brain_Mask;      
    end

    R2sE_anLR_nii.PixelDimensions = [R2sE_anLR_nii.PixelDimensions,1];
    R2sE_anLR_nii.ImageSize = [R2sE_anLR_nii.ImageSize,numel(path_R2sE_maps)];
    R2sE_anLR_nii.Datatype = 'double';
    R2sE_anLR_nii.BitsPerPixel = 64;
    niftiwrite(BrainMask_anLR_lBubbleRemoved,fullfile(path_tmp_results,[datestr(today,'yymmdd') '_anLR_LocalMaskswoBubbles.nii']),...
               R2sE_anLR_nii,'Compressed',true);
    save(fullfile(path_tmp_results,[datestr(today,'yymmdd') '_BrainBubbleMasked_anLR.mat']),...
        'BrainMask_anLR_lBubbleRemoved','-v7.3');
end

end