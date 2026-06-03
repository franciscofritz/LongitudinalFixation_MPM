function correlation_shrinkage_MPM(mpm_data, shrinkage_data, brain_names, time_brains, params)

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1500];
set(gcf,'Position',plot_pos);
t = tiledlayout(3,3);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

% Now perform correlation analysis
for mpm_indx = 1:numel(mpm_data)-1
    brain_info = brain_names{mpm_indx,1};
    list_brains = unique(brain_info);
    time_info = time_brains{mpm_indx,1};
    time_threshold = time_info < params.MaxTimeAnalysis;
    colour_list = brewermap(numel(list_brains),'Dark2');

    for roi_idx = 1:size(mpm_data{mpm_indx,1},2)
        ax(3*(mpm_indx-1)+roi_idx) = nexttile(t);
        % Extract data for current MPM and ROI
        mpm_values = mpm_data{mpm_indx,1}(:, roi_idx);
        vol_values = shrinkage_data{mpm_indx,1}(:, roi_idx);
        
        % Remove NaN pairs
        valid_idx = ~isnan(mpm_values) & ~isnan(vol_values) & time_threshold & vol_values ~= 0;
        
        % Correlation analysis
        if sum(valid_idx) > 3  % Need at least 3 points
            [r_corr(mpm_indx, roi_idx), p_corr(mpm_indx, roi_idx)] = ...
                corr(mpm_values(valid_idx), vol_values(valid_idx));

            % Scatter plot
            for brain_indx = 1:numel(list_brains)
                brain_valid_idx = strcmp(list_brains(brain_indx),brain_info);
                scatter(vol_values(valid_idx & brain_valid_idx),...
                        mpm_values(valid_idx & brain_valid_idx), 50, 'filled', ...
                        'ColorVariable', colour_list(brain_indx,:),... 
                        'MarkerFaceAlpha', 0.8); hold on;
            end

            % Add regression line
            p_fit = polyfit(vol_values(valid_idx), mpm_values(valid_idx), 1);
            vol_range = [min(vol_values(valid_idx)), max(vol_values(valid_idx))];
            plot(vol_range, polyval(p_fit, vol_range), '-', ...
                'LineWidth', 2);
            
            % Add correlation text
            r_val = r_corr(mpm_indx, roi_idx);
            p_val = p_corr(mpm_indx, roi_idx);
            
            % Format p-value
            if p_val < 0.001
                p_str = 'p < 0.001';
            else
                p_str = sprintf('p = %.3f', p_val);
            end
            
            % Position text in upper left or upper right based on correlation sign
            if r_val > 0
                text_x = 0.05; text_align = 'left';
            else
                text_x = 0.95; text_align = 'right';
            end
            
            text(text_x, 0.95, sprintf('r = %.3f\n%s', r_val, p_str), ...
                'Units', 'normalized', 'FontSize', 15, 'FontWeight', 'bold', ...
                'VerticalAlignment', 'top', 'HorizontalAlignment', text_align, ...
                'BackgroundColor', 'white', 'EdgeColor', 'k');
        else
            r_corr(mpm_indx, roi_idx) = NaN;
            p_corr(mpm_indx, roi_idx) = NaN;

            text(0.5, 0.5, 'Insufficient data', ...
                'Units', 'normalized', 'HorizontalAlignment', 'center', ...
                'FontSize', 12, 'Color', [0.5 0.5 0.5]);
        end
       
        grid minor; box off;
        
        % Labels only on edges
        if roi_idx == 1
            switch mpm_indx
                case {1,2}
                    ylabel([params.MPM_name(mpm_indx) ' [1/s]'], 'FontSize', 16, 'FontWeight', 'bold');
                case 3
                    ylabel([params.MPM_name(mpm_indx) ' [p.u.]'], 'FontSize', 16, 'FontWeight', 'bold');
                case 4
                    ylabel('N_A [n.u.]', 'FontSize', 16, 'FontWeight', 'bold');        
            end
        end
        
        if mpm_indx == 3
            xlabel('Volume change', 'FontSize', 16, 'FontWeight', 'bold');
        end
        
        % Titles only on top row
        if mpm_indx == 1
            title(params.tissue_name(roi_idx), 'FontSize', 16, 'FontWeight', 'bold');
        end
    end
    linkaxes([ax(1+3*(mpm_indx-1)) ax(2+3*(mpm_indx-1)) ax(3+3*(mpm_indx-1))],'y');
    if mpm_indx == 4
        ax(1+3*(mpm_indx-1)), ylim([0.5,1.5]);
        ax(2+3*(mpm_indx-1)), ylim([0.5,1.5]);
        ax(3+3*(mpm_indx-1)), ylim([0.5,1.5]);
    end
end

leg = legend(list_brains',"Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'Position',plot_pos));
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
% Export
if strcmp(params.rVol_metric,'ANTs')
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_MPM_Volume_ANTsBased_Correlation.svg']),'-dsvg');
else
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_MPM_Volume_SPMBased_Correlation.svg']),'-dsvg');
end
    %exportgraphics(gcf, fullfile(params.output_results, ...
%    [datestr(today,'yymmdd') '_MPM_Volume_Correlation.svg']), 'Resolution', 300);

end