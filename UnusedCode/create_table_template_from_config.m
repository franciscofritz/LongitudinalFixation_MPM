function table_template = create_table_template_from_config(brain_config, table_type)
%CREATE_TABLE_TEMPLATE_FROM_CONFIG Create table template from brain config
%
%   TABLE_TEMPLATE = create_table_template_from_config(BRAIN_CONFIG, TABLE_TYPE)
%
%   Creates a table template with proper variable names and structure
%   based on the brain configuration. This ensures consistency between
%   config file and analysis tables.
%
%   Inputs:
%       brain_config - Brain configuration structure
%       table_type - 'tissue' (default), 'WMfibres', or 'dGMregions'
%
%   Outputs:
%       table_template - Empty table with correct variable names
%
%   The template includes columns for:
%       - MPM-Contrast, ROI, Time, FolderName, Fixative, Threshold
%       - Statistical measures (Mean, Median, SD, SEM, etc.)
%
%   This template can be populated with analysis results and ensures
%   all required metadata is consistent with brain_config.

    if nargin < 2
        table_type = 'tissue';
    end
    
    % Base variable names (common to all table types)
    base_vars = ["MPM-Contrast", "ROI", "Time", "FolderName", "Fixative", "Threshold"];
    
    % Statistical variable names
    stats_vars = ["Mean_Region", "Sd_mean_Region", "SEM_mean_Region", ...
                  "Median_Region", "Sd_median_Region", "SEM_median_Region"];
    
    switch lower(table_type)
        case 'tissue'
            % Tissue class table (dGM, cGM, WM, CSF)
            table_varNames = [base_vars, "rV_SPM", "rV_ANTs", stats_vars];
            
        case 'wmfibres' | 'wm'
            % White matter fibres table
            table_varNames = [base_vars, "AnalysisSpace", "Number_voxels", ...
                            "Perc_VolumeChange", stats_vars];
            
        case 'dgmregions' | 'dgm'
            % Deep grey matter regions table
            table_varNames = [base_vars, "AnalysisSpace", "Number_voxels", ...
                            "Perc_VolumeChange", stats_vars];
            
        otherwise
            error('Unknown table_type: %s. Use ''tissue'', ''WMfibres'', or ''dGMregions''', table_type);
    end
    
    % Create empty table with correct variable names
    num_rows = 0;
    table_template = table('Size', [num_rows, length(table_varNames)], ...
                          'VariableTypes', repmat({'cell'}, 1, length(table_varNames)), ...
                          'VariableNames', cellstr(table_varNames));
    
    % Add metadata about the config
    table_template.Properties.UserData = struct();
    table_template.Properties.UserData.brain_name = brain_config.brain_name;
    table_template.Properties.UserData.config_date = datestr(now, 'yyyymmdd');
    table_template.Properties.UserData.table_type = table_type;
    table_template.Properties.UserData.folders_used = brain_config.folder_names(brain_config.analysis_folders_used);
    table_template.Properties.UserData.days_used = brain_config.days_hh(brain_config.analysis_folders_used);
    table_template.Properties.UserData.fixative_used = brain_config.fixative(brain_config.analysis_folders_used);
    
end

