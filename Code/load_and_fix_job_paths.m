function matlabbatch = load_and_fix_job_paths(job_file_path)
%LOAD_AND_FIX_JOB_PATHS Load SPM job file and fix hardcoded paths
%
%   MATLABBATCH = load_and_fix_job_paths(JOB_FILE_PATH)
%
%   Loads an SPM batch job file and replaces hardcoded paths with 
%   dynamically detected paths from paths_config().
%
%   Returns the fixed matlabbatch structure that can be passed to 
%   spm_jobman('run', matlabbatch, ...).

    % Get current paths
    paths = paths_config();
    
    % Handle cell input
    if iscell(job_file_path)
        job_file_path = job_file_path{1};
    end
    
    % Ensure job file exists
    if ~exist(job_file_path, 'file')
        error('Job file not found: %s', job_file_path);
    end
    
    % Set paths variable for job files to use
    paths_local = paths;
    
    % Run the job file to create matlabbatch
    % Use evalc to capture output and run in current function workspace
    evalc(sprintf('run(''%s'')', job_file_path));
    
    % Check if matlabbatch was created
    if ~exist('matlabbatch', 'var')
        error('Job file did not create matlabbatch variable: %s', job_file_path);
    end
    
    % Common path replacements
    old_spm_path = '/home/lagos/Documents/MATLAB/spm12';
    new_spm_path = paths.spm_path;
    
    old_hmri_b1 = '/home/lagos/Documents/MATLAB/spm12/toolbox/hMRI-toolbox/config/local/hmri_b1_local_exvivo_defaults.m';
    new_hmri_b1 = paths.hmri_b1_config;
    
    old_tpm_base = '/home/lagos/Documents/MATLAB/spm12/tpm/TPM.nii';
    new_tpm_base = paths.spm_tpm;
    
    old_canonical_base = '/home/lagos/Documents/MATLAB/spm12/canonical';
    new_canonical_base = paths.spm_canonical;
    
    % Also handle lowercase variant
    old_spm_path_lower = '/home/lagos/matlab/spm12';
    old_tpm_base_lower = '/home/lagos/matlab/spm12/tpm/TPM.nii';
    
    % Recursively replace paths in the batch structure
    matlabbatch = replace_paths_in_structure(matlabbatch, old_spm_path, new_spm_path);
    matlabbatch = replace_paths_in_structure(matlabbatch, old_hmri_b1, new_hmri_b1);
    matlabbatch = replace_paths_in_structure(matlabbatch, old_tpm_base, new_tpm_base);
    matlabbatch = replace_paths_in_structure(matlabbatch, old_canonical_base, new_canonical_base);
    
    % Handle lowercase variants
    if ~strcmpi(old_spm_path_lower, old_spm_path)
        matlabbatch = replace_paths_in_structure(matlabbatch, old_spm_path_lower, new_spm_path);
        matlabbatch = replace_paths_in_structure(matlabbatch, old_tpm_base_lower, new_tpm_base);
    end
    
    % Return the fixed matlabbatch
    % (already assigned to output variable)
    
end

function struct_out = replace_paths_in_structure(struct_in, old_path, new_path)
% Recursively replace paths in a structure
    
    struct_out = struct_in;
    
    if isstruct(struct_out)
        fields = fieldnames(struct_out);
        for i = 1:length(fields)
            field_name = fields{i};
            for j = 1:numel(struct_out)
                if iscell(struct_out(j).(field_name))
                    struct_out(j).(field_name) = cellfun(@(x) replace_path_in_value(x, old_path, new_path), ...
                        struct_out(j).(field_name), 'UniformOutput', false);
                elseif ischar(struct_out(j).(field_name)) || isstring(struct_out(j).(field_name))
                    struct_out(j).(field_name) = replace_path_in_value(struct_out(j).(field_name), old_path, new_path);
                elseif isstruct(struct_out(j).(field_name))
                    struct_out(j).(field_name) = replace_paths_in_structure(struct_out(j).(field_name), old_path, new_path);
                end
            end
        end
    elseif iscell(struct_out)
        for i = 1:numel(struct_out)
            struct_out{i} = replace_paths_in_structure(struct_out{i}, old_path, new_path);
        end
    end
end

function value_out = replace_path_in_value(value_in, old_path, new_path)
% Replace path in a single value (string or cell)
    
    if ischar(value_in) || isstring(value_in)
        value_str = char(value_in);
        if contains(value_str, old_path)
            value_out = strrep(value_str, old_path, new_path);
            if isstring(value_in)
                value_out = string(value_out);
            end
        else
            value_out = value_in;
        end
    else
        value_out = value_in;
    end
end
