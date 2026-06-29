function paths = get_shrinkage_work_paths(preprocessing_work_dir, analysis_date_prefix)
%GET_SHRINKAGE_WORK_PATHS Folder layout for step 5.5 shrinkage work under tmp.

    if nargin < 2 || isempty(analysis_date_prefix)
        analysis_date_prefix = '';
    end

    root_name = [analysis_date_prefix 'ShrinkageToFirstPFA'];
    paths = struct();
    paths.root = fullfile(preprocessing_work_dir, root_name);
    paths.tpms_first_pfa = fullfile(paths.root, 'tpms_first_pfa');
    paths.ants_composite = fullfile(paths.root, 'ants_composite');
    paths.tables = fullfile(paths.root, 'tables');
    paths.figures = fullfile(paths.root, 'figures');
    paths.transform_log = fullfile(paths.root, 'ants_transform_chains.log');
end
