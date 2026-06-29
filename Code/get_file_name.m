function name = get_file_name(path)
%GET_FILE_NAME  Base filename including compound extensions (e.g. .nii.gz).

    [~, n, e] = fileparts(path);
    if strcmp(e, '.gz')
        [~, n2, e2] = fileparts(n);
        name = [n2 e2 e];
    else
        name = [n e];
    end
end
