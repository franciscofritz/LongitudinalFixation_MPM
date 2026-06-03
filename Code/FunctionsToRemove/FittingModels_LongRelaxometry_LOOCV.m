function [table_mean_results,function_mean_fitted,...
    table_all_results, function_all_fitted] = FittingModels_LongRelaxometry_LOOCV(xdata_cell,ydata_cell,params)
    
    table_varNames = ["MPM-Contrast","ROI","Model","Model_offset",...
                      "Model_offset_sd","Model_ShortRatio","Model_ShortRatio_sd",...
                      "Model_ShortTime","Model_ShortTime_sd","Model_LongRatio",...
                      "Model_LongRatio_sd","Model_LongTime","Model_LongTime_sd",...
                      "SSE","nMAE","R-squared","BIC","dBIC_toIY","RowIndex_FittedModel","ColumnIndex_FittedModel",...
                      "MeanDifference_AvgInSitu","SdDifference_AvgInSitu","BrainRemovedInFitting"];
    
    table_mean_varNames = ["MPM-Contrast","ROI","Model","Model_mean_offset",...
                           "Model_mean_sd_offset","Model_mean_ShortRatio","Model_mean_sd_ShortRatio",...
                           "Model_mean_ShortTime","Model_mean_sd_ShortTime","Model_mean_LongRatio",...
                           "Model_mean_sd_LongRatio","Model_mean_LongTime","Model_mean_sd_LongTime",...
                           "mean_SSE","mean_sd_SSE","mean_BIC","mean_sd_BIC","mean_dBIC_toIY","mean_sd_dBIC_toIY",...
                           "RowIndex_FittedModel","ColumnIndex_FittedModel"];

    aux_for_averaging = [];
    raw_table = [];
    raw_mean_table = [];
    
    for fit_index = 1:numel(ydata_cell)
        xdata = xdata_cell{fit_index};
        ydata = ydata_cell{fit_index};
        BrainList = params.Brain_names_LLOC{fit_index};

        if isfield(params,'time_threshold')
            time_to_remove = find(xdata > params.time_threshold);
            xdata(time_to_remove) = [];
            ydata(time_to_remove,:) = [];
            BrainList(time_to_remove) = [];
        end
    
        for tissue_indx = 1:size(ydata,2)
            Tissue = params.Tissue_Classes(tissue_indx);
            options = optimoptions("lsqnonlin","MaxFunctionEvaluations",1e+04,"MaxIterations",1000);
                
            for model_indx = 1:3

                [fun_type,initial_x,nparams,model_name,lb,ub] = get_model(model_indx);
                
                unique_brain = unique(BrainList);
                                
                for indx_brain = 1:(numel(unique_brain) + 1)
                    if indx_brain == (numel(unique_brain) + 1)
                        xdata_to_fit = xdata;
                        ydata_to_fit = ydata(:,tissue_indx);
                        str_brain_table = "None";
                        disp('Fitting all data');
                    else
                        brain_to_remove = strcmp(BrainList,unique_brain(indx_brain));
                        xdata_to_fit = xdata(~brain_to_remove);
                        xdata_to_test = xdata(brain_to_remove);
                        ydata_to_fit = ydata(~brain_to_remove,tissue_indx);
                        ydata_to_test = ydata(brain_to_remove,tissue_indx);
                        str_brain_table = unique_brain(indx_brain);
                        disp(["Fitting all times points except the ones from " unique_brain(indx_brain)]);
                    end

                    fun_min = @(x) fun_type(x,xdata_to_fit) - ydata_to_fit;

                    [funmin_fit,SSE,residual,~,~,~,jacob_fit] = lsqnonlin(fun_min,initial_x,lb,ub,options);
        
                    % The first term is the function "evaluated" with the fitted
                    % parameters
                    if ~any(strcmp(unique_brain,"Brain2")) && indx_brain > 1
                        indx_brain = indx_brain + 1;
                    end
                    
                    function_all_fitted{model_indx,tissue_indx + 3*(fit_index-1),indx_brain} = @(x) fun_type(funmin_fit,x);
                        
                    % The third term are the sd of the fitted parameters
                    funmin_fit_sd = sqrt(diag(SSE/(length(xdata_to_fit)-nparams)*inv(jacob_fit'*jacob_fit)));
                    
                    estimated_BIC(model_indx,indx_brain) = length(xdata_to_fit)*log(SSE/length(xdata_to_fit)) + nparams*log(length(xdata_to_fit));
                    
                    deltaBIC = estimated_BIC(model_indx,indx_brain)-estimated_BIC(1,indx_brain);
                    
                    SS_residual = sum((ydata_to_test - fun_type(funmin_fit,xdata_to_test)).^2);
                    SS_total = sum((ydata_to_test - mean(ydata_to_test)).^2);
                    %-FJv22(21.11): Short and long times (+sd) must be saved as
                    %reciprocal values of the fitted parameters. For sd, error
                    %propagation is used.
                    entry_to_append = {params.MPM_names{fit_index},Tissue,model_name,...
                                       funmin_fit(1),funmin_fit_sd(1),... %Offset
                                       funmin_fit(2),funmin_fit_sd(2),... %Short fixative ratio
                                       1/funmin_fit(3),abs(funmin_fit_sd(3)/(funmin_fit(3))^2)}; %Short fixative time
                    
                    if length(funmin_fit) == 3
                        entry_to_append = horzcat(entry_to_append,{0,0,0,0,SSE,mean(abs(residual))/mean(ydata_to_fit),...
                                                                   (1-SS_residual/SS_total),estimated_BIC(model_indx,indx_brain),deltaBIC,...
                                                                   model_indx,tissue_indx + 3*(fit_index-1)});
                    else
                        entry_to_append = horzcat(entry_to_append,{funmin_fit(4),funmin_fit_sd(4),... % Long fixative ratio
                                           1/funmin_fit(5),abs(funmin_fit_sd(5)/(funmin_fit(5))^2),... % Long fixative time
                                           SSE,mean(abs(residual))/mean(ydata_to_fit),...
                                           (1-SSE/SS_total),...
                                           estimated_BIC(model_indx,indx_brain),deltaBIC,...
                                           model_indx,tissue_indx + 3*(fit_index-1)});
                    end
        
                    if isfield(params,"IScomparison_mean") && isfield(params,"IScomparison_sd")
                        mean_difference = funmin_fit(1)/params.IScomparison_mean{fit_index}(tissue_indx) - 1;
                        sd_difference = (mean_difference + 1)*sqrt((params.IScomparison_sd{fit_index}(tissue_indx)/params.IScomparison_mean{fit_index}(tissue_indx))^2 ...
                                        + (funmin_fit_sd(1)/funmin_fit(1))^2);
                        entry_to_append = horzcat(entry_to_append,{mean_difference,sd_difference,str_brain_table});
                    else % I am assuming that you need both. Otherwise the difference is not calculated.
                        entry_to_append = horzcat(entry_to_append,{0,0,str_brain_table});
                    end
                    
                    if indx_brain < numel(unique_brain)+1
                        aux_for_averaging = [aux_for_averaging; entry_to_append([4:2:14,17:20])];
    
                        if indx_brain == numel(unique_brain)
                            aux_for_table = [mean(cell2mat(aux_for_averaging),1,'omitnan'); std(cell2mat(aux_for_averaging),[],1,'omitnan')];
                            aux_for_table = aux_for_table(:)';
                            aux_for_table([18,20]) = [];
                            mean_entry_to_append = horzcat(params.MPM_names{fit_index},Tissue,model_name,...
                                                    aux_for_table);
                            raw_mean_table = [raw_mean_table;mean_entry_to_append];
                            function_mean_fitted{model_indx,tissue_indx + 3*(fit_index-1)} = @(x) fun_type(aux_for_table(1:2:(5+4*(model_indx==3))),x);
                        end
                    end
        
                    raw_table = [raw_table;entry_to_append];
                end
            end
        end
    end  
    table_all_results = cell2table(raw_table,'VariableNames',table_varNames);
    table_mean_results = array2table(raw_mean_table,'VariableNames',table_mean_varNames);
end

function [fun_type,initial_x,nparams,model_name,lb,ub] = get_model(model_indx)
    switch model_indx-1
        case 0 % Inverse YH model
            fun_type = @(b,x) 1./(b(1) - b(2).*(1 - exp(-b(3).*x)));
            initial_x = [1 0.5 1];
            nparams = 3;
            model_name = "IY_model";
        case 1 % SES model
            fun_type = @(b,x) b(1) + b(2).*(1 - exp(-b(3).*x));
            initial_x = [1 0.5 1];
            nparams = 3;
            model_name = "SES_M1_model";
        case 2 % DES model
            fun_type = @(b,x) b(1) + b(2).*(1 - exp(-b(3).*x)) + b(4).*(1 - exp(-b(5).*x));
            initial_x = [1 1 0.5 0 0.5];
            nparams = 5;
            model_name = "DES_M2_model";
    end
    
    lb = zeros(nparams,1);
    ub = 1000*ones(nparams,1);
    
    if nparams == 5
        lb(4) = -ub(4);
    end
end