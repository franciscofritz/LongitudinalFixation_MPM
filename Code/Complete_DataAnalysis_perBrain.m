function Complete_DataAnalysis_perBrain(folder_list,folder_list_out,params)
% Here folder list is four cell directories:
% folder_list{1,1}: Contains all the LongReg images per timepoint per
% contrast
% folder_list{1,2}: Contains all the tissue classes
% folder_list{1,3}: Contains all the LongReg fibres
% folder_list{1,4}: Contains all the LongReg regions.

if isempty(params.AllMPMs_analysis)
    disp('Analysis file does not exist, so it will be created now')
    if ~exist(folder_list_out,'dir')
        mkdir(folder_list_out);
    end

    %Load the tissue probability masks here:
    % Tissue Classes
    [MapTissueClasses, BrainMask] = get_TissueClasses(fullfile(folder_list{2}),params);
    TissueSize_tc = zeros(numel(folder_list{1}),size(MapTissueClasses,4),2);
    
    % White matter fibres and deep Gray matter fibres
    [MapWmFibres, MapdGMRegions] = get_lr_TPM_ROIs(fullfile(folder_list{3}),fullfile(folder_list{4}));
    TissueSize_wm = zeros(numel(folder_list{1}),size(MapWmFibres,4),2);
    TissueSize_dgm = zeros(numel(folder_list{1}),size(MapdGMRegions,4),2);
    
    % Variables
    MTsat_Results_TS = cell(numel(folder_list{1}),5,2);
    R1_Results_TS = cell(numel(folder_list{1}),5,2);
    R2s_Results_TS = cell(numel(folder_list{1}),5,2);
    R2sE_Results_TS = cell(numel(folder_list{1}),5,2);
    A_Results_TS = cell(numel(folder_list{1}),5,2);
    
    MTsat_Results_WMf = cell(numel(folder_list{1}),5,2);
    R1_Results_WMf = cell(numel(folder_list{1}),5,2);
    R2s_Results_WMf = cell(numel(folder_list{1}),5,2);
    R2sE_Results_WMf = cell(numel(folder_list{1}),5,2);
    A_Results_WMf = cell(numel(folder_list{1}),5,2);
    
    MTsat_Results_dGMr = cell(numel(folder_list{1}),5,2);
    R1_Results_dGMr = cell(numel(folder_list{1}),5,2);
    R2s_Results_dGMr = cell(numel(folder_list{1}),5,2);
    R2sE_Results_dGMr = cell(numel(folder_list{1}),5,2);
    A_Results_dGMr = cell(numel(folder_list{1}),5,2);
    
    % Get bubble mask here:
    params_bubble.Brain_Mask = BrainMask;
    if ~exist(params.tmp_path_bubbles,'dir')
        mkdir(params.tmp_path_bubbles);
    else
        rmdir(params.tmp_path_bubbles,"s");
        mkdir(params.tmp_path_bubbles);
    end
    
    [LocalBubbleMask, GlobalBubbleMask] = get_BubbleMasks(fullfile(folder_list{1}),params.tmp_path_bubbles,params_bubble);
    
    disp('Creating global TPMs masked by the air bubbles...')
    gb_MapTissueClasses = MapTissueClasses .* GlobalBubbleMask;
    gb_MapWmFibres = MapWmFibres .* GlobalBubbleMask .* BrainMask;
    gb_MapdGMRegions = MapdGMRegions .* GlobalBubbleMask .* BrainMask;
    
    for indx_folders = 1:numel(folder_list{1})
        disp(['Analysing day: ' num2str(indx_folders) ' of ' num2str(numel(folder_list{1}))]);
        
        if indx_folders == 1
            prefix_images = '^rtrth_.*';
        else
            prefix_images = '^aLR_.*';
        end

        MTsat_nii = cfg_getfile('FPList',fullfile(folder_list{1}{indx_folders}),[prefix_images params.MPM_names{1} '.*.nii$']); 
        if isempty(MTsat_nii)
           MTsat_nii = cfg_getfile('FPList',fullfile(folder_list{1}{indx_folders}),[prefix_images params.MPM_names{1} '.*_Warped.nii.gz$']); 
        end
        R1_nii = cfg_getfile('FPList',fullfile(folder_list{1}{indx_folders}),[prefix_images params.MPM_names{2} '.nii$']); 
        R2s_nii = cfg_getfile('FPList',fullfile(folder_list{1}{indx_folders}),[prefix_images params.MPM_names{3} '.*.nii$']); 
        A_nii = cfg_getfile('FPList',fullfile(folder_list{1}{indx_folders}),[prefix_images params.MPM_names{4} '.nii$']); 
        R2sE_nii = cfg_getfile('FPList',fullfile(folder_list{1}{indx_folders}),[prefix_images params.MPM_names{5} '.nii$']); 
        
        MTsat_img = acid_read_vols(spm_vol(MTsat_nii{:}),spm_vol(MTsat_nii{:}),1);
        R1_img = acid_read_vols(spm_vol(R1_nii{:}),spm_vol(R1_nii{:}),1);
        R2s_img = acid_read_vols(spm_vol(R2s_nii{:}),spm_vol(R2s_nii{:}),1);
        A_img = acid_read_vols(spm_vol(A_nii{:}),spm_vol(A_nii{:}),1);
        R2sE_img = reshape(acid_read_vols(spm_vol(R2sE_nii{:}),spm_vol(R2sE_nii{:}),1),[numel(MTsat_img),1]);
        
        MTsat_img = reshape(MTsat_img .* double(MTsat_img > 0 & MTsat_img < 5),[numel(MTsat_img),1]); 
        R1_img = reshape(R1_img .* double(R1_img > 0 & R1_img < 10),[numel(R1_img),1]);
        R2s_img = reshape(R2s_img .* double(R2s_img > 0 & R2s_img < 100),[numel(R2s_img),1]);
        A_img = reshape(A_img .* double(A_img > 0 & A_img < 10000),[numel(A_img),1]);
        
        for threshold_indx = 1:5 
            threshold_value = 0.4 + 0.1*threshold_indx;
            disp(['... with TPMs threshold of ' num2str(threshold_value)]);
    
            Th_MapTissue = cat(5,(MapTissueClasses > threshold_value) .* squeeze(LocalBubbleMask(:,:,:,indx_folders)),...
                                squeeze(gb_MapTissueClasses > threshold_value));
            
            if threshold_indx == 1 && indx_folders == 1
                matrix_size(1,:) = size(Th_MapTissue);
            end
            
            Th_MapTissue = reshape(permute(Th_MapTissue,[1,2,3,5,4]),[prod(matrix_size(1,1:3)),matrix_size(1,4:5)]);

            MTsat_res = mat2cell(Th_MapTissue .* MTsat_img,prod(matrix_size(1,1:3)),matrix_size(1,4),ones(1,matrix_size(1,5)));                          
            MTsat_Results_TS(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), MTsat_res, 'UniformOutput', false);
            clear MTsat_res;
            
            R1_res = mat2cell(Th_MapTissue .* R1_img,prod(matrix_size(1,1:3)),matrix_size(1,4),ones(1,matrix_size(1,5)));
            R1_Results_TS(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R1_res, 'UniformOutput', false);
            clear R1_res;

            R2s_res = mat2cell(Th_MapTissue .* R2s_img,prod(matrix_size(1,1:3)),matrix_size(1,4),ones(1,matrix_size(1,5)));
            R2s_Results_TS(indx_folders,threshold_indx,:) = ...    
                cellfun(@(x) sparse(x), R2s_res, 'UniformOutput', false);
            clear R2s_res;

            A_res = mat2cell(Th_MapTissue .* A_img,prod(matrix_size(1,1:3)),matrix_size(1,4),ones(1,matrix_size(1,5)));
            A_Results_TS(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), A_res, 'UniformOutput', false);
            clear A_res;

            R2sE_res = mat2cell(Th_MapTissue .* R2sE_img,prod(matrix_size(1,1:3)),matrix_size(1,4),ones(1,matrix_size(1,5)));
            R2sE_Results_TS(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R2sE_res, 'UniformOutput', false);
            clear R2sE_res;

            for indx_tc = 1:size(Th_MapTissue,2)
                TissueSize_tc(indx_folders,indx_tc,:) = cat(3,nnz(squeeze(Th_MapTissue(:,indx_tc,1))),...
                                                        nnz(squeeze(Th_MapTissue(:,indx_tc,2))));
            end
            
            clear 'Th_MapTissue';
    
            Th_MapWmFibres = cat(5,(MapWmFibres > threshold_value) .* squeeze(LocalBubbleMask(:,:,:,indx_folders)),...
                                squeeze(gb_MapWmFibres > threshold_value));

            if threshold_indx == 1 && indx_folders == 1
                matrix_size(2,:) = size(Th_MapWmFibres);
            end

            Th_MapWmFibres = reshape(permute(Th_MapWmFibres,[1,2,3,5,4]),[prod(matrix_size(2,1:3)),matrix_size(2,4:5)]);
                                                          
            MTsat_res = mat2cell(Th_MapWmFibres .* MTsat_img, prod(matrix_size(2,1:3)),matrix_size(2,4),ones(1,matrix_size(2,5)));
            MTsat_Results_WMf(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), MTsat_res, 'UniformOutput', false);
            clear MTsat_res;

            R1_res = mat2cell(Th_MapWmFibres .* R1_img, prod(matrix_size(2,1:3)),matrix_size(2,4),ones(1,matrix_size(2,5)));
            R1_Results_WMf(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R1_res, 'UniformOutput', false);
            clear R1_res;

            R2s_res = mat2cell(Th_MapWmFibres .* R2s_img, prod(matrix_size(2,1:3)),matrix_size(2,4),ones(1,matrix_size(2,5)));
            R2s_Results_WMf(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R2s_res, 'UniformOutput', false);
            clear R2s_res;

            A_res = mat2cell(Th_MapWmFibres .* A_img, prod(matrix_size(2,1:3)),matrix_size(2,4),ones(1,matrix_size(2,5)));
            A_Results_WMf(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), A_res, 'UniformOutput', false);
            clear A_res;

            R2sE_res = mat2cell(Th_MapWmFibres .* R2sE_img, prod(matrix_size(2,1:3)),matrix_size(2,4),ones(1,matrix_size(2,5)));
            R2sE_Results_WMf(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R2sE_res, 'UniformOutput', false);
            clear R2sE_res;

            for indx_wm = 1:size(Th_MapWmFibres,2)
                TissueSize_wm(indx_folders,indx_wm,:) = cat(2,nnz(squeeze(Th_MapWmFibres(:,indx_wm,1))),...
                                                        nnz(squeeze(Th_MapWmFibres(:,indx_wm,2))));
            end
    
            clear 'Th_MapWmFibres';
    
            Th_MapdGMRegions = cat(5,(MapdGMRegions > threshold_value) .* squeeze(LocalBubbleMask(:,:,:,indx_folders)),...
                                squeeze(gb_MapdGMRegions > threshold_value));

            if threshold_indx == 1 && indx_folders == 1
                matrix_size(3,:) = size(Th_MapdGMRegions);
            end

            Th_MapdGMRegions = reshape(permute(Th_MapdGMRegions,[1,2,3,5,4]),[prod(matrix_size(3,1:3)),matrix_size(3,4:5)]);

            MTsat_res = mat2cell(Th_MapdGMRegions .* MTsat_img, prod(matrix_size(3,1:3)),matrix_size(3,4),ones(1,matrix_size(3,5)));
            MTsat_Results_dGMr(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), MTsat_res, 'UniformOutput', false);
            clear MTsat_res;

            R1_res = mat2cell(Th_MapdGMRegions .* R1_img, prod(matrix_size(3,1:3)),matrix_size(3,4),ones(1,matrix_size(3,5)));
            R1_Results_dGMr(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R1_res, 'UniformOutput', false);
            clear R1_res;
            
            R2s_res = mat2cell(Th_MapdGMRegions .* R2s_img, prod(matrix_size(3,1:3)),matrix_size(3,4),ones(1,matrix_size(3,5)));
            R2s_Results_dGMr(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R2s_res, 'UniformOutput', false);
            clear R2s_res;

            A_res = mat2cell(Th_MapdGMRegions .* A_img, prod(matrix_size(3,1:3)),matrix_size(3,4),ones(1,matrix_size(3,5)));
            A_Results_dGMr(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), A_res, 'UniformOutput', false);
            clear A_res;

            R2sE_res = mat2cell(Th_MapdGMRegions .* R2sE_img, prod(matrix_size(1,1:3)),matrix_size(3,4),ones(1,matrix_size(3,5)));
            R2sE_Results_dGMr(indx_folders,threshold_indx,:) = ...
                cellfun(@(x) sparse(x), R2sE_res, 'UniformOutput', false);
            clear R2sE_res;

            for indx_dgm = 1:size(Th_MapdGMRegions,2)
                TissueSize_dgm(indx_folders,indx_dgm,:) = cat(2,nnz(squeeze(Th_MapdGMRegions(:,indx_dgm,1))),...
                                                            nnz(squeeze(Th_MapdGMRegions(:,indx_dgm,2))));
            end
    
            clear 'Th_MapdGMRegions';
        end
    end
    
    save(fullfile(folder_list_out,[datestr(today,'yymmdd') '_AllMPM_wTS_wWMf_wdGMr.mat']),...
        'MTsat_Results_TS','R1_Results_TS','R2s_Results_TS','R2sE_Results_TS','A_Results_TS',...
        'MTsat_Results_WMf','R1_Results_WMf','R2s_Results_WMf','R2sE_Results_WMf','A_Results_WMf',...
        'MTsat_Results_dGMr','R1_Results_dGMr','R2s_Results_dGMr','R2sE_Results_dGMr','A_Results_dGMr',...
        'TissueSize_tc','TissueSize_wm','TissueSize_dgm','LocalBubbleMask','GlobalBubbleMask','matrix_size','-v7.3');
