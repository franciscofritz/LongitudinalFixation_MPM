%-----------------------------------------------------------------------
% Job saved on 21-May-2025 14:21:33 by cfg_util (rev $Rev: 6460 $)
% spm SPM - SPM12 (6906)
% cfg_basicio BasicIO - Unknown
%-----------------------------------------------------------------------
matlabbatch{1}.spm.tools.hmri.hmri_config.hmri_setdef.customised = '<UNDEFINED>';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.output.outdir = '<UNDEFINED>';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.sensitivity.RF_us = '-';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.b1_type.i3D_EPI.b1input = '<UNDEFINED>';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.b1_type.i3D_EPI.b0input = '<UNDEFINED>';
% Get paths dynamically - paths variable must be set by calling function
% If paths not set, try to get it from paths_config
if ~exist('paths', 'var')
    paths = paths_config();
end
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.b1_type.i3D_EPI.b1parameters.b1defaults = {paths.hmri_b1_config};
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.raw_mpm.MT = '<UNDEFINED>';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.raw_mpm.PD = '<UNDEFINED>';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.raw_mpm.T1 = '<UNDEFINED>';
matlabbatch{2}.spm.tools.hmri.create_mpm.subj.popup = false;
