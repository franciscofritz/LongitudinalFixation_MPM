function [ExVivo_3T_7T_Table, corr_3T_7T] = CreateTable_ReferenceWholeBrain_ExVivo(mode, output_results)
%CREATETABLE_REFERENCEWHOLEBRAIN_EXVIVO  Create table and/or correlation analysis for 3T vs 7T ex vivo data.
%
%   [ExVivo_3T_7T_Table, corr_3T_7T] = CreateTable_ReferenceWholeBrain_ExVivo(mode, output_results)
%
%   INPUT:
%       mode : (optional) string specifying what to compute:
%              - 'table'     : Only create the table
%              - 'correlation' : Only compute correlation (no table)
%              - 'both'      : Create both table and correlation (default)
%       output_results : (optional) directory to save figures. If empty, figures are not saved.
%
%   OUTPUT:
%       ExVivo_3T_7T_Table : Table with 3T and 7T values (empty if mode='correlation')
%       corr_3T_7T         : Struct with correlation statistics (empty if mode='table')
%
%   Example:
%       % Both table and correlation
%       [T, C] = CreateTable_ReferenceWholeBrain_ExVivo('both', fullfile(pwd,'Results'));
%
%       % Only table
%       T = CreateTable_ReferenceWholeBrain_ExVivo('table');
%
%       % Only correlation
%       C = CreateTable_ReferenceWholeBrain_ExVivo('correlation', fullfile(pwd,'Results'));

    if nargin < 1 || isempty(mode)
        mode = 'both';
    end
    
    if nargin < 2
        output_results = [];
    end
    
    % Validate mode
    valid_modes = {'table', 'correlation', 'both'};
    if ~ismember(lower(mode), valid_modes)
        error('Mode must be one of: ''table'', ''correlation'', or ''both''');
    end
    mode = lower(mode);
    
    % Initialize outputs
    ExVivo_3T_7T_Table = table();
    corr_3T_7T = struct();
    
    % Get current directory (should be Code/ExVivo_3T_7T)
    base_dir = fileparts(mfilename('fullpath'));
    if isempty(base_dir)
        base_dir = pwd;
    end

    % Load images using niftiread/niftiinfo (replacing acid_read_vols/spm_vol)
    fprintf('Loading 3T and 7T ex vivo images...\n');
    R1_7T_info = niftiinfo(fullfile(base_dir,'7T','r2018-08-03-203024_v5Recon_15pcMask_8kBeta_Echo_01_Magnitude_0p8_R1.nii'));
    R1_7T = double(niftiread(R1_7T_info));
    R2s_7T_info = niftiinfo(fullfile(base_dir,'7T','r2018-08-03-203024_v5Recon_15pcMask_8kBeta_Echo_01_Magnitude_0p8_R2s_OLS.nii'));
    R2s_7T = double(niftiread(R2s_7T_info));

    R1_3T_info = niftiinfo(fullfile(base_dir,'3T','s2018-07-22_16-56-194259-00001-00001-1_R1.nii'));
    R1_3T = double(niftiread(R1_3T_info));
    R2s_3T_info = niftiinfo(fullfile(base_dir,'3T','s2018-07-22_16-56-194259-00001-00001-1_R2s_OLS.nii'));
    R2s_3T = double(niftiread(R2s_3T_info));

    % Load segments using niftiread/niftiinfo (replacing acid_read_vols/spm_vol)
    if ~strcmp(mode, 'correlation')