else
    disp('Analysis file exists; therefore the following file located in...');
    disp(fullfile(folder_list_out,params.AllMPMs_analysis{:}));
    disp('... will be loaded.');
    load(fullfile(folder_list_out,params.AllMPMs_analysis{:}));
end

params.folder_out = folder_list_out;
params.ListName_ForTable= ["dGM","cGM","WM","cerebGM","cerebWM"]';
params.ListName_ForPlot= ["dGM","cGM","WM"];
params.TableName = [datestr(today,'yymmdd') '_TableSummaryMPMs_wTS.mat'];
params.ROI_analysed = 'wTS';
params.tissue_size = TissueSize_tc;
get_TableSummary_and_Figure(MTsat_Results_TS,R1_Results_TS,R2s_Results_TS,...
                            R2sE_Results_TS,A_Results_TS,params);
delete *_Results_TS

fileID = fopen(fullfile(folder_list{3},'ROI_WmFibreList.txt'),'r');
FibreROIsName = textscan(fileID,'%s');
params.ListName_ForTable = strrep(FibreROIsName{1,1},'.nii','');
params.ListName_ForPlot= ["cc","slf","sfof"];
params.TableName = [datestr(today,'yymmdd') '_TableSummaryMPMs_wWMfibres.mat'];
params.ROI_analysed = 'wWMf';
params.tissue_size = TissueSize_wm;
get_TableSummary_and_Figure(MTsat_Results_WMf,R1_Results_WMf,R2s_Results_WMf,...
                            R2sE_Results_WMf,A_Results_WMf,params); % For WM
delete *_Results_WMf

fileID = fopen(fullfile(folder_list{4},'ROI_dGMRegionsList.txt'),'r');
dGMRegionsROIsName = textscan(fileID,'%s');
params.ListName_ForTable = strrep(dGMRegionsROIsName{1,1},'.nii','');
params.ListName_ForPlot= ["avg-amg_merged","avg-gpi_merged","avg-ppn_merged"];
params.TableName = [datestr(today,'yymmdd') '_TableSummaryMPMs_wdGMregions.mat'];
params.ROI_analysed = 'wdGMr';
params.tissue_size = TissueSize_dgm;
get_TableSummary_and_Figure(MTsat_Results_dGMr,R1_Results_dGMr,R2s_Results_dGMr,...
                            R2sE_Results_dGMr,A_Results_dGMr,params); % For dGM
delete *_Results_sGMr
end
