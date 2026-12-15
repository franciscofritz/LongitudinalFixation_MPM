function region_value_column = get_region_value_column(params)
% Return the table variable name for regional MPM summary values (mean or median).

    if isfield(params, 'region_value_column') && ~isempty(params.region_value_column)
        region_value_column = char(params.region_value_column);
        return;
    end

    if isfield(params, 'stats') && strcmp(params.stats, 'Mean')
        region_value_column = 'Mean_Region';
    else
        region_value_column = 'Median_Region';
    end
end
