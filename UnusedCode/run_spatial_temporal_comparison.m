function run_spatial_temporal_comparison(brain_folders, results_folder, invivo_path, output_dir)
%RUN_SPATIAL_TEMPORAL_COMPARISON
%   Main script to run the spatial-temporal comparison analysis
%
%   This script:
%   1. Runs voxel-wise correlation functions to get tissue-class-specific slopes
%   2. Extracts mean values from tables
%   3. Compares slopes with mean ratios
%   4. Creates figures
%
%   INPUT:
%       brain_folders: cell array of brain folder paths
%       results_folder: path to Results folder
%       invivo_path: path to in vivo data folder
%       output_dir: directory to save results

    fprintf('===============================================================\n');
    fprintf('Spatial-Temporal Comparison Analysis\n');
    fprintf('===============================================================\n');

    % ====================================================================
    % STEP 1: Run correlation functions and extract tissue-class-specific slopes
    % ====================================================================
    fprintf('\n[STEP 1] Computing tissue-class-specific correlation slopes...\n');
    
    correlation_results = struct();
    
    % Comparison 1: In vivo vs In situ
    fprintf('  Computing: In vivo vs In situ...\n');
    try
        corr_invivo_insitu = apply_y_deformations_and_correlate_invivo(...
            brain_folders, invivo_path, [], output_dir);
        
        % Extract tissue-class-specific slopes
        if isfield(corr_invivo_insitu, 'tissue_classes')
            correlation_results.invivo_vs_insitu = corr_invivo_insitu.tissue_classes;
        else
            warning('Tissue-class-specific results not found for in vivo vs in situ');
        end
    catch ME
        warning('Could not compute in vivo vs in situ correlations: %s', ME.message);
    end
    
    % Comparison 2: In situ vs First PFA
    fprintf('  Computing: In situ vs First PFA...\n');
    try
        corr_insitu_firstPFA = voxelwise_corr_insitu_vs_firstPFA(brain_folders, output_dir);
        
        % Extract tissue-class-specific slopes
        % Note: This function may need modification to output tissue-class-specific results
        % For now, we'll extract from the whole-brain results structure
        correlation_results.insitu_vs_firstPFA = extract_tissue_slopes_from_corr(corr_insitu_firstPFA);
    catch ME
        warning('Could not compute in situ vs first PFA correlations: %s', ME.message);
    end
    
    % Comparison 3: First PFA vs Day 30
    fprintf('  Computing: First PFA vs Day 30...\n');
    try
        corr_firstPFA_day30 = voxelwise_corr_PFA_first_vs_day90(brain_folders, 30, output_dir);
        correlation_results.firstPFA_vs_day30 = extract_tissue_slopes_from_corr(corr_firstPFA_day30);
    catch ME
        warning('Could not compute first PFA vs day 30 correlations: %s', ME.message);
    end
    
    % Comparison 4: First PFA vs Day 90
    fprintf('  Computing: First PFA vs Day 90...\n');
    try
        corr_firstPFA_day90 = voxelwise_corr_PFA_first_vs_day90(brain_folders, 90, output_dir);
        correlation_results.firstPFA_vs_day90 = extract_tissue_slopes_from_corr(corr_firstPFA_day90);
    catch ME
        warning('Could not compute first PFA vs day 90 correlations: %s', ME.message);
    end
    
    % Comparison 5: Last PFA vs PBS
    fprintf('  Computing: Last PFA vs PBS...\n');
    try
        corr_lastPFA_PBS = voxelwise_corr_lastPFA_vs_PBS(brain_folders, output_dir);
        correlation_results.lastPFA_vs_PBS = extract_tissue_slopes_from_corr(corr_lastPFA_PBS);
    catch ME
        warning('Could not compute last PFA vs PBS correlations: %s', ME.message);
    end
    
    % ====================================================================
    % STEP 2: Run the comparison analysis
    % ====================================================================
    fprintf('\n[STEP 2] Running spatial-temporal comparison...\n');
    
    comparison_results = compare_spatial_slopes_with_temporal_ratios(...
        brain_folders, correlation_results, results_folder, invivo_path, output_dir);
    
    % Save results
    if ~isempty(output_dir) && exist(output_dir, 'dir')
        results_file = fullfile(output_dir, sprintf('%s_SpatialTemporalComparison_Results.mat', ...
            datestr(now, 'yymmdd')));
        save(results_file, 'comparison_results', '-v7.3');
        fprintf('  Results saved: %s\n', results_file);
    end
    
    fprintf('\n===============================================================\n');
    fprintf('Analysis complete!\n');
    fprintf('===============================================================\n');
end

function tissue_slopes = extract_tissue_slopes_from_corr(corr_results)
%EXTRACT_TISSUE_SLOPES_FROM_CORR
%   Extract tissue-class-specific slopes from correlation results
%   This is a helper function that tries to extract tissue-specific data
%   from the correlation function outputs

    tissue_slopes = struct();
    tissue_classes = {'dGM', 'cGM', 'WM'};
    contrasts = {'R1', 'R2s', 'MTsat'};
    
    % Check if tissue-class-specific results already exist
    for cont = 1:numel(contrasts)
        contrast_name = contrasts{cont};
        
        if ~isfield(corr_results, contrast_name)
            continue;
        end
        
        % Check for tissue-class-specific fields
        for t = 1:numel(tissue_classes)
            tissue_name = tissue_classes{t};
            
            if isfield(corr_results.(contrast_name), tissue_name)
                tissue_slopes.(contrast_name).(tissue_name) = ...
                    corr_results.(contrast_name).(tissue_name);
            else
                % If not found, create placeholder
                tissue_slopes.(contrast_name).(tissue_name) = struct('slope', NaN);
            end
        end
    end
    
    % If no tissue-specific results found, try to use whole-brain results
    % as a fallback (though this is not ideal)
    if isempty(fieldnames(tissue_slopes))
        for cont = 1:numel(contrasts)
            contrast_name = contrasts{cont};
            
            if isfield(corr_results, contrast_name) && ...
               isfield(corr_results.(contrast_name), 'all') && ...
               isfield(corr_results.(contrast_name).all, 'slope')
                
                % Use whole-brain slope for all tissues (not ideal but better than nothing)
                for t = 1:numel(tissue_classes)
                    tissue_name = tissue_classes{t};
                    tissue_slopes.(contrast_name).(tissue_name) = ...
                        corr_results.(contrast_name).all;
                end
            end
        end
    end
end

