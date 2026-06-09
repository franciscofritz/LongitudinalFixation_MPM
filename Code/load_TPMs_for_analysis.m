function [anLR_masks, BrainMask] = load_TPMs_for_analysis(input_folder_segments)
% Load tissue classes (c1-c5) and resample to MPM reference space if needed.
% SynthSeg outputs 1 mm isotropic; MPM data is typically 0.8 mm. Uses the same
% antsApplyTransforms identity reslice as Step 4 (prepare_or_apply_ants_template_registration).

    timepoint_folder = fileparts(input_folder_segments);
    ref_mpm = '';
    ref_mpm = first_matching_path(timepoint_folder, { ...
        'anLR_*MTsat*.nii*', 'optAntsLR*MTsat*.nii*', ...
        'anLR_*R1*.nii*', 'optAntsLR*R1*.nii*', ...
        'anLR_*R2s*.nii*', 'optAntsLR*R2s*.nii*'});

    cGM_nii = dir(fullfile(input_folder_segments,'c1*.nii*'));
    wm_nii = dir(fullfile(input_folder_segments,'c2*.nii*'));
    dGM_nii = dir(fullfile(input_folder_segments,'c3*.nii*'));
    sol_nii = dir(fullfile(input_folder_segments,'c5*.nii*'));

    tc_files = {fullfile(dGM_nii(1).folder,dGM_nii(1).name); ...
                fullfile(cGM_nii(1).folder,cGM_nii(1).name); ...
                fullfile(wm_nii(1).folder,wm_nii(1).name); ...
                fullfile(sol_nii(1).folder,sol_nii(1).name)};

    for c = 1:4
        info = niftiinfo(tc_files{c});
        vol = info.MultiplicativeScaling * (double(niftiread(info)) + info.AdditiveOffset);
        if ~isempty(ref_mpm)
            ref_info = niftiinfo(ref_mpm);
            ref_size = ref_info.ImageSize(1:3);
            if ~isequal(size(vol), ref_size)
                tmp_out = fullfile(timepoint_folder, sprintf('_tmp_tc_reslice_%d.nii', c));
                cmd = sprintf('antsApplyTransforms -d 3 -r "%s" -i "%s" -o "%s" -n NearestNeighbor', ...
                    ref_mpm, tc_files{c}, tmp_out);
                [st, msg] = system(cmd);
                if st == 0 && exist(tmp_out, 'file')
                    vol = double(niftiread(tmp_out));
                    delete(tmp_out);
                else
                    warning('load_TPMs_for_analysis: antsApplyTransforms reslice failed: %s', msg);
                end
            end
        end
        anLR_masks(:,:,:,c) = vol;
    end

    BrainMask = sum(anLR_masks,4) > 0.9;
end

function file_path = first_matching_path(folder_path, patterns)
    file_path = '';
    for k = 1:numel(patterns)
        files = dir(fullfile(folder_path, patterns{k}));
        files = files(~[files.isdir]);
        if ~isempty(files)
            file_path = fullfile(files(1).folder, files(1).name);
            return;
        end
    end
end