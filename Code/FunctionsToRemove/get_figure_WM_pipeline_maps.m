function get_figure_WM_pipeline_maps(Mye_noPip,Mye_Pip,Fe_noPip,Fe_Pip,params)

    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 750 1000];
    set(gcf,'Position',plot_pos);
    t = tiledlayout(4,4);
    t.TileSpacing = "loose";
    t.Padding = "tight";
    t.TileIndexing = "columnmajor";

    sorted_order = {[2 1 3]; [3 2 1]; [3 1 2]};
    counter = ones(4,1);
    colormap_range = [-0.2 0.2; 0.5 0.8; -550 0; -550 0];


    for map_indx = 1:16
        switch map_indx
            case {1,2,5}
                DataImg = permute(Mye_noPip,sorted_order{counter(1,1)});
                counter(1,1) = counter(1,1)+1;
                index_colormap = 1;
            case {3,4,7}
                DataImg = permute(Mye_Pip,sorted_order{counter(2,1)});
                counter(2,1) = counter(2,1)+1;
                index_colormap = 2;
            case {9,10,13}
                DataImg = permute(Fe_noPip,sorted_order{counter(3,1)});
                counter(3,1) = counter(3,1)+1;
                index_colormap = 3;
            case {11,12,15}
                DataImg = permute(Fe_Pip,sorted_order{counter(4,1)});
                counter(4,1) = counter(4,1)+1;
                index_colormap = 4;
        end
        
        ax(map_indx) = nexttile(t);
        if ~any(map_indx == [6, 8, 14, 16])
            img = squeeze(DataImg(:,:,round(end/2)));
            imagesc(img,colormap_range(index_colormap,:));
            
%             if any(map_indx == [2, 4, 10, 12])
%                 colorbar(ax(map_indx),"eastoutside");
%             end
        end
        colormap(ax(map_indx),"gray");
    end

    set(findobj(gcf,'type','axes'), 'visible', 'off', 'YDir', 'normal');
    set(findobj(gcf,'Position',plot_pos));
    exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_Stueber_WMMaps.png']),'Resolution',300);

end