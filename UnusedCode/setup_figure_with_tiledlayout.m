function [fig_handle, t, plot_pos] = setup_figure_with_tiledlayout(rows, cols, plot_pos, fig_name)
%SETUP_FIGURE_WITH_TILEDLAYOUT  Create a figure with tiledlayout and default settings.
%
%   [fig_handle, t, plot_pos] = setup_figure_with_tiledlayout(rows, cols, plot_pos, fig_name)
%
%   INPUTS:
%       rows      : number of rows for tiledlayout
%       cols      : number of columns for tiledlayout
%       plot_pos  : [x, y, width, height] position vector (optional)
%                   If empty or not provided, uses default [100 100 1000 1000]
%       fig_name  : figure name (optional)
%
%   OUTPUTS:
%       fig_handle : handle to the figure
%       t          : tiledlayout handle
%       plot_pos   : position vector used
%
%   Example:
%       [fig, t, pos] = setup_figure_with_tiledlayout(2, 4, [100 100 1500 1250], 'My Figure');

    if nargin < 3 || isempty(plot_pos)
        plot_pos = [100 100 1000 1000];
    end
    
    if nargin < 4
        fig_name = '';
    end

    fig_handle = figure;
    if ~isempty(fig_name)
        fig_handle.Name = fig_name;
    end
    set(fig_handle, get_default_figure_settings());
    set(gcf, 'Position', plot_pos);
    
    t = tiledlayout(rows, cols);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";
end

