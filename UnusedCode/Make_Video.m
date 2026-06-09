function Make_Video(pth_images,pth_video,params)

if ~isfield(params,'mode')
    error('This is not defined. This is required to know what kind of video to make');
end

% Basic video setup
for video_loop = params.loop
    fig_handle = figure;
    set(fig_handle,get_default_figure_settings());
    plot_pos = [100 100 1600 1000];
    set(gcf,'Position',plot_pos);

    if params.is_segment
        writerObj = VideoWriter(fullfile(pth_video,[params.step_file_name '_' params.name_loop num2str(video_loop) '.avi']));
    else
        writerObj = VideoWriter(fullfile(pth_video,[params.step_file_name params.name_loop{video_loop} '.avi']));        
    end
    writerObj.FrameRate = 2;
    open(writerObj);

    switch params.mode
        case 1
            t = tiledlayout(1,3);
            t.TileSpacing = "loose";
            t.Padding = "tight";
            t.TileIndexing = "columnmajor";
            for folder_indx = 1:numel(pth_images)
                params.file_name{folder_indx} = erase(params.file_name{folder_indx},'_is');
                params.file_name{folder_indx} = erase(params.file_name{folder_indx},'_ve');
                if isfield(params,'prefix_vol')
                    if size(params.prefix_vol,2) > 1
                        indx_col = find(params.loop == video_loop);
                        Image_data = cfg_getfile('FPList',fullfile(pth_images{folder_indx}),[params.prefix_vol{folder_indx,indx_col} '.*' params.file_name{folder_indx} '.*' params.name_loop{video_loop} '.nii$']);
                    else
                        Image_data = cfg_getfile('FPList',fullfile(pth_images{folder_indx}),[params.prefix_vol{folder_indx} '.*' params.file_name{folder_indx} '.*' params.name_loop{video_loop} '.nii$']);
                    end
                elseif isfield(params,'suffix_vol')
                    if size(params.suffix_vol,2) > 1
                        indx_col = find(params.loop == video_loop);
                        Image_data = cfg_getfile('FPList',fullfile(pth_images{folder_indx}),['.*' params.name_loop{video_loop} '.*' params.suffix_vol{folder_indx,indx_col} '.nii$']);
                    else
                        Image_data = cfg_getfile('FPList',fullfile(pth_images{folder_indx}),['.*' params.name_loop{video_loop} '.*' params.suffix_vol{folder_indx} '.nii$']);
                    end
                end
                
                if folder_indx == 1
                    Ref_data = Image_data;
                    VolRef_data = spm_vol(Ref_data);
                end
                Vol_data = spm_vol(Image_data);
                Image_vol = acid_read_vols(Vol_data{1,1},VolRef_data{1,1},1);
                colormap gray;
                ax(1) = nexttile(t);
                imagesc(Image_vol(:,:,round(end/2)),params.clim{video_loop});
                ax(2) = nexttile(t);
                imagesc(squeeze(Image_vol(:,round(end/2),:)),params.clim{video_loop}),...
                        title([params.name_loop{video_loop} ' volume: ' params.file_name{folder_indx}]);
                ax(3) = nexttile(t);
                imagesc(squeeze(Image_vol(round(end/2),:,:)),params.clim{video_loop});
                set(ax(1),'Visible','off');
                set(ax(2),'Visible','off');
                set(ax(3),'Visible','off');
                frame = getframe(gcf);
                writeVideo(writerObj,frame);
                delete(nexttile(1));
                delete(nexttile(2));
                delete(nexttile(3));
            end
        case 2
            for folder_indx = 1:numel(pth_images)
                Image_data = cfg_getfile('FPList',fullfile(pth_images(folder_indx)),[params.prefix_vol{folder_indx} num2str(video_loop) '.*'  params.file_name{folder_indx} '.*' '.nii$']);
                if folder_indx == 1
                    Ref_data = Image_data;
                    VolRef_data = spm_vol(Ref_data);
                end
                Vol_data = spm_vol(Image_data);
                Image_vol = acid_read_vols(Vol_data{1,1},VolRef_data{1,1},1);
                colormap gray;
                subplot(1,3,1), imagesc(Image_vol(:,:,round(end/2)),params.clim);
                subplot(1,3,2), imagesc(squeeze(Image_vol(:,round(end/2),:)),params.clim),...
                    title(['Volume: ' params.file_name{folder_indx} ', at segment c' num2str(video_loop)]);
                subplot(1,3,3), imagesc(squeeze(Image_vol(round(end/2),:,:)),params.clim);
                frame = getframe(gcf);
                writeVideo(writerObj,frame);
            end
        case 3
            if ~params.isfibres
                Image_data = cfg_getfile('FPList',fullfile(pth_images),[params.prefix_vol num2str(video_loop) '_Renormalised_.*' '.nii$']);
            else
                Image_data = cfg_getfile('FPList',fullfile(pth_images),[params.prefix_vol params.file_name{video_loop} '.*.nii$']);
            end                
            Vol_data = spm_vol(Image_data);
            RefVol = acid_read_vols(params.RefVol{1,1},params.RefVol{1,1},1);
            Image_vol = acid_read_vols(Vol_data{1,1},params.RefVol{1,1},1);
            Image_vol = Image_vol >= 0.9;
            
            for z_axis = 1:size(RefVol,3)
                if params.isfibres
                    title(['Fibre ' params.file_name{video_loop} ' at 90% threshold']);
                else
                    title(['Tissue class' params.name_loop num2str(video_loop) ' at 90% threshold']);
                end
                ax1 = axes;
                A = imagesc([0,size(RefVol,1)],[0,size(RefVol,2)],RefVol(:,:,z_axis),params.clim{1});
                ax2 = axes;
                B = imagesc([0,size(Image_vol,1)],[0,size(Image_vol,2)],Image_vol(:,:,z_axis),'AlphaData',0.5);
                linkaxes([ax1,ax2]);
                ax2.Visible = 'off';
                ax2.XTick = [];
                ax2.YTick = [];
                colormap(ax1,'gray');
                colormap(ax2,'parula');
                set(ax2,'color','none','visible','off');
                %set(ax1,'title',['Fibre ' params.file_name{video_loop}]);
                frame = getframe(gcf);
                writeVideo(writerObj,frame);
                cla(ax1);
                cla(ax2);
            end
        case 4 %This is a special one where a 2x3 subplot is made. It is required the list of paths of mask files to mask on, loaded in the params.mask_data_mode4!
            t = tiledlayout(2,3);
            t.TileSpacing = "loose";
            t.Padding = "tight";
            t.TileIndexing = "columnmajor";
            for folder_indx = 1:numel(pth_images)
                Image_data = cfg_getfile('FPList',fullfile(pth_images{folder_indx}),[params.prefix_vol{folder_indx} params.file_name{folder_indx} '.*' params.name_loop{video_loop} '.nii$']);
                                                
                if folder_indx == 1
                    Ref_data = Image_data;
                    VolRef_data = spm_vol(Ref_data);
                end
                Vol_data = spm_vol(Image_data);
                Image_vol = acid_read_vols(Vol_data{1,1},VolRef_data{1,1},1);
                Mask_vol = params.mask_data_mode4(:,:,:,folder_indx);

                colormap gray;
                ax(1) = nexttile(t);
                imagesc(Image_vol(:,:,round(end/2)),params.clim{video_loop});
                ax(2) = nexttile(t);
                imagesc(squeeze(Image_vol(:,round(end/2),:)),params.clim{video_loop}),...
                        title([params.name_loop{video_loop} ' volume: ' params.file_name{folder_indx}]);
                ax(3) = nexttile(t);
                imagesc(squeeze(Image_vol(round(end/2),:,:)),params.clim{video_loop});
                ax(4) = nexttile(t);
                imagesc(Mask_vol(:,:,round(end/2)).*Image_vol(:,:,round(end/2)),params.clim{video_loop});
                ax(5) = nexttile(t);
                imagesc(squeeze(Mask_vol(:,round(end/2),:).*Image_vol(:,round(end/2),:)),params.clim{video_loop});
                ax(6) = nexttile(t);
                imagesc(squeeze(Mask_vol(round(end/2),:,:).*Image_vol(round(end/2),:,:)),params.clim{video_loop});
                set(ax(1),'Visible','off');
                set(ax(2),'Visible','off');
                set(ax(3),'Visible','off');
                set(ax(4),'Visible','off');
                set(ax(5),'Visible','off');
                set(ax(6),'Visible','off');
                frame = getframe(gcf);
                writeVideo(writerObj,frame);
                delete(nexttile(1));
                delete(nexttile(2));
                delete(nexttile(3));
                delete(nexttile(4));
                delete(nexttile(5));
                delete(nexttile(6));
            end
    end
    close(writerObj);
    close(fig_handle);
end

end