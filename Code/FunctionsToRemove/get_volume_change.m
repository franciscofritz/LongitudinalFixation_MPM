function get_volume_change(main_folder_brains,params)

fig_handle = figure;
set(fig_handle,get_default_figure_settings());
plot_pos = [100 100 1500 1250];
set(gcf,'Position',plot_pos);
t = tiledlayout(2,3);
t.TileSpacing = "loose";
t.Padding = "tight";
t.TileIndexing = "rowmajor";

ax(1) = nexttile(t,[1,3]);
ax(2) = nexttile(t);
ax(3) = nexttile(t);
ax(4) = nexttile(t);
           
[main_folder_brains,~] = fileparts(main_folder_brains);
[~,Brain_Name] = fileparts(main_folder_brains);

whole_time = [];
k_term_fit = [];
whole_brain_vol = [];
whole_dGM_vol = [];
whole_cGM_vol = [];
whole_WM_vol = [];

for brain_data = 1:numel(main_folder_brains)
    path_custom_mask = fullfile(main_folder_brains{brain_data},'250103_TissueReg');
    %path_logJacobian = fullfile(main_folder_brains{brain_data},'250103_LongReg');

    path_sub_TPMs = fullfile(main_folder_brains{brain_data},'tmp_preprocessing_folder','250103_antsLongReg');
    load(fullfile(main_folder_brains{brain_data},'timepoints_brain.mat'),'days_hh');

    cGM_files_list = dir(fullfile(path_sub_TPMs,'*','c1*.nii'));
    WM_files_list = dir(fullfile(path_sub_TPMs,'*','c2*.nii'));
    dGM_files_list = dir(fullfile(path_sub_TPMs,'*','c3*.nii'));

    CustomMask_files_list = dir(fullfile(path_custom_mask,'*','InverseWarped_TPMs','inv_anLR_Dilated*'));
    %LogJacobian_files_list = dir(fullfile(path_logJacobian,'*','anLR_masked*logJacobian*'));

    data_to_remove = get_dates_to_remove({path_custom_mask});
    
    for file_indx = 1:numel(cGM_files_list)
        if file_indx == 1
            customMask_nii = dir(fullfile(main_folder_brains{brain_data},['Dilated_' Brain_Name{brain_data} '_HH_Mask.nii']));
            %logJac_nii = dir(fullfile(LogJacobian_files_list(1).folder,LogJacobian_files_list(1).name));
            %logJac_nii_vol = niftiinfo(fullfile(logJac_nii.folder,logJac_nii.name));
            %logJac_vol = ones(size(niftiread(logJac_nii_vol)));
        else
            customMask_nii = dir(fullfile(CustomMask_files_list(file_indx-1).folder,CustomMask_files_list(file_indx-1).name));
            %logJac_nii = dir(fullfile(LogJacobian_files_list(file_indx-1).folder,LogJacobian_files_list(file_indx-1).name));
            %logJac_nii_vol = niftiinfo(fullfile(logJac_nii.folder,logJac_nii.name));
            %logJac_vol = logJac_nii_vol.MultiplicativeScaling * ...
            %  (double(niftiread(logJac_nii_vol)) + logJac_nii_vol.AdditiveOffset);
        end

        %Jac_vol = exp(logJac_vol);
        
        customMask_nii_vol = niftiinfo(fullfile(customMask_nii.folder,customMask_nii.name));
        customMask_vol = customMask_nii_vol.MultiplicativeScaling * ...
              (double(niftiread(customMask_nii_vol)) + customMask_nii_vol.AdditiveOffset);

        cGM_vol_nii = niftiinfo(fullfile(cGM_files_list(file_indx).folder,cGM_files_list(file_indx).name));
        cGM_vol = cGM_vol_nii.MultiplicativeScaling * ...
                  (double(niftiread(cGM_vol_nii)) + cGM_vol_nii.AdditiveOffset);

        wm_vol_nii = niftiinfo(fullfile(WM_files_list(file_indx).folder,WM_files_list(file_indx).name)); 
        WM_vol = wm_vol_nii.MultiplicativeScaling * ...
                 (double(niftiread(wm_vol_nii)) + wm_vol_nii.AdditiveOffset);

        dGM_vol_nii = niftiinfo(fullfile(dGM_files_list(file_indx).folder,dGM_files_list(file_indx).name));
        dGM_vol = dGM_vol_nii.MultiplicativeScaling * ...
                 (double(niftiread(dGM_vol_nii)) + dGM_vol_nii.AdditiveOffset);

        wholeBrain = (cGM_vol + WM_vol + dGM_vol) .* customMask_vol;

        TotalVol(file_indx,3) = sum((cGM_vol .* customMask_vol) > 0.9,'all');
        TotalVol(file_indx,4) = sum((WM_vol .* customMask_vol) > 0.9,'all');
        TotalVol(file_indx,2) = sum((dGM_vol .* customMask_vol) > 0.9,'all');
        TotalVol(file_indx,1) = sum(wholeBrain > 0.9,'all');

        %if file_indx == 1
        %    cGM_vol_is = (cGM_vol .* customMask_vol) > 0.9;
        %    WM_vol_is = (WM_vol .* customMask_vol) > 0.9;
        %    dGM_vol_is = (dGM_vol .* customMask_vol) > 0.9;
        %    wholeBrain_is = wholeBrain > 0.9;
        %end

        %TotalVol(file_indx,7) = sum(Jac_vol(cGM_vol_is),'all')/sum(cGM_vol_is,'all') - 1;
        %TotalVol(file_indx,8) = sum(Jac_vol(WM_vol_is),'all')/sum(WM_vol_is,'all') - 1;
        %TotalVol(file_indx,6) = sum(Jac_vol(dGM_vol_is),'all')/sum(dGM_vol_is,'all') - 1;
        %TotalVol(file_indx,5) = sum(Jac_vol(wholeBrain_is),'all')/sum(wholeBrain_is,'all') - 1;
        if ~isempty(data_to_remove{1})
            [~,time_name,~] = fileparts(cGM_files_list(file_indx).folder);
            if any(strcmp(time_name,data_to_remove{1}))
                TotalVol(file_indx,:) = NaN;
                days_hh(file_indx) = NaN;
            end
        end
    end

    for subplot_indx = 1:4
        percentage_vol_change = (1 - TotalVol(1:end,subplot_indx)/TotalVol(1,subplot_indx))*100;
        scatter(ax(subplot_indx),days_hh(1:numel(TotalVol(:,subplot_indx))),...
                percentage_vol_change,'filled','DisplayName',Brain_Name{brain_data}); grid minor; box off;
        hold(ax(subplot_indx),'on');
        grid(ax(subplot_indx), 'minor'); % Minor grid on
        box(ax(subplot_indx), 'off'); % Remove box
        xlim(ax(subplot_indx),[0,150]);hold on;
        xlabel(ax(subplot_indx),'Time [days]'); hold on;
    end
   
    whole_time = [whole_time; days_hh(1:numel(TotalVol(:,subplot_indx)))-days_hh(1)];
    k_term_fit = [k_term_fit,(0:(numel(TotalVol(:,subplot_indx))-1))];
    whole_brain_vol = [whole_brain_vol;(1 - TotalVol(:,1)/TotalVol(1,1))];
    whole_dGM_vol = [whole_dGM_vol;(1 - TotalVol(:,2)/TotalVol(1,2))];
    whole_cGM_vol = [whole_cGM_vol;(1 - TotalVol(:,3)/TotalVol(1,3))];
    whole_WM_vol = [whole_WM_vol;(1 - TotalVol(:,4)/TotalVol(1,4))];
    clearvars TotalVol
