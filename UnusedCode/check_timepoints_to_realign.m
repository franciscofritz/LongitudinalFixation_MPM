function [index_corrected, Matrix_Transformation] = ...
                check_timepoints_to_realign(folder_list, params)

index_corrected = [];
[~, folder_name, ~] = fileparts(folder_list);
load(params.Matrix_Transformation);

re_search_index = 0;
if numel(params.file_name) ~= numel(folder_list)
    re_search_index = 1;
end

switch params.brain_name
    case 'Brain1'
        index_corrected = find(strcmp(folder_name, '180526'));
        if re_search_index
            Matrix_Transformation = Mat(find(strcmp(params.file_name, '180526')));
        else
            Matrix_Transformation = Mat(index_corrected);
        end
    case 'Brain3'
        index_corrected(1) = find(strcmp(folder_name, '190703'));
        index_corrected(2) = find(strcmp(folder_name, '190722'));
        if re_search_index
            Matrix_Transformation = Mat(find(strcmp(params.file_name, '190703') | strcmp(folder_name, '190722')));
        else
            Matrix_Transformation = Mat(index_corrected);
        end
    case 'Brain5'
        index_corrected = find(strcmp(folder_name, '190818'));
        if re_search_index
            Matrix_Transformation = Mat(find(strcmp(params.file_name, '190818')));
        else
            Matrix_Transformation = Mat(index_corrected);
        end
    case 'Brain6'
        index_corrected(1) = find(strcmp(folder_name, '200402'));
        index_corrected(2) = find(strcmp(folder_name, '200403'));
        if re_search_index
            Matrix_Transformation = Mat(find(strcmp(params.file_name, '200402') | strcmp(folder_name, '200403')));
        else
            Matrix_Transformation = Mat(index_corrected);
        end
    otherwise
        index_corrected = 0;
        return;
end

end