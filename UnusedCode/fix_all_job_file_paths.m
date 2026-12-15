function fix_all_job_file_paths()
%FIX_ALL_JOB_FILE_PATHS Update all job files to use dynamic paths
%
%   This function reads all job files in JobFolder, replaces hardcoded
%   paths with calls to paths_config(), and saves them back.
%
%   Note: This modifies the job files in place. Make sure to backup first!

    % Get current paths
    paths = paths_config();
    
    % Get all job files
    job_folder = paths.job_folder;
    job_files = dir(fullfile(job_folder, '*.m'));
    
    % Paths to replace
    old_paths = {
        '/home/lagos/Documents/MATLAB/spm12'
        '/home/lagos/matlab/spm12'
    };
    
    fprintf('Fixing %d job files...\n', length(job_files));
    
    for i = 1:length(job_files)
        job_file = fullfile(job_files(i).folder, job_files(i).name);
        fprintf('Processing: %s\n', job_files(i).name);
        
        % Read file as text
        fid = fopen(job_file, 'r');
        if fid == -1
            warning('Could not open %s', job_file);
            continue;
        end
        
        file_content = fread(fid, '*char')';
        fclose(fid);
        
        % Replace paths
        modified = false;
        for p = 1:length(old_paths)
            old_path = old_paths{p};
            
            % Replace TPM paths
            if contains(file_content, old_path)
                % Replace /path/to/spm12/tpm/TPM.nii with paths.spm_tpm
                file_content = regexprep(file_content, ...
                    [regexptranslate('escape', old_path) '/tpm/TPM\.nii'], ...
                    ''' + paths.spm_tpm(1:end-4) + ''''); % Remove .nii to add ,1 etc
                
                % Replace canonical paths
                file_content = regexprep(file_content, ...
                    [regexptranslate('escape', old_path) '/canonical'], ...
                    'paths.spm_canonical');
                
                % Replace hMRI toolbox paths
                file_content = regexprep(file_content, ...
                    [regexptranslate('escape', old_path) '/toolbox/hMRI-toolbox/config/local/hmri_b1_local_exvivo_defaults\.m'], ...
                    'paths.hmri_b1_config');
                
                modified = true;
            end
        end
        
        % If modified, we need to add paths_config() call at the beginning
        if modified
            % Check if paths_config is already called
            if ~contains(file_content, 'paths_config')
                % Add paths = paths_config(); after first comment block
                % Find end of header comment
                comment_end = regexp(file_content, '^%[-=]+', 'end', 'once', 'lineanchors');
                if isempty(comment_end)
                    comment_end = 1;
                else
                    comment_end = comment_end + 1;
                end
                
                % Insert paths_config call
                insert_text = sprintf('\n%% Get paths dynamically\npaths = paths_config();\n\n');
                file_content = [file_content(1:comment_end) insert_text file_content(comment_end+1:end)];
            end
            
            % Write back
            fid = fopen(job_file, 'w');
            if fid == -1
                warning('Could not write %s', job_file);
                continue;
            end
            fprintf(fid, '%s', file_content);
            fclose(fid);
            fprintf('  -> Fixed\n');
        else
            fprintf('  -> No changes needed\n');
        end
    end
    
    fprintf('Done fixing job files.\n');
end

