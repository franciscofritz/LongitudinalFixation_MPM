function apply_transform_to_MPM(folder_list,folder_list_out,params)
% List of open inputs
% Reorient Images: Images to reorient - cfg_files
% Reorient Images: Reorientation Matrix - cfg_entry
% read reoriented MT images for removing outliers

nrun = numel(folder_list);

if isfield(params,'jobpath')
    jobfile = params.jobpath_transform;
else
    jobfile = {'apply_transform_job.m'};
end

jobs = repmat(jobfile, 1, nrun);
inputs = cell(2, nrun);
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
end

if params.force_identity
    Mat_to_use{1} = eye(4);
end

for indx_folder = 1:nrun

    if ~exist(folder_list_out{indx_folder},'dir')
        mkdir(folder_list_out{indx_folder});
    end

    MTsat_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^s.*' params.MPM_names{1} '.nii$']); 
    A_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^s.*' params.MPM_names{4} '.nii$']);    
    R1_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^s.*' params.MPM_names{2} '.nii$']); 
    R2s_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^s.*' params.MPM_names{3} '.nii$']); 
    R2sError_Nii = cfg_getfile('FPList',fullfile(folder_list{indx_folder}),['^s.*' params.MPM_names{5} '.nii$']);

    inputs{1,indx_folder} = [MTsat_Nii;R1_Nii;...
                            R2s_Nii;A_Nii;R2sError_Nii]; % Reorient Images: Images to reorient - cfg_files
    inputs{2,indx_folder} = Mat_to_use{indx_folder}; 
      
    if isfield(params, 'copydata_destination') && isfield(params, 'copydata')
        if ~exist(params.copydata_destination{indx_folder},'dir') && params.copydata
            mkdir(params.copydata_destination{indx_folder});
        end
    end
end

for indx_job = 1:nrun
    spm_jobman('run', jobs{indx_job}, inputs{:,indx_job});
end

end