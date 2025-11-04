function set_longreg_nonInSitu(folder_input,folder_output,params)

% This script runs across the each time point of the brains 1,2,3,5,6 and 
% calculates the transformation from brain at time point N to first time 
% point. To this end, it combines the longitudinal transformation from
% brain N to brain-mid-point (per brain) and the inverse from brain
% mid-point to first time point. For the resulting transformation per brain
% and time point the jacobian map is calculated.
% S.Mohammadi 7.07.2025

spm('defaults', 'FMRI');
files_to_deform = dir(fullfile(folder_input,'**/rtr*MTsat*RESAMP.nii'));
% 
if ~strcmp(params.brain_name,'Brain5') % Removes the in situ point
    files_to_deform(1) = [];
    params.timepoint_name(1) = [];
end

disp('. Performing serial longitudinal registration for dataset.');
inputs = cell(2,1);
inputs{1,1} = fullfile({files_to_deform.folder}',{files_to_deform.name}');
inputs{2,1} = (1:numel(files_to_deform));
spm_jobman('run', params.batch_serial_longreg_job, inputs{:});

deform_files = dir(fullfile(folder_input,'**/y*RESAMP.nii'));
fullpath_output_folder = cell(numel(deform_files),1);

% start generating the inverse transformation for the first time point
for def_indx = 1:numel(deform_files)
    indx_output_folder = ...
        cellfun(@(d) contains(files_to_deform(def_indx).name, d), params.timepoint_name);  
    
    fullpath_output_folder{def_indx} = ...
        fullfile(folder_output, params.timepoint_name{indx_output_folder});
    
    if ~exist(fullpath_output_folder{def_indx},'dir')
        mkdir(fullpath_output_folder{def_indx});
    else
        rmdir(fullpath_output_folder{def_indx},'s');
        mkdir(fullpath_output_folder{def_indx});
    end
    
    disp(['. Applying deformation to 1.5 resampled data of folder ' params.timepoint_name{indx_output_folder}]);
    inputs  = cell(3,1);
    inputs{1,1} = fullfile({deform_files(def_indx).folder}',{deform_files(def_indx).name}');
    inputs{2,1} = {fullfile(files_to_deform(def_indx).folder,files_to_deform(def_indx).name)}; % Deformations: Image to base inverse on - cfg_files
    inputs{3,1} = fullpath_output_folder(def_indx); % Deformations: Apply to - cfg_files
    spm_jobman('run',  params.write_deformation_job, inputs{:});

    if def_indx == 1 % Get inverse of the deformation for the  time-point
        disp(['. Obtaining inverse deformation of folder ' params.timepoint_name{indx_output_folder}]);
        inputs{3,1} = ['i' deform_files(def_indx).name]; % Deformations: Save as - cfg_entry
        inputs{4,1} = fullpath_output_folder(def_indx); % Deformations: Apply to - cfg_files
        spm_jobman('run', params.inverse_deformation_job, inputs{:});
    end
end
    
% start combining deformation fields and calculating the resulting
% jacobian % Tissue shrinkage estimation
for def_indx = 1:numel(deform_files)
    disp(['. Estimating Jacobian for folder ' params.timepoint_name{def_indx}]);
    [~, timepoint_folder] = fileparts(fullpath_output_folder(def_indx));
    inputs = cell(6,1);
    inputs{1,1} = fullfile({deform_files(def_indx).folder}',{deform_files(def_indx).name}'); % Deformations: Deformation Field - cfg_files
    inputs{2,1} = fullfile(fullpath_output_folder(1),['y_i' deform_files(1).name]); % Deformations: Deformation Field - cfg_files
    inputs{3,1} = ['CompositeDefToFirstExVivo_' timepoint_folder]; % Deformations: Save as - cfg_entry
    inputs{4,1} = fullpath_output_folder(def_indx); % Deformations: Output directory - cfg_files
    inputs{5,1} = ['JacDet_CompositeDefToFirstExVivo_' timepoint_folder]; % Deformations: Save as - cfg_entry
    inputs{6,1} = fullpath_output_folder(def_indx); % Deformations: Output directory - cfg_files
    spm_jobman('run', params.combine_deformations_job, inputs{:});
end

end