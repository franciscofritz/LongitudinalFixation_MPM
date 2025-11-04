function [FixedHydMaps, FixedHydMaps_sd] =  get_variation_fixation_modeling(R1_InVivo_MeanNorm,R2s_InVivo_MeanNorm,...
                                                                       DataStruct,PreferModels_Table,WeightR1,WeightR2s,...
                                                                       dGM_InVivo_Thr,cGM_InVivo_Thr,WM_InVivo_Thr,params)
    
R1fun_cGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
R1fun_cGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_1",...
                                     4:13));
R1fun_WM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
R1fun_WM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_1",...
                                     4:13));
R1fun_dGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
R1fun_dGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_1",...
                                     4:13));

R2sfun_cGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
R2sfun_cGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",...
                                     4:13));
R2sfun_WM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
R2sfun_WM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_2*",...
                                     4:13));
R2sfun_dGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
R2sfun_dGM_model_params = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",...
                                     4:13));

% m_params = (a,sd_a,b,sd_b,c,sd_c,d,sd_d,e,sd_e)
Generalised_ErrorPropagation = @(time,m_params) ...
    sqrt(m_params(2).^2 + (abs(1 - exp(-time./m_params(5))).*m_params(4)).^2 + ...
    (abs(m_params(3).*time/m_params(5).^2.*exp(-time./m_params(5))).*m_params(6)).^2 + ...
    (abs(1 - exp(-time./m_params(9))).*m_params(8)).^2 + ...
    (abs(m_params(7).*time.*(m_params(9) ~= 0)./(m_params(9) + (m_params(9) == 0)).^2.*exp(-time./m_params(9))).*m_params(10)).^2);

for days_indx = 25:35
    days_R1 = days_indx;
    days_R2s = days_indx;

    % Model-evaluated values are given here
    R1fun_cGM_eval = DataStruct.FittedModels_Functions{R1fun_cGM_indexes(1),R1fun_cGM_indexes(2)}(days_R1) * (1+WeightR1(2));
    R1fun_WM_eval = DataStruct.FittedModels_Functions{R1fun_WM_indexes(1),R1fun_WM_indexes(2)}(days_R1) * (1+WeightR1(1));
    R1fun_dGM_eval = DataStruct.FittedModels_Functions{R1fun_dGM_indexes(1),R1fun_dGM_indexes(2)}(days_R1) * (1+WeightR1(3));

    R2sfun_cGM_eval = DataStruct.FittedModels_Functions{R2sfun_cGM_indexes(1),R2sfun_cGM_indexes(2)}(days_R2s) * (1+WeightR2s(2));
    R2sfun_WM_eval = DataStruct.FittedModels_Functions{R2sfun_WM_indexes(1),R2sfun_WM_indexes(2)}(days_R2s) * (1+WeightR2s(1));
    R2sfun_dGM_eval = DataStruct.FittedModels_Functions{R2sfun_dGM_indexes(1),R2sfun_dGM_indexes(2)}(days_R2s) * (1+WeightR2s(3));
    
    % Error propagation of the model-evaluated values are given here.
    R1fun_cGM_sd_eval = Generalised_ErrorPropagation(days_R1,full(R1fun_cGM_model_params));
    R1fun_WM_sd_eval = Generalised_ErrorPropagation(days_R1,full(R1fun_WM_model_params));
    R1fun_dGM_sd_eval = Generalised_ErrorPropagation(days_R1,full(R1fun_dGM_model_params));

    R2sfun_cGM_sd_eval = Generalised_ErrorPropagation(days_R2s,full(R2sfun_cGM_model_params));
    R2sfun_WM_sd_eval = Generalised_ErrorPropagation(days_R2s,full(R2sfun_WM_model_params));
    R2sfun_dGM_sd_eval = Generalised_ErrorPropagation(days_R2s,full(R2sfun_dGM_model_params));

    FixedHydMaps(:,:,:,1,days_indx-24) = R1_InVivo_MeanNorm + R1fun_cGM_eval*cGM_InVivo_Thr + R1fun_WM_eval*WM_InVivo_Thr + R1fun_dGM_eval*dGM_InVivo_Thr;
    FixedHydMaps(:,:,:,2,days_indx-24) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval*cGM_InVivo_Thr + R2sfun_WM_eval*WM_InVivo_Thr + R2sfun_dGM_eval*dGM_InVivo_Thr;

    FixedHydMaps_sd(:,:,:,1,days_indx-24) = R1fun_cGM_sd_eval*cGM_InVivo_Thr + R1fun_WM_sd_eval*WM_InVivo_Thr + R1fun_dGM_sd_eval*dGM_InVivo_Thr;
    FixedHydMaps_sd(:,:,:,2,days_indx-24) = R2sfun_cGM_sd_eval*cGM_InVivo_Thr + R2sfun_WM_sd_eval*WM_InVivo_Thr + R2sfun_dGM_sd_eval*dGM_InVivo_Thr;
end