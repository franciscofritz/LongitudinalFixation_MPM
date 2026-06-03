function get_figure_WM_pipeline_full_3maps(Mye_noPip,Mye_aux_map,Mye_Pip,...
                                           Fe_noPip,Fe_aux_map,Fe_Pip,...
                                           WM_mask,params)

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 750 1000];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(5,4);
    t.TileSpacing = "loose";%"loose";
    t.Padding = "tight";%"tight";
    t.TileIndexing = "rowmajor";

    % Colormap used
    hot_colormap = hot;
    abyss_colormap = get_abyss_colormap();
    biology_colormap = [abyss_colormap;[0 0 0]; flipud(hot_colormap)];
    biology_colormap([1:50,end-50:end],:) = [];        

    sorted_order = {[2 1 3]; [3 2 1]; [3 1 2]};
    counter = ones(4,1);
    colormap_range = [-0.8 0.8; -0.8 0.8; -550 550; -550 550];

    for map_indx = 1:20
        if ~any(map_indx == [6,8,14,16:20])
            switch map_indx
                case {1,2,5}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Mye_noPip.*WM_mask,sorted_order{counter(1,1)});
                    counter(1,1) = counter(1,1)+1;
                    index_colormap = 1;
                case {3,4,7}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Fe_noPip.*WM_mask,sorted_order{counter(3,1)});
                    counter(3,1) = counter(3,1)+1;
                    index_colormap = 3;
                case {9,10,13}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Mye_Pip.*WM_mask,sorted_order{counter(2,1)});
                    counter(2,1) = counter(2,1)+1;
                    index_colormap = 2;     
                case {11,12,15}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Fe_Pip.*WM_mask,sorted_order{counter(4,1)});
                    counter(4,1) = counter(4,1)+1;
                    index_colormap = 4;
            end
            
            img = squeeze(DataImg(:,:,round(end/2)));
            imagesc(img,colormap_range(index_colormap,:));
            colormap(ax(map_indx),biology_colormap);
            set(ax(map_indx), 'visible', 'off', 'YDir', 'normal');
        
        elseif ~any(map_indx == 1:16)
            if map_indx == 17
                ax(map_indx) = nexttile(t,[1 2]);
                histogram(Mye_noPip(WM_mask(:)),40,'FaceColor',[254,217,166]/255); hold on;
                plot(mean(Mye_noPip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[230,171,2]/255, 'LineWidth',2);grid minor; box off;
                pd_gauss = fitdist(Mye_noPip(WM_mask(:)),'Normal');
                disp(['For mye-no_pipeline, \mu: ' num2str(pd_gauss.mu) ', \sigma: ' num2str(pd_gauss.sigma)]);
            elseif map_indx == 18
                histogram(ax(17),Mye_Pip(WM_mask(:)),40,'FaceColor',[178,223,138]/255); hold on;
                plot(ax(17),mean(Mye_Pip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[51,160,44]/255, 'LineWidth',2);grid minor; box off;                
                pd_gauss = fitdist(Mye_Pip(WM_mask(:)),'Normal');
                disp(['For mye-pipeline, \mu: ' num2str(pd_gauss.mu) ', \sigma: ' num2str(pd_gauss.sigma)]);
                for vol_indx = 1:size(Mye_aux_map,4)
                    plot_aux_vol = squeeze(Mye_aux_map(:,:,:,vol_indx));
                    histogram(ax(17),plot_aux_vol(WM_mask(:)),40,'FaceColor',[222,203,228]/255); hold on;
                    plot(ax(17),mean(plot_aux_vol(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[117,112,179]/255, 'LineWidth',2);grid minor; box off;
                    pd_gauss = fitdist(plot_aux_vol(WM_mask(:)),'Normal');
                    disp(['For mye-pipeline var ' num2str(vol_indx) ', \mu: ' num2str(pd_gauss.mu) ', \sigma: ' num2str(pd_gauss.sigma)]);
                end
                plot(ax(17),[0.5 0.5],[0 7e4],'-.x','color',[251,154,153]/255, 'LineWidth',2);grid minor; box off;
            elseif map_indx == 19
                ax(map_indx-1) = nexttile(t,[1 2]);
                histogram(Fe_noPip(WM_mask(:)),40,'FaceColor',[254,217,166]/255); hold on;
                plot(mean(Fe_noPip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[230,171,2]/255, 'LineWidth',2);grid minor; box off;
                pd_gauss = fitdist(Fe_noPip(WM_mask(:)),'Normal');
                disp(['For Fe-no_pipeline, \mu: ' num2str(pd_gauss.mu) ', \sigma: ' num2str(pd_gauss.sigma)]);
            elseif map_indx == 20
                histogram(ax(18),Fe_Pip(WM_mask(:)),40,'FaceColor',[178,223,138]/255); hold on;
                plot(ax(18),mean(Fe_Pip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[51,160,44]/255, 'LineWidth',2);grid minor; box off;
                pd_gauss = fitdist(Fe_Pip(WM_mask(:)),'Normal');
                disp(['For Fe-pipeline, \mu: ' num2str(pd_gauss.mu) ', \sigma: ' num2str(pd_gauss.sigma)]);
                for vol_indx = 1:size(Fe_aux_map,4)
                    plot_aux_vol = squeeze(Fe_aux_map(:,:,:,vol_indx));
                    histogram(ax(18),plot_aux_vol(WM_mask(:)),40,'FaceColor',[222,203,228]/255); hold on;
                    plot(ax(18),mean(plot_aux_vol(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[117,112,179]/255, 'LineWidth',2);grid minor; box off;
                    pd_gauss = fitdist(plot_aux_vol(WM_mask(:)),'Normal');
                    disp(['For Fe-pipeline var ' num2str(vol_indx) ', \mu: ' num2str(pd_gauss.mu) ', \sigma: ' num2str(pd_gauss.sigma)]);
                end
                plot(ax(18),[212 212],[0 7e4],'-.x','color',[251,154,153]/255, 'LineWidth',2);grid minor; box off;
                leg = legend({'No pipeline','Mean no pipeline', ...
                              'Pipeline','Mean pipeline',...
                              'Pipeline + Bias','Mean pipeline + Bias',...
                              'Pipeline - Bias','Mean pipeline - Bias',...
                              'Histology reference'},...
                              "Orientation","vertical","NumColumns",2);
                leg.Layout.Tile = 'south';
            end
        else
            ax(map_indx) = nexttile(t);
            set(ax(map_indx), 'visible', 'off'); 
        end
    end
    
    set(findobj(gcf,'type','axes'), 'FontSize', 18, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_Stueber_PipelineResults.png']),'Resolution',300);
end