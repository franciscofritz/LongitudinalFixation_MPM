function get_figure_ROIs(Myelin_map_woPipeline,Myelin_map_woOffset,Myelin_map,...
                         Iron_map_woPipeline,Iron_map_woOffset,Iron_map,...
                         dGM_Segments_Volumes,WM_Fibres_Volumes,params)

%Figure setup and plotting
fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1300 1000];
set(gcf,'Position',plot_pos);
t = tiledlayout(2,1);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

analysis_indx = [];

if isfield(params,'fibres_list')
    analysis_indx = [analysis_indx 1];
end

if isfield(params,'dGM_list')
    analysis_indx = [analysis_indx 2];
end

%Table variables
table_varNames = ["Tissue Class","Linear Model","Microstructure",...
                  "Mean_woPipeline","Sd_woPipeline",...
                  "Mean_woOffset","Sd_woOffset",...
                  "Mean_wPipeline","Sd_wPipeline"];

for an_indx = analysis_indx
    raw_table = [];
    PlotTable_woPipeline = [];
    PlotTable_woOffset = [];
    PlotTable_wPipeline = [];

    grp_woPipeline = [];
    grp_woOffset = [];
    grp_wPipeline = [];

    if an_indx == 1
        ROI_data = dGM_Segments_Volumes;
        map_woPipeline = Iron_map_woPipeline;
        map_woOffset = Iron_map_woOffset;
        map_wPipeline = Iron_map;
        ROI_list = params.dGM_list;
        microstructure = 'IronConcentration';
    elseif an_indx == 2
        ROI_data = WM_Fibres_Volumes;
        map_woPipeline = Myelin_map_woPipeline;
        map_woOffset = Myelin_map_woOffset;
        map_wPipeline = Myelin_map;
        ROI_list = params.fibres_list;
        microstructure = 'MyelinVolumeFraction';
    end

    for vol_indx = 1:size(ROI_data,4)
        threshold_roi = squeeze(ROI_data(:,:,:,vol_indx)) > params.threshold_tissue;
        mean_woPipeline = mean(map_woPipeline(threshold_roi));
        sd_woPipeline = std(map_woPipeline(threshold_roi));
        mean_woOffset = mean(map_woOffset(threshold_roi));
        sd_woOffset = std(map_woOffset(threshold_roi));
        mean_wPipeline = mean(map_wPipeline(threshold_roi));
        sd_wPipeline = std(map_wPipeline(threshold_roi));
               
        PlotTable_woPipeline = [PlotTable_woPipeline; map_woPipeline(threshold_roi)];
        grp_woPipeline = [grp_woPipeline; vol_indx.*ones(length(map_woPipeline(threshold_roi)),1)];
        PlotTable_woOffset = [PlotTable_woOffset; map_woOffset(threshold_roi)];
        grp_woOffset = [grp_woOffset; vol_indx.*ones(length(map_woOffset(threshold_roi)),1)];
        PlotTable_wPipeline = [PlotTable_wPipeline; map_wPipeline(threshold_roi)];
        grp_wPipeline = [grp_wPipeline; vol_indx.*ones(length(map_wPipeline(threshold_roi)),1)];

        entry_to_append = {ROI_list{vol_indx},params.equations,microstructure,...
                           mean_woPipeline, sd_woPipeline, mean_woOffset, sd_woOffset,...
                           mean_wPipeline, sd_wPipeline}; 

        raw_table = [raw_table;entry_to_append];
    end
    table_results = cell2table(raw_table,'VariableNames',table_varNames);
    ax(an_indx) = nexttile(t);
    boxchart(grp_woPipeline,PlotTable_woPipeline); hold on;
    boxchart(grp_woOffset,PlotTable_woOffset); hold on;
    xticks(1:numel(ROI_list));
    xticklabels(ROI_list);
end

end