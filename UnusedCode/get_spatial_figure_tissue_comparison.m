function get_spatial_figure_tissue_comparison()
close all; clear; clc;

brain_path = fullfile(pwd,'Brain3/240109_LongReg/');

in_situ = dir(fullfile(brain_path,'181102_is','rtrth_*.nii'));
fix30_days = dir(fullfile(brain_path,'181203','aLR_rtrth_*.nii'));
fix90_days = dir(fullfile(brain_path,'190205','aLR_rtrth_*.nii'));
fix_lastday = dir(fullfile(brain_path,'190306','aLR_rtrth_*.nii'));
hydration = dir(fullfile(brain_path,'190828','aLR_rtrth_*.nii')); 

fig_indexes = [3,4,2,1];
clim_contrast = {[0,5.5];[20,50];[0.5 2];[3000 8000]};

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(4,5);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";
%colour_list = brewermap(5,'YlGnBu');

for indx_fig = 1:4
    fi = fig_indexes(indx_fig);
    vol_to_plot = double(niftiread(fullfile(in_situ(fi).folder,in_situ(fi).name)));
    ax(1+5*(indx_fig-1)) = nexttile(t);
    imagesc(squeeze(vol_to_plot(:,end/2+20,:)),clim_contrast{indx_fig});
    if indx_fig == 1
        title('In situ');
        ylabel('R_1 map');
    end
    
    vol_to_plot = double(niftiread(fullfile(fix30_days(fi).folder,fix30_days(fi).name)));
    ax(2+5*(indx_fig-1)) = nexttile(t);
    imagesc(squeeze(vol_to_plot(:,end/2+20,:)),clim_contrast{indx_fig});
    vol_to_plot = double(niftiread(fullfile(fix90_days(fi).folder,fix90_days(fi).name)));
    ax(3+5*(indx_fig-1)) = nexttile(t);
    imagesc(squeeze(vol_to_plot(:,end/2+20,:)),clim_contrast{indx_fig});
    vol_to_plot = double(niftiread(fullfile(fix_lastday(fi).folder,fix_lastday(fi).name)));
    ax(4+5*(indx_fig-1)) = nexttile(t);
    imagesc(squeeze(vol_to_plot(:,end/2+20,:)),clim_contrast{indx_fig});
    vol_to_plot = double(niftiread(fullfile(hydration(fi).folder,hydration(fi).name)));
    ax(5+5*(indx_fig-1)) = nexttile(t);
    imagesc(squeeze(vol_to_plot(:,end/2+20,:)),clim_contrast{indx_fig});
    colorbar();
end

for indx_sub = 1:20
    axis(ax(indx_sub),'off');
    colormap(ax(indx_sub),brewermap([],'YlGnBu'));
end