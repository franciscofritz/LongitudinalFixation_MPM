function tissue_slopes = extract_tissue_class_slopes_from_correlations(corr_results, tissue_masks)
%EXTRACT_TISSUE_CLASS_SLOPES_FROM_CORRELATIONS
%   Extract or compute tissue-class-specific correlation slopes from correlation results
%
%   INPUT:
%       corr_results: struct from voxel-wise correlation functions
%                    Should have fields: R1, R2s, MTsat
%                    Each with subfield: .all (whole-brain stats)
%       tissue_masks: struct with fields: mask_c1 (cGM), mask_c2 (WM), mask_c3 (dGM)
%                    Each mask should be a logical array matching the data size
%
%   OUTPUT:
%       tissue_slopes: struct with tissue-class-specific slopes
%                      Structure: .R1.dGM, .R1.cGM, .R1.WM, etc.

    tissue_slopes = struct();
    
    % Define tissue classes (order: c1=cGM, c2=WM, c3=dGM)
    tissue_names = {'cGM', 'WM', 'dGM'};
    mask_fields = {'mask_c1', 'mask_c2', 'mask_c3'};
    
    % Extract data from corr_results
    % Note: This assumes corr_results contains the raw data vectors
    % If not, we need to recompute correlations per tissue class
    
    % Check if we have raw data in corr_results
    has_raw_data = false;
    if isfield(corr_results, 'data')
        has_raw_data = true;
    end
    
    % For each contrast
    contrasts = {'R1', 'R2s', 'MTsat'};
    for cont = 1:numel(contrasts)
        contrast_name = contrasts{cont};
        
        if ~isfield(corr_results, contrast_name)
            continue;
        end
        
        % For each tissue class
        for t = 1:numel(tissue_names)
            tissue_name = tissue_names{t};
            mask_field = mask_fields{t};
            
            % Check if tissue-specific results already exist
            if isfield(corr_results.(contrast_name), tissue_name) && ...
               isfield(corr_results.(contrast_name).(tissue_name), 'slope')
                % Already computed, just extract
                tissue_slopes.(contrast_name).(tissue_name) = ...
                    corr_results.(contrast_name).(tissue_name);
            elseif has_raw_data && isfield(tissue_masks, mask_field)
                % Need to compute from raw data
                mask = tissue_masks.(mask_field);
                
                if isfield(corr_results.data, contrast_name)
                    x_data = corr_results.data.(contrast_name).x;
                    y_data = corr_results.data.(contrast_name).y;
                    
                    % Apply tissue mask
                    x_tissue = x_data(mask);
                    y_tissue = y_data(mask);
                    
                    % Compute correlation
                    stats = local_fit_and_stats(x_tissue, y_tissue);
                    tissue_slopes.(contrast_name).(tissue_name) = stats;
                else
                    tissue_slopes.(contrast_name).(tissue_name) = struct('slope', NaN);
                end
            else
                % Cannot compute, set to NaN
                tissue_slopes.(contrast_name).(tissue_name) = struct('slope', NaN);
            end
        end
    end
end

function out = local_fit_and_stats(x, y)
%LOCAL_FIT_AND_STATS  Orthogonal Distance Regression (ODR) + correlation.
%   Same as in voxelwise_corr functions

    out = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                 'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                 'slope_SE',NaN,'offset_SE',NaN);

    if isempty(x) || isempty(y) || numel(x) ~= numel(y)
        return;
    end

    % Remove NaN, Inf, and zero values
    valid = ~isnan(x) & ~isnan(y) & isfinite(x) & isfinite(y) ...
            & (x ~= 0) & (y ~= 0);
    if ~any(valid)
        return;
    end

    x = x(valid);
    y = y(valid);
    n = numel(x);

    % Center data
    mx = mean(x);
    my = mean(y);
    X = [x-mx, y-my];

    % Total least squares via SVD
    [~,~,V] = svd(X,0);
    v = V(:,end);
    
    if abs(v(2)) < eps
        a = Inf;
        b = NaN;
        out.slope = a;
        out.offset = b;
        return;
    else
        a = -v(1)/v(2);
        b = my - a*mx;
    end

    % Pearson correlation and p-value
    C = corrcoef(x,y);
    r = C(1,2);
    if n > 2 && ~isnan(r)
        t_stat = r*sqrt((n-2)/(1-r^2));
        out.p = 2 * (1 - tcdf(abs(t_stat), n-2));
    else
        out.p = NaN;
    end

    % Calculate standard errors (simplified version)
    if n > 2 && isfinite(a)
        y_pred = a * x + b;
        residuals = y - y_pred;
        residual_variance = sum(residuals.^2) / (n - 2);
        
        D = [x, ones(n,1)];
        DtD = D' * D;
        if cond(DtD) < 1e12
            cov_params = residual_variance * inv(DtD);
            se_slope = sqrt(cov_params(1,1));
            se_offset = sqrt(cov_params(2,2));
            
            t_critical = tinv(0.975, n-2);
            slope_CI = [a - t_critical * se_slope, a + t_critical * se_slope];
            offset_CI = [b - t_critical * se_offset, b + t_critical * se_offset];
            
            out.slope_SE = se_slope;
            out.offset_SE = se_offset;
            out.slope_CI = slope_CI;
            out.offset_CI = offset_CI;
        end
    end

    out.slope  = a;
    out.offset = b;
    out.r      = r;
    out.n      = n;
end