% Since the 7T was coregistered to the 3T, the segments ARE the same
% between each other.
        cGM_TPM_info = niftiinfo(fullfile(base_dir,'Segments','c1rR2s_OLS_0p8.nii'));
        cGM_TPM = double(niftiread(cGM_TPM_info));
        WM_TPM_info = niftiinfo(fullfile(base_dir,'Segments','c2rR2s_OLS_0p8.nii'));
        WM_TPM = double(niftiread(WM_TPM_info));
        dGM_TPM_info = niftiinfo(fullfile(base_dir,'Segments','c3rR2s_OLS_0p8.nii'));
        dGM_TPM = double(niftiread(dGM_TPM_info));
        CC_TPM_info = niftiinfo(fullfile(base_dir,'Segments','ManualCC_inOriginalHH1Space.nii'));
        CC_TPM = double(niftiread(CC_TPM_info));
    end
    
    % Load segments for correlation (whole brain mask)
    if ~strcmp(mode, 'table')
        cGM_TPM_corr_info = niftiinfo(fullfile(base_dir,'Segments','c1rR2s_OLS_0p8.nii'));
        cGM_TPM_corr = double(niftiread(cGM_TPM_corr_info));
        WM_TPM_corr_info = niftiinfo(fullfile(base_dir,'Segments','c2rR2s_OLS_0p8.nii'));
        WM_TPM_corr = double(niftiread(WM_TPM_corr_info));
        dGM_TPM_corr_info = niftiinfo(fullfile(base_dir,'Segments','c3rR2s_OLS_0p8.nii'));
        dGM_TPM_corr = double(niftiread(dGM_TPM_corr_info));
    end

    % ------------------------------------------------------------------------
    % Create table (if mode is 'table' or 'both')
    % ------------------------------------------------------------------------
    if strcmp(mode, 'table') || strcmp(mode, 'both')
        fprintf('\n===============================================================\n');
        fprintf('Creating table with 3T and 7T values...\n');
        fprintf('===============================================================\n');
        
        cell_to_table = [];
        table_varNames = {'MPM-Contrast','Tissue Class','Magnetic Field','Threshold','Mean_Region','Std_Region','Median_Region'};

% Obtain mean and standard deviation
for field_indx = 1:2
    switch field_indx
        case 1
            field_vols = {R1_3T; R2s_3T};
            field_name = '3 T';
        case 2
            field_vols = {R1_7T; R2s_7T};
            field_name = '7 T';
    end
    for contrast_indx = 1:2
        contrast_vol = field_vols{contrast_indx};
        switch contrast_indx
            case 1
                contrast_name = "R_1";
            case 2
                contrast_name = "R_2*";
        end
        for segm_indx = 1:4
            switch segm_indx
                case 1
                    region_vol = cGM_TPM;
                    region_name = "cGM";
                case 2
                    region_vol = WM_TPM;
                    region_name = "WM";
                case 3
                    region_vol = dGM_TPM;
                    region_name = "dGM";
                case 4
                    region_vol = CC_TPM .* WM_TPM;
                    region_name = "CC";
            end
            for thres_indx = 0.5:0.1:0.9
                entry_to_append = {contrast_name,region_name,field_name,thres_indx,...
                                   mean(contrast_vol(region_vol > thres_indx)),...
                                   std(contrast_vol(region_vol > thres_indx)),...
                                   median(contrast_vol(region_vol > thres_indx))};
                cell_to_table = [cell_to_table; entry_to_append];
            end
        end
    end

        % Save values in table
ExVivo_3T_7T_Table = cell2table(cell_to_table,"VariableNames",table_varNames);
        save(fullfile(base_dir,"Table_ExVivo_3T_7T_Reference.mat"), "ExVivo_3T_7T_Table");
        fprintf('Table saved to Table_ExVivo_3T_7T_Reference.mat\n');
    end

    % ------------------------------------------------------------------------
    %  Compact voxel-wise correlation between 3T and 7T (R₁ and R₂*)
%  - Similar orthogonal regression + correlation analysis as in
%    voxelwise_corr_PFA_first_vs_day90.m
    %  - Uses Orthogonal Distance Regression (ODR) via Total Least Squares
    %  - Figure: 1 row × 2 cols (R₁ and R₂* for whole brain only)
    % ------------------------------------------------------------------------
    if strcmp(mode, 'correlation') || strcmp(mode, 'both')
        fprintf('\n===============================================================\n');
        fprintf('Starting 3T vs 7T Ex vivo correlation analysis (ODR method)\n');
        fprintf('===============================================================\n');

