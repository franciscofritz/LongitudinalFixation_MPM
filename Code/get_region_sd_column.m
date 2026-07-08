function region_sd_column = get_region_sd_column(params)
% Return the table variable name for regional MPM spread (voxel-wise SD).

    if isfield(params, 'region_sd_column') && ~isempty(params.region_sd_column)
        region_sd_column = char(params.region_sd_column);
        return;
    end

    if isfield(params, 'stats') && strcmp(params.stats, 'Mean')
        region_sd_column = 'Sd_mean_Region';
    else
        region_sd_column = 'Sd_median_Region';
    end
end
