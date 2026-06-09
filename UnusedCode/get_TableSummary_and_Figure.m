function get_TableSummary_and_Figure(MT_vol,R1_vol,R2s_vol,R2sE_vol,A_vol,...
                                     params)

Old_table_data = {dir(fullfile(params.folder_out,['*Table*' params.ROI_analysed '*.mat'])).name};

if exist(fullfile(params.folder_out,params.TableName),'file')
    disp('Table results exists, so only figures will be generated');
    load(fullfile(params.folder_out,params.TableName));
    time_in_days = params.days.days_hh;
elseif ~isempty(Old_table_data)
    disp('Old table(s) was/were found. Loading the last one available');
    load(fullfile(params.folder_out,Old_table_data{end}));
    time_in_days = params.days.days_hh;
else
     table_varNames = ["MPM-Contrast","ROI","Time","FolderName","Fixative","Threshold","Type_BubbleMask",...
                      "Number_voxels","Mean_Region","Sd_mean_Region","SEM_mean_Region",...
                      "Median_Region","Sd_median_Region","SEM_median_Region"];
    
    time_in_days = params.days.days_hh;
    size_for_table = size(MT_vol{1,1,1},2)*size(MT_vol,3);
    cell_for_table = [];
    
    for thres_indx = 1:size(MT_vol,2)
        Threshold_varName = repmat(0.4 + 0.1*thres_indx,size_for_table,1);
        disp(['Creating table for threshold ' num2str(0.4 + 0.1*thres_indx)]);
        for time_indx = 1:size(MT_vol,1)
            disp(['at time-point ' num2str(time_indx)]);
            Time_varName = repmat(time_in_days(time_indx),size_for_table,1);
            Fixative_varName = repmat(params.FixativeName.TissueFixative(time_indx),size_for_table,1);
            Folder_varName = repmat(params.folder_names(time_indx),size_for_table,1);
            TissueSize_varName = params.tissue_size(time_indx,:,:);
            
            for contrast_indx = 1:5
                switch contrast_indx
                    case 1
                        contrast_vol = num2cell(cat(3,full(MT_vol{time_indx,thres_indx,1}),...
                                        full(MT_vol{time_indx,thres_indx,2})),1);
                        contrast_name = repmat("MTsat",size_for_table,1);
                    case 2
                        contrast_vol = num2cell(cat(3,full(R1_vol{time_indx,thres_indx,1}),...
                                        full(R1_vol{time_indx,thres_indx,2})),1);
                        contrast_name = repmat("R_1",size_for_table,1);
                    case 3
                        contrast_vol = num2cell(cat(3,full(R2s_vol{time_indx,thres_indx,1}),...
                                        full(R2s_vol{time_indx,thres_indx,2})),1);
                        contrast_name = repmat("R_2*",size_for_table,1);
                    case 4
                        contrast_vol = num2cell(cat(3,full(A_vol{time_indx,thres_indx,1}),...
                                        full(A_vol{time_indx,thres_indx,2})),1);
                        contrast_name = repmat("A",size_for_table,1);
                    case 5
                        contrast_vol = num2cell(cat(3,full(R2sE_vol{time_indx,thres_indx,1}),...
                                        full(R2sE_vol{time_indx,thres_indx,2})),1);
                        contrast_name = repmat("R_2*E",size_for_table,1);
                end
                
                mean_values = squeeze(cellfun(@(x) mean(x(x~=0)),contrast_vol));
                sd_values = squeeze(cellfun(@(x) mean(x(x~=0)),contrast_vol));
                sem_values = sd_values./sqrt(cellfun(@(x) nnz(x),contrast_vol));
                    
                median_values = squeeze(cellfun(@(x) median(x(x~=0)),contrast_vol));
                mad_values = 1.48 * sd_values;
                sem_mad_values = 1.48 * sem_values;
    
                BubbleMask_varName = repmat(["LocalBubble_Mask","GlobalBubble_Mask"],size(contrast_vol,2),1);
                tissue_class_varName = repmat(params.ListName_ForTable,size(contrast_vol,3),1);
                         
                entry_to_append = horzcat(cellstr(contrast_name),cellstr(tissue_class_varName(:)),num2cell(Time_varName),...
                                          Folder_varName,cellstr(Fixative_varName(:)),num2cell(Threshold_varName(:)),cellstr(BubbleMask_varName(:)),...
                                          num2cell(TissueSize_varName(:)),num2cell(mean_values(:)),num2cell(sd_values(:)),num2cell(sem_values(:)),...
                                          num2cell(median_values(:)),num2cell(mad_values(:)),num2cell(sem_mad_values(:)));
                
                cell_for_table =  [cell_for_table;entry_to_append];
            end
        end
    end
    
    TableTissue = cell2table(cell_for_table,"VariableNames",table_varNames);
    save(fullfile(params.folder_out,params.TableName),'TableTissue');
