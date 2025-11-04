%-----------------------------------------------------------------------
% Job saved on 22-Aug-2019 20:08:35 by cfg_util (rev $Rev: 6460 $)
% spm SPM - SPM12 (6906)
% cfg_basicio BasicIO - Unknown
% dtijobs DTI tools - Unknown
% impexp_NiftiMrStruct NiftiMrStruct - Unknown
%-----------------------------------------------------------------------
matlabbatch{1}.spm.util.imcalc.input = '<UNDEFINED>';
matlabbatch{1}.spm.util.imcalc.output = '<UNDEFINED>';
matlabbatch{1}.spm.util.imcalc.outdir = '<UNDEFINED>';
matlabbatch{1}.spm.util.imcalc.expression = 'i1.*(i1>=0 & i1<10)';
% -FJv21(20.04): Originally was from 0 to 100. However, it was reduced to 0
% to 10.So now the problem with one brain in HH5 (190510) was solved.
matlabbatch{1}.spm.util.imcalc.var = struct('name', {}, 'value', {});
matlabbatch{1}.spm.util.imcalc.options.dmtx = 0;
matlabbatch{1}.spm.util.imcalc.options.mask = 0;
matlabbatch{1}.spm.util.imcalc.options.interp = 1;
matlabbatch{1}.spm.util.imcalc.options.dtype = 4;
matlabbatch{2}.spm.spatial.preproc.channel(1).vols = '<UNDEFINED>';
matlabbatch{2}.spm.spatial.preproc.channel(1).biasreg = 1;
matlabbatch{2}.spm.spatial.preproc.channel(1).biasfwhm = Inf;
matlabbatch{2}.spm.spatial.preproc.channel(1).write = [0 0];
matlabbatch{2}.spm.spatial.preproc.channel(2).vols(1) = cfg_dep('Image Calculator: ImCalc Computed Image', substruct('.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), substruct('.','files'));
matlabbatch{2}.spm.spatial.preproc.channel(2).biasreg = 1;
matlabbatch{2}.spm.spatial.preproc.channel(2).biasfwhm = Inf;
matlabbatch{2}.spm.spatial.preproc.channel(2).write = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(1).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-1.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(1).ngaus = 2;
matlabbatch{2}.spm.spatial.preproc.tissue(1).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(1).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(2).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-2.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(2).ngaus = 2;
matlabbatch{2}.spm.spatial.preproc.tissue(2).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(2).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(3).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-3.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(3).ngaus = 2;
matlabbatch{2}.spm.spatial.preproc.tissue(3).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(3).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(4).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-4.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(4).ngaus = 3;
matlabbatch{2}.spm.spatial.preproc.tissue(4).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(4).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(5).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-5.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(5).ngaus = 4;
matlabbatch{2}.spm.spatial.preproc.tissue(5).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(5).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(6).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-6.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(6).ngaus = 2;
matlabbatch{2}.spm.spatial.preproc.tissue(6).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(6).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(7).tpm = {fullfile(pwd,'Skripte/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-7.nii,1')};
matlabbatch{2}.spm.spatial.preproc.tissue(7).ngaus = 2;
matlabbatch{2}.spm.spatial.preproc.tissue(7).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(7).warped = [0 0];
matlabbatch{2}.spm.spatial.preprocwarp.mrf = 1;
matlabbatch{2}.spm.spatial.preprocwarp.cleanup = 1;
matlabbatch{2}.spm.spatial.preprocwarp.reg = [0 0.001 0.5 0.05 0.2];
matlabbatch{2}.spm.spatial.preprocwarp.affreg = 'mni';
matlabbatch{2}.spm.spatial.preprocwarp.fwhm = 0;
matlabbatch{2}.spm.spatial.preprocwarp.samp = 3;
matlabbatch{2}.spm.spatial.preprocwarp.write = [0 0];