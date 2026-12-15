function [table_all_results, function_all_fitted] = ...
    fit_longitudinal_relaxometry_models_loocv(xdata_cell,ydata_cell,params)
    
    table_varNames = ["MPM-Contrast","ROI","Model","Model_offset",...
                      "Model_offset_sd","Model_ShortRatio","Model_ShortRatio_sd",...
                      "Model_ShortTime","Model_ShortTime_sd","Model_LongRatio",...
                      "Model_LongRatio_sd","Model_LongTime","Model_LongTime_sd",...
                      "SSE","RMSE","nRMSE","tau-corr","AICc","BIC",...
                      "RowIndex_FittedModel","ColumnIndex_FittedModel",...
                      "MeanDifference_AvgInSitu","SdDifference_AvgInSitu","BrainRemovedInFitting"];
    
    raw_table = [];     
    for fit_index = 1:numel(ydata_cell)
        disp(['Fitting the MPM fit index: ' num2str(fit_index)]);
        xdata = xdata_cell{fit_index};
        ydata = ydata_cell{fit_index};
        brain_names = params.brain_names_by_contrast{fit_index};

        if isfield(params,'time_threshold')
            time_to_remove = find(xdata > params.time_threshold);
            xdata(time_to_remove) = [];
            ydata(time_to_remove,:) = [];
            brain_names(time_to_remove) = [];

            if fit_index == 4 %for NA analysis, remove the in situ point
                ydata(xdata == 0,:) = [];
                brain_names(xdata == 0) = [];
                xdata(xdata == 0) = [];

                % Check also for NaN values
                xdata(isnan(ydata(:,1))) = [];
                brain_names(isnan(ydata(:,1))) = [];
                ydata(isnan(ydata(:,1)),:) = [];
            end
        end
    
        for tissue_indx = 1:size(ydata,2)
            tissue_name = params.tissue_classes(tissue_indx);
                
            for model_indx = 1:4
                disp(['Fitting model number #' num2str(model_indx-1)]);
                [fun_type,initial_x,nparams,model_name,lb,ub,options] = get_model(model_indx);
                
                unique_brain = unique(brain_names);
                                
                for indx_brain = 1:(numel(unique_brain) + 1)
                    if indx_brain == (numel(unique_brain) + 1)
                        x_train = xdata;
                        x_test = x_train;
                        y_train = ydata(:,tissue_indx);
                        y_test = y_train;
                        str_brain_table = "None";
                        disp('Fitting all data');
                    else
                        brain_to_remove = strcmp(brain_names,unique_brain(indx_brain));
                        x_train = xdata(~brain_to_remove);
                        x_test = xdata(brain_to_remove);
                        y_train = ydata(~brain_to_remove,tissue_indx);
                        y_test = ydata(brain_to_remove,tissue_indx);
                        str_brain_table = unique_brain(indx_brain);
                        disp(["Fitting all times points except the ones from " unique_brain(indx_brain)]);
                    end

                    fun_min = @(x) fun_type(x,x_train) - y_train;

                    [funmin_fit,SSE_fit,~,~,~,~,jacob_fit] = lsqnonlin(fun_min,initial_x,lb,ub,options);
        
                    % The first term is the function "evaluated" with the fitted
                    % parameters
                    if ~any(strcmp(unique_brain,"Brain2")) && indx_brain > 1
                        indx_brain = indx_brain + 1;
                    end
                                            
                    % The third term are the sd of the fitted parameters
                    funmin_fit_sd = sqrt(diag(SSE_fit/(length(x_train)-nparams)*inv(jacob_fit'*jacob_fit)));
                    
                    function_all_fitted{model_indx,tissue_indx + 3*(fit_index-1),indx_brain} = @(x) fun_type(funmin_fit,x);

                    % Evaluation with respect to the test data
                    y_pred = fun_type(funmin_fit,x_test);
                    SSE = sum((y_test - y_pred).^2);
                    RMSE = sqrt(SSE/numel(y_test));
                    nRMSE_test = RMSE/mean(y_test);
                    r_test = corr(y_test,y_pred,'Type','Kendall');
                    
                    eAICc = length(x_train)*log(SSE_fit/length(x_train)) + 2*nparams + 2*nparams*(2*nparams + 1)/(length(x_train) - nparams - 1);
                    eBIC = length(x_train)*log(SSE_fit/length(x_train)) + nparams*log(length(x_train));
                                       
                    %-FJv22(21.11): Short and long times (+sd) must be saved as
                    %reciprocal values of the fitted parameters. For sd, error
                    %propagation is used.
                    fun_params = zeros(2,5);
                    fun_params(1,1:length(funmin_fit)) = funmin_fit;
                    fun_params(2,1:length(funmin_fit)) = funmin_fit_sd;
                    fun_params(2,[3,5]) = abs(fun_params(2,[3,5]))./(fun_params(1,[3,5])).^2;
                    fun_params(1,[3,5]) = 1./fun_params(1,[3,5]);
                    fun_params(isnan(fun_params) | isinf(fun_params)) = 0;

                    entry_to_append = horzcat({params.mpm_names{fit_index},tissue_name,model_name},...
                                       num2cell([fun_params(:)',SSE,RMSE,nRMSE_test,r_test,eAICc...
                                       eBIC,model_indx,tissue_indx + 3*(fit_index-1)])); %Short fixative time
                    
                    if isfield(params,"insitu_reference_mean") && isfield(params,"insitu_reference_sd") ...
                            && (~isfield(params, "use_insitu_reference") || params.use_insitu_reference)
                        mean_difference = funmin_fit(1)/params.insitu_reference_mean{fit_index}(tissue_indx) - 1;
                        sd_difference = (mean_difference + 1)*sqrt((params.insitu_reference_sd{fit_index}(tissue_indx)/params.insitu_reference_mean{fit_index}(tissue_indx))^2 ...
                                        + (funmin_fit_sd(1)/funmin_fit(1))^2);
                        entry_to_append = horzcat(entry_to_append,{mean_difference,sd_difference,str_brain_table});
                    else % I am assuming that you need both. Otherwise the difference is not calculated.
                        entry_to_append = horzcat(entry_to_append,{0,0,str_brain_table});
                    end
                    
                    raw_table = [raw_table;entry_to_append];
                end
            end
        end
    end  
    table_all_results = cell2table(raw_table,'VariableNames',table_varNames);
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
        case 3 % null model
            fun_type = @(b,x) b .* ones(numel(x),1);
            initial_x = 2;
            nparams = 1;
            model_name = "NULL_M3_model";
    end
    
    lb = zeros(nparams,1);
    ub = 1000*ones(nparams,1);
    
    if nparams == 5
        lb(4) = -ub(4);
    end

    options = optimoptions("lsqnonlin","MaxFunctionEvaluations",1e+04,"MaxIterations",1000);
end