function debug_log(location, message, data, hypothesisId, runId)
%DEBUG_LOG Write debug log entry to NDJSON file (optional, controlled by DEBUG_MODE)
%   debug_log(location, message, data, hypothesisId, runId)
%   
%   This function only logs if DEBUG_MODE is set to true. To enable:
%   setenv('DEBUG_MODE', '1');  % or in MATLAB: setenv('DEBUG_MODE','1')
%   
%   location: file:line location (e.g., 'file.m:42')
%   message: log message string
%   data: struct with additional data
%   hypothesisId: hypothesis identifier (A, B, C, etc.)
%   runId: run identifier (default: 'run1')

    % Check if debug mode is enabled (via environment variable)
    debug_mode = strcmpi(getenv('DEBUG_MODE'), '1') || strcmpi(getenv('DEBUG_MODE'), 'true');
    if ~debug_mode
        return;  % Silent exit if debug mode not enabled
    end

    if nargin < 5
        runId = 'run1';
    end
    if nargin < 4
        hypothesisId = '';
    end
    if nargin < 3
        data = struct();
    end
    
    log_path = fullfile(fileparts(mfilename('fullpath')), '..', '.cursor', 'debug.log');
    sessionId = 'debug-session';
    % Use datenum for compatibility (MATLAB R2014b+)
    timestamp = round(datenum(now - datenum('1970-01-01')) * 86400 * 1000);
    
    log_entry = struct();
    log_entry.id = sprintf('log_%d_%s', timestamp, char(randi([97 122], 1, 3)));
    log_entry.timestamp = timestamp;
    log_entry.location = location;
    log_entry.message = message;
    log_entry.data = data;
    log_entry.sessionId = sessionId;
    log_entry.runId = runId;
    log_entry.hypothesisId = hypothesisId;
    
    % Write as NDJSON (one JSON object per line)
    json_str = jsonencode(log_entry);
    
    % Ensure directory exists
    log_dir = fileparts(log_path);
    if ~exist(log_dir, 'dir')
        mkdir(log_dir);
    end
    
    % Append to log file
    fid = fopen(log_path, 'a');
    if fid ~= -1
        fprintf(fid, '%s\n', json_str);
        fclose(fid);
    end
end
