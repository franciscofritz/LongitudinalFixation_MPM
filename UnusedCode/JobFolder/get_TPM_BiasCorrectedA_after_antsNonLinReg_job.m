%-----------------------------------------------------------------------
% Job saved on 02-Dec-2024 14:14:11 by cfg_util (rev $Rev: 6460 $)
% spm SPM - SPM12 (6906)
% cfg_basicio BasicIO - Unknown
%-----------------------------------------------------------------------
matlabbatch{1}.spm.util.imcalc.input = '<UNDEFINED>';
matlabbatch{1}.spm.util.imcalc.output = '<UNDEFINED>';
matlabbatch{1}.spm.util.imcalc.outdir = '<UNDEFINED>';
matlabbatch{1}.spm.util.imcalc.expression = 'i1 .* ((i2 + i3 + i4 + i5) > 0.9)';
matlabbatch{1}.spm.util.imcalc.var = struct('name', {}, 'value', {});
matlabbatch{1}.spm.util.imcalc.options.dmtx = 0;
matlabbatch{1}.spm.util.imcalc.options.mask = 0;
matlabbatch{1}.spm.util.imcalc.options.interp = 1;
matlabbatch{1}.spm.util.imcalc.options.dtype = 16;
matlabbatch{2}.spm.spatial.preproc.channel(1).vols = '<UNDEFINED>';
matlabbatch{2}.spm.spatial.preproc.channel(1).biasreg = 1;
matlabbatch{2}.spm.spatial.preproc.channel(1).biasfwhm = 60;
matlabbatch{2}.spm.spatial.preproc.channel(1).write = [0 0];
matlabbatch{2}.spm.spatial.preproc.channel(2).vols(1) = cfg_dep('Image Calculator: ImCalc Computed Image', substruct('.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), substruct('.','files'));
matlabbatch{2}.spm.spatial.preproc.channel(2).biasreg = 0.001;
matlabbatch{2}.spm.spatial.preproc.channel(2).biasfwhm = 30;
matlabbatch{2}.spm.spatial.preproc.channel(2).write = [1 1];
matlabbatch{2}.spm.spatial.preproc.tissue(1).tpm = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo/eTPM_cGM_NoCerebellum.nii,1'};
matlabbatch{2}.spm.spatial.preproc.tissue(1).ngaus = 1;
matlabbatch{2}.spm.spatial.preproc.tissue(1).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(1).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(2).tpm = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo/eTPM_WM_NoCerebellum.nii,1'};
matlabbatch{2}.spm.spatial.preproc.tissue(2).ngaus = 1;
matlabbatch{2}.spm.spatial.preproc.tissue(2).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(2).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(3).tpm = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-7.nii,1'};
matlabbatch{2}.spm.spatial.preproc.tissue(3).ngaus = 1;
matlabbatch{2}.spm.spatial.preproc.tissue(3).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(3).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(4).tpm = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo/eTPM_Cerebellum.nii,1'};
matlabbatch{2}.spm.spatial.preproc.tissue(4).ngaus = 2;
matlabbatch{2}.spm.spatial.preproc.tissue(4).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(4).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(5).tpm = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo/eTPM_cortex_deepsc1_deepcortex-3.nii,1'};
matlabbatch{2}.spm.spatial.preproc.tissue(5).ngaus = 3;
matlabbatch{2}.spm.spatial.preproc.tissue(5).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(5).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.tissue(6).tpm = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/TPM_ExVivo/eTPM_eTPM4plus5plus6.nii,1'};
matlabbatch{2}.spm.spatial.preproc.tissue(6).ngaus = 3;
matlabbatch{2}.spm.spatial.preproc.tissue(6).native = [1 0];
matlabbatch{2}.spm.spatial.preproc.tissue(6).warped = [0 0];
matlabbatch{2}.spm.spatial.preproc.warp.mrf = 1;
matlabbatch{2}.spm.spatial.preproc.warp.cleanup = 1;
matlabbatch{2}.spm.spatial.preproc.warp.reg = [0 0.001 0.5 0.05 0.2];
matlabbatch{2}.spm.spatial.preproc.warp.affreg = 'mni';
matlabbatch{2}.spm.spatial.preproc.warp.fwhm = 0;
matlabbatch{2}.spm.spatial.preproc.warp.samp = 1;
matlabbatch{2}.spm.spatial.preproc.warp.write = [1 1];
