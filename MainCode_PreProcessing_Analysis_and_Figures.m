% Main Code LongitudinalCoregistration and Analysis of the ex vivo human
% brains.
clc; clear; close all;
addpath(genpath(fullfile(pwd,'Code')));

analysis_folder_name = '260108_Analysis';%'250515_TissueReg'; % Mandatory folder in all loaded brain folders.
analyzed_data_folders = find_analyzed_data_folders(analysis_folder_name);

run_preprocessing_response = input('Is it preprocessing required? [y]: ','s');

if should_run_step(run_preprocessing_response)
    disp('Preprocessing starting...');
    preprocessing_options = build_preprocessing_options();
    for brain_index = 1:numel(analyzed_data_folders)
        brain_folder = fileparts(analyzed_data_folders{brain_index});
        disp(['Starting preprocessing for ' brain_folder]);
        run_longitudinal_preprocessing_pipeline(brain_folder, preprocessing_options);
        close all;
    end
end

%corr_Brain1 = voxelwise_corr_PFA_first_vs_day90(fullfile(pwd,'Brain1'));

%brain_list = {fullfile(pwd,'Brain1'), fullfile(pwd,'Brain3'), ...
%               fullfile(pwd,'Brain5'), fullfile(pwd,'Brain6')};
%corr_all_90 = voxelwise_corr_PFA_first_vs_day90(brain_list);

update_spm_relative_volume_tables(analyzed_data_folders);

run_results_response = input('Run the figures/rest of analysis? [y]: ','s');

if should_run_step(run_results_response)
    disp(['It is assumed that the folder Analysis, together with all the' ...
        ' tables are available for this step']);
    
    if ~exist(fullfile(pwd,'Results'),'dir')
        mkdir(fullfile(pwd,'Results'));
    end

    analysis_options = build_tissue_stage_analysis_options(analyzed_data_folders);
    fitted_params_path = fullfile(analysis_options.output_results, ...
        [datestr(today,'yymmdd') '_Fitted_Params.mat']);
    
    if ~exist(fitted_params_path,"file")
       Fitted_Params = run_tissue_stage_analysis_and_figures(analyzed_data_folders, analysis_options);
       save(fitted_params_path,"Fitted_Params");
    else
       load(fitted_params_path);
    end

    % Note: get_microstructure_from_pipeline_reduced was removed for journal submission
    % as it required WM fibre and dGM region analysis which has been removed from the pipeline
    % disp('Microstructure analysis skipped - requires WM/dGM data which has been removed for journal submission');
end

function analyzed_data_folders = find_analyzed_data_folders(analysis_folder_name)
    folder_query.GetSubfolder_List = 1;
    folder_query.FolderName = analysis_folder_name;
    folder_query.onlyfolder = 0;
    [~, analyzed_data_folders] = get_FileandFoldersList(folder_query);
end

function run_step = should_run_step(user_response)
    run_step = isempty(user_response) || strcmp(user_response,'y');
end

function preprocessing_options = build_preprocessing_options()
    preprocessing_options.clean_tmp_dir = 1;
    preprocessing_options.steps_to_execute = 6;
    preprocessing_options.analysis_date = '260108';
    preprocessing_options.analyse_only = [];
    preprocessing_options.tissue_class_analysis_only = 1;
    preprocessing_options.sub_space_analysis = 0;
end

function update_spm_relative_volume_tables(analyzed_data_folders)
    for brain_index = 1:numel(analyzed_data_folders)
        analysis_folder = analyzed_data_folders{brain_index};
        table_brain = dir(fullfile(analysis_folder,'*_TableSummaryMPMs_wTS.mat'));
        load(fullfile(table_brain.folder,table_brain.name),'TableTissue');
        full_table = TableTissue;
        mpm_contrasts = unique(full_table.("MPM-Contrast"));
        table_rV_SPM = dir(fullfile(fileparts(analysis_folder),'*rVSPM*.mat'));
        if isempty(table_rV_SPM)
            continue;
        end
        disp(['rV SPM data found for ' fileparts(analysis_folder) '. Updating...']);
        load(fullfile(table_rV_SPM.folder,table_rV_SPM.name),'TableTissue');
        spm_table = TableTissue;

        for mpm_index = 1:numel(mpm_contrasts)
            mpm_rows = ismember(full_table.("MPM-Contrast"),mpm_contrasts{mpm_index});
            contrast_table = full_table(mpm_rows,:);
            
            [matched_rows, matched_locations] = ismember( ...
                string(contrast_table.FolderName) + "_" + string(contrast_table.ROI), ...
                string(spm_table.FolderName)  + "_" + string(spm_table.ROI) );

            contrast_table.rV_SPM(matched_rows) = spm_table.rV_SPM(matched_locations(matched_rows));
            full_table.rV_SPM(mpm_rows) = contrast_table.rV_SPM;
        end

        TableTissue = full_table;
        save(fullfile(analysis_folder,[datestr(today,'yymmdd') '_TableSummaryMPMs_UPDATED_wTS.mat']),'TableTissue');
    end
end

function analysis_options = build_tissue_stage_analysis_options(analyzed_data_folders)
    analysis_options.output_results = fullfile(pwd,'Results');
    analysis_options.invivo_path = {fullfile(pwd,'Code/InVivo_3T');...
                                   fullfile(pwd,'Code/ExVivo_3T_7T')};
    analysis_options.stats = 'Median';
    analysis_options.MaxTimeAnalysis = 150;
    analysis_options.threshold_tissue = 0.9;
    [~, brain_list] = fileparts(fileparts(analyzed_data_folders)); 
    analysis_options.data_to_remove = get_dates_to_remove(string(brain_list));
end


