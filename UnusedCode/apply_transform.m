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
        % Legacy: load from file
        load(params.Matrix_Transformation);
        if exist('Mat','var')
            Mat_input = Mat;
        elseif exist('mat','var')
            Mat_input = mat;
        else
            error('Wrong name of the cell variable in manual_transformation.mat');
        end
    elseif isnumeric(params.Matrix_Transformation) || iscell(params.Matrix_Transformation)
        % Direct cell array or numeric
        Mat_input = params.Matrix_Transformation;
    else
        error('Invalid Matrix_Transformation format');
    end
    
    % Handle size mismatches (can be n, n-1, or n+1 folders)
    if iscell(Mat_input)
        num_mats = length(Mat_input);
    else
        num_mats = size(Mat_input, 1);
    end
    
    num_folders = numel(folder_list);
    
    if num_mats == num_folders
        Mat_to_use = Mat_input;
    elseif num_mats == num_folders - 1
        % First folder uses identity, rest use provided matrices
        if iscell(Mat_input)
            Mat_to_use = [{eye(4)}; Mat_input(:)];
        else
            Mat_to_use = [{eye(4)}; num2cell(Mat_input, 2)];
        end
    elseif num_mats == num_folders + 1
        % Skip first matrix
        if iscell(Mat_input)
            Mat_to_use = Mat_input(2:end);
        else
            Mat_to_use = Mat_input(2:end, :);
        end
    else
        error('Transformation matrices (%d) must match number of folders (%d), or be %d-1 or %d+1', ...
            num_mats, num_folders, num_folders, num_folders);
    end
    
    % Ensure cell format for indexing
    if ~iscell(Mat_to_use) && isnumeric(Mat_to_use)
        Mat_to_use = num2cell(Mat_to_use, 2);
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