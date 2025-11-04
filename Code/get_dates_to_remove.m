function data_to_remove = get_dates_to_remove(str_brains)

data_to_remove = cell(numel(str_brains),1);

for brain_indx = 1:numel(str_brains)
    switch str_brains(brain_indx)
        case "Brain1"
            dates_brain = [];
        case "Brain2"
            dates_brain = [];
        case "Brain3"
            dates_brain = ["181208","190122"];
        case "Brain5"
            dates_brain = ["190513","190627","220228","220305"];
        case "Brain6"
            dates_brain = ["200402","200404","201028"];
    end
    data_to_remove{brain_indx,1} = dates_brain;
end

end

