function paths = get_shrinkage_work_paths(preprocessing_work_dir, analysis_date_prefix)
%GET_SHRINKAGE_WORK_PATHS Folder layout for step 5.5 shrinkage work under tmp.

    if nargin < 2 || isempty(analysis_date_prefix)
        analysis_date_prefix = '';
    end

    root_name = [analysis_date_prefix 'ShrinkageToFirstPFA'];
    paths = struct();
    paths.root = fullfile(preprocessing_work_dir, root_name);
    paths.tpms_ants_native = fullfile(paths.root, 'tpms_ants_native');
    paths.tpms_spm_resamp = fullfile(paths.root, 'tpms_spm_resamp');
    paths.tpms_first_pfa = paths.tpms_ants_native; % legacy alias
    paths.ants_composite = fullfile(paths.root, 'ants_composite');
    paths.tables = fullfile(paths.root, 'tables');
    paths.figures = fullfile(paths.root, 'figures');
    paths.transform_log = fullfile(paths.root, 'ants_transform_chains.log');
end
