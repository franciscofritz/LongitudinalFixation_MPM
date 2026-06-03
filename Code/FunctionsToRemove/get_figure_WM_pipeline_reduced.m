function get_figure_WM_pipeline_reduced(Mye_noPip,Mye_Pip,Fe_noPip,Fe_Pip,WM_mask,params)

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 750 1000];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,4);
    t.TileSpacing = "loose";%"loose";
    t.Padding = "tight";%"tight";
    t.TileIndexing = "rowmajor";

    % Colormap used
    hot_colormap = hot;
    abyss_colormap = get_abyss_colormap();
    biology_colormap = [abyss_colormap;[0 0 0]; flipud(hot_colormap)];
    biology_colormap([1:50,end-50:end],:) = [];

    sorted_order = {[2 1 3]; [3 1 2]};
    counter = ones(6,1);
    colormap_range = [-0.8 0.8; -0.8 0.8; -550 550; -550 550; -1500 1500; -100 100];

    for map_indx = 1:14
        if ~any(map_indx == 13:14)
            switch map_indx
                case {1,2}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Mye_noPip.*WM_mask,sorted_order{counter(1,1)});
                    counter(1,1) = counter(1,1)+1;
                    index_colormap = 1;
                case {3,4}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Fe_noPip.*WM_mask,sorted_order{counter(3,1)});
                    counter(3,1) = counter(3,1)+1;
                    index_colormap = 3;
                case {5,6}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Mye_Pip.*WM_mask,sorted_order{counter(2,1)});
                    counter(2,1) = counter(2,1)+1;
                    index_colormap = 2;     
                case {7,8}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute(Fe_Pip.*WM_mask,sorted_order{counter(4,1)});
                    counter(4,1) = counter(4,1)+1;
                    index_colormap = 4;
                case {9,10}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute((Mye_Pip./Mye_noPip-1)*100.*WM_mask,sorted_order{counter(5,1)});
                    DataImg(isnan(DataImg(:,:,:))) = 0;
                    counter(5,1) = counter(5,1)+1;
                    index_colormap = 5;     
                case {11,12}
                    ax(map_indx) = nexttile(t);
                    DataImg = permute((Fe_Pip./Fe_noPip-1)*100.*WM_mask,sorted_order{counter(6,1)});
                    DataImg(isnan(DataImg(:,:,:))) = 0;
                    counter(6,1) = counter(6,1)+1;
                    index_colormap = 6;
            end
            
            img = squeeze(DataImg(:,:,round(end/2)));
            imagesc(img,colormap_range(index_colormap,:));
            if ~any(map_indx == 9:12)
                colormap(ax(map_indx),biology_colormap);
                colorbar(ax(map_indx),"southoutside");
            else
                colormap(ax(map_indx),"gray");
                colorbar(ax(map_indx),"southoutside");
            end
            set(ax(map_indx), 'visible', 'off', 'YDir', 'normal');
        else
            if map_indx == 13
                ax(map_indx) = nexttile(t,[1 2]);
                histogram(ax(map_indx),Mye_noPip(WM_mask(:)),40,'FaceColor',[254,217,166]/255); hold on;
                plot(ax(map_indx),mean(Mye_noPip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[230,171,2]/255, 'LineWidth',2);grid minor; box off;
                histogram(ax(map_indx),Mye_Pip(WM_mask(:)),40,'FaceColor',[178,223,138]/255); hold on;
                plot(ax(map_indx),mean(Mye_Pip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[51,160,44]/255, 'LineWidth',2);grid minor; box off;                
                plot(ax(map_indx),[0.5 0.5],[0 7e4],'-.x','color',[251,154,153]/255, 'LineWidth',2);grid minor; box off;
            else
                ax(map_indx) = nexttile(t,[1 2]);
                histogram(ax(map_indx),Fe_noPip(WM_mask(:)),40,'FaceColor',[254,217,166]/255); hold on;
                plot(ax(map_indx),mean(Fe_noPip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[230,171,2]/255, 'LineWidth',2);grid minor; box off;
                histogram(ax(map_indx),Fe_Pip(WM_mask(:)),40,'FaceColor',[178,223,138]/255); hold on;
                plot(ax(map_indx),mean(Fe_Pip(WM_mask(:)))*ones(1,2),[0 7e4],'-.x','color',[51,160,44]/255, 'LineWidth',2);grid minor; box off;
                plot(ax(map_indx),[212 212],[0 7e4],'-.x','color',[251,154,153]/255, 'LineWidth',2);grid minor; box off;
                leg = legend({'No pipeline','Mean no pipeline', ...
                              'Pipeline','Mean pipeline',...
                              'Histology reference'},...
                              "Orientation","vertical","NumColumns",2);
                leg.Layout.Tile = 'south';
            end
        end
    end
    
    set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
    set(findobj(gcf,'Position',plot_pos));
    print(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_Stueber_PipelineResults.svg']),'-dsvg');
    %exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_Stueber_PipelineResults.png']),'Resolution',300);
end