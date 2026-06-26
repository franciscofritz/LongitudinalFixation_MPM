%-----------------------------------------------------------------------
% Job saved on 13-Jun-2025 19:33:55 by cfg_util (rev $Rev: 8183 $)
% spm SPM - SPM25 (25.01.02)
% cfg_basicio BasicIO - Unknown
%-----------------------------------------------------------------------
paths = ensure_job_paths();
matlabbatch{1}.spm.tools.hmri.autoreor.reference = '<UNDEFINED>';
matlabbatch{1}.spm.tools.hmri.autoreor.template = spm_canonical_template_spec(paths);
matlabbatch{1}.spm.tools.hmri.autoreor.other = {''};
matlabbatch{1}.spm.tools.hmri.autoreor.output.outdir = '<UNDEFINED>';
matlabbatch{1}.spm.tools.hmri.autoreor.dep = 'individual';
matlabbatch{2}.spm.util.reorient.srcfiles = '<UNDEFINED>';
matlabbatch{2}.spm.util.reorient.transform.transM(1) = cfg_dep('Auto-Reorient: transformation matrix M', substruct('.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), substruct('.','M'));
matlabbatch{2}.spm.util.reorient.prefix = '<UNDEFINED>';
