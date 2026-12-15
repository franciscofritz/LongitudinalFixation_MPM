function file_list = manage_file_compression(input_files, output_folder, operation, keep_compressed)
%MANAGE_FILE_COMPRESSION Manage file compression/decompression efficiently
%
%   FILE_LIST = manage_file_compression(INPUT_FILES, OUTPUT_FOLDER, OPERATION, KEEP_COMPRESSED)
%
%   This function addresses the redundancy of repeated compression/decompression
%   by managing files intelligently:
%   - Keeps files uncompressed during active processing
%   - Only compresses for storage
%   - Tracks file states to avoid redundant operations
%
%   Inputs:
%       INPUT_FILES - Cell array of file paths or struct from dir()
%       OUTPUT_FOLDER - Folder where processed files should be
%       OPERATION - 'decompress' or 'compress'
%       KEEP_COMPRESSED - If true, keeps compressed versions after decompression
%
%   Outputs:
%       FILE_LIST - Cell array of full paths to files ready for processing
%
%   Strategy:
%   - For SPM operations: Always decompress, never compress input
%   - Track which files are compressed/uncompressed
%   - Only compress final outputs, not intermediates
%   - Use file modification times to avoid redundant operations

    if nargin < 4
        keep_compressed = false;
    end
    
    % Convert input to cell array of full paths
    if isstruct(input_files)
        file_list = fullfile({input_files.folder}', {input_files.name}');
    elseif ischar(input_files) || isstring(input_files)
        file_list = cellstr(input_files);
    else
        file_list = input_files;
    end
    
    switch lower(operation)
        case 'decompress'
            % Decompress files needed for SPM processing
            for i = 1:length(file_list)
                file_path = file_list{i};
                
                % Check if compressed
                if endsWith(file_path, '.gz')
                    uncompressed_path = erase(file_path, '.gz'); % Remove .gz
                    
                    % Check if uncompressed version exists and is newer
                    if exist(uncompressed_path, 'file')
                        comp_info = dir(file_path);
                        uncomp_info = dir(uncompressed_path);
                        
                        % If uncompressed is newer or same age, use it
                        if uncomp_info.datenum >= comp_info.datenum
                            file_list{i} = uncompressed_path;
                            continue;
                        end
                    end
                    
                    % Decompress
                    if exist(file_path, 'file')
                        fprintf('Decompressing: %s\n', file_path);
                        gunzip(file_path, fileparts(uncompressed_path));
                        file_list{i} = uncompressed_path;
                        
                        % Optionally remove compressed version
                        if ~keep_compressed
                            delete(file_path);
                        end
                    end
                end
            end
            
        case 'compress'
            % Compress files for storage (final outputs only)
            for i = 1:length(file_list)
                file_path = file_list{i};
                
                % Only compress .nii files, not .gz
                if endsWith(file_path, '.nii') && ~endsWith(file_path, '.gz')
                    compressed_path = [file_path '.gz'];
                    
                    % Check if already compressed and newer
                    if exist(compressed_path, 'file')
                        comp_info = dir(compressed_path);
                        uncomp_info = dir(file_path);
                        
                        % If compressed is newer, skip
                        if comp_info.datenum >= uncomp_info.datenum
                            continue;
                        end
                    end
                    
                    % Compress
                    if exist(file_path, 'file')
                        fprintf('Compressing: %s\n', file_path);
                        gzip(file_path, fileparts(file_path));
                        delete(file_path);
                    end
                end
            end
            
        otherwise
            error('Operation must be ''decompress'' or ''compress''');
    end
end

