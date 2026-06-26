function autoalign_maps_before_spm_longitudinal_registration(folder_list,folder_list_out,params)
% This function performs auto-alignment and segmentation of MTsat and A maps
% using preconfigured SPM12 batch jobs.

dates_to_remove = get_dates_to_remove(string(params.brain_name));

% Load SPM defaults
spm('defaults', 'FMRI');

autoalign_batch = load_and_fix_job_paths(params.autoalign_job);
resample_batch = load_and_fix_job_paths(params.resampling_job);
segmentation_batch = load_and_fix_job_paths(params.segmentation_job);

for indx_folder = 1:numel(folder_list)
    if any(strcmp(dates_to_remove{1},params.timepoint_name{indx_folder}))
        continue;
    end

    try
        % Look for specific files needed for autoalign and longitudinal registration:
        % 1. cleaned_masked*MTsat*.nii* (cleaned masked MTsat - for reference)
        % 2. bc_*A*.nii* (bias-corrected A maps - for alignment)
        % Exclude BiasField files and other intermediate files
        
        % Track which files were decompressed (to delete them later)
        files_decompressed = false(0);
        files_original_paths = cell(0, 1);
        files_nii_paths = cell(0, 1);
        
        % Find MTsat reference file: first check .nii, then .nii.gz
        mtsat_ref_path = '';
        mtsat_ref_decompressed = false;
        mtsat_ref_original_gz = '';
        
        % Find all cleaned_masked*MTsat* files (both .nii and .nii.gz)
        mtsat_all = dir(fullfile(folder_list{indx_folder}, 'cleaned_masked*MTsat*.nii*'));
        mtsat_nii = mtsat_all(~endsWith({mtsat_all.name}', '.gz'));
        mtsat_gz = mtsat_all(endsWith({mtsat_all.name}', '.gz'));
        
        if ~isempty(mtsat_nii)
            % Use .nii file if available
            mtsat_ref_path = fullfile(mtsat_nii(1).folder, mtsat_nii(1).name);
            mtsat_ref_decompressed = false;
            % Check if corresponding .gz exists
            mtsat_gz_check = dir(fullfile(folder_list{indx_folder}, [mtsat_nii(1).name '.gz']));
            if ~isempty(mtsat_gz_check)
                mtsat_ref_original_gz = fullfile(mtsat_gz_check(1).folder, mtsat_gz_check(1).name);
            end
        elseif ~isempty(mtsat_gz)
            % Decompress .nii.gz if only .gz version exists
            mtsat_ref_original_gz = fullfile(mtsat_gz(1).folder, mtsat_gz(1).name);
            gunzip(mtsat_ref_original_gz);
            [~, base_name, ~] = fileparts(mtsat_ref_original_gz);
            mtsat_ref_path = fullfile(mtsat_gz(1).folder, base_name);
            mtsat_ref_decompressed = true;
        end
        
        if isempty(mtsat_ref_path) || ~exist(mtsat_ref_path, 'file')
            error('No cleaned_masked*MTsat* reference file found in %s. This file is required for longitudinal registration.', folder_list{indx_folder});
        end
        
        % Find bc_*A* files: first check .nii, then .nii.gz
        other_mpms = cell(0, 1);
        bc_a_files_all = dir(fullfile(folder_list{indx_folder}, 'bc_*A*.nii*'));
        bc_a_files_nii = bc_a_files_all(~endsWith({bc_a_files_all.name}', '.gz'));
        bc_a_files_gz = bc_a_files_all(endsWith({bc_a_files_all.name}', '.gz'));
               
        % Process .nii files first
        for i = 1:numel(bc_a_files_nii)
            file_path = fullfile(bc_a_files_nii(i).folder, bc_a_files_nii(i).name);
            other_mpms{end+1} = file_path;
            files_decompressed(end+1) = false;
            files_nii_paths{end+1} = file_path;
            % Check if corresponding .gz exists
            gz_check = dir(fullfile(folder_list{indx_folder}, [bc_a_files_nii(i).name '.gz']));
            if ~isempty(gz_check)
                files_original_paths{end+1} = fullfile(gz_check(1).folder, gz_check(1).name);
            else
                files_original_paths{end+1} = '';
            end
        end
        
        % Process .gz files (decompress and add to list, avoid duplicates)
        for i = 1:numel(bc_a_files_gz)
            file_path_gz = fullfile(bc_a_files_gz(i).folder, bc_a_files_gz(i).name);
            [~, base_name, ~] = fileparts(file_path_gz);
            file_path_nii = fullfile(bc_a_files_gz(i).folder, base_name);
            
            % Check if already added (from .nii version)
            if ~any(strcmp(file_path_nii, other_mpms))
                gunzip(file_path_gz);
                other_mpms{end+1} = file_path_nii;
                files_decompressed(end+1) = true;
                files_nii_paths{end+1} = file_path_nii;
                files_original_paths{end+1} = file_path_gz;
            end
        end
        
        % Remove duplicates from other_mpms
        [~, unique_indices] = unique(other_mpms, 'stable');
        other_mpms = other_mpms(unique_indices);
        files_decompressed = files_decompressed(unique_indices);
        files_nii_paths = files_nii_paths(unique_indices);
        files_original_paths = files_original_paths(unique_indices);
        
        % If no other files, use empty cell array as per job file template
        if isempty(other_mpms)
            other_mpms = {''};
        end
        
        % Create list of all files to reorient (reference + other files)
        % This is needed for the reorient step (input 5: srcfiles)
        all_files_to_reorient = {mtsat_ref_path};
        if ~isempty(other_mpms) && ~strcmp(other_mpms{1}, '')
            all_files_to_reorient = [all_files_to_reorient; other_mpms(:)];
        end

        % Create output dir
        if ~exist(folder_list_out{indx_folder},'dir')
            mkdir(folder_list_out{indx_folder});
        else
            rmdir(folder_list_out{indx_folder},'s');
            mkdir(folder_list_out{indx_folder});
        end

        % Run AutoAlign
        % SPM autoreor expects:
        % 1. Reference: cell array with file path (no volume index needed for 3D volumes)
        % 2. Output directory: cell array with directory path
        % 3. Other files: cell array of file paths (if empty, should be {''} not empty cell)
        % 4. Prefix: string for reorient step
        disp(['. Performing autoaling for timepoint ' params.timepoint_name{indx_folder}]);
        
        % Verify reference file exists and is .nii (not .nii.gz)
        if ~exist(mtsat_ref_path, 'file')
            error('Reference MTsat file not found: %s', mtsat_ref_path);
        end
        if endsWith(mtsat_ref_path, '.gz')
            error('Reference file must be .nii (not .nii.gz): %s', mtsat_ref_path);
        end
        
        inputs = cell(5,1);
        % Input 1: Reference file - SPM cfg_files expects cell array with .nii file (not .nii.gz)
        inputs{1,1} = {mtsat_ref_path};
        
        % Input 2: Output directory - must be cell array
        if ~iscell(folder_list_out(indx_folder))
            inputs{2,1} = {folder_list_out{indx_folder}};
        else
            inputs{2,1} = folder_list_out(indx_folder);
        end
        
        % Input 3: Other files - must be cell array
        % Note: "Other files" are files that get aligned TO the reference
        % We only include the A maps here, NOT the reference (which is already the reference)
        other_mpms_valid = cell(0, 1);
        
        % Add the A map files (but NOT the reference, since it's already the reference)
        for oi = 1:numel(other_mpms)
            if ~isempty(other_mpms{oi}) && ~strcmp(other_mpms{oi}, '')
                if ~exist(other_mpms{oi}, 'file')
                    warning('Other file not found, skipping: %s', other_mpms{oi});
                elseif endsWith(other_mpms{oi}, '.gz')
                    warning('Other file is compressed (.nii.gz), skipping (must be .nii): %s', other_mpms{oi});
                else
                    % Skip if this is the reference file (already used as reference)
                    if ~strcmp(other_mpms{oi}, mtsat_ref_path)
                        other_mpms_valid{end+1} = other_mpms{oi};
                    end
                end
            end
        end
        
        % If no valid other files, use {''} as per job template
        if isempty(other_mpms_valid)
            inputs{3,1} = {''};
        else
            inputs{3,1} = other_mpms_valid;
        end
        
        % Input 4: Prefix for reorientation
        inputs{4,1} = deblank('r');
        
        % Input 5: Source files for reorient step - include BOTH reference AND other files
        % This is the key: we want BOTH the reference MTsat AND the A maps to be reoriented
        % The reference file is NOT automatically reoriented, so we must include it explicitly here
        all_files_to_reorient = cell(0, 1);
        % Add reference file first
        all_files_to_reorient{end+1} = mtsat_ref_path;
        % Then add the other files
        all_files_to_reorient = [all_files_to_reorient; other_mpms_valid];
        inputs{5,1} = all_files_to_reorient;
        
        % Debug output
        fprintf('  Reference file: %s\n', mtsat_ref_path);
        fprintf('  Output directory: %s\n', folder_list_out{indx_folder});
        fprintf('  Other files (%d):\n', numel(inputs{3,1}));
        for oi = 1:numel(inputs{3,1})
            if ~isempty(inputs{3,1}{oi}) && ~strcmp(inputs{3,1}{oi}, '')
                fprintf('    %s\n', inputs{3,1}{oi});
            else
                fprintf('    (empty)\n');
            end
        end
        fprintf('  Files to reorient (%d):\n', numel(inputs{5,1}));
        for ri = 1:numel(inputs{5,1})
            fprintf('    %s\n', inputs{5,1}{ri});
        end
        
        spm_jobman('run', autoalign_batch, inputs{:});
        
        % Wait a moment for SPM to finish writing files
        pause(1.0);  % Increased wait time
        
        % Check all files in input and output folders for debugging
        % SPM may create reoriented files in either location
        fprintf('  Debug: Listing ALL files in input folder:\n');
        all_input_files_debug = dir(fullfile(folder_list{indx_folder}, '*'));
        for dbg_i = 1:min(30, numel(all_input_files_debug))
            if ~all_input_files_debug(dbg_i).isdir
                fprintf('    %s\n', all_input_files_debug(dbg_i).name);
            end
        end
        fprintf('  Debug: Listing ALL files in output folder:\n');
        all_output_files_debug = dir(fullfile(folder_list_out{indx_folder}, '*'));
        for dbg_i = 1:min(30, numel(all_output_files_debug))
            if ~all_output_files_debug(dbg_i).isdir
                fprintf('    %s\n', all_output_files_debug(dbg_i).name);
            end
        end
        
        % Check for reoriented reference file
        % SPM saves it in output_folder/AutoReorient/cleaned*MTsat.nii (without 'r' prefix)
        [~, mtsat_ref_name, ~] = fileparts(mtsat_ref_path);
        autoreor_subdir = fullfile(folder_list_out{indx_folder}, 'AutoReorient');
        
        % Check multiple possible locations for the reference file
        reoriented_ref_patterns = {
            fullfile(autoreor_subdir, [mtsat_ref_name '.nii']);  % AutoReorient subdirectory (without 'r')
            fullfile(autoreor_subdir, [mtsat_ref_name '.nii.gz']);
            fullfile(folder_list{indx_folder}, ['r' mtsat_ref_name '.nii']);  % Input folder with 'r'
            fullfile(folder_list_out{indx_folder}, ['r' mtsat_ref_name '.nii']);  % Output folder with 'r'
        };
        
        fprintf('  Checking for reoriented reference file:\n');
        reoriented_ref_file = '';
        for check_idx = 1:numel(reoriented_ref_patterns)
            exists = exist(reoriented_ref_patterns{check_idx}, 'file');
            fprintf('    %s - exists: %d\n', reoriented_ref_patterns{check_idx}, exists);
            if exists && isempty(reoriented_ref_file)
                reoriented_ref_file = reoriented_ref_patterns{check_idx};
            end
        end
        
        % Find reoriented files:
        % 1. Reference MTsat: saved in output_folder/AutoReorient/ (without 'r' prefix)
        % 2. bc_*A* files: saved with 'r' prefix in input folder, need to move to output
        
        % Check AutoReorient subdirectory for reference file
        reoriented_ref_in_autoreor = '';
        if exist(autoreor_subdir, 'dir')
            ref_files_autoreor = dir(fullfile(autoreor_subdir, 'cleaned_masked*MTsat*.nii*'));
            if ~isempty(ref_files_autoreor)
                % Take .nii if available, otherwise .nii.gz
                ref_nii = ref_files_autoreor(~endsWith({ref_files_autoreor.name}', '.gz'));
                if ~isempty(ref_nii)
                    reoriented_ref_in_autoreor = fullfile(ref_nii(1).folder, ref_nii(1).name);
                else
                    reoriented_ref_in_autoreor = fullfile(ref_files_autoreor(1).folder, ref_files_autoreor(1).name);
                end
                fprintf('  Found reoriented reference in AutoReorient: %s\n', ref_files_autoreor(1).name);
            end
        end
        
        % Find rbc_*A* files (only bc_*A* files get 'r' prefix and are saved in input folder)
        % Note: No need to check for BiasField - bc_* pattern already excludes them
        rbc_a_files_nii = dir(fullfile(folder_list{indx_folder}, 'rbc_*A*.nii'));
        rbc_a_files_gz = dir(fullfile(folder_list{indx_folder}, 'rbc_*A*.nii.gz'));
        rbc_a_files = [rbc_a_files_nii; rbc_a_files_gz];
        
        fprintf('  Found %d reoriented bc_*A* files:\n', numel(rbc_a_files));
        for dbg_i = 1:numel(rbc_a_files)
            fprintf('    %s (in: %s)\n', rbc_a_files(dbg_i).name, rbc_a_files(dbg_i).folder);
        end
        
        % Move rbc_*A* files from input folder to output folder
        for i = 1:numel(rbc_a_files)
            src_path = fullfile(rbc_a_files(i).folder, rbc_a_files(i).name);
            dest_path = fullfile(folder_list_out{indx_folder}, rbc_a_files(i).name);
            if ~exist(dest_path, 'file')
                movefile(src_path, dest_path);
                fprintf('  Moved reoriented file: %s -> %s\n', rbc_a_files(i).name, folder_list_out{indx_folder});
            end
        end
        
        % Also move/copy reference file from AutoReorient to output folder if found
        if ~isempty(reoriented_ref_in_autoreor)
            [~, ref_name, ref_ext] = fileparts(reoriented_ref_in_autoreor);
            if isempty(ref_ext) || strcmp(ref_ext, '.gz')
                [~, ref_name_base, ref_ext_base] = fileparts(ref_name);
                ref_name = ref_name_base;
                ref_ext = ref_ext_base;
            end
            dest_ref_path = fullfile(folder_list_out{indx_folder}, [ref_name ref_ext]);
            if ~exist(dest_ref_path, 'file')
                copyfile(reoriented_ref_in_autoreor, dest_ref_path);
                fprintf('  Copied reoriented reference: %s -> %s\n', ref_name, folder_list_out{indx_folder});
            end
        end

        % Clean up .nii files after alignment:
        % 1. Delete if they were decompressed (mtsat_ref_decompressed or files_decompressed)
        % 2. Delete if both .nii and .nii.gz existed originally
        % IMPORTANT: Do NOT delete reoriented files (those with 'r' prefix)
        
        % Check if reoriented files exist (SPM creates them with 'r' prefix)
        [~, mtsat_name, ~] = fileparts(mtsat_ref_path);
        reoriented_ref_path = fullfile(folder_list{indx_folder}, ['r' mtsat_name]);
        
        % Delete MTsat reference if it was decompressed OR if both .nii and .gz existed
        % But only if the reoriented version doesn't exist (SPM might create it in input folder)
        if mtsat_ref_decompressed || (~isempty(mtsat_ref_original_gz) && exist(mtsat_ref_original_gz, 'file'))
            if exist(mtsat_ref_path, 'file')
                % Check if reoriented version exists (in input or output folder)
                reoriented_exists_input = exist(reoriented_ref_path, 'file');
                reoriented_exists_output = exist(fullfile(folder_list_out{indx_folder}, ['r' mtsat_name]), 'file');
                % Only delete if reoriented version doesn't exist in either location
                if ~reoriented_exists_input && ~reoriented_exists_output && ~startsWith(mtsat_name, 'r')
                    delete(mtsat_ref_path);
                end
            end
        end
        
        % Delete bc_*A* files if they were decompressed OR if both .nii and .gz existed
        for i = 1:numel(files_nii_paths)
            file_path = files_nii_paths{i};
            if exist(file_path, 'file')
                [~, file_name, ~] = fileparts(file_path);
                % Skip if it's already a reoriented file
                if startsWith(file_name, 'r')
                    continue;
                end
                % Check if reoriented version exists
                reoriented_a_path_input = fullfile(folder_list{indx_folder}, ['r' file_name]);
                reoriented_a_path_output = fullfile(folder_list_out{indx_folder}, ['r' file_name]);
                reoriented_exists = exist(reoriented_a_path_input, 'file') || exist(reoriented_a_path_output, 'file');
                % Delete if it was decompressed OR if original .gz exists, but only if reoriented doesn't exist
                if ~reoriented_exists && (files_decompressed(i) || (~isempty(files_original_paths{i}) && exist(files_original_paths{i}, 'file')))
                    delete(file_path);
                end
            end
        end
        
        % Clean up any decompressed .nii.gz files from output folder that were created during processing
        % (SPM outputs .nii files, but if any were compressed, we decompressed them)
        output_nii_gz = dir(fullfile(folder_list_out{indx_folder}, '*.nii.gz'));
        if ~isempty(output_nii_gz)
            for i = 1:numel(output_nii_gz)
                % Check if corresponding .nii exists (was decompressed)
                [~, base_name, ~] = fileparts(output_nii_gz(i).name);
                nii_version = fullfile(output_nii_gz(i).folder, base_name);
                if exist(nii_version, 'file')
                    % .nii file exists, so .nii.gz was decompressed - keep .nii, could remove .nii.gz
                    % But actually, we should keep both for now - the .nii is used by next step
                    % This cleanup will happen later if needed
                end
            end
        end

        % Run resampling
        disp(['. Performing resampling for timepoint ' params.timepoint_name{indx_folder}]);
        
        % Find reoriented files in output folder:
        % 1. Reference MTsat: cleaned_masked*MTsat* (copied from AutoReorient, no 'r' prefix)
        % 2. bc_*A* files: rbc_*A* (moved from input folder, with 'r' prefix)
        
        % Check for reference MTsat file in output folder (should have been copied there)
        mtsat_ref_files = dir(fullfile(folder_list_out{indx_folder}, 'cleaned_masked*MTsat*.nii*'));
        if isempty(mtsat_ref_files) && exist(autoreor_subdir, 'dir')
            % Also check AutoReorient subdirectory as fallback
            mtsat_ref_files = dir(fullfile(autoreor_subdir, 'cleaned_masked*MTsat*.nii*'));
        end
        
        % Check for rbc_*A* files in output folder (should already be there after move)
        rbc_a_files_resamp = dir(fullfile(folder_list_out{indx_folder}, 'rbc_*A*.nii*'));
        
        if isempty(mtsat_ref_files) || isempty(rbc_a_files_resamp)
            fprintf('  ERROR: Missing reoriented files for resampling:\n');
            fprintf('    Reference MTsat files found: %d\n', numel(mtsat_ref_files));
            fprintf('    rbc_*A* files found: %d\n', numel(rbc_a_files_resamp));
            error('No reoriented files found in output folder for %s', params.timepoint_name{indx_folder});
        end
        
        % Find cleaned_masked MTsat file for resampling
        % Reference file is in output_folder (copied from AutoReorient) without 'r' prefix
        mtsat_ref_nii = mtsat_ref_files(~endsWith({mtsat_ref_files.name}', '.gz'));
        if isempty(mtsat_ref_nii)
            % Decompress if only .gz version exists
            if ~isempty(mtsat_ref_files)
                gunzip(fullfile(mtsat_ref_files(1).folder, mtsat_ref_files(1).name));
                mtsat_ref_nii = dir(fullfile(mtsat_ref_files(1).folder, erase(mtsat_ref_files(1).name, '.gz')));
            end
        end
        
        if isempty(mtsat_ref_nii)
            error('No cleaned_masked*MTsat* file found in output folder for %s', params.timepoint_name{indx_folder});
        end
        
        mtsat_masked_resampled = fullfile(mtsat_ref_nii(1).folder, mtsat_ref_nii(1).name);
        
        % Verify file exists and is .nii (not .nii.gz)
        if ~exist(mtsat_masked_resampled, 'file')
            error('MTsat file for resampling not found: %s', mtsat_masked_resampled);
        end
        if endsWith(mtsat_masked_resampled, '.gz')
            error('MTsat file for resampling must be .nii (not .nii.gz): %s', mtsat_masked_resampled);
        end
        
        inputs = cell(1,1);
        inputs{1,1} = {mtsat_masked_resampled};
        jobs = resample_batch;

        if (strcmp(params.brain_name,'Brain5') && indx_folder == 1) || ...
            (~strcmp(params.brain_name,'Brain5') && indx_folder == 2)
            % Find bias-corrected A map (should be reoriented as rbc_*A*)
            % Note: rbc_*A* pattern already excludes BiasField files (they start with 'BiasField' not 'bc_')
            
            % Use the rbc_*A* files we already found
            if isempty(rbc_a_files_resamp)
                error('No rbc_*A* files found in output folder for %s', params.timepoint_name{indx_folder});
            end
            
            % Get the first rbc_*A* file and decompress if needed
            rbc_a_nii = rbc_a_files_resamp(~endsWith({rbc_a_files_resamp.name}', '.gz'));
            if isempty(rbc_a_nii)
                % Decompress if only .gz version exists
                gunzip(fullfile(rbc_a_files_resamp(1).folder, rbc_a_files_resamp(1).name));
                rbc_a_nii = dir(fullfile(rbc_a_files_resamp(1).folder, erase(rbc_a_files_resamp(1).name, '.gz')));
            end
            
            if isempty(rbc_a_nii)
                error('No rbc_*A*.nii file found after decompression for %s', params.timepoint_name{indx_folder});
            end
            
            bc_a_file = fullfile(rbc_a_nii(1).folder, rbc_a_nii(1).name);
            
            % Verify file exists and is .nii (not .nii.gz)
            if ~exist(bc_a_file, 'file')
                error('Bias-corrected A map file for resampling not found: %s', bc_a_file);
            end
            if endsWith(bc_a_file, '.gz')
                error('Bias-corrected A map file for resampling must be .nii (not .nii.gz): %s', bc_a_file);
            end
            
            inputs{1,2} = {bc_a_file};
            jobs = {resample_batch, resample_batch};
        end

        spm_jobman('run', jobs, inputs{:});

        % Run Segmentation for resample data.
        if (strcmp(params.brain_name,'Brain5') && indx_folder == 1) || ...
            (~strcmp(params.brain_name,'Brain5') && indx_folder == 2)
            disp(['. Performing segmentation for timepoint ' params.timepoint_name{indx_folder}]);
            inputs = cell(3,1);
            % Look for resampled A map (.nii or .nii.gz - decompress if needed)
            resampled_Amap_nii = dir(fullfile(folder_list_out{indx_folder},'**','r*bc*A*RESAMP.nii'));
            resampled_Amap_gz = dir(fullfile(folder_list_out{indx_folder},'**','r*bc*A*RESAMP.nii.gz'));
            resampled_Amap = [resampled_Amap_nii; resampled_Amap_gz];
            
            if isempty(resampled_Amap)
                error('No resampled bias-corrected A map found for segmentation in %s. Expected pattern: r*bc*A*RESAMP.nii', ...
                      folder_list_out{indx_folder});
            end
            
            % Use first match and decompress if needed
            a_map_path = fullfile(resampled_Amap(1).folder, resampled_Amap(1).name);
            if endsWith(a_map_path, '.gz')
                gunzip(a_map_path);
                % Update path to point to decompressed .nii file
                a_map_path = erase(a_map_path, '.gz');
            end
            
            if ~exist(a_map_path, 'file')
                error('Resampled A map file not found: %s', a_map_path);
            end
            if endsWith(a_map_path, '.gz')
                error('Resampled A map file must be .nii (not .nii.gz): %s', a_map_path);
            end
            inputs{1,1} = {a_map_path};
            inputs{2,1} = {resampled_Amap.folder};
    
            % Look for resampled MTsat (.nii or .nii.gz - decompress if needed)
            aligned_MTsat_nii = dir(fullfile(folder_list_out{indx_folder},'**',...
                                         'r*MTsat*RESAMP.nii'));
            aligned_MTsat_gz = dir(fullfile(folder_list_out{indx_folder},'**',...
                                         'r*MTsat*RESAMP.nii.gz'));
            aligned_MTsat = [aligned_MTsat_nii; aligned_MTsat_gz];
            
            if isempty(aligned_MTsat)
                error('No resampled MTsat file found for segmentation in %s. Expected pattern: r*MTsat*RESAMP.nii', ...
                      folder_list_out{indx_folder});
            end
            
            % Use first match and decompress if needed
            mtsat_path = fullfile(aligned_MTsat(1).folder, aligned_MTsat(1).name);
            if endsWith(mtsat_path, '.gz')
                gunzip(mtsat_path);
                % Update path to point to decompressed .nii file
                mtsat_path = erase(mtsat_path, '.gz');
            end
            
            if ~exist(mtsat_path, 'file')
                error('Resampled MTsat file not found: %s', mtsat_path);
            end
            if endsWith(mtsat_path, '.gz')
                error('Resampled MTsat file must be .nii (not .nii.gz): %s', mtsat_path);
            end
            inputs{3,1} = {mtsat_path};
            spm_jobman('run', segmentation_batch, inputs{:});

            resampled_segments = dir(fullfile(folder_list_out{indx_folder},'**','c*nii'));
            arrayfun(@(f) gzip(fullfile(f.folder, f.name)), resampled_segments);
            arrayfun(@(f) delete(fullfile(f.folder, f.name)), resampled_segments);
    
            segments_to_delete = dir(fullfile(folder_list_out{indx_folder},'**','rc*nii'));
            arrayfun(@(f) delete(fullfile(f.folder, f.name)), segments_to_delete);
        end

        realigned_mpm_list = dir(fullfile(folder_list_out{indx_folder},'rtr*nii'));

        % Compressing files for saving space... especially the ones that
        % are not used at all anymore.
        for gzip_indx = 1:numel(realigned_mpm_list)
            gzip(fullfile(realigned_mpm_list(gzip_indx).folder, ...
                          realigned_mpm_list(gzip_indx).name));
        end
        arrayfun(@(f) delete(fullfile(f.folder, f.name)), realigned_mpm_list);
    catch ME_inner
        fprintf('[WARNING] Error processing MTsat file in folder: %s\n', params.timepoint_name{indx_folder});
        fprintf('[ERROR] %s\n', ME_inner.message);
        continue;  % Go to next MTsat file
    end
end

end
