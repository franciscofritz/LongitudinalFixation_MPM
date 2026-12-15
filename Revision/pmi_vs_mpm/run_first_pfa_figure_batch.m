%RUN_FIRST_PFA_FIGURE_BATCH Non-interactive runner for first-PFA PMI figure.
cd(fileparts(fileparts(fileparts(mfilename('fullpath')))));
addpath(genpath('Code'));
addpath(fullfile('Revision', 'pmi_vs_mpm'));
brains = {'Brain1', 'Brain2', 'Brain3', 'Brain5', 'Brain6'};
analysis_folder_paths = cellfun( ...
    @(b) fullfile(pwd, b, '260108_Analysis'), brains, 'UniformOutput', false);
get_figure_pmi_vs_mpm_first_pfa(analysis_folder_paths);
disp('SUCCESS');
