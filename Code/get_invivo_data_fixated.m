function ExVivoMaps = get_invivo_data_fixated(R1_InSitu_Mean, R1_InSitu_Std, R2s_InSitu_Mean, R2s_InSitu_Std, ...
                                                               DataStruct, dGM, WM, cGM, params)
%GET_INVIVO_DATA_FIXATED Convert in situ data to ex vivo estimates
%   This function converts in situ mean and std R1 and R2* maps to ex vivo
%   estimates using the preferred model evaluated at day 90.
%
%   Inputs:
%       R1_InSitu_Mean: Mean R1 map for in situ data
%       R1_InSitu_Std: Standard deviation R1 map for in situ data
%       R2s_InSitu_Mean: Mean R2* map for in situ data
%       R2s_InSitu_Std: Standard deviation R2* map for in situ data
%       DataStruct: Structure containing fitted models and preferred models table
%       dGM: Deep gray matter mask
%       WM: White matter mask
%       cGM: Cortical gray matter mask
%       params: Parameters structure containing corr_step3 with offsets
%
%   Outputs:
%       ExVivoMaps: Converted ex vivo maps at day 90 (R1 and R2*)

    % Get preferred models table from DataStruct
    PreferModels_Table = DataStruct.FittedPreferModels_Table;
    
    % Day 90 for ex vivo estimation
    day_90 = 90;
    
    % Get indexes for preferred models for each tissue class and contrast
    % R1 models
    R1fun_cGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
    R1fun_WM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
    R1fun_dGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
    
    % R2* models
    R2sfun_cGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
    R2sfun_WM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
    R2sfun_dGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
    
    % Get model parameters for error propagation (columns 4:13 contain parameters with sd)
    R1fun_cGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_1", 4:13));
    R1fun_WM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_1", 4:13));
    R1fun_dGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_1", 4:13));
    
    R2sfun_cGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_2*", 4:13));
    R2sfun_WM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_2*", 4:13));
    R2sfun_dGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_2*", 4:13));
    
    % Generalized error propagation function (from get_variation_fixation_modeling.m)
    % m_params = (a,sd_a,b,sd_b,c,sd_c,d,sd_d,e,sd_e)
    Generalised_ErrorPropagation = @(time,m_params) ...
        sqrt(m_params(2).^2 + (abs(1 - exp(-time./m_params(5))).*m_params(4)).^2 + ...
        (abs(m_params(3).*time/m_params(5).^2.*exp(-time./m_params(5))).*m_params(6)).^2 + ...
        (abs(1 - exp(-time./m_params(9))).*m_params(8)).^2 + ...
        (abs(m_params(7).*time.*(m_params(9) ~= 0)./(m_params(9) + (m_params(9) == 0)).^2.*exp(-time./m_params(9))).*m_params(10)).^2);
    
    % Evaluate preferred models at day 90 (ex vivo)
    R1fun_cGM_eval_day90 = DataStruct.FittedModels_Functions{R1fun_cGM_indexes(1),R1fun_cGM_indexes(2)}(day_90);
    R1fun_WM_eval_day90 = DataStruct.FittedModels_Functions{R1fun_WM_indexes(1),R1fun_WM_indexes(2)}(day_90);
    R1fun_dGM_eval_day90 = DataStruct.FittedModels_Functions{R1fun_dGM_indexes(1),R1fun_dGM_indexes(2)}(day_90);
    
    R2sfun_cGM_eval_day90 = DataStruct.FittedModels_Functions{R2sfun_cGM_indexes(1),R2sfun_cGM_indexes(2)}(day_90);
    R2sfun_WM_eval_day90 = DataStruct.FittedModels_Functions{R2sfun_WM_indexes(1),R2sfun_WM_indexes(2)}(day_90);
    R2sfun_dGM_eval_day90 = DataStruct.FittedModels_Functions{R2sfun_dGM_indexes(1),R2sfun_dGM_indexes(2)}(day_90);
    
    % Error propagation for model evaluations at day 90
    R1fun_cGM_sd_day90 = Generalised_ErrorPropagation(day_90, full(R1fun_cGM_model_params));
    R1fun_WM_sd_day90 = Generalised_ErrorPropagation(day_90, full(R1fun_WM_model_params));
    R1fun_dGM_sd_day90 = Generalised_ErrorPropagation(day_90, full(R1fun_dGM_model_params));
    
    R2sfun_cGM_sd_day90 = Generalised_ErrorPropagation(day_90, full(R2sfun_cGM_model_params));
    R2sfun_WM_sd_day90 = Generalised_ErrorPropagation(day_90, full(R2sfun_WM_model_params));
    R2sfun_dGM_sd_day90 = Generalised_ErrorPropagation(day_90, full(R2sfun_dGM_model_params));
    
    % Get offsets from params.corr_step3
    offset_R1 = params.corr_step3.R1.all.offset;
    offset_R2s = params.corr_step3.R2s.all.offset;
    
    % Get offset standard deviations if available
    if isfield(params.corr_step3.R1.all, 'offset_sd')
        offset_R1_sd = params.corr_step3.R1.all.offset_sd;
    else
        offset_R1_sd = 0;
    end
    
    if isfield(params.corr_step3.R2s.all, 'offset_sd')
        offset_R2s_sd = params.corr_step3.R2s.all.offset_sd;
    else
        offset_R2s_sd = 0;
    end
    
    % Create tissue-specific model evaluation maps at day 90
    R1_model_eval_day90 = R1fun_cGM_eval_day90 * cGM + R1fun_WM_eval_day90 * WM + R1fun_dGM_eval_day90 * dGM;
    R2s_model_eval_day90 = R2sfun_cGM_eval_day90 * cGM + R2sfun_WM_eval_day90 * WM + R2sfun_dGM_eval_day90 * dGM;
    
    % Calculate ex vivo maps: in situ mean * model evaluation (day 90) + offset
    ExVivoMaps(:,:,:,1) = R1_InSitu_Mean .* R1_model_eval_day90 + offset_R1;
    ExVivoMaps(:,:,:,2) = R2s_InSitu_Mean .* R2s_model_eval_day90 + offset_R2s;
    
    % Error propagation for the converted maps
    % For multiplication: sd(A*B) = sqrt((A*sd_B)^2 + (B*sd_A)^2)
    % For addition: sd(A*B + C) = sqrt(sd(A*B)^2 + sd_C^2)
    
    % Error propagation for model evaluation maps at day 90
    R1_model_sd_day90 = R1fun_cGM_sd_day90 * cGM + R1fun_WM_sd_day90 * WM + R1fun_dGM_sd_day90 * dGM;
    R2s_model_sd_day90 = R2sfun_cGM_sd_day90 * cGM + R2sfun_WM_sd_day90 * WM + R2sfun_dGM_sd_day90 * dGM;
    
    % Error propagation for multiplication: sd(A*B) = sqrt((A*sd_B)^2 + (B*sd_A)^2)
    % Then add offset error: sd(A*B + C) = sqrt(sd(A*B)^2 + sd_C^2)
    ExVivoMaps_sd_R1 = sqrt((R1_InSitu_Mean .* R1_model_sd_day90).^2 + (R1_model_eval_day90 .* R1_InSitu_Std).^2);
    ExVivoMaps_sd_R1 = sqrt(ExVivoMaps_sd_R1.^2 + offset_R1_sd^2);
    
    ExVivoMaps_sd_R2s = sqrt((R2s_InSitu_Mean .* R2s_model_sd_day90).^2 + (R2s_model_eval_day90 .* R2s_InSitu_Std).^2);
    ExVivoMaps_sd_R2s = sqrt(ExVivoMaps_sd_R2s.^2 + offset_R2s_sd^2);
    
    % Note: Standard deviation maps are calculated but not returned in the output.
    % If needed, they can be added to the function signature as additional outputs.
    
end
