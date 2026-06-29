function summarize_tissuewise_mpm_metrics_in_template_space(input_folder_list,output_folder,params)

table_varNames = ["MPM-Contrast","ROI","Time","FolderName","Fixative","Threshold",...
                  "Perc_VolumeChange","Mean_Region","Sd_mean_Region",...
                  "SEM_mean_Region","Median_Region","Sd_median_Region","SEM_median_Region"];

assert_output_folder_does_not_contain_inputs(input_folder_list, output_folder);

if ~exist(output_folder,'dir')
    mkdir(output_folder);
elseif ~is_existing_tissue_summary_available(params)
    rmdir(output_folder,'s');
    mkdir(output_folder);
end

% Get analysis metadata - prefer from brain_config if available
% This ensures consistency with config file
if isfield(params, 'brain_config') && isstruct(params.brain_config)
    try
        metadata = get_analysis_metadata_from_config(params.brain_config, params.time_tissue_indx);
        time_in_days = metadata.time_days;
        fixative_info = metadata.fixative;
        folder_info = metadata.folder_names;
    catch ME
        warning('Could not extract metadata from brain_config: %s. Using legacy params.', ME.message);
        % Fallback to legacy params structure
        time_in_days = params.days.days_hh(params.time_tissue_indx);
        if iscell(params.FixativeName.TissueFixative)
            fixative_info = params.FixativeName.TissueFixative(params.time_tissue_indx);
        else
            fixative_info = params.FixativeName.TissueFixative(params.time_tissue_indx);
        end
        folder_info = params.folder_names;
    end
else
    % Fallback to legacy params structure
    time_in_days = params.days.days_hh(params.time_tissue_indx);
    if iscell(params.FixativeName.TissueFixative)
        fixative_info = params.FixativeName.TissueFixative(params.time_tissue_indx);
    else
        fixative_info = params.FixativeName.TissueFixative(params.time_tissue_indx);
    end
    folder_info = params.folder_names;
end

cell_for_table_TS = [];
    
disp('. Getting datasets...')
disp('.. Getting all TPMs for MPMs in nLR space and estimating time-common TPMs.');
if isfield(params, 'reference_tissue_classes_folder') && ~isempty(params.reference_tissue_classes_folder)
    tissue_folder = params.reference_tissue_classes_folder;
else
    error(['No reference tissue_classes folder provided. ', ...
        'Run ensure_step6_reference_tissue_classes before Step 6 analysis.']);
end
if ~has_shrinkage_tpm_classes(tissue_folder)
    error('Reference tissue_classes missing c1-c3 in %s.', tissue_folder);
end
disp(['.. Using reference tissue_classes: ' tissue_folder]);
[commonTissueClasses, BrainMask] = load_TPMs_for_analysis(tissue_folder);
commonTissueClasses = reshape(commonTissueClasses,[],size(commonTissueClasses,4));
ListName_ForTable_TS= ["dGM";"cGM";"WM";"CSF"]';

% Get bubble mask here:
disp('.. Estimating all bubble masks in nLR space.');
params_bubble.Brain_Mask = BrainMask;
params_bubble.folder_names = params.folder_names;

if ~exist(params.tmp_path_bubbles,'dir')
    mkdir(params.tmp_path_bubbles);
else
    rmdir(params.tmp_path_bubbles,"s");
    mkdir(params.tmp_path_bubbles);
end

anLR_LocalBubbleMask = get_BubbleMasks(input_folder_list,params.tmp_path_bubbles,params_bubble);
anLR_LocalBubbleMask = reshape(anLR_LocalBubbleMask,[],size(anLR_LocalBubbleMask,4));

disp('.. Analysis will be done per time-point separately (to AVOID memory collapse)');
    
