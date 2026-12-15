function brain_list = get_canonical_brain_list(available_brains)
%GET_CANONICAL_BRAIN_LIST Return Brain1–Brain6 in fixed plot order.

    canonical_brains = ["Brain1", "Brain2", "Brain3", "Brain5", "Brain6"];
    available_brains = string(available_brains);
    brain_list = canonical_brains(ismember(canonical_brains, available_brains));
end
