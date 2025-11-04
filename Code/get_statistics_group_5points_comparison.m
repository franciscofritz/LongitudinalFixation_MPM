function [difference, weighted_mean, weighted_sd, ...
          t_statistic, p_value, SolutionMedianValues] = ...
                        get_statistics_group_5points_comparison(invivo_values, ...
                                                        insitu_values, ...
                                                        newPFA_table, ...
                                                        commonPFA_table, ...
                                                        lastPFA_table, ...
                                                        PBS_table, ...
                                                        complete_medium_table, ...
                                                        params)

MPM_index_value = params.MPM_index_value;
MPM_name = params.MPM_name;
tissue_name = params.tissue_name;
tissue_indx = params.tissue_index_value;
difference = NaN*ones(1,5);
t_statistic = NaN*ones(1,5);
p_value = NaN*ones(1,5);

PBSMedianVals_Solution = complete_medium_table(ismember(complete_medium_table.("ROI"), "Solution") & ...
                                               ismember(complete_medium_table.("MPM-Contrast"),MPM_name(MPM_index_value)) & ...
                                               ismember(complete_medium_table.Fixative,'PBS'),{'Brain_Name','Median_Region'});
PBSMedianVals_Solution.Properties.VariableNames = {'Brain_Name','Solution_Median_Region'};
SolutionMedianValues = PBSMedianVals_Solution.Solution_Median_Region;

if MPM_index_value == 4
    % A normalisation for in situ brains
    dataset1 = complete_medium_table.Brain_Name(ismember(complete_medium_table.("ROI"), tissue_name(tissue_indx)) & ...
                                                ismember(complete_medium_table.("MPM-Contrast"),MPM_name(MPM_index_value)) & ...
                                                ismember(complete_medium_table.Fixative,'In-Situ'));
    values1 = insitu_values;
    [~,loc] = ismember(dataset1,PBSMedianVals_Solution.Brain_Name);
    normalised_table = table(dataset1(loc ~= 0),values1(loc ~= 0)./PBSMedianVals_Solution.Solution_Median_Region(loc(loc ~= 0)),...
        'VariableNames',{'Brain_Name','Median_Region'});
    insitu_values = normalised_table.Median_Region;

    % A normalisation for new PFA time-points range
    dataset1 = newPFA_table.Brain_Name;
    values1 = newPFA_table.Median_Region;
    [~,loc] = ismember(dataset1,PBSMedianVals_Solution.Brain_Name);
    normalised_table = table(dataset1(loc ~= 0),values1(loc ~= 0)./PBSMedianVals_Solution.Solution_Median_Region(loc(loc ~= 0)),...
        'VariableNames',{'Brain_Name','Median_Region'});
    newPFA_table = normalised_table;

    % A normalisation for the rest of the time-points
    commonPFA_table = join(commonPFA_table,PBSMedianVals_Solution,'Keys','Brain_Name');
    commonPFA_table.Median_Region = commonPFA_table.Median_Region ./ commonPFA_table.Solution_Median_Region;
    lastPFA_table = join(lastPFA_table,PBSMedianVals_Solution,'Keys','Brain_Name');
    lastPFA_table.Median_Region = lastPFA_table.Median_Region ./ lastPFA_table.Solution_Median_Region;
    PBS_table = join(PBS_table,PBSMedianVals_Solution,'Keys','Brain_Name');
    PBS_table.Median_Region = PBS_table.Median_Region ./ PBS_table.Solution_Median_Region;
end

% Summary statistics for each tissue stage: weighted mean,
% weighted variance and total degrees of freedom.
summaryTable_nPFA = groupsummary(newPFA_table,{'Brain_Name'},{'mean','std'},'Median_Region');
summaryTable_cPFA = groupsummary(commonPFA_table,{'Brain_Name'},{'mean','std'},'Median_Region');
summaryTable_lPFA = groupsummary(lastPFA_table,{'Brain_Name'},{'mean','std'},'Median_Region');

summaryTable_nPFA.Properties.VariableNames = {'Brain_Name','Sample_Size','Mean_Median_Region','Std_Median_Region'};
summaryTable_cPFA.Properties.VariableNames = summaryTable_nPFA.Properties.VariableNames;
summaryTable_lPFA.Properties.VariableNames = summaryTable_nPFA.Properties.VariableNames;

weighted_mean_nPFA = sum(summaryTable_nPFA.Mean_Median_Region .* summaryTable_nPFA.Sample_Size)/ sum(summaryTable_nPFA.Sample_Size);
weighted_mean_cPFA = sum(summaryTable_cPFA.Mean_Median_Region .* summaryTable_cPFA.Sample_Size)/ sum(summaryTable_cPFA.Sample_Size);
weighted_mean_lPFA = sum(summaryTable_lPFA.Mean_Median_Region .* summaryTable_lPFA.Sample_Size)/ sum(summaryTable_lPFA.Sample_Size); 