for indx_folders = 1:numel(input_folder_list)
    disp(['Analysing day: ' num2str(indx_folders) ' of ' num2str(numel(input_folder_list))]);

    [anLR_MTsat, anLR_R1, anLR_R2s, anLR_A] = load_anLR_MPMs_for_analysis(input_folder_list{indx_folders});
    
    for threshold_indx = 1:5
        threshold_value = 0.4 + 0.1*threshold_indx;
        disp(['... creating table with TPMs threshold of ' num2str(threshold_value)]);           
        disp('... ... getting values for tissue classes');
                
        Th_Map_anLR = double(squeeze((commonTissueClasses > threshold_value .* squeeze(anLR_LocalBubbleMask(:,indx_folders)))));
        Th_Map_anLR_count = squeeze(sum(Th_Map_anLR,1))';
        Th_Map_anLR(Th_Map_anLR(:,:) == 0) = NaN;

        %if indx_folders > 1
        %    PercVolChange_anLR_TPMs(:,1) = get_TissueShrinkage(input_folder_list{indx_folders},...
        %                                                       params.segments_for_shrinkage_estimation);
        %else
            PercVolChange_anLR_TPMs = ones(3,1);
        %end
        PercVolChange_anLR_TPMs(4,1) = 0;

        tissue_class_list = ListName_ForTable_TS(:);
            
        for contrast_indx = 1:4
            switch contrast_indx
                case 1
                    contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_MTsat);
                    contrast_name = repmat("MTsat",1,size(Th_Map_anLR,2));
                case 2
                    contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_R1);
                    contrast_name = repmat("R_1",1,size(Th_Map_anLR,2));
                case 3
                    contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_R2s);
                    contrast_name = repmat("R_2*",1,size(Th_Map_anLR,2));
                case 4
                    contrast_vol_anLR = squeeze(Th_Map_anLR .* anLR_A);
                    contrast_name = repmat("A",1,size(Th_Map_anLR,2));
            end

            contrast_name = contrast_name(:);
    
            mean_values = squeeze(mean(contrast_vol_anLR,1,'omitnan'))';
            sd_values = squeeze(std(contrast_vol_anLR,[],1,'omitnan'))';
            sem_values = sd_values./sqrt(Th_Map_anLR_count);
            
            median_values = squeeze(median(contrast_vol_anLR,1,'omitnan')');
            mad_values = squeeze(mad(contrast_vol_anLR,[],1)');
            sem_mad_values = mad_values./sqrt(Th_Map_anLR_count);
    
            size_for_table = numel(mean_values);
            
            tissue_class_varName = repmat(tissue_class_list,1,size(mean_values,2));
            tissue_class_varName = tissue_class_varName(:);       
            PercVolume_varName = PercVolChange_anLR_TPMs(:);
            
            Time_varName = repmat(time_in_days(indx_folders),size_for_table,1);
            Fixative_varName = repmat(fixative_info(indx_folders),size_for_table,1);
            Threshold_varName = repmat(threshold_value,size_for_table,1);
            Folder_varName = repmat(folder_info(indx_folders),size_for_table,1);
            
            entry_to_append = horzcat(cellstr(contrast_name),cellstr(tissue_class_varName),num2cell(Time_varName),Folder_varName,...
                                      cellstr(Fixative_varName),num2cell(Threshold_varName),...
                                      num2cell(PercVolume_varName),num2cell(mean_values),num2cell(sd_values),...
                                      num2cell(sem_values),num2cell(median_values),num2cell(mad_values),num2cell(sem_mad_values));
        
            cell_for_table_TS = [cell_for_table_TS;entry_to_append];
            clearvars contrast_vol_anLR;
        end
    end
    
    clearvars Th_Map_anLR PercVolChange_anLR_TPMs;
end

if ~params.isTSavailable && params.tissue_class_analysis_only
    disp('Table for tissue classes saved');
    TableTissue = cell2table(cell_for_table_TS,"VariableNames",table_varNames);
    save(fullfile(output_folder,[datestr(today,'yymmdd') '_TableSummaryMPMs_wTS.mat']),'TableTissue');
    params.TStable = fullfile(output_folder,[datestr(today,'yymmdd') '_TableSummaryMPMs_wTS.mat']);
end

if params.tissue_class_analysis_only
    params.folder_out = output_folder;
    params.ListName_ForPlot= ["dGM","cGM","WM"];
    params.ROI_analysed = 'wTS';
    get_Figure_fromTable_FastMode(params.TStable,params);
end

end

function assert_output_folder_does_not_contain_inputs(input_folder_list, output_folder)
% Avoid deleting TissueReg or any other parent folder that contains analysis inputs.
    output_abs = append_path_separator(get_absolute_path(output_folder));

    for i = 1:numel(input_folder_list)
        input_abs = append_path_separator(get_absolute_path(input_folder_list{i}));
        if strcmp(input_abs, output_abs) || startsWith(input_abs, output_abs)
            error(['Refusing to clear output folder because it contains an input folder: %s. ', ...
                   'Use a separate analysis output folder.'], output_folder);
        end
    end
end

function tf = is_existing_tissue_summary_available(params)
    tf = isfield(params, 'isTSavailable') && params.isTSavailable;
end

function path_with_sep = append_path_separator(path_in)
    path_with_sep = fullfile(path_in, '');
end
