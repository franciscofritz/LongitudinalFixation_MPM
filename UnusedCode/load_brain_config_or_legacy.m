function brain_config = load_brain_config_or_legacy(brain_path, time_folder_names)
%LOAD_BRAIN_CONFIG_OR_LEGACY Load brain config or fall back to legacy files
%
%   BRAIN_CONFIG = load_brain_config_or_legacy(BRAIN_PATH, TIME_FOLDER_NAMES)
%
%   Tries to load consolidated brain_config.mat. If not found, loads
%   individual .mat files and creates compatible structure.
%
%   Inputs:
%       brain_path - Path to brain folder
%       time_folder_names - Optional. Cell array of folder names (used for fallback calculation)
%
%   This provides backward compatibility while transitioning to new system.

    config_file = fullfile(brain_path, 'brain_config.mat');
    
    if exist(config_file, 'file')
        % Use consolidated config
        brain_config = load_brain_config(brain_path);
    else
        % Fall back to legacy individual files
        fprintf('Using legacy individual .mat files for %s\n', brain_path);
        brain_config = struct();
        
        % Load or calculate days_hh
        timepoints_file = fullfile(brain_path, 'timepoints_brain.mat');
        if exist(timepoints_file, 'file')
            S = load(timepoints_file, 'days_hh');
            if isfield(S, 'days_hh')
                brain_config.days_hh = S.days_hh(:);
            elseif nargin >= 2 && ~isempty(time_folder_names)
                brain_config.days_hh = datenum(time_folder_names,'yymmdd') - datenum(time_folder_names(1),'yymmdd');
            else
                % Try to get folder names from Nii_MPM
                nii_mpm = fullfile(brain_path, 'Nii_MPM');
                if exist(nii_mpm, 'dir')
                    folders = dir(nii_mpm);
                    folders = folders([folders.isdir] & ~ismember({folders.name}, {'.', '..'}));
                    folder_names = {folders.name}';
                    try
                        brain_config.days_hh = datenum(folder_names,'yymmdd') - datenum(folder_names(1),'yymmdd');
                    catch
                        brain_config.days_hh = (0:length(folder_names)-1)';
                    end
                else
                    error('Cannot calculate days_hh: timepoints_brain.mat not found and no Nii_MPM folder');
                end
            end
        elseif nargin >= 2 && ~isempty(time_folder_names)
            brain_config.days_hh = datenum(time_folder_names,'yymmdd') - datenum(time_folder_names(1),'yymmdd');
        else
            % Try to get folder names from Nii_MPM
            nii_mpm = fullfile(brain_path, 'Nii_MPM');
            if exist(nii_mpm, 'dir')
                folders = dir(nii_mpm);
                folders = folders([folders.isdir] & ~ismember({folders.name}, {'.', '..'}));
                folder_names = {folders.name}';
                try
                    brain_config.days_hh = datenum(folder_names,'yymmdd') - datenum(folder_names(1),'yymmdd');
                catch
                    brain_config.days_hh = (0:length(folder_names)-1)';
                end
            else
                error('Cannot calculate days_hh: timepoints_brain.mat not found and no Nii_MPM folder');
            end
        end
        
        % Load fixative names
        fixative_file = fullfile(brain_path, 'TissueFixativeNames.mat');
        if exist(fixative_file, 'file')
            S = load(fixative_file, 'TissueFixative');
            if isfield(S, 'TissueFixative')
                brain_config.fixative = S.TissueFixative;
                if ~iscell(brain_config.fixative)
                    brain_config.fixative = cellstr(brain_config.fixative);
                end
            else
                brain_config.fixative = {};
            end
        else
            brain_config.fixative = {};
        end
        
        % Load transformation matrices
        transform_file = fullfile(brain_path, 'manual_transformation.mat');
        if exist(transform_file, 'file')
            S = load(transform_file);
            if isfield(S, 'Mat')
                brain_config.transformation_matrices = S.Mat;
                brain_config.has_transformations = true;
            elseif isfield(S, 'mat')
                brain_config.transformation_matrices = S.mat;
                brain_config.has_transformations = true;
            else
                brain_config.has_transformations = false;
                brain_config.transformation_matrices = {};
            end
        else
            brain_config.has_transformations = false;
            brain_config.transformation_matrices = {};
        end
        
        brain_config.transformation_file = transform_file;
    end
    
end