weighted_var_nPFA = sum(summaryTable_nPFA.Std_Median_Region.^2 .* (summaryTable_nPFA.Sample_Size - 1));
weighted_var_cPFA = sum(summaryTable_cPFA.Std_Median_Region.^2 .* (summaryTable_cPFA.Sample_Size - 1));
weighted_var_lPFA = sum(summaryTable_lPFA.Std_Median_Region.^2 .* (summaryTable_lPFA.Sample_Size - 1));

df_nPFA = sum(summaryTable_nPFA.Sample_Size) - height(summaryTable_nPFA);
df_cPFA = sum(summaryTable_cPFA.Sample_Size) - height(summaryTable_cPFA);
df_lPFA = sum(summaryTable_lPFA.Sample_Size) - height(summaryTable_lPFA);

weighted_mean = [invivo_values(1);mean(insitu_values);weighted_mean_nPFA;weighted_mean_cPFA;weighted_mean_lPFA;mean(PBS_table.Median_Region)];
weighted_sd = sqrt([invivo_values(2)^2;var(insitu_values);weighted_var_nPFA;weighted_var_cPFA;weighted_var_lPFA;sum(var(PBS_table.Median_Region))]);

%Different groups for statistical estimation
wm_Group1 = {invivo_values(1);insitu_values;weighted_mean_nPFA;weighted_mean_cPFA;lastPFA_table.Median_Region};
wv_Group1 = {invivo_values(2);[];weighted_var_nPFA;weighted_var_cPFA;[]};
df_Group1 = {0;0;df_nPFA;df_cPFA;df_lPFA};
ss_Group1 = {25;4;sum(summaryTable_nPFA.Sample_Size);sum(summaryTable_cPFA.Sample_Size);sum(summaryTable_lPFA.Sample_Size)};

wm_Group2 = {insitu_values;newPFA_table.Median_Region;weighted_mean_cPFA;weighted_mean_lPFA;PBS_table.Median_Region};
wv_Group2 = {[];[];weighted_var_cPFA;weighted_var_lPFA;[]};
df_Group2 = {0;df_nPFA;df_cPFA;df_lPFA;0};
ss_Group2 = {4;sum(summaryTable_nPFA.Sample_Size);sum(summaryTable_cPFA.Sample_Size);sum(summaryTable_lPFA.Sample_Size);4};

% Statistics estimation:
for group_indx = 1:5
    difference(group_indx) = (weighted_mean(group_indx+1)./weighted_mean(group_indx) - 1) * 100;

    if group_indx == 1
        if MPM_index_value ~= 4
            [~,p,~,stats] = ttest(wm_Group2{group_indx},wm_Group1{group_indx},'Alpha',0.05,'Tail','both');
            t_statistic(group_indx) = stats.tstat;
            p_value(group_indx) = p;
        else
            t_statistic(group_indx) = 0;
            p_value(group_indx) = 1;
            difference(group_indx) = NaN;
        end
    elseif group_indx == 2 || group_indx == 5
        num_bootstrap_samples = 1000;
        bootstrap_means1 = zeros(num_bootstrap_samples,1);
        bootstrap_means2 = zeros(num_bootstrap_samples,1);

        for boot_indx = 1:num_bootstrap_samples
            bootstrap_sample1 = datasample(wm_Group1{group_indx},numel(wm_Group2{group_indx}),'Replace',true);
            bootstrap_sample2 = datasample(wm_Group2{group_indx},numel(wm_Group1{group_indx}),'Replace',true);

            bootstrap_means1(boot_indx) = mean(bootstrap_sample1);
            bootstrap_means2(boot_indx) = mean(bootstrap_sample2);
        end
        [h,p] = ttest(bootstrap_means1,bootstrap_means2);%,'Vartype','unequal');
        t_statistic(group_indx) = h;
        p_value(group_indx) = p;
    else
        pooled_var = (wv_Group1{group_indx} + wv_Group2{group_indx})/(df_Group1{group_indx} + df_Group2{group_indx});
        pooled_se = sqrt(pooled_var * (1/ss_Group1{group_indx} + 1/ss_Group2{group_indx}));
        t_statistic(group_indx) = (wm_Group1{group_indx} - wm_Group2{group_indx})/ pooled_se;

        df_group = pooled_se.^4 /((pooled_var/ss_Group1{group_indx})^2/df_Group1{group_indx} + (pooled_var/ss_Group2{group_indx})^2/df_Group2{group_indx});
        p_value(group_indx) = 2 * (1 - tcdf(abs(t_statistic(group_indx)), df_group));
    end
end                           

end