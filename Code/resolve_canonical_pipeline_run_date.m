function run_date = resolve_canonical_pipeline_run_date(brain_path, pipeline_options)
%RESOLVE_CANONICAL_PIPELINE_RUN_DATE YYMMDD shared by TissueReg, shrinkage, Analysis.

    [~, run_date] = get_latest_tissue_reg_folder(brain_path);

    if isempty(run_date) && nargin >= 2 && isstruct(pipeline_options) && ...
            isfield(pipeline_options, 'analysis_date') && ~isempty(pipeline_options.analysis_date)
        run_date = char(pipeline_options.analysis_date);
    end

    if isempty(run_date)
        error('resolve_canonical_pipeline_run_date:NoRunDate', ...
            ['No *_TissueReg folder found under %s and no analysis_date provided.'], ...
            brain_path);
    end
end
