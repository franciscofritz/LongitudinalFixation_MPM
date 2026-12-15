function [hits, preferred_path] = find_longreg_resampled_mtsat(tp_folder)
%FIND_LONGREG_RESAMPLED_MTSAT Locate resampled MTsat after Step 5 autoalign.
%
%   [HITS, PREFERRED_PATH] = find_longreg_resampled_mtsat(TP_FOLDER)
%
%   Reference MTsat is reoriented without an 'r' prefix (cleaned_masked*MTsat*);
%   SPM resampling writes cleaned*MTsat*RESAMP* under derivatives/RESAMP/.
%   Legacy r*MTsat*RESAMP* names are accepted as fallback.

    hits = struct('name', {}, 'folder', {}, 'date', {}, 'bytes', {}, 'isdir', {}, 'datenum', {});
    preferred_path = '';
    if nargin < 1 || isempty(tp_folder) || ~exist(tp_folder, 'dir')
        return;
    end

    glob_patterns = {
        'cleaned*MTsat*RESAMP*.nii'
        'cleaned*MTsat*RESAMP*.nii.gz'
        'r*MTsat*RESAMP*.nii'
        'r*MTsat*RESAMP*.nii.gz'};

    search_roots = {
        fullfile(tp_folder, 'derivatives', 'RESAMP')
        tp_folder};

    for root_idx = 1:numel(search_roots)
        root = search_roots{root_idx};
        if ~exist(root, 'dir')
            continue;
        end
        for p = 1:numel(glob_patterns)
            found = dir(fullfile(root, glob_patterns{p}));
            hits = [hits; found(~[found.isdir])]; %#ok<AGROW>
        end
    end

    if isempty(hits)
        for p = 1:numel(glob_patterns)
            found = dir(fullfile(tp_folder, '**', glob_patterns{p}));
            found = found(~[found.isdir]);
            if p <= 2
                mask = cellfun(@(f) contains(f, 'RESAMP'), {found.folder});
                found = found(mask);
            end
            hits = [hits; found]; %#ok<AGROW>
        end
    end

    hits = unique_dir_hits(hits);
    hits = sort_resampled_mtsat_hits(hits);
    if ~isempty(hits)
        preferred_path = fullfile(hits(1).folder, hits(1).name);
    end
end

function hits = unique_dir_hits(hits)
    if isempty(hits)
        return;
    end
    paths = arrayfun(@(f) fullfile(f.folder, f.name), hits, 'UniformOutput', false);
    [~, ia] = unique(paths, 'stable');
    hits = hits(ia);
end

function hits = sort_resampled_mtsat_hits(hits)
    if isempty(hits)
        return;
    end
    scores = zeros(numel(hits), 1);
    for k = 1:numel(hits)
        if startsWith(hits(k).name, 'cleaned')
            scores(k) = scores(k) + 100;
        end
        if contains(hits(k).folder, 'derivatives') && contains(hits(k).folder, 'RESAMP')
            scores(k) = scores(k) + 50;
        end
        if endsWith(hits(k).name, '.nii') && ~endsWith(hits(k).name, '.nii.gz')
            scores(k) = scores(k) + 10;
        end
    end
    [~, ord] = sort(scores, 'descend');
    hits = hits(ord);
end