% Flatten images
R1_3T_vec  = R1_3T(:);
R1_7T_vec  = R1_7T(:);
R2s_3T_vec = R2s_3T(:);
R2s_7T_vec = R2s_7T(:);

        % Flatten tissue probability maps (for whole brain mask only)
        cGM_vec = cGM_TPM_corr(:);
        WM_vec  = WM_TPM_corr(:);
        dGM_vec = dGM_TPM_corr(:);

        % Tissue probability threshold and whole brain mask
thr_tpm  = 0.8;
        
        % Create mask_all: sum TPMs first, then threshold
        sum_tpms = cGM_vec + WM_vec + dGM_vec;
        mask_all = sum_tpms > thr_tpm;
        
        % Create individual tissue masks: threshold each TPM individually
mask_cGM = cGM_vec > thr_tpm;
mask_WM  = WM_vec  > thr_tpm;
mask_dGM = dGM_vec > thr_tpm;

% Basic consistency check
n_vox = numel(R1_3T_vec);
if any([numel(R1_7T_vec), numel(R2s_3T_vec), numel(R2s_7T_vec), ...
                numel(mask_all)] ~= n_vox)
    error('Segmentation and/or MPM maps do not have the same number of voxels.');
end

% -------------------------------------------------------------------------
        % Compact computation of voxel-wise stats (whole brain only)
% -------------------------------------------------------------------------
        fprintf('Computing orthogonal distance regression (ODR) statistics...\n');

contrasts = struct( ...
    'field', {'R1','R2s'}, ...
            'label_tex', {'R_1','R_2^*'}, ...
    'x',     {R1_3T_vec, R2s_3T_vec}, ...
    'y',     {R1_7T_vec, R2s_7T_vec} );

        fprintf('  Computing R₁ statistics (whole brain, n=%d voxels)...\n', sum(mask_all));
        corr_3T_7T.R1.all = local_fit_and_stats(R1_3T_vec, R1_7T_vec, mask_all);
        
        fprintf('  Computing R₂* statistics (whole brain, n=%d voxels)...\n', sum(mask_all));
        corr_3T_7T.R2s.all = local_fit_and_stats(R2s_3T_vec, R2s_7T_vec, mask_all);

        % -------------------------------------------------------------------------
        % Compact plotting: 1 row × 2 cols (R₁ and R₂* for whole brain only)
        % -------------------------------------------------------------------------
        fprintf('\nGenerating figure...\n');

        fig_name = 'R₁ and R₂* voxel-wise correlation (3T vs 7T, ex vivo, whole brain)';
        [fig_handle, t, plot_pos] = setup_figure_with_tiledlayout(1, 2, [100 100 1200 600], fig_name);

        % Prepare tissue masks for crosses (order: WM, cGM, dGM)
        tissue_masks = {mask_WM, mask_cGM, mask_dGM};
        tissue_labels = {'WM', 'cGM', 'dGM'};
        % High contrast colors: cyan, magenta, yellow
        tissue_colors = {[0, 1, 1], [1, 0, 1], [1, 1, 0]};

        % R₁ plot
        ax1 = nexttile(t);
        stats_R1 = corr_3T_7T.R1.all;
        sig_str_R1 = '';
        if ~isnan(stats_R1.p)
            if stats_R1.p < 0.001
                sig_str_R1 = '***';
            elseif stats_R1.p < 0.01
                sig_str_R1 = '**';
            elseif stats_R1.p < 0.05
                sig_str_R1 = '*';
            end
        end
        local_scatter_kde_plot(R1_3T_vec, R1_7T_vec, mask_all, stats_R1, ax1, ...
                               'R_1', 'Whole brain', sig_str_R1, tissue_masks, tissue_labels, tissue_colors);

        % R₂* plot
        ax2 = nexttile(t);
        stats_R2s = corr_3T_7T.R2s.all;
        sig_str_R2s = '';
        if ~isnan(stats_R2s.p)
            if stats_R2s.p < 0.001
                sig_str_R2s = '***';
            elseif stats_R2s.p < 0.01
                sig_str_R2s = '**';
            elseif stats_R2s.p < 0.05
                sig_str_R2s = '*';
    end
