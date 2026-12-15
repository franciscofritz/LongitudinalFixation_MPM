%RUN_LASTPFA_PBS_VOXEL_VIOLINS Non-interactive runner for voxel boxplot figure.
%
%   From repo root:
%       run('Revision/lastPFA_PBS_violins/run_lastPFA_PBS_voxel_violins.m')
%
%   Or:
%       cd Revision/lastPFA_PBS_violins
%       run_lastPFA_PBS_voxel_violins
%
%   Replot from saved G: cache (no re-extract):
%       params = struct('output_results', this_dir, ...
%           'data_root', 'G:\LongitudinalDeformations_HHBrains', ...
%           'cache_file', 'lastPFA_PBS_voxel_cache_Gdrive.mat', ...
%           'force_reextract', false);
%       get_figure_lastPFA_PBS_voxel_violins(["Brain1","Brain3","Brain5","Brain6"], params);
this_dir = fileparts(mfilename('fullpath'));
repo_root = fileparts(fileparts(this_dir));
cd(repo_root);
addpath(genpath(fullfile(repo_root, 'Code')));
addpath(this_dir);

params = struct();
params.output_results = this_dir;
params.threshold_tissue = 0.9;
params.repo_root = repo_root;  % Code helpers via addpath from D: repo
params.data_root = 'G:\LongitudinalDeformations_HHBrains';
params.force_reextract = false;  % use cache for fast replot; set true to rebuild
params.cache_file = 'lastPFA_PBS_voxel_cache_Gdrive.mat';

get_figure_lastPFA_PBS_voxel_violins(["Brain1", "Brain3", "Brain5", "Brain6"], params);
disp('SUCCESS');
