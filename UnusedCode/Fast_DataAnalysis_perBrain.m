function Fast_DataAnalysis_perBrain(folder_list,folder_list_out,params)
% Here folder list is four cell directories:
% folder_list{1,1}: Contains all the LongReg images per timepoint per
% contrast
% folder_list{1,2}: Contains all the tissue classes
% folder_list{1,3}: Contains all the LongReg fibres
% folder_list{1,4}: Contains all the LongReg regions.

if ~(params.isTSavailable && params.isdGMavailable && params.isWMavailable)
    table_varNames = ["MPM-Contrast","ROI","Time","FolderName","Fixative","Threshold","AnalysisSpace",...
                      "Number_voxels","Perc_VolumeChange","Mean_Region","Sd_mean_Region",...
                      "SEM_mean_Region","Median_Region","Sd_median_Region","SEM_median_Region"];

    disp('Analysis file does not exist, so it will be created now')
    if ~exist(folder_list_out,'dir')
        mkdir(folder_list_out);
    end

    time_in_days = params.days.days_hh;
    cell_for_table_TS = [];
    cell_for_table_WMf = [];
    cell_for_table_dGMr = [];
    
    %Set up and get right-away the shrinkage and comparison in subject
    %space.
    %disp('Getting inverse-warped TPMs for MPMs in subject space.');
    %get_inverseWarped_tpms(folder_list{1}, params.wrap_folder, params.subject_space_folder, params);

    %Load the tissue probability masks here:
    % Tissue Classes
    if params.tissue_class_analysis_only
        disp('Getting TPMs for MPMs in anLR space and estimating time-common TPMs.');
        [MapTissueClasses, BrainMask] = get_TissueClasses(folder_list{1},params);
        MapTissueClasses = reshape(MapTissueClasses,[prod(size(MapTissueClasses,1:3)),size(MapTissueClasses,4:5)]);
        ListName_ForTable_TS= ["dGM";"cGM";"WM";"CSF"]';
    end
    
    % White matter fibres and deep Gray matter fibres
    if params.rois_analysis_only 
        disp('Getting common anLR deep GM regions and WM fibres.');
        [MapWmFibres, MapdGMRegions] = get_lr_TPM_ROIs(folder_list{2},folder_list{3});
        MapWmFibres = reshape(MapWmFibres,[],size(MapWmFibres,4));
        MapdGMRegions = reshape(MapdGMRegions,[],size(MapdGMRegions,4));
        
        fileID = fopen(fullfile(folder_list{2}{1},'ROI_WmFibreList.txt'),'r');
        FibreROIsName = textscan(fileID,'%s');
        ListName_ForTable_WMf = strrep(FibreROIsName{1,1},'.nii.gz','');
        fclose(fileID);
        
        fileID = fopen(fullfile(folder_list{3}{1},'ROI_dGMRegionsList.txt'),'r');
        dGMRegionsROIsName = textscan(fileID,'%s');
        ListName_ForTable_dGMr = strrep(dGMRegionsROIsName{1,1},'.nii.gz','');
        fclose(fileID);
    end

    % Get bubble mask here:
    params_bubble.Brain_Mask = BrainMask;
    if ~exist(params.tmp_path_bubbles,'dir')
        mkdir(params.tmp_path_bubbles);
    else
        rmdir(params.tmp_path_bubbles,"s");
        mkdir(params.tmp_path_bubbles);
    end
    
    params_bubble.subject_space_folder = params.subject_space_folder;
    
    disp('Getting bubble-masked brain masks in anLR and subject spaces.');
    params_bubble.sub_space_analysis = params.sub_space_analysis;
    [anLR_LocalBubbleMask, ~] = get_BubbleMasks(fullfile(folder_list{1}),params.tmp_path_bubbles,params_bubble);
    anLR_LocalBubbleMask = reshape(anLR_LocalBubbleMask,[],size(anLR_LocalBubbleMask,4));
    %sub_LocalBubbleMask = reshape(sub_LocalBubbleMask,[],size(sub_LocalBubbleMask,4));
    
    for indx_folders = 1:numel(folder_list{1})
        disp(['Analysing day: ' num2str(indx_folders) ' of ' num2str(numel(folder_list{1}))]);
        
        % Loading TPMs in anLR and subject space
        [anLR_TPM_masks, ~] = load_TPMs_for_analysis(folder_list{1}{indx_folders},...
                                          fullfile(folder_list{1}{indx_folders},'InverseWarped_TPMs'),params);
        
        % Loading MPMs in anLR and subject space (MTsat, R1 and R2s)
        if params.sub_space_analysis
            [sub_MTsat, sub_R1, sub_R2s] = load_subSpace_MPMs_for_analysis(fullfile(params.subject_space_folder{indx_folders}),...
                                                                          params.MPM_names);
        end

        [anLR_MTsat, anLR_R1, anLR_R2s, anLR_A] = load_anLR_MPMs_for_analysis(folder_list{1}{indx_folders},...
                                                                      params.MPM_names);

        for threshold_indx = 5%1:5
            threshold_value = 0.4 + 0.1*threshold_indx;
            disp(['... creating table with TPMs threshold of ' num2str(threshold_value)]);

            loop_for_table = [1*(params.tissue_class_analysis_only),[2,3]*(params.rois_analysis_only)];
            loop_for_table(loop_for_table == 0) = [];

            for ROI_indx = loop_for_table
                switch ROI_indx
                    case 1
                        disp('... ... getting the total deformation per tissue class')
                        
                        disp('... ... getting values for tissue classes');
                        Th_Map_anLR = cat(3,(anLR_TPM_masks > threshold_value) .* squeeze(anLR_LocalBubbleMask(:,indx_folders)),...
                                    squeeze((MapTissueClasses(:,:,threshold_indx) .* squeeze(anLR_LocalBubbleMask(:,indx_folders)))));
                        Th_Map_anLR_count = squeeze(sum(Th_Map_anLR,1));
                        Th_Map_anLR(Th_Map_anLR(:,:,:) == 0) = NaN;

                        if indx_folders > 1
                            params_deformation.custom_brain_mask = params.custom_brain_mask;
                            params_deformation.threshold = threshold_value;
                            [TotalVolChange_anLR_TPMs(:,1),PercVolChange_anLR_TPMs(:,1)] = estimate_total_deformation(params.wrap_folder{indx_folders}, ...
                                anLR_TPM_masks .* squeeze(anLR_LocalBubbleMask(:,indx_folders)), params_deformation);
                            [TotalVolChange_anLR_TPMs(:,2),PercVolChange_anLR_TPMs(:,2)] = estimate_total_deformation(params.wrap_folder{indx_folders}, ...
                                MapTissueClasses(:,:,threshold_indx) .* squeeze(anLR_LocalBubbleMask(:,indx_folders)), params_deformation);
                            TotalVolChange_anLR_TPMs(4,:) = 0; %CSF has not a "volume change".
                            PercVolChange_anLR_TPMs(4,:) = 0;
                        else
                            TotalVolChange_anLR_TPMs = zeros(4,2);
                            PercVolChange_anLR_TPMs = zeros(4,2);
                        end

                        if params.sub_space_analysis
                            Th_Map_sub = (sub_TPM_masks > threshold_value) .* squeeze(sub_LocalBubbleMask(:,indx_folders));
                            Th_Map_sub_count = squeeze(sum(Th_Map_sub,1))';
                            Th_Map_sub(Th_Map_sub(:,:) == 0) = NaN;
                        end

                        tissue_class_list = ListName_ForTable_TS(:);
                    case 2
                        disp('... ... getting values for white matter fibres');
                        Th_Map_anLR = (MapWmFibres .* squeeze(anLR_LocalBubbleMask(:,indx_folders)) .* BrainMask(:)) > threshold_value;
                        
                        Th_Map_anLR_count = squeeze(sum(Th_Map_anLR,1));
                        Th_Map_anLR = double(Th_Map_anLR);
                        Th_Map_anLR(Th_Map_anLR(:,:) == 0) = NaN;

                        if indx_folders > 1
                            params_deformation.custom_brain_mask = params.custom_brain_mask;
                            params_deformation.threshold = threshold_value;
                            [TotalVolChange_anLR_TPMs,PercVolChange_anLR_TPMs] = estimate_total_deformation(params.wrap_folder{indx_folders}, ...
                                MapWmFibres .* squeeze(anLR_LocalBubbleMask(:,indx_folders)), params_deformation);
                        else
                            TotalVolChange_anLR_TPMs = zeros(size(Th_Map_anLR,2),1);
                            PercVolChange_anLR_TPMs = zeros(size(Th_Map_anLR,2),1);
                        end
                        
                        tissue_class_list = ListName_ForTable_WMf;
                    case 3
                        disp('... ... getting values for deep gray matter regions');
                        Th_Map_anLR = (MapdGMRegions .*  squeeze(anLR_LocalBubbleMask(:,indx_folders)) .* BrainMask(:)) > threshold_value;
                        
                        Th_Map_anLR_count = squeeze(sum(Th_Map_anLR,1));
                        Th_Map_anLR = double(Th_Map_anLR);
                        Th_Map_anLR(Th_Map_anLR(:,:,:) == 0) = NaN;

                        if indx_folders > 1
                            params_deformation.custom_brain_mask = params.custom_brain_mask;
                            params_deformation.threshold = threshold_value;
                            [TotalVolChange_anLR_TPMs,PercVolChange_anLR_TPMs] = estimate_total_deformation(params.wrap_folder{indx_folders}, ...
                                MapdGMRegions .* squeeze(anLR_LocalBubbleMask(:,indx_folders)), params_deformation);
                        else
                            TotalVolChange_anLR_TPMs = zeros(size(Th_Map_anLR,2),1);
                            PercVolChange_anLR_TPMs = zeros(size(Th_Map_anLR,2),1);
                        end
                        
                        tissue_class_list = ListName_ForTable_dGMr;
                end
            
                for contrast_indx = 1:4
                    switch contrast_indx
                        case 1
                            contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_MTsat);
                            contrast_name = repmat("MTsat",[size(Th_Map_anLR,2),size(Th_Map_anLR,3)]);

                            if ROI_indx == 1 && params.sub_space_analysis
                                contrast_vol_sub = squeeze(Th_Map_sub .* sub_MTsat);
                                contrast_name = [contrast_name(:); repmat("MTsat",[size(contrast_vol_sub,2),1])];
                            else
                                contrast_name = contrast_name(:);
                            end

                        case 2
                            contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_R1);
                            contrast_name = repmat("R_1",[size(Th_Map_anLR,2),size(Th_Map_anLR,3)]);

                            if ROI_indx == 1 && params.sub_space_analysis
                                contrast_vol_sub = squeeze(Th_Map_sub .* sub_R1);
                                contrast_name = [contrast_name(:); repmat("R_1",[size(contrast_vol_sub,2),1])];
                            else
                                contrast_name = contrast_name(:);
                            end
                            
                        case 3
                            contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_R2s);
                            contrast_name = repmat("R_2*",[size(Th_Map_anLR,2),size(Th_Map_anLR,3)]);

                            if ROI_indx == 1 && params.sub_space_analysis
                                contrast_vol_sub = squeeze(Th_Map_sub .* sub_R2s);
                                contrast_name = [contrast_name(:); repmat("R_2*",[size(contrast_vol_sub,2),1])];
                            else
                                contrast_name = contrast_name(:);
                            end

                        case 4
                            contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_A);
                            contrast_name = repmat("A",[prod(size(Th_Map_anLR,2:3)),1]);
                    end
    
                    mean_values_anLR = squeeze(mean(contrast_vol_anLR,1,'omitnan'));
                    sd_values_anLR = squeeze(std(contrast_vol_anLR,[],1,'omitnan'));
                    sem_values_anLR = sd_values_anLR./sqrt(Th_Map_anLR_count);
                    
                    median_values_anLR = squeeze(median(contrast_vol_anLR,1,'omitnan'));
                    mad_values_anLR = 1.48 * sd_values_anLR;
                    sem_mad_values_anLR = 1.48 * sem_values_anLR;

                    size_for_table = numel(mean_values_anLR);
                    
                    if ROI_indx == 1 && contrast_indx ~= 4 && params.sub_space_analysis
                        mean_values_sub = squeeze(mean(contrast_vol_sub,1,'omitnan'))';
                        sd_values_sub = squeeze(std(contrast_vol_sub,[],1,'omitnan'))';
                        sem_values_sub = (sd_values_sub./sqrt(Th_Map_sub_count));

                        mean_values = [mean_values_anLR(:); mean_values_sub];
                        sd_values = [sd_values_anLR(:); sd_values_sub];
                        sem_values = [sem_values_anLR(:); sem_values_sub];
                        
                        median_values_sub = squeeze(median(contrast_vol_sub,1,'omitnan'))';
                        mad_values_sub = (1.48 * sd_values_sub);
                        sem_mad_values_sub = (1.48 * sem_values_sub);

                        median_values = [median_values_anLR(:); median_values_sub];
                        mad_values = [mad_values_anLR(:); mad_values_sub];
                        sem_mad_values = [sem_mad_values_anLR(:); sem_mad_values_sub]; 

                        size_for_table = size_for_table + numel(mean_values_sub);

                        tissue_class_varName = repmat(tissue_class_list,1,size(mean_values_anLR,2));
                        tissue_class_varName = [tissue_class_varName(:); tissue_class_list(1:3)];
                        BubbleMask_varName = repmat(["anLR_local", "anLR_common"],size(mean_values_anLR,1),1);
                        BubbleMask_varName = [BubbleMask_varName(:); repmat("sub_local",numel(mean_values_sub),1)];
                        TissueSize_varName = [Th_Map_anLR_count(:); Th_Map_sub_count];
                    else
                        mean_values = mean_values_anLR(:);
                        sd_values = sd_values_anLR(:);
                        sem_values = sem_values_anLR(:);

                        median_values = median_values_anLR(:);
                        mad_values = mad_values_anLR(:);
                        sem_mad_values = sem_mad_values_anLR(:); 
                        
                        if ROI_indx == 1
                            tissue_class_varName = repmat(tissue_class_list,1,size(mean_values_anLR,2));
                            tissue_class_varName = tissue_class_varName(:);
                            BubbleMask_varName = repmat(["anLR_local", "anLR_common"],size(mean_values_anLR,1),1);
                        else
                            tissue_class_varName = tissue_class_list(:);
                            BubbleMask_varName = repmat("anLR_common",size(mean_values_anLR',1),1);
                        end                            
                        BubbleMask_varName = BubbleMask_varName(:);
                        TissueSize_varName = Th_Map_anLR_count(:);
                        PercVolume_varName = PercVolChange_anLR_TPMs(:);
                    end
            
                    Time_varName = repmat(time_in_days(indx_folders),size_for_table,1);
                    Fixative_varName = repmat(params.FixativeName.TissueFixative(indx_folders),size_for_table,1);
                    Threshold_varName = repmat(threshold_value,size_for_table,1);
                    Folder_varName = repmat(params.folder_names(indx_folders),size_for_table,1);
                    
                    entry_to_append = horzcat(cellstr(contrast_name),cellstr(tissue_class_varName),num2cell(Time_varName),Folder_varName,...
                                              cellstr(Fixative_varName),num2cell(Threshold_varName),cellstr(BubbleMask_varName),num2cell(TissueSize_varName),...
                                              num2cell(PercVolume_varName),num2cell(mean_values),num2cell(sd_values),...
                                              num2cell(sem_values),num2cell(median_values),num2cell(mad_values),num2cell(sem_mad_values));
                
                    if ROI_indx == 1
                        cell_for_table_TS = [cell_for_table_TS;entry_to_append];
                    elseif ROI_indx == 2
                        cell_for_table_WMf = [cell_for_table_WMf;entry_to_append];
                    else
                        cell_for_table_dGMr = [cell_for_table_dGMr;entry_to_append];
                    end
                    clearvars contrast_vol_anLR;
                    if params.sub_space_analysis
                        clearvars  contrast_vol_sub;
                    end
                end
                clearvars Th_Map_anLR TotalVolChange_anLR_TPMs PercVolChange_anLR_TPMs;
                if params.sub_space_analysis
                    clearvars  Th_Map_sub;
                end
            end
        end
    end

    if ~params.isTSavailable && params.tissue_class_analysis_only
        disp('Table for tissue classes saved');
        TableTissue = cell2table(cell_for_table_TS,"VariableNames",table_varNames);
        save(fullfile(folder_list_out,[datestr(today,'yymmdd') '_TableSummaryMPMs_wTS.mat']),'TableTissue');
        params.TStable = fullfile(folder_list_out,[datestr(today,'yymmdd') '_TableSummaryMPMs_wTS.mat']);
    end

    if ~params.isWMavailable && params.rois_analysis_only 
        TableTissue = cell2table(cell_for_table_WMf,"VariableNames",table_varNames);
        save(fullfile(folder_list_out,[datestr(today,'yymmdd') '_TableSummaryMPMs_wWMfibres.mat']),'TableTissue');
        params.WMtable = fullfile(folder_list_out,[datestr(today,'yymmdd') '_TableSummaryMPMs_wWMfibres.mat']);
    end

    if ~params.isdGMavailable && params.rois_analysis_only
        TableTissue = cell2table(cell_for_table_dGMr,"VariableNames",table_varNames);
        save(fullfile(folder_list_out,[datestr(today,'yymmdd') '_TableSummaryMPMs_wdGMregions.mat']),'TableTissue');
        params.dGMtable = fullfile(folder_list_out,[datestr(today,'yymmdd') '_TableSummaryMPMs_wdGMregions.mat']);
    end
end

if params.tissue_class_analysis_only
    params.folder_out = folder_list_out;
    params.ListName_ForPlot= ["dGM","cGM","WM"];
    params.ROI_analysed = 'wTS';
    get_Figure_fromTable_FastMode(params.TStable,params);
end

% if params.rois_analysis_only 
%     params.ListName_ForPlot= ["cc","slf","sfof"];
%     params.ROI_analysed = 'wWMf';
%     get_Figure_fromTable_FastMode(params.WMtable,params);
%     
%     params.ListName_ForPlot= ["avg-amg_merged","avg-gpi_merged","avg-ppn_merged"];
%     params.ROI_analysed = 'wdGMr';
%     get_Figure_fromTable_FastMode(params.dGMtable,params);
% end

end
