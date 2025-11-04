function [MapROI_WMFibres, MapROI_dGMRegions] = get_lr_TPM_ROIs(path_longReg_WMFibres, path_longReg_dGMRegions)

for indx_folder = 1:2
    switch indx_folder
        case 1
            disp('Getting the common WM fibres.');
            main_dir = path_longReg_WMFibres;
            TextFile_Name = 'ROI_WmFibreList.txt';
        case 2
            disp('Getting the common dGM fibres.');
            main_dir = path_longReg_dGMRegions;
            TextFile_Name = 'ROI_dGMRegionsList.txt';
    end

    for list_indx = 1:numel(main_dir)
        ROI_List = dir(fullfile(main_dir{list_indx},'norm_anLR*.nii.gz'));

        switch indx_folder
            case 1
                isString = cellfun(@(x) isempty(regexp(x, 'norm_anLR_JHU-ICBM-labels-1_mm_\d{1,2}\.nii\.gz$', 'once')),...
                                    {ROI_List.name});
                
                filtered_files = ROI_List(isString);
            case 2
                isString = cellfun(@(x) contains(x, '_merged.nii.gz'),...
                                    {ROI_List.name});
                
                filtered_files = ROI_List(isString);
        end
    
        Full_ROIList = fullfile(main_dir{list_indx},{filtered_files.name}');
        
        % Save file list which indicates which fibre is what index - and also
        % save it as variable just in case (for plotting)
        if list_indx == 1
            roi_ref = niftiread(Full_ROIList{1});
            if indx_folder == 1
                MapROI_WMFibres = ones([size(roi_ref),length(Full_ROIList)]);
            else
                MapROI_dGMRegions = ones([size(roi_ref),length(Full_ROIList)]);
            end
            fileID = fopen(fullfile(main_dir{list_indx},TextFile_Name),'w');
        end

        for roi_list_indx = 1:length(Full_ROIList)
            roi_nii = niftiinfo(Full_ROIList{roi_list_indx});
            roi_vol = double(roi_nii.MultiplicativeScaling * ...
                (niftiread(roi_nii) + roi_nii.AdditiveOffset));
            if indx_folder == 1
                MapROI_WMFibres(:,:,:,roi_list_indx) = squeeze(MapROI_WMFibres(:,:,:,roi_list_indx)) & (roi_vol > 0.9);
            else
                MapROI_dGMRegions(:,:,:,roi_list_indx) = squeeze(MapROI_dGMRegions(:,:,:,roi_list_indx)) & (roi_vol > 0.9);
            end
            if list_indx == 1
                [~, roi_name, ~] = fileparts(Full_ROIList{roi_list_indx});
                fprintf(fileID,'%s\r\n',roi_name);
            end
        end   
        
        if list_indx == 1
            fclose(fileID);
        end
    end
end