end
        local_scatter_kde_plot(R2s_3T_vec, R2s_7T_vec, mask_all, stats_R2s, ax2, ...
                               'R_2^*', 'Whole brain', sig_str_R2s, tissue_masks, tissue_labels, tissue_colors);

        % Add colorbar for KDE
        cb = colorbar(ax2, 'southoutside');
        cb.Label.String = 'Probability density estimate';

        % Set font sizes and formatting
        set(findobj(fig_handle, 'type', 'axes'), 'FontSize', 20, 'FontWeight', 'bold');
        set(fig_handle, 'Position', plot_pos);

        % Save figure if output directory is available
        if ~isempty(output_results) && exist(output_results, 'dir')
            name_file = '_VoxelwiseCorr_3T_7T_ExVivo_WholeBrain';
            fprintf('Saving figure: %s\n', [datestr(today, 'yymmdd') name_file '.svg']);
            print(fig_handle, fullfile(output_results, [datestr(today, 'yymmdd') name_file '.svg']), '-dsvg');
        end
        
        % Save correlation struct
        if strcmp(mode, 'correlation') || strcmp(mode, 'both')
            save(fullfile(base_dir,"Table_ExVivo_3T_7T_Reference.mat"), "corr_3T_7T", '-append');
        end

        fprintf('\n===============================================================\n');
        fprintf('Correlation analysis complete!\n');
        fprintf('===============================================================\n');
    end
end

