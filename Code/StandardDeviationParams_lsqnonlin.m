function sd_values = StandardDeviationParams_fminsearch(xdata,ydata,model_grad,fit_params)
    %Code based from:
    %https://groups.google.com/g/comp.soft-sys.matlab/c/JJOqLCNJjF0?pli=1
    %J = jacobianest(model,fit_params);
    Sigma = sqrt(sum((ydata-model(fit_params)).^2)/(length(xdata) - 2))*(J'\J);
    sd_values = sqrt(diag(Sigma));
end