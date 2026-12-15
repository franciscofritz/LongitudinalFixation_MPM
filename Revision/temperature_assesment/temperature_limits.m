function fig_handles = temperature_limits()
%GET_FIGURE_MD_ADC_TEMPERATURE_ASSESSMENT  Violin plots of MD across ADC measurements.
%
%   fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir)
%   fig_handles = get_figure_MD_ADC_temperature_assessment(results_dir, 'SavePath', path)
%
%   Creates three figures:
%     fig_handles.md    - 3x1 MD violins per mask label (1 ventricles, 2 brain, 3 outside)
%     fig_handles.ratio - 1x1 voxelwise ratio violins (all labels > 0)
%     fig_handles.proxy - 3-panel SVG-ready temperature proxy summary

    addpath('D:\LongitudinalFixation_Paper\LongitudinalFixation_MPM\Code');

    % ---- Equations to be plotted ----
    t1_temp = @(m,c,t) m.*t + c;
    r1_temp = @(m,c,t) 1./(m.*t + c);

    m_array = [3.4 17.4; 1.1 4.1] * 10^(-3); % unfixed: WM/cGM; fixed: WM/cGM.
    c_array = [695.8 962; 230.6 232.7] * 10^(-3); % unfixed: WM/cGM; fixed: WM/cGM.

    temperature_sampling = 0:0.1:80; % in degrees.

    % ---- Figure 1: MD by label ----
    fig_handles = figure;
    set(fig_handles, get_default_figure_settings());
    set(fig_handles, 'Position', [200 200 1500 900]);

    t = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    str_titles = ["Unfixed","Fixed"];

    for plots_scenarios = 1:4        
        ax(plots_scenarios) = nexttile(t);
        
        m = m_array(fix((plots_scenarios-1)/2+1),:);
        c = c_array(fix((plots_scenarios-1)/2+1),:);

        if ~(rem(plots_scenarios, 2) == 0)
            temp_func =  @(m,c) t1_temp(m, c, temperature_sampling);
            ylabel_str = 'T_1 values [s]';
            title(ax(plots_scenarios), sprintf("Tissue type: %s", str_titles(fix((plots_scenarios-1)/2+1))));
        else
            temp_func =  @(m,c) r1_temp(m, c, temperature_sampling);
            ylabel_str = 'R_1 values [s]';
        end

        plot(ax(plots_scenarios), temperature_sampling, temp_func(m(1), c(1)), 'DisplayName', 'WM temperature dependency');
        ylabel(ax(plots_scenarios), ylabel_str);
        hold(ax(plots_scenarios), 'on');
        plot(ax(plots_scenarios), temperature_sampling, temp_func(m(2), c(2)), 'DisplayName', 'cGM temperature dependency');       
        ylabel(ax(plots_scenarios), ylabel_str);

        if plots_scenarios > 2
            xlabel(ax(plots_scenarios), 'Temperature [°C]');
        end

        grid(ax(plots_scenarios), 'on'); grid(ax(plots_scenarios), 'minor'); box(ax(plots_scenarios), 'off');

        if plots_scenarios == 4
            legend(ax(plots_scenarios), 'Location','southoutside');
        end
        
        if fix((plots_scenarios-1)/2+1) == 1
            xline(4, '--', 'LineWidth', 0.5, 'Alpha', 0.5, 'Label', 'Fridge temp.');
            xline(22, '--', 'LineWidth', 0.5, 'Alpha', 0.5, 'Label', 'Room temp.');
            xline(37, '--', 'LineWidth', 0.5, 'Alpha', 0.5, 'Label', 'In vivo temp.');
        else
            xline(4, '--', 'LineWidth', 0.5, 'Alpha', 0.5, 'Label', 'Fridge temp.');
            xline(22, '--', 'LineWidth', 0.5, 'Alpha', 0.5, 'Label', 'Room temp.');
        end
    end

    linkaxes([ax(1) ax(3)], 'y');
    linkaxes([ax(2) ax(4)], 'y');

    sgtitle(t, 'Temperature benchmarks based on Birkls studies');

   
end