%% ------------------------------------------------------------------------
%  Local helper functions (shared compactly via loops above)
%% ------------------------------------------------------------------------
function out = local_fit_and_stats(vol1,vol2,mask)
%LOCAL_FIT_AND_STATS  Orthogonal Distance Regression (ODR) + correlation.
%   Uses Total Least Squares (TLS) / Orthogonal Distance Regression (ODR)
%   via Singular Value Decomposition (SVD) to estimate slope and offset.
%   This method minimizes the perpendicular distance from points to the
%   regression line, accounting for errors in both x and y variables.
%   Also computes Pearson correlation and significance.
%   Input: vol1, vol2 are column vectors of data points, mask is logical mask.
%   Note: Removes all voxels where either vol1 or vol2 is zero.
%   Output: Includes 95% confidence intervals for slope and offset.

    % Remove NaN, Inf, and zero values from either volume
    valid = mask & ~isnan(vol1) & ~isnan(vol2) & isfinite(vol1) & isfinite(vol2) ...
            & (vol1 ~= 0) & (vol2 ~= 0);
    out = struct('slope',NaN,'offset',NaN,'r',NaN,'p',NaN,'n',0,...
                 'slope_CI',[NaN NaN],'offset_CI',[NaN NaN],...
                 'slope_SE',NaN,'offset_SE',NaN);
    if ~any(valid), return; end

    x = vol1(valid);
    y = vol2(valid);
    n = numel(x);

    % Center data
    mx = mean(x); my = mean(y);
    X  = [x-mx, y-my];

    % Total least squares via SVD (Orthogonal Distance Regression)
    [~,~,V] = svd(X,0);
    v = V(:,end);
    % Line in centered coordinates: v1*(Xc) + v2*(Yc) = 0
    % Convert to y = a*x + b form
    if abs(v(2)) < eps
        a = Inf; b = NaN;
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
        out.p  = 2 * (1 - tcdf(abs(t_stat), n-2));
    else
        out.p  = NaN;
    end

    % Calculate perpendicular residuals (orthogonal distances to the line)
    % Distance from point (x_i, y_i) to line y = a*x + b
    % Perpendicular distance = |a*x_i - y_i + b| / sqrt(a^2 + 1)
    perp_distances = abs(a*x - y + b) / sqrt(a^2 + 1);
    
    % Estimate residual variance (mean squared perpendicular distance)
    % Degrees of freedom: n - 2 (for 2 parameters: slope and offset)
    if n > 2
        residual_variance = sum(perp_distances.^2) / (n - 2);
        residual_std = sqrt(residual_variance);
    else
        residual_std = NaN;
    end

    % Calculate standard errors for slope and offset
    % For ODR, we use the design matrix approach with proper scaling
    if n > 2 && isfinite(a) && isfinite(residual_std) && ~isnan(residual_std)
        % Design matrix: [x, ones(n,1)]
        D = [x, ones(n,1)];
        
        % For ODR, we need to account for errors in both x and y
        % Approximate covariance matrix using the residual variance
        % and the inverse of the design matrix
        try
            % Covariance matrix of parameters
            % For ODR, we use a modified approach that accounts for errors in both variables
            % The covariance is approximately: sigma^2 * inv(D'*D) with adjustment
            DtD = D' * D;
            if cond(DtD) < 1e12  % Check for numerical stability
                cov_params = residual_variance * inv(DtD);
                
                % Standard errors (square root of diagonal)
                se_slope = sqrt(cov_params(1,1));
                se_offset = sqrt(cov_params(2,2));
                
                % 95% confidence intervals using t-distribution (n-2 degrees of freedom)
                t_critical = tinv(0.975, n-2);  % 97.5th percentile for 95% CI
                
                slope_CI = [a - t_critical * se_slope, a + t_critical * se_slope];
                offset_CI = [b - t_critical * se_offset, b + t_critical * se_offset];
                
                out.slope_SE = se_slope;
                out.offset_SE = se_offset;
                out.slope_CI = slope_CI;
                out.offset_CI = offset_CI;
            else
                % Numerical instability
                out.slope_SE = NaN;
                out.offset_SE = NaN;
                out.slope_CI = [NaN NaN];
                out.offset_CI = [NaN NaN];
            end
        catch
            % If calculation fails, set to NaN
            out.slope_SE = NaN;
            out.offset_SE = NaN;
            out.slope_CI = [NaN NaN];
            out.offset_CI = [NaN NaN];
        end
    else
        out.slope_SE = NaN;
        out.offset_SE = NaN;
        out.slope_CI = [NaN NaN];
        out.offset_CI = [NaN NaN];
    end

    out.slope  = a;
    out.offset = b;
    out.r      = r;
    out.n      = n;
end

function local_scatter_kde_plot(vol1, vol2, mask, stats, ax, contrast_label_tex, tissue_label, sig_str, tissue_masks, tissue_labels, tissue_colors)
%LOCAL_SCATTER_KDE_PLOT  Scatter plot using scatter_kde with regression line.
%   vol1 = 3T values (x-axis)
%   vol2 = 7T values (y-axis)
%   mask = tissue mask
%   stats = regression statistics
%   ax = axes handle
%   contrast_label_tex = contrast label with TeX formatting (e.g., 'R_1' or 'R_2^*')
%   tissue_label = tissue label
%   sig_str = significance string ('', '*', '**', '***') - not used in new format
%   tissue_masks = (optional) cell array of tissue masks for highest density crosses
%   tissue_labels = (optional) cell array of tissue labels (e.g., {'WM', 'cGM', 'dGM'})
%   tissue_colors = (optional) cell array of RGB colors for each tissue cross
%   Note: Removes all voxels where either vol1 or vol2 is zero.

    if nargin < 9
        tissue_masks = {};
    end
    
    if nargin < 10
        tissue_labels = {};
    end
    
    if nargin < 11
        tissue_colors = {};
    end

    % Remove zero values from either volume
    valid_mask = mask & ~isnan(vol1) & ~isnan(vol2) & isfinite(vol1) & isfinite(vol2) ...
                 & (vol1 ~= 0) & (vol2 ~= 0);
    if ~any(valid_mask)
        text(ax, 0.5, 0.5, 'No valid voxels', 'HorizontalAlignment', 'center');
        axis(ax, 'off');
        return;
    end

    x = vol1(valid_mask);
    y = vol2(valid_mask);
    
    % Determine contrast type for axis limits
    is_R1 = contains(contrast_label_tex, 'R_1') || contains(contrast_label_tex, 'R1');
    
    % Subsample for plotting if too many points (scatter_kde can be slow)
    max_plot_points = 50000;
    if numel(x) > max_plot_points
        idx = randperm(numel(x), max_plot_points);
        x_plot = x(idx);
        y_plot = y(idx);
    else
        x_plot = x;
        y_plot = y;
    end

    % Use scatter_kde for density visualization
    axes(ax);
    scatter_kde(x_plot, y_plot, 'filled', 'MarkerSize', 20);
    hold(ax, 'on');
    
    % Add tissue-specific crosses if masks provided
    if ~isempty(tissue_masks) && ~isempty(tissue_labels) && ~isempty(tissue_colors)
        for t_idx = 1:numel(tissue_masks)
            if ~isempty(tissue_masks{t_idx})
                % Extract tissue-specific values using the mask
                tissue_mask_vec = tissue_masks{t_idx}(valid_mask);
                x_tissue = x(tissue_mask_vec);
                y_tissue = y(tissue_mask_vec);
                
                if numel(x_tissue) > 10  % Need sufficient points
                    % Compute highest density estimate for this tissue
                    [x_peak, y_peak] = local_compute_highest_density(x_tissue, y_tissue);
                    
                    % Plot cross with high contrast color
                    if ~isnan(x_peak) && ~isnan(y_peak)
                        plot(ax, x_peak, y_peak, 'x', 'Color', tissue_colors{t_idx}, ...
                            'MarkerSize', 20, 'LineWidth', 4, 'DisplayName', tissue_labels{t_idx});
                    end
                end
            end
        end
    end
    
    % Set axis limits based on contrast type
    if is_R1
        lims = [0, 8];
    else % R2s
        lims = [0, 80];
    end
    
    if ~any(isinf(lims)) && ~any(isnan(lims))
        plot(ax, lims, lims, 'k--', 'LineWidth', 1);
        xlim(ax, lims); ylim(ax, lims);
        if all(isfinite([stats.slope, stats.offset]))
            x_line = linspace(lims(1), lims(2), 100);
            y_line = stats.slope * x_line + stats.offset;
            plot(ax, x_line, y_line, 'r-', 'LineWidth', 1.5);
        end
    end
    
    % Title with statistics (3 lines: contrast/brain, m/b, r and n)
    title(ax, sprintf('%s %s\nm=%.3f, b=%.3f\nr=%.3f, n=%d', ...
          contrast_label_tex, tissue_label, ...
          stats.slope, stats.offset, stats.r, stats.n), ...
          'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    
    xlabel(ax, sprintf('%s 3T', contrast_label_tex), 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    ylabel(ax, sprintf('%s 7T', contrast_label_tex), 'FontSize', 20, 'FontWeight', 'bold', 'Interpreter', 'tex');
    axis(ax, 'square');
    grid(ax, 'minor');
    box(ax, 'off');
    hold(ax, 'off');
end

function [x_peak, y_peak] = local_compute_highest_density(x, y)
%LOCAL_COMPUTE_HIGHEST_DENSITY  Compute highest density point using 2D histogram.
%   x, y = data points (column vectors)
%   Returns the center of the bin with the highest count

    x_peak = NaN;
    y_peak = NaN;
    
    if isempty(x) || isempty(y) || numel(x) ~= numel(y)
        return;
    end
    
    % Remove NaN and Inf
    valid = isfinite(x) & isfinite(y);
    x = x(valid);
    y = y(valid);
    
    if numel(x) < 10
        return;
    end
    
    % Create 2D histogram with adaptive binning
    n_bins = min(50, ceil(sqrt(numel(x))));  % Adaptive number of bins
    
    try
        % Create 2D histogram
        [N, Xedges, Yedges] = histcounts2(x, y, n_bins, n_bins);
        
        % Find bin with maximum count
        [~, max_idx] = max(N(:));
        [row_idx, col_idx] = ind2sub(size(N), max_idx);
        
        % Get center of the bin
        x_peak = (Xedges(col_idx) + Xedges(col_idx + 1)) / 2;
        y_peak = (Yedges(row_idx) + Yedges(row_idx + 1)) / 2;
    catch
        % If histogram fails, use median as fallback
        x_peak = median(x);
        y_peak = median(y);
    end
end
