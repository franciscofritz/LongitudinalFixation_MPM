function apply_transform(folder_list,folder_list_out,params)
% List of open inputs
% Reorient Images: Images to reorient - cfg_files
% Reorient Images: Reorientation Matrix - cfg_entry
% read reoriented MT images for removing outliers

nrun = numel(folder_list);

if isfield(params,'jobpath')
    jobfile = params.jobpath;
else
    jobfile = {'apply_transform_job.m'};
end

spm('defaults', 'FMRI');

if ~isfield(params,'Matrix_Transformation')
    error('Transformation matrices not available, code stops here!');
else
    if ischar(params.Matrix_Transformation) || isstring(params.Matrix_Transformation)
        load(params.Matrix_Transformation);
        if exist('Mat','var')
            if size(Mat,1) == numel(folder_list) || size(Mat,2) == numel(folder_list)
                Mat_to_use = Mat;
            elseif size(Mat,1) == numel(folder_list)-1 || size(Mat,2) == numel(folder_list)-1
                Mat_to_use = [eye(4);Mat];
            elseif size(Mat,1) == numel(folder_list)+1 || size(Mat,2) == numel(folder_list)+1
                Mat_to_use = Mat(2:end);
            else
                error('At least 2 less/1 more transformation matrices than time points');
            end
        elseif exist('mat','var')
            if size(mat,1) == numel(folder_list) || size(mat,2) == numel(folder_list)
                Mat_to_use = mat;
            elseif size(mat,1) == numel(folder_list)-1 || size(mat,2) == numel(folder_list)-1
                Mat_to_use = [eye(4);mat];
            else
                error('At least 2 less/1 more transformation matrices than time points');
            end
        else
            error('Wrong name of the cell variable in manual_transformation.mat');
        end
    elseif isnumeric(params.Matrix_Transformation) || iscell(params.Matrix_Transformation)
        Mat_to_use = params.Matrix_Transformation;
    end
    disp('. Manual transformation matrices loaded.');
end

if params.force_identity
    Mat_to_use{1} = eye(4);
end

for indx_folder = 1:nrun
    [~, timepoint_folder] = fileparts(folder_list{indx_folder});
    disp(['. Getting files to transform from (Thresholded data) folder ' timepoint_folder]);

    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    else
        rmdir(folder_list_out{indx_folder},'s');
        mkdir(folder_list_out{indx_folder});
    end

    mpm_files = dir(fullfile(folder_list{indx_folder},'th*nii*'));
    bc_a_mpm_file = dir(fullfile(folder_list{indx_folder},'bc_th*nii*'));
    masked_mt_file = dir(fullfile(folder_list{indx_folder},'cleaned_masked_th*nii*')); 
    
    list_files = [mpm_files; bc_a_mpm_file; masked_mt_file];

    arrayfun(@(f) copyfile(fullfile(f.folder, f.name), ...
                           fullfile(folder_list_out{indx_folder}, f.name)),...
                           list_files);

    all_files = dir(fullfile(folder_list_out{indx_folder},'*.nii.gz'));
    for gunzip_indx = 1:numel(all_files)
        gunzip(fullfile(all_files(gunzip_indx).folder, ...
                        all_files(gunzip_indx).name));
    end
    
    all_gunziped_files = dir(fullfile(folder_list_out{indx_folder},'*.nii'));
    
    disp('. All images loaded for manual transformation');
    inputs = cell(2,1);
    inputs{1,1} = fullfile({all_gunziped_files.folder}',{all_gunziped_files.name}');
    inputs{2,1} = Mat_to_use{indx_folder};
    spm_jobman('run', jobfile, inputs{:});

    disp(['. Compressing and deleting images from (Manually-reg data) folder ' timepoint_folder '.']);

    all_transformed_files = dir(fullfile(folder_list_out{indx_folder},'tr*.nii'));
    for gzip_indx = 1:numel(all_transformed_files)
        gzip(fullfile(all_transformed_files(gzip_indx).folder, ...
                      all_transformed_files(gzip_indx).name));
    end

    arrayfun(@(f) delete(fullfile(f.folder, f.name)), all_transformed_files);
    arrayfun(@(f) delete(fullfile(folder_list_out{indx_folder}, f.name)), list_files);   
    
    remaining_files = dir(fullfile(folder_list_out{indx_folder},'*.nii'));
    arrayfun(@(f) delete(fullfile(f.folder, f.name)), remaining_files);
end

end