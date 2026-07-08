function get_timescales_and_gradient_figure1(data_table,params)

brain_list = unique(data_table.Brain_Name, 'stable');
colour_list = get_brain_plot_colours(brain_list);

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [200 200 900 400];
set(gcf,'Position',plot_pos);
t = tiledlayout(3,1);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

% -----------------------------------------
% TOP AXIS: full scale 0 ? 620 days
% -----------------------------------------
ax(1) = nexttile(t);
for data_indx = 1:numel(brain_list)
    XData = unique(data_table.Time(ismember(data_table.Brain_Name,brain_list(data_indx))));
    scatter(XData',0.25-0.05.*(data_indx-1).*ones(1,numel(XData)),...%,semMPM_toPlot,...
            50,'filled','ColorVariable',colour_list(data_indx,:),'MarkerFaceAlpha',0.8); grid minor; box off; ...
            hold on; 
end

xlim([0 620]);
ylim([0 0.3]);
set(ax(1),'YTick',[]);

ax(2) = nexttile(t);
for data_indx = 1:numel(brain_list)
    XData = unique(data_table.Time(ismember(data_table.Brain_Name,brain_list(data_indx))));
    XData(XData > 150) = [];
    scatter(XData',0.25-0.05.*(data_indx-1).*ones(1,numel(XData)),...%,semMPM_toPlot,...
            50,'filled','ColorVariable',colour_list(data_indx,:),'MarkerFaceAlpha',0.8); grid minor; box off; ...
            hold on; 
end

xlim([0 150]);
ylim([0 0.3]);
set(ax(2),'YTick',[]);

ax(3) = nexttile(t);
% Create a horizontal 1×620 gradient strip
X = linspace(0,620,620);
grad = repmat(X, [20 1]);    % 20 pixels tall
imagesc([0 620], [0 1], grad);
colormap(ax(3), flipud(gray)); % dark ? light like the figure
set(ax(3), 'visible', 'off','YDir','normal');
xlabel('Time (days)');

% Link axes horizontally (optional)
linkaxes([ax(1) ax(3)],'x');
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_TimeScale_Gradient_Figure1.svg']),'-dsvg');
