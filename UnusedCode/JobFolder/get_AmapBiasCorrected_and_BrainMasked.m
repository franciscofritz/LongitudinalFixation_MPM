% List of open inputs
% Segment: Volumes - cfg_files
% Image Calculator: Output Directory - cfg_files
% Image Calculator: Input Images - cfg_files
% Image Calculator: Output Filename - cfg_entry
% Image Calculator: Output Directory - cfg_files
% Image Calculator: Input Images - cfg_files
% Image Calculator: Output Filename - cfg_entry
% Image Calculator: Output Directory - cfg_files
% Image Calculator: Output Filename - cfg_entry
% Image Calculator: Output Directory - cfg_files
nrun = X; % enter the number of runs here
jobfile = {'/projects/crunchie/FrankProjects/LongitudinalDeformation_HHBrains/Code/JobFolder/get_AmapBiasCorrected_and_BrainMasked_job.m'};
jobs = repmat(jobfile, 1, nrun);
inputs = cell(10, nrun);
for crun = 1:nrun
end
spm('defaults', 'FMRI');
spm_jobman('run', jobs, inputs{:});
