function log_step55_segmentation_inputs(method_label, source_label, seg_paths, grid_reference)
%LOG_STEP55_SEGMENTATION_INPUTS Console summary for Step 5.5 TPM / segmentation inputs.
%
%   method_label   - 'ANTs' or 'SPM'
%   source_label   - short strategy description
%   seg_paths      - char path(s), folder (lists c1-c3), or cellstr of files
%   grid_reference - optional TPM reference grid image (char)

    if nargin < 4
        grid_reference = '';
    end

    fprintf('Step 5.5 [%s]: %s\n', method_label, source_label);

    if ischar(seg_paths) && isfolder(seg_paths)
        seg_paths = collect_tpm_class_paths(seg_paths);
    elseif ischar(seg_paths)
        seg_paths = {seg_paths};
    end

    for path_idx = 1:numel(seg_paths)
        if ~isempty(seg_paths{path_idx})
            fprintf('  segmentation file: %s\n', seg_paths{path_idx});
        end
    end

    if ~isempty(grid_reference)
        fprintf('  TPM reference grid: %s\n', grid_reference);
    end
end

function paths = collect_tpm_class_paths(tpm_folder)
    class_prefixes = {'c1', 'c2', 'c3'};
    paths = cell(1, numel(class_prefixes));
    for class_idx = 1:numel(class_prefixes)
        files = dir(fullfile(tpm_folder, [class_prefixes{class_idx} '*.nii*']));
        files = files(~[files.isdir]);
        if ~isempty(files)
            paths{class_idx} = fullfile(files(1).folder, files(1).name);
        else
            paths{class_idx} = '';
        end
    end
    paths = paths(~cellfun(@isempty, paths));
end
