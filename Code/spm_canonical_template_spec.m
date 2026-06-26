function spec = spm_canonical_template_spec(paths, template_name)
%SPM_CANONICAL_TEMPLATE_SPEC SPM canonical template for batch jobs: {'.../avg152T1.nii,1'}.
    paths = resolve_job_paths(paths);
    if nargin < 2 || isempty(template_name)
        template_name = 'avg152T1.nii';
    end
    template_path = fullfile(paths.spm_canonical, template_name);
    validate_job_asset_paths(paths, 'canonical_files', {template_path});
    spec = {[template_path ',1']};
end

function paths = resolve_job_paths(paths)
    if nargin < 1 || isempty(paths)
        paths = ensure_job_paths();
    end
end
