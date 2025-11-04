function [InSituMaps, FixedHydMaps] =  get_invivo_data_fixated(R1_InVivo_MeanNorm,R2s_InVivo_MeanNorm,...
                                                               DataStruct,PreferModels_Table,WeightR1,WeightR2s,...
                                                               dGM_InVivo_Thr,cGM_InVivo_Thr,WM_InVivo_Thr,params)
    
    Bias_to_add = params.RMSE_Bias;

    for maps_indx = 1:2
        switch maps_indx
            case 1
                days_R1 = 0;
                days_R2s = 0;
            case 2
                days_R1 = 30;
                days_R2s = 30;
        end

        R1fun_cGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
        R1fun_cGM_eval = DataStruct.FittedModels_Functions{R1fun_cGM_indexes(1),R1fun_cGM_indexes(2)}(days_R1) * (1+WeightR1(2));
        R1fun_cGM_eval_w_pBias = (DataStruct.FittedModels_Functions{R1fun_cGM_indexes(1),R1fun_cGM_indexes(2)}(days_R1) + Bias_to_add(1,2)) * (1+WeightR1(2));
        R1fun_cGM_eval_w_nBias = (DataStruct.FittedModels_Functions{R1fun_cGM_indexes(1),R1fun_cGM_indexes(2)}(days_R1) - Bias_to_add(1,2)) * (1+WeightR1(2));

        R1fun_WM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
        R1fun_WM_eval = DataStruct.FittedModels_Functions{R1fun_WM_indexes(1),R1fun_WM_indexes(2)}(days_R1) * (1+WeightR1(1));
        R1fun_WM_eval_w_pBias = (DataStruct.FittedModels_Functions{R1fun_WM_indexes(1),R1fun_WM_indexes(2)}(days_R1) + Bias_to_add(1,3)) * (1+WeightR1(1));
        R1fun_WM_eval_w_nBias = (DataStruct.FittedModels_Functions{R1fun_WM_indexes(1),R1fun_WM_indexes(2)}(days_R1) - Bias_to_add(1,3)) * (1+WeightR1(1));
        
        R1fun_dGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_1",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
        R1fun_dGM_eval = DataStruct.FittedModels_Functions{R1fun_dGM_indexes(1),R1fun_dGM_indexes(2)}(days_R1) * (1+WeightR1(3));
        R1fun_dGM_eval_w_pBias = (DataStruct.FittedModels_Functions{R1fun_dGM_indexes(1),R1fun_dGM_indexes(2)}(days_R1) + Bias_to_add(1,1)) * (1+WeightR1(3));
        R1fun_dGM_eval_w_nBias = (DataStruct.FittedModels_Functions{R1fun_dGM_indexes(1),R1fun_dGM_indexes(2)}(days_R1) - Bias_to_add(1,1)) * (1+WeightR1(3));

        R2sfun_cGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "cGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
        R2sfun_cGM_eval = DataStruct.FittedModels_Functions{R2sfun_cGM_indexes(1),R2sfun_cGM_indexes(2)}(days_R2s) * (1+WeightR2s(2));
        R2sfun_cGM_eval_w_pBias = (DataStruct.FittedModels_Functions{R2sfun_cGM_indexes(1),R2sfun_cGM_indexes(2)}(days_R2s) + Bias_to_add(2,2)) * (1+WeightR2s(2));
        R2sfun_cGM_eval_w_nBias = (DataStruct.FittedModels_Functions{R2sfun_cGM_indexes(1),R2sfun_cGM_indexes(2)}(days_R2s) - Bias_to_add(2,2)) * (1+WeightR2s(2));
        
        R2sfun_WM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "WM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
        R2sfun_WM_eval = DataStruct.FittedModels_Functions{R2sfun_WM_indexes(1),R2sfun_WM_indexes(2)}(days_R2s) * (1+WeightR2s(1));
        R2sfun_WM_eval_w_pBias = (DataStruct.FittedModels_Functions{R2sfun_WM_indexes(1),R2sfun_WM_indexes(2)}(days_R2s) + Bias_to_add(2,3)) * (1+WeightR2s(1));
        R2sfun_WM_eval_w_nBias = (DataStruct.FittedModels_Functions{R2sfun_WM_indexes(1),R2sfun_WM_indexes(2)}(days_R2s) - Bias_to_add(2,3)) * (1+WeightR2s(1));

        R2sfun_dGM_indexes = table2array(PreferModels_Table(PreferModels_Table.("ROI") == "dGM" & PreferModels_Table.("MPM-Contrast") == "R_2*",["RowIndex_FittedModel","ColumnIndex_FittedModel"]));
        R2sfun_dGM_eval = DataStruct.FittedModels_Functions{R2sfun_dGM_indexes(1),R2sfun_dGM_indexes(2)}(days_R2s) * (1+WeightR2s(3));
        R2sfun_dGM_eval_w_pBias = (DataStruct.FittedModels_Functions{R2sfun_dGM_indexes(1),R2sfun_dGM_indexes(2)}(days_R2s) + Bias_to_add(2,1)) * (1+WeightR2s(3));
        R2sfun_dGM_eval_w_nBias = (DataStruct.FittedModels_Functions{R2sfun_dGM_indexes(1),R2sfun_dGM_indexes(2)}(days_R2s) - Bias_to_add(2,1)) * (1+WeightR2s(3));
    
        if maps_indx == 1
            InSituMaps(:,:,:,1) = R1_InVivo_MeanNorm + R1fun_cGM_eval*cGM_InVivo_Thr + R1fun_WM_eval*WM_InVivo_Thr + R1fun_dGM_eval*dGM_InVivo_Thr;
            InSituMaps(:,:,:,2) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval*cGM_InVivo_Thr + R2sfun_WM_eval*WM_InVivo_Thr + R2sfun_dGM_eval*dGM_InVivo_Thr;
            InSituMaps(:,:,:,3) = R1_InVivo_MeanNorm + R1fun_cGM_eval_w_pBias*cGM_InVivo_Thr + R1fun_WM_eval_w_pBias*WM_InVivo_Thr + R1fun_dGM_eval_w_pBias*dGM_InVivo_Thr;
            InSituMaps(:,:,:,4) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval_w_pBias*cGM_InVivo_Thr + R2sfun_WM_eval_w_pBias*WM_InVivo_Thr + R2sfun_dGM_eval_w_pBias*dGM_InVivo_Thr;       
            InSituMaps(:,:,:,5) = R1_InVivo_MeanNorm + R1fun_cGM_eval_w_nBias*cGM_InVivo_Thr + R1fun_WM_eval_w_nBias*WM_InVivo_Thr + R1fun_dGM_eval_w_nBias*dGM_InVivo_Thr;
            InSituMaps(:,:,:,6) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval_w_nBias*cGM_InVivo_Thr + R2sfun_WM_eval_w_nBias*WM_InVivo_Thr + R2sfun_dGM_eval_w_nBias*dGM_InVivo_Thr;       
        else
            FixedHydMaps(:,:,:,1) = R1_InVivo_MeanNorm + R1fun_cGM_eval*cGM_InVivo_Thr + R1fun_WM_eval*WM_InVivo_Thr + R1fun_dGM_eval*dGM_InVivo_Thr;
            FixedHydMaps(:,:,:,2) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval*cGM_InVivo_Thr + R2sfun_WM_eval*WM_InVivo_Thr + R2sfun_dGM_eval*dGM_InVivo_Thr;
            FixedHydMaps(:,:,:,3) = R1_InVivo_MeanNorm + R1fun_cGM_eval_w_pBias*cGM_InVivo_Thr + R1fun_WM_eval_w_pBias*WM_InVivo_Thr + R1fun_dGM_eval_w_pBias*dGM_InVivo_Thr;
            FixedHydMaps(:,:,:,4) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval_w_pBias*cGM_InVivo_Thr + R2sfun_WM_eval_w_pBias*WM_InVivo_Thr + R2sfun_dGM_eval_w_pBias*dGM_InVivo_Thr;
            FixedHydMaps(:,:,:,5) = R1_InVivo_MeanNorm + R1fun_cGM_eval_w_nBias*cGM_InVivo_Thr + R1fun_WM_eval_w_nBias*WM_InVivo_Thr + R1fun_dGM_eval_w_nBias*dGM_InVivo_Thr;
            FixedHydMaps(:,:,:,6) = R2s_InVivo_MeanNorm + R2sfun_cGM_eval_w_nBias*cGM_InVivo_Thr + R2sfun_WM_eval_w_nBias*WM_InVivo_Thr + R2sfun_dGM_eval_w_nBias*dGM_InVivo_Thr;
        end
    end
end