end

% Fitting data here
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% The equation used is r\Delta V_k = 1 - (\delta)^-3 * 
% exp(-3*(t_k - t_0)/t_c); where t_c and \delta are being fitted.
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
y_data = log((1-whole_brain_vol)*100);
x_data = [k_term_fit', -whole_time];

index_to_remove = find(whole_time > 150);
y_data(index_to_remove) = [];
x_data(index_to_remove,:) = [];
y_data(isnan(y_data)) = [];
x_data(isnan(x_data(:,2)),:) = [];

t_c = robustfit(x_data,y_data,'bisquare');
t_c = x_data\y_data;
model_to_fit = @(time) 1 - exp(t_c(2).*time).*exp(-t_c(3).*time);

fplot(ax(1),@(x) model_to_fit(x)*100,[0,150],'-.k','LineWidth',2); hold on;

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Figure setup and export
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
linkaxes(ax(2:4),'y');
ylabel(ax(1),'% volume shrinkage, \DeltaV(t) []','FontSize',20,'FontWeight','bold');
ylabel(ax(2),'% volume shrinkage, \DeltaV(t) []','FontSize',20,'FontWeight','bold');
title(ax(1),'Whole brain','FontSize',20,'FontWeight','bold');
title(ax(2),'Deep gray matter (dGM)','FontSize',20,'FontWeight','bold');
title(ax(3),'Cortical gray matter (cGM)','FontSize',20,'FontWeight','bold');
title(ax(4),'White Matter (WM)','FontSize',20,'FontWeight','bold');
leg = legend(ax(4));
leg.NumColumns = 5;
leg.Orientation = 'horizontal';
leg.Layout.Tile = 'south';
set(findobj(gcf,'type','axes'), 'FontSize', 20, 'FontWeight', 'bold');
set(findobj(gcf,'Position',plot_pos))
exportgraphics(gcf,fullfile(params.output_results,[datestr(today,'yymmdd') '_VolumeShrinkage.png']),'Resolution',300);





