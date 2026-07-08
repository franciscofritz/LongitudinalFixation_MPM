function colour_list = get_brain_plot_colours(brain_names)
%GET_BRAIN_PLOT_COLOURS Stable Dark2 colors for Brain1, Brain2, Brain3, Brain5, Brain6.

    canonical_brains = ["Brain1", "Brain2", "Brain3", "Brain5", "Brain6"];
    canonical_colours = brewermap(numel(canonical_brains), 'Dark2');

    brain_names = string(brain_names);
    colour_list = zeros(numel(brain_names), 3);
    for brain_idx = 1:numel(brain_names)
        match_idx = find(canonical_brains == brain_names(brain_idx), 1);
        if isempty(match_idx)
            error('get_brain_plot_colours:UnknownBrain', ...
                'No plot colour assigned for %s.', brain_names(brain_idx));
        end
        colour_list(brain_idx, :) = canonical_colours(match_idx, :);
    end
end
