function names = list_subdirectory_names(parent_dir)
%LIST_SUBDIRECTORY_NAMES Return non-hidden child folder names under parent_dir.

    if nargin < 1 || isempty(parent_dir) || ~exist(parent_dir, 'dir')
        names = {};
        return;
    end

    entries = dir(parent_dir);
    is_child_dir = [entries.isdir] & ~ismember({entries.name}, {'.', '..'});
    names = {entries(is_child_dir).name}';
end
