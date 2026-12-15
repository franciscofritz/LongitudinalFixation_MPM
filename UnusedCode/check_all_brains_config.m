function inconsistencies = check_all_brains_config(brain_paths, create_configs)
%CHECK_ALL_BRAINS_CONFIG Check all brains for configuration inconsistencies
%
%   INCONSISTENCIES = check_all_brains_config(BRAIN_PATHS, CREATE_CONFIGS)
%
%   Checks all brains and reports inconsistencies in folder counts vs data arrays.
%
%   Inputs:
%       brain_paths - Cell array of brain folder paths, or base path containing BrainX folders
%       create_configs - If true, creates config files if missing (default: false)
%
%   Outputs:
%       inconsistencies - Structure with inconsistency details per brain

    if nargin < 2
        create_configs = false;
    end
    
    % Get brain paths if base path provided
    if ischar(brain_paths) || isstring(brain_paths)
        base_path = char(brain_paths);
        brain_folders = dir(fullfile(base_path, 'Brain*'));
        brain_folders = brain_folders([brain_folders.isdir]);
        brain_paths = fullfile({brain_folders.folder}', {brain_folders.name}');
    end
    
    inconsistencies = struct();
    
    fprintf('Checking %d brain(s) for configuration inconsistencies...\n\n', length(brain_paths));
    
    for i = 1:length(brain_paths)
        brain_path = brain_paths{i};
        [~, brain_name] = fileparts(brain_path);
        
        fprintf('========================================\n');
        fprintf('Checking %s\n', brain_name);
        fprintf('========================================\n');
        
        config_file = fullfile(brain_path, 'brain_config.mat');
        
        % Create config if needed
        if create_configs || ~exist(config_file, 'file')
            if ~exist(config_file, 'file')
                fprintf('Config file not found, creating...\n');
            end
            try
                create_brain_config_file(brain_path, config_file);
            catch ME
                fprintf('ERROR creating config for %s: %s\n', brain_name, ME.message);
                inconsistencies.(brain_name) = struct('error', ME.message);
                continue;
            end
        end
        
        % Load config
        try
            brain_config = load_brain_config(brain_path);
        catch ME
            fprintf('ERROR loading config for %s: %s\n', brain_name, ME.message);
            inconsistencies.(brain_name) = struct('error', ME.message);
            continue;
        end
        
        % Check inconsistencies
        brain_incons = {};
        
        % Count folders in Nii_MPM
        nii_mpm_path = fullfile(brain_path, 'Nii_MPM');
        if exist(nii_mpm_path, 'dir')
            nii_folders = dir(nii_mpm_path);
            nii_count = sum([nii_folders.isdir] & ~ismember({nii_folders.name}, {'.', '..'}));
            
            % Check days_hh count
            num_days = sum(~isnan(brain_config.days_hh));
            if num_days ~= nii_count
                brain_incons{end+1} = sprintf('days_hh: %d elements, Nii_MPM folders: %d', ...
                    num_days, nii_count);
            end
            
            % Check fixative count
            num_fixative = sum(~cellfun(@isempty, brain_config.fixative));
            if num_fixative ~= nii_count
                brain_incons{end+1} = sprintf('Fixative names: %d elements, Nii_MPM folders: %d', ...
                    num_fixative, nii_count);
            end
            
            % Check transformation matrices count
            if brain_config.has_transformations
                num_transforms = length(brain_config.transformation_matrices);
                % Transformation matrices can be n, n-1, or n+1
                if ~ismember(num_transforms, [nii_count-1, nii_count, nii_count+1])
                    brain_incons{end+1} = sprintf('Transformation matrices: %d elements, Nii_MPM folders: %d (expected %d, %d-1, or %d+1)', ...
                        num_transforms, nii_count, nii_count, nii_count, nii_count);
                end
            end
            
            % Check analysis folder count
            num_analysis = sum(brain_config.in_analysis);
            fprintf('  Nii_MPM folders: %d\n', nii_count);
            fprintf('  Analysis folders: %d\n', num_analysis);
            fprintf('  Days (days_hh): %d\n', num_days);
            fprintf('  Fixative names: %d\n', num_fixative);
            if brain_config.has_transformations
                fprintf('  Transformation matrices: %d\n', length(brain_config.transformation_matrices));
            else
                fprintf('  Transformation matrices: none\n');
            end
            
            if isempty(brain_incons)
                fprintf('  ✓ No inconsistencies found\n');
            else
                fprintf('  ✗ Inconsistencies found:\n');
                for j = 1:length(brain_incons)
                    fprintf('    - %s\n', brain_incons{j});
                end
                inconsistencies.(brain_name) = struct('issues', {brain_incons}, ...
                    'nii_count', nii_count, ...
                    'num_days', num_days, ...
                    'num_fixative', num_fixative, ...
                    'has_transformations', brain_config.has_transformations);
                if brain_config.has_transformations
                    inconsistencies.(brain_name).num_transforms = length(brain_config.transformation_matrices);
                end
            end
        else
            fprintf('  WARNING: Nii_MPM folder not found\n');
            brain_incons{end+1} = 'Nii_MPM folder not found';
            inconsistencies.(brain_name) = struct('issues', {brain_incons});
        end
        
        fprintf('\n');
    end
    
    % Summary
    fprintf('========================================\n');
    fprintf('SUMMARY\n');
    fprintf('========================================\n');
    brain_names = fieldnames(inconsistencies);
    if isempty(brain_names)
        fprintf('✓ All brains are consistent!\n');
    else
        fprintf('✗ Found inconsistencies in %d brain(s):\n', length(brain_names));
        for i = 1:length(brain_names)
            fprintf('  - %s\n', brain_names{i});
            if isfield(inconsistencies.(brain_names{i}), 'issues')
                for j = 1:length(inconsistencies.(brain_names{i}).issues)
                    fprintf('    %s\n', inconsistencies.(brain_names{i}).issues{j});
                end
            end
        end
    end
    
end