end

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Figure section
%-FJv22(16.12): For plotting purposes, the table is reduced here.
TableforPlotting = TableTissue(:,["MPM-Contrast","ROI","Threshold","Type_BubbleMask",...
                                  "Mean_Region","Sd_mean_Region","SEM_mean_Region",...
                                  "Median_Region","Sd_median_Region","SEM_median_Region"]);
markers = {'o--';'-s'};
contrast_type = ["R_1";"R_2*";"MTsat";"A"];
ROI = params.ListName_ForPlot;

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1300 1000];
set(gcf,'Position',plot_pos);
t = tiledlayout(4,3);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "columnmajor";

for region_indx = 1:numel(ROI)
    for contrast_indx = 1:numel(contrast_type)
        TableValuesContrast =  TableforPlotting(TableforPlotting.("ROI") == ROI(region_indx) & ...
                                                TableforPlotting.("MPM-Contrast") == contrast_type(contrast_indx) & ...
                                                TableforPlotting.Threshold == 0.9,:);
        if isempty(TableValuesContrast)
            TableValuesContrast =  TableforPlotting(contains(TableforPlotting.("ROI"),ROI(region_indx)) & ...
                                                    TableforPlotting.("MPM-Contrast") == contrast_type(contrast_indx) & ...
                                                    TableforPlotting.Threshold == 0.9,:);
        end
        ax(contrast_indx + numel(contrast_type)*(region_indx - 1)) = nexttile(t);
        errorbar(time_in_days,TableValuesContrast.Mean_Region(TableValuesContrast.Type_BubbleMask == "LocalBubble_Mask"),...
                 TableValuesContrast.SEM_mean_Region(TableValuesContrast.Type_BubbleMask == "LocalBubble_Mask"),markers{1}); hold on;
        errorbar(time_in_days,TableValuesContrast.Mean_Region(TableValuesContrast.Type_BubbleMask == "GlobalBubble_Mask"),...
                 TableValuesContrast.SEM_mean_Region(TableValuesContrast.Type_BubbleMask == "GlobalBubble_Mask"),markers{2}); grid minor; box off;
    end
end

for fig_indx = 1:4
    linkaxes([ax(fig_indx) ax(fig_indx+4) ax(fig_indx+8)],'y');
end
grid(ax(12),'minor');

ylabel(ax(1),'R_1 [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'R_2* [1/s]','FontSize',20,'FontWeight','bold');
ylabel(ax(3),'MTsat [a.u.]','FontSize',20,'FontWeight','bold'); 
ylabel(ax(4),'A [a.u.]','FontSize',20,'FontWeight','bold'); 
title(ax(1),ROI(1),'FontSize',20,'FontWeight','bold');
title(ax(5),ROI(2),'FontSize',20,'FontWeight','bold');
title(ax(9),ROI(3),'FontSize',20,'FontWeight','bold');
xlabel(ax(8),'Time [days]','FontSize',20,'FontWeight','bold');
leg = legend({'Local bubble mask','Global bubble mask'},...
              "Orientation","horizontal");
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos));
[~,f,~] = fileparts(fileparts(params.folder_out));
exportgraphics(gcf,fullfile(pwd,[datestr(today,'yymmdd') '_PreliminaryResult_' f '_' params.ROI_analysed '_LocalGlobalBubbleMask_Comparison.png']),'Resolution',300);

end