function get_figure_WM_pipeline_histograms(Mye_noPip,Mye_noFix,Mye_Pip,...
                                           Fe_noPip,Fe_noFix,Fe_Pip,params)

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [-100 -100 1600 1000];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(1,2);
    t.TileSpacing = "compact";%"loose";
    t.Padding = "tight";
    t.TileIndexing = "rowmajor";

    colour_indexing = {[179,88,6]/255;[118,42,131]/255;[27,120,55]/255;...
                       [241,163,64]/255;[153,112,171]/255;[90,174,97]/255;...
                       [178,24,43]/255};

    hist_reference = [0.5 0.279; 212 212]; % ppm
     
    NonPipelineData = [Mye_noPip';Fe_noPip'];
    NonFixativePipelineData = [Mye_noFix';Fe_noFix'];
    PipelineData = [Mye_Pip';Fe_Pip'];
    ax = zeros(2,1);

    for micro_indx = 1:2
        ax(micro_indx) = nexttile(t);
        for pip_indx = 1:3
            switch pip_indx
                case 1
                    DataHistogram = NonPipelineData(micro_indx,:);
                    string_method = 'No pipeline';
                case 2
                    DataHistogram = NonFixativePipelineData(micro_indx,:);
                    string_method = 'Pipeline - no fixative';
                case 3
                    DataHistogram = PipelineData(micro_indx,:);
                    string_method = 'Pipeline';
            end
            histogram(DataHistogram,'FaceColor',colour_indexing{pip_indx}); hold on;
            plot(repmat(mean(DataHistogram),1,2),[0 1e4],'-.xk','Color',colour_indexing{pip_indx+3},'LineWidth',2);
            disp(['Difference Lit microstructure ' num2str(micro_indx) ' to ' string_method ' is ' num2str(mean(DataHistogram) - hist_reference(micro_indx,1)) ' (' num2str((mean(DataHistogram)/hist_reference(micro_indx,1)-1)*100) '%)']);
        end
        plot([hist_reference(micro_indx,1) hist_reference(micro_indx,1)],[0 1e4],'-.x','color',colour_indexing{7}, 'LineWidth',2);
    end

    ylim(ax(1),[0, 1e4]); xlabel(ax(1),'Myelin volume fraction [n.u.]'); 
    ylim(ax(2),[0, 1e4]); xlabel(ax(2),'Iron concentration [ppm]');
    ylabel(ax(1),{'Frequency','[Number of voxels in white matter]'});
    box(ax(1),'off'); grid(ax(1),'minor');
    box(ax(2),'off'); grid(ax(2),'minor');
    leg = legend({'No pipeline','Mean no pipeline', ...
                  'Pipeline - no fixative','Mean pipeline no fix.', ...
                  'Pipeline','Mean pipeline',...
                  'Histology reference'},...
                  "Orientation","horizontal");
    leg.Layout.Tile = 'south';
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_Stueber_WMHistograms.png']),'Resolution',300);
end