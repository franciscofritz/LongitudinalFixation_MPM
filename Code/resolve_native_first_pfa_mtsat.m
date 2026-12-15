function mtsat_path = resolve_native_first_pfa_mtsat( ...
        threshold_mpm_root, first_pfa_folder, preprocessing_work_dir, analysis_date_prefix)
%RESOLVE_NATIVE_FIRST_PFA_MTSAT Native first-PFA MTsat (ANTs JacDet -R grid).

    mtsat_path = '';
    if nargin >= 4 && ~isempty(preprocessing_work_dir)
        ants_prep = fullfile(preprocessing_work_dir, [analysis_date_prefix 'optimizedAntsTemplate']);
        if exist(ants_prep, 'dir')
            opt_patterns = {
                [first_pfa_folder '_cleaned_masked_th_tr_*MTsat.nii*']
                [first_pfa_folder '_cleaned_masked_tr_*MTsat.nii*']
                [first_pfa_folder '_cleaned_masked_th_*MTsat.nii*']
                [first_pfa_folder '_cleaned_*MTsat.nii*']};
            mtsat_path = first_matching_path(ants_prep, opt_patterns);
            if ~isempty(mtsat_path)
                return;
            end
            opt_mtsat_paths = get_optimized_mtsat_inputs(ants_prep);
            mtsat_path = find_optimized_mtsat_for_timepoint(opt_mtsat_paths, first_pfa_folder, []);
            if ~isempty(mtsat_path) && exist(mtsat_path, 'file')
                return;
            end
        end
    end

    threshold_dir = fullfile(threshold_mpm_root, first_pfa_folder);
    if ~exist(threshold_dir, 'dir')
        error('resolve_native_first_pfa_mtsat:MissingThresholdFolder', ...
            'ThresholdMPM folder not found: %s', threshold_dir);
    end

    threshold_patterns = {
        'cleaned_masked_th_tr_*MTsat.nii*'
        'cleaned_masked_tr_*MTsat.nii*'
        'cleaned_masked_th_*MTsat.nii*'
        'cleaned_*MTsat.nii*'};
    mtsat_path = first_matching_path(threshold_dir, threshold_patterns);
    if isempty(mtsat_path)
        error('resolve_native_first_pfa_mtsat:NoMTsat', ...
            'No cleaned native MTsat found for first PFA %s.', first_pfa_folder);
    end
end
