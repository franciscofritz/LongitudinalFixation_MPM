function [table_results,function_fitted] = FittingModels_LongRelaxometry(xdata_cell,ydata_cell,params)
    
    table_varNames = ["MPM-Contrast","ROI","Model","Model_offset",...
                      "Model_offset_sd","Model_ShortRatio","Model_ShortRatio_sd",...
                      "Model_ShortTime","Model_ShortTime_sd","Model_LongRatio",...
                      "Model_LongRatio_sd","Model_LongTime","Model_LongTime_sd",...
                      "SSE","AICc","BIC","RowIndex_FittedModel","ColumnIndex_FittedModel",...
                      "MeanDifference_AvgInSitu","SdDifference_AvgInSitu"];
    
    %figure();
    raw_table = [];
    for fit_index = 1:numel(ydata_cell)
        xdata = xdata_cell{fit_index};
        ydata = ydata_cell{fit_index};      
    
        if isfield(params,'time_threshold')
            time_to_remove = find(xdata > params.time_threshold);
            xdata(time_to_remove) = [];
            ydata(time_to_remove,:) = [];
        end
    
        for tissue_indx = 1:size(ydata,2)
            Tissue = params.Tissue_Classes(tissue_indx);
           
            for model_indx = 1:3
                [fun_type,initial_x,nparams,model_name,lb,ub,options] = get_model(model_indx);

                fun_min = @(x) fun_type(x,xdata) - ydata(:,tissue_indx);
            
                [funmin_fit,SSE,~,~,~,~,jacob_fit] = lsqnonlin(fun_min,initial_x,lb,ub,options);
    
                % The first term is the function "evaluated" with the fitted
                % parameters
                function_fitted{model_indx,tissue_indx + 3*(fit_index-1)} = @(x) fun_type(funmin_fit,x);
                
                % The third term are the sd of the fitted parameters
                funmin_fit_sd = sqrt(diag(SSE/(length(xdata)-nparams)*inv(jacob_fit'*jacob_fit)));
                
                eBIC = length(xdata)*log(SSE/length(xdata)) + nparams*log(length(xdata));
                eAICc = length(xdata)*log(SSE/length(xdata)) + 2*nparams + 2*nparams*(2*nparams + 1)/(length(xdata) - nparams - 1);
                                
                %-FJv22(21.11): Short and long times (+sd) must be saved as
                %reciprocal values of the fitted parameters. For sd, error
                %propagation is used.
                fun_params = zeros(2,5);
                fun_params(1,1:length(funmin_fit)) = funmin_fit;
                fun_params(2,1:length(funmin_fit)) = funmin_fit_sd;
                fun_params(2,[3,5]) = abs(fun_params(2,[3,5]))./(fun_params(1,[3,5])).^2;
                fun_params(isnan(fun_params)) = 0;

                entry_to_append = horzcat({params.MPM_names{fit_index},Tissue,model_name},...
                                   num2cell([fun_params(:)',SSE,eAICc,eBIC,...
                                   model_indx,tissue_indx + 3*(fit_index-1)])); %Short fixative time
                
                if isfield(params,"IScomparison_mean") && isfield(params,"IScomparison_sd")
                    mean_difference = funmin_fit(1)/params.IScomparison_mean{fit_index}(tissue_indx) - 1;
                    sd_difference = (mean_difference + 1)*sqrt((params.IScomparison_sd{fit_index}(tissue_indx)/params.IScomparison_mean{fit_index}(tissue_indx))^2 ...
                                    + (funmin_fit_sd(1)/funmin_fit(1))^2);
                    entry_to_append = horzcat(entry_to_append,{mean_difference,sd_difference});
                else % I am assuming that you need both. Otherwise the difference is not calculated.
                    entry_to_append = horzcat(entry_to_append,{0,0});
                end

                raw_table = [raw_table;entry_to_append];
            end
        end
    end
    
    table_results = cell2table(raw_table,'VariableNames',table_varNames);
end

function [fun_type,initial_x,nparams,model_name,lb,ub,options] = get_model(model_indx)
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

    options = optimoptions("lsqnonlin","MaxFunctionEvaluations",1e+04,"MaxIterations",1000);
end