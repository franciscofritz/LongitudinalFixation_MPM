%-----------------------------------------------------------------------
% Single-channel MTsat segmentation for shrinkage / Step 6 TPM fallback.
% Writes native-space c1-c3 (cGM, WM, dGM) using ex-vivo TPM priors.
%-----------------------------------------------------------------------
paths = ensure_job_paths();
matlabbatch{1}.spm.spatial.preproc.channel(1).vols = '<UNDEFINED>';
matlabbatch{1}.spm.spatial.preproc.channel(1).biasreg = 0.001;
matlabbatch{1}.spm.spatial.preproc.channel(1).biasfwhm = 60;
matlabbatch{1}.spm.spatial.preproc.channel(1).write = [1 1];
matlabbatch{1}.spm.spatial.preproc.tissue(1).tpm = exvivo_tpm_spec(paths, 'eTPM_cGM_NoCerebellum.nii');
matlabbatch{1}.spm.spatial.preproc.tissue(1).ngaus = 1;
matlabbatch{1}.spm.spatial.preproc.tissue(1).native = [1 1];
matlabbatch{1}.spm.spatial.preproc.tissue(1).warped = [0 0];
matlabbatch{1}.spm.spatial.preproc.tissue(2).tpm = exvivo_tpm_spec(paths, 'eTPM_WM_NoCerebellum.nii');
matlabbatch{1}.spm.spatial.preproc.tissue(2).ngaus = 1;
matlabbatch{1}.spm.spatial.preproc.tissue(2).native = [1 1];
matlabbatch{1}.spm.spatial.preproc.tissue(2).warped = [0 0];
matlabbatch{1}.spm.spatial.preproc.tissue(3).tpm = exvivo_tpm_spec(paths, 'eTPM_cortex_deepsc1_deepcortex-7.nii');
matlabbatch{1}.spm.spatial.preproc.tissue(3).ngaus = 1;
matlabbatch{1}.spm.spatial.preproc.tissue(3).native = [1 1];
matlabbatch{1}.spm.spatial.preproc.tissue(3).warped = [0 0];
matlabbatch{1}.spm.spatial.preproc.warp.mrf = 1;
matlabbatch{1}.spm.spatial.preproc.warp.cleanup = 1;
matlabbatch{1}.spm.spatial.preproc.warp.reg = [0 0.001 0.5 0.05 0.2];
matlabbatch{1}.spm.spatial.preproc.warp.affreg = 'mni';
matlabbatch{1}.spm.spatial.preproc.warp.fwhm = 0;
matlabbatch{1}.spm.spatial.preproc.warp.samp = 3;
matlabbatch{1}.spm.spatial.preproc.warp.write = [0 0];
