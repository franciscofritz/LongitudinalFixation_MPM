function [anLR_masks, BrainMask, ref_mpm] = load_TPMs_for_analysis(input_folder_segments)
% Load tissue classes (c1-c5) and resample to MPM reference space if needed.
% SynthSeg outputs 1 mm isotropic; MPM data is typically 0.8 mm. Uses the same
% antsApplyTransforms identity reslice as Step 4 (prepare_or_apply_ants_template_registration).

    timepoint_folder = fileparts(input_folder_segments);
    ref_mpm = first_matching_path(timepoint_folder, { ...
        'anLR_*MTsat*.nii*', 'optAntsLR*MTsat*.nii*', ...
        'anLR_*R1*.nii*', 'optAntsLR*R1*.nii*', ...
        'anLR_*R2s*.nii*', 'optAntsLR*R2s*.nii*'});
    if isempty(ref_mpm)
        error('load_TPMs_for_analysis:MissingReferenceMPM', ...
            'No anLR reference MPM found in %s.', timepoint_folder);
    end

    cGM_nii = dir(fullfile(input_folder_segments,'c1*.nii*'));
    wm_nii = dir(fullfile(input_folder_segments,'c2*.nii*'));
    dGM_nii = dir(fullfile(input_folder_segments,'c3*.nii*'));
    sol_nii = dir(fullfile(input_folder_segments,'c5*.nii*'));

    tc_files = {fullfile(dGM_nii(1).folder,dGM_nii(1).name); ...
                fullfile(cGM_nii(1).folder,cGM_nii(1).name); ...
                fullfile(wm_nii(1).folder,wm_nii(1).name); ...
                fullfile(sol_nii(1).folder,sol_nii(1).name)};

    anLR_masks = [];
    for c = 1:4
        info = niftiinfo(tc_files{c});
        if info.MultiplicativeScaling == 0
            vol = double(niftiread(info)) + info.AdditiveOffset;
        else
            vol = info.MultiplicativeScaling * (double(niftiread(info)) + info.AdditiveOffset);
        end

        if ~isempty(ref_mpm)
            if ~nifti_volumes_share_grid(tc_files{c}, ref_mpm)
                tmp_out = fullfile(timepoint_folder, sprintf('_tmp_tc_reslice_%d.nii', c));
                ants_reslice_to_reference(tc_files{c}, ref_mpm, tmp_out, 'NearestNeighbor');
                vol = double(niftiread(tmp_out));
                delete(tmp_out);
            elseif ~isequal(size(vol), niftiinfo(ref_mpm).ImageSize(1:3))
                tmp_out = fullfile(timepoint_folder, sprintf('_tmp_tc_reslice_%d.nii', c));
                ants_reslice_to_reference(tc_files{c}, ref_mpm, tmp_out, 'NearestNeighbor');
                vol = double(niftiread(tmp_out));
                delete(tmp_out);
            end
        end
        if isempty(anLR_masks)
            anLR_masks = zeros([size(vol), 4]);
        end
        anLR_masks(:,:,:,c) = vol;
    end

    BrainMask = sum(anLR_masks, 4) > 0.9;
end
