function index_corrected = apply_manual_alignment_for_segment_and_AbCorrected(folder_list, params)

index_corrected = [];

switch params.Brain_Name
    case 'Brain1'
        index_corrected = find(strcmp(params.file_name, '180526'));
    case 'Brain3'
        index_corrected = find(strcmp(params.file_name, '190722'));
    case 'Brain5'
        index_corrected(1) = find(strcmp(params.file_name, '190818'));
        index_corrected(2) = find(strcmp(params.file_name, '220228'));
        index_corrected(3) = find(strcmp(params.file_name, '220305'));
    case 'Brain6'
        index_corrected(1) = find(strcmp(params.file_name, '200402'));
        index_corrected(2) = find(strcmp(params.file_name, '200403'));
    otherwise
        index_corrected = 0;
        return;
end

params.index_to_apply = index_corrected;
load(params.Matrix_Transformation);
params.Matrix_Transformation = Mat(index_corrected);
apply_transform_to_MPM(folder_list(index_corrected),...
                       folder_list(index_corrected),...
                       params);

end