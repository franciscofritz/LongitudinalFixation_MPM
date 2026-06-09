function abs_path = get_absolute_path(path_input)
%GET_ABSOLUTE_PATH Convert path to absolute path for reproducibility
%
%   ABS_PATH = get_absolute_path(PATH_INPUT)
%
%   Converts a relative or absolute path to an absolute path.
%   This is important for brain_config files that need to be reproducible
%   across different systems/directories.
%
%   Inputs:
%       path_input - Relative or absolute path
%
%   Outputs:
%       abs_path - Absolute path

    if isempty(path_input)
        abs_path = pwd;
        return;
    end
    
    % Convert to char if string
    if isstring(path_input)
        path_input = char(path_input);
    end
    
    % If already absolute (Windows: starts with drive letter, Unix: starts with /)
    if (ispc && length(path_input) >= 2 && path_input(2) == ':') || ...
       (~ispc && length(path_input) >= 1 && path_input(1) == '/')
        abs_path = path_input;
    else
        % Convert to absolute using cd (more reliable than fileparts)
        try
            old_dir = pwd;
            cd(path_input);
            abs_path = pwd;
            cd(old_dir);
        catch
            % Fallback: construct absolute path
            if isfile(path_input) || isdir(path_input)
                [parent, name, ext] = fileparts(path_input);
                if isempty(parent)
                    parent = pwd;
                end
                abs_path = fullfile(get_absolute_path(parent), [name ext]);
            else
                % Path doesn't exist yet, construct from current directory
                abs_path = fullfile(pwd, path_input);
            end
        end
    end
    
    % No need to normalize path separators - MATLAB's fullfile() handles this
    % The path returned will work correctly with fullfile() for cross-platform compatibility
end

