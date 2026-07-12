function summarize_tissuewise_mpm_metrics_in_template_space(input_folder_list,output_folder,params)

table_varNames = ["MPM-Contrast","ROI","Time","FolderName","Fixative","Threshold",...
                  "rV_SPM","rV_ANTs","Mean_Region","Sd_mean_Region",...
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
[commonTissueClasses, BrainMask, brain_mask_ref_mpm] = load_TPMs_for_analysis(tissue_folder);
commonTissueClasses = reshape(commonTissueClasses,[],size(commonTissueClasses,4));
ListName_ForTable_TS= ["dGM";"cGM";"WM";"CSF"]';

reference_tp_dir = fileparts(tissue_folder);
[~, reference_timepoint_folder] = fileparts(reference_tp_dir);

% Get bubble mask here:
disp('.. Estimating all bubble masks in nLR space.');
params_bubble.Brain_Mask = BrainMask;
params_bubble.brain_mask_reference_nii = brain_mask_ref_mpm;
params_bubble.reference_timepoint_folder = reference_timepoint_folder;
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
    
    for threshold_value = tissue_tpm_thresholds()
        disp(['... creating table with TPMs threshold of ' num2str(threshold_value)]);           
        disp('... ... getting values for tissue classes');
                
        Th_Map_anLR = double(squeeze((commonTissueClasses > threshold_value) .* squeeze(anLR_LocalBubbleMask(:,indx_folders))));
        Th_Map_anLR_count = squeeze(sum(Th_Map_anLR,1))';
        Th_Map_anLR(Th_Map_anLR(:,:) <= 0) = NaN;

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
            
            Time_varName = repmat(time_in_days(indx_folders),size_for_table,1);
            Fixative_varName = repmat(fixative_info(indx_folders),size_for_table,1);
            Threshold_varName = repmat(threshold_value,size_for_table,1);
            Folder_varName = repmat(folder_info(indx_folders),size_for_table,1);
            
            entry_to_append = horzcat(cellstr(contrast_name),cellstr(tissue_class_varName),num2cell(Time_varName),Folder_varName,...
                                      cellstr(Fixative_varName),num2cell(Threshold_varName),...
                                      num2cell(NaN(size_for_table,1)),num2cell(NaN(size_for_table,1)),...
                                      num2cell(mean_values),num2cell(sd_values),...
                                      num2cell(sem_values),num2cell(median_values),num2cell(mad_values),num2cell(sem_mad_values));
        
            cell_for_table_TS = [cell_for_table_TS;entry_to_append];
            clearvars contrast_vol_anLR;
        end
    end
    
    clearvars Th_Map_anLR;
end

if ~params.isTSavailable && params.tissue_class_analysis_only
    disp('Table for tissue classes saved');
    TableTissue = cell2table(cell_for_table_TS,"VariableNames",table_varNames);
    TableTissue = merge_step6_shrinkage_rv_columns(TableTissue, params);
    table_date_prefix = resolve_step6_table_date_prefix(params);
    table_output_path = fullfile(output_folder, [table_date_prefix '_TableSummaryMPMs_wTS.mat']);
    save(table_output_path,'TableTissue');
    params.TStable = table_output_path;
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

function TableTissue = merge_step6_shrinkage_rv_columns(TableTissue, params)
    if ~isfield(params, 'preprocessing_work_dir') || isempty(params.preprocessing_work_dir) || ...
            ~isfield(params, 'run_date') || isempty(params.run_date)
        warning('merge_step6_shrinkage_rv_columns:MissingPaths', ...
            'Step 6: preprocessing_work_dir or run_date not set; rV_SPM and rV_ANTs remain NaN.');
        return;
    end

    rv_paths = resolve_shrinkage_rv_tables_for_step6(params.preprocessing_work_dir, params.run_date);
    if isfield(params, 'steps_to_execute') && ~isempty(params.steps_to_execute) && ...
            ~any(is_tissue_shrinkage_step(params.steps_to_execute)) && ...
            ~strcmp(rv_paths.status, 'ok') && ~strcmp(rv_paths.status, 'partial_methods')
        warning('merge_step6_shrinkage_rv_columns:Step55Skipped', ...
            'Step 6: Step 5.5 was not run and no shrinkage tables were found; rV columns are NaN.');
    end

    if ~isempty(rv_paths.spm_path)
        TableTissue = merge_shrinkage_rv_into_mpm_table(TableTissue, rv_paths.spm_path, 'rV_SPM');
    end
    if ~isempty(rv_paths.ants_path)
        TableTissue = merge_shrinkage_rv_into_mpm_table(TableTissue, rv_paths.ants_path, 'rV_ANTs');
    end
end

function table_date_prefix = resolve_step6_table_date_prefix(params)
    if isfield(params, 'run_date') && ~isempty(params.run_date)
        table_date_prefix = char(params.run_date);
        return;
    end
    table_date_prefix = datestr(today, 'yymmdd');
end
