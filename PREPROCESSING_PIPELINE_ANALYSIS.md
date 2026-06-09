# Preprocessing Pipeline Analysis and Refactoring Report

## Executive Summary

This document provides a comprehensive analysis of the preprocessing pipeline (`run_longitudinal_preprocessing_pipeline.m`) and associated functions, identifying:
1. Hardcoded paths that need to be made configurable
2. Redundant or unnecessary processes
3. Unused functions in the Code/ folder
4. Consistency issues with Brain1 folder structure

---

## 1. HARDCODED PATHS ANALYSIS

### 1.1 Critical Hardcoded Paths (Must Fix)

#### SPM Paths
- **Location**: `Code/build_preprocessing_step_options.m` line 7
- **Path**: `/home/lagos/Documents/MATLAB/spm12/`
- **Impact**: Will fail on any system that doesn't have SPM installed at this exact path
- **Solution**: Use environment variable or detect SPM path dynamically

#### hMRI Toolbox Configuration Path
- **Location**: `Code/create_MPM.m` line 38
- **Path**: `/home/lagos/Documents/MATLAB/spm12/toolbox/hMRI-toolbox/config/local/hmri_local_exvivo_defaults.m`
- **Impact**: MPM creation will fail if hMRI toolbox is installed elsewhere
- **Solution**: Detect hMRI toolbox path relative to SPM or use configurable path

#### SPM TPM Paths in Job Files
- **Locations**: Multiple job files in `Code/JobFolder/`
  - `get_AmapBiasCorrected_and_BrainMasked_job.m` (lines 10, 14, 18, 22, 26, 30, 78, 82, 86, 90, 94, 98)
  - `batch_autoaligne_job.m` (line 7)
  - `get_segments_and_AbiasCorrected_job.m` (lines 28-48, 91-111)
  - `get_segmentation_for_ANTsTemplate_job.m` (lines 19-39)
  - `Thresholding_and_BiasCorrecting_job.m` (lines 55-79)
- **Path Pattern**: `/home/lagos/Documents/MATLAB/spm12/tpm/TPM.nii`
- **Impact**: Segmentation steps will fail
- **Solution**: Use SPM path detection to construct TPM paths dynamically

#### ANTS Script Path
- **Location**: `Code/prepare_or_apply_ants_template_registration.m` line 84, `Code/run_ants_nonLinearRegistration.m` line 52
- **Path**: `fullfile(pwd,'Code/antsRegistrationSyN.sh')`
- **Impact**: Should work if run from project root, but could fail if run from different directory
- **Solution**: Use absolute path relative to script location

### 1.2 Relative Paths Using pwd (Should Improve)

#### Code and Job Folder Paths
- **Location**: Multiple files use `fullfile(pwd,'Code','JobFolder')`
- **Files**: `run_longitudinal_preprocessing_pipeline.m`, `build_preprocessing_step_options.m`
- **Impact**: Depends on current working directory when script is run
- **Solution**: Use `mfilename('fullpath')` to get script location and build paths relative to that

#### Example Hardcoded References:
```matlab
% In build_preprocessing_step_options.m:
path_code_jobfile = fullfile(pwd,'Code','JobFolder');

% In create_template_and_correlate_across_brains.m:
possible_paths = {fullfile(pwd, 'Code', ants_script), ...
                 fullfile(pwd, ants_script), ...};

% In prepare_or_apply_ants_template_registration.m:
ants_function = fullfile(pwd,'Code/antsRegistrationSyN.sh');
```

### 1.3 Brain-Specific Hardcoded Values

#### Date-Based Folder Names
- **Location**: `MainCode_PreProcessing_Analysis_and_Figures.m` line 7, 18
- **Values**: `'250515_Analysis'`, `'250515'`
- **Impact**: Pipeline expects folders with specific date prefixes
- **Solution**: Make analysis_date configurable and consistent across pipeline

#### Timepoint Names in check_timepoints_to_realign.m
- **Location**: `Code/check_timepoints_to_realign.m`
- **Values**: Hardcoded dates for each brain (e.g., '180526' for Brain1, '190703' for Brain3)
- **Impact**: Must update function when adding new brains or timepoints
- **Solution**: Move timepoint-to-transform mapping to configuration file

---

## 2. REDUNDANT AND UNNECESSARY PROCESSES

### 2.1 Commented-Out Code Sections

#### Video Generation Code
- **Location**: Multiple locations in `run_longitudinal_preprocessing_pipeline.m`
- **Lines**: 114-115, 146-147, 238-245, 290-291
- **Status**: All video generation code is commented out
- **Recommendation**: Remove if not needed, or implement as optional feature

#### Alternative Data Analysis Path
- **Location**: `run_longitudinal_preprocessing_pipeline.m` lines 276-280
- **Status**: Fast_DataAnalysis_perBrain call is commented out
- **Recommendation**: Remove if `summarize_tissuewise_mpm_metrics_in_template_space` is the only path used

### 2.2 Redundant Folder Operations

#### Multiple Copy/Unzip Operations
- **Location**: `run_longitudinal_preprocessing_pipeline.m` step 1.5 (lines 129-135)
- **Issue**: Copies MPMs from Results.zip, unzips, copies files, then removes Results folder
- **Recommendation**: Streamline to avoid intermediate copies if possible

#### Repeated Directory Creation and Deletion
- **Location**: Multiple functions (e.g., `threshold_mask_and_bias_correct_mpm_maps.m` lines 26-31)
- **Pattern**: 
  ```matlab
  if ~exist(folder, 'dir')
      mkdir(folder);
  else
      rmdir(folder, 's');
      mkdir(folder);
  end
  ```
- **Issue**: Deletes entire folder just to recreate it
- **Recommendation**: Clear contents selectively if needed, or use file-specific cleanup

### 2.3 Unnecessary Version Checks

#### MATLAB Version Compatibility
- **Location**: `run_longitudinal_preprocessing_pipeline.m` lines 17-23
- **Issue**: Special handling for MATLAB 2020b vs other versions for `fileparts` function
- **Recommendation**: Test if current MATLAB version needs this, may be obsolete

### 2.4 Redundant Data Compression

#### Gzip Operations
- **Location**: Multiple functions compress/uncompress files repeatedly
- **Examples**: 
  - `threshold_mask_and_bias_correct_mpm_maps.m`: Gunzip for processing, then gzip results
  - `apply_transform.m`: Similar pattern
- **Issue**: Inefficient I/O if files are processed multiple times
- **Recommendation**: Keep uncompressed during processing pipeline, compress only for final storage

### 2.5 Unused Parameters

#### Force Identity Transform
- **Location**: `Code/apply_transform.m` lines 49-51
- **Issue**: `params.force_identity` flag exists but may never be used
- **Recommendation**: Verify usage, remove if unused

#### Copy Data Flags
- **Location**: Multiple locations with `params.copydata` flags
- **Issue**: Conditional copying that may not be necessary in current workflow
- **Recommendation**: Review if conditional copying is still needed

---

## 3. UNUSED FUNCTIONS IN Code/ FOLDER

Based on analysis of function calls and references, the following functions appear to be **UNUSED** and can potentially be removed:

### 3.1 Completely Unused Functions

1. **`Code/Complete_DataAnalysis_perBrain.m`**
   - Status: Old version replaced by `Fast_DataAnalysis_perBrain.m` and `summarize_tissuewise_mpm_metrics_in_template_space.m`
   - Calls: Not referenced in main pipeline or analysis code

2. **`Code/Thresholding_and_BiasCorrecting.m`** (non-Reduced version)
   - Status: Replaced by `Thresholding_and_BiasCorrecting_Reduced.m`
   - Calls: Not referenced

3. **`Code/FittingModels_LongRelaxometry.m`** (base version)
   - Status: Replaced by `fit_longitudinal_relaxometry_models_loocv.m`
   - Calls: Not used in `run_tissue_stage_analysis_and_figures.m`

4. **`Code/FittingModels_LongRelaxometry_LOOCV.m`**
   - Status: Replaced by cleaned version
   - Calls: Not used

5. **`Code/FittingModels_LongRelaxometry_LOOCVafterModelSelection.m`**
   - Status: Functionality integrated into cleaned version
   - Calls: Not referenced

6. **`Code/get_figure_BIC_comparison.m`**
   - Status: Replaced by `get_figure_AICc_BIC_comparison_onlyFittedModel.m`
   - Calls: Not used

7. **`Code/get_figure_BIC_comparison_wLOOCV.m`**
   - Status: Not used in current analysis
   - Calls: Not referenced

8. **`Code/get_figure_BIC_comparison_onlyFittedModel.m`**
   - Status: Replaced by AICc version
   - Calls: Not used

9. **`Code/get_figure_temporal_fixation.m`**
   - Status: Replaced by `get_figure_temporal_fixation_onlyprefmodel.m`
   - Calls: Not used

10. **`Code/get_figure_tissue_stage_comparison_4points_curve_PBS.m`**
    - Status: Replaced by 5points version
    - Calls: Not used

11. **`Code/get_figure_tissue_stage_comparison_4points_PBS.m`**
    - Status: Replaced by 5points version
    - Calls: Not used

12. **`Code/get_figure_tissue_stage_comparison_5points_curve_without_Na_PBS.m`**
    - Status: May be experimental/alternative version
    - Calls: Not used in main analysis

13. **`Code/get_figure_tissue_stage_comparison_5points_PBS.m`**
    - Status: Replaced by curve version
    - Calls: Not used

14. **`Code/get_figure_WM_pipeline_full.m`**
    - Status: Replaced by full_3maps version
    - Calls: Not referenced

15. **`Code/get_nRMSE_fit_per_brain.m`**
    - Status: Replaced by `get_nRMSE_nMAE_Rsquare_fit_per_brain.m` or `get_tau_nRMSE_LOOCV_per_brain_afterModelSelection.m`
    - Calls: Not used

16. **`Code/apply_transform_to_MPM.m`**
    - Status: Not referenced anywhere
    - Calls: Not used

17. **`Code/apply_manual_alignment_for_ANTs_nonReg.m`**
    - Status: Not called in pipeline
    - Calls: Not used

18. **`Code/apply_manual_alignment_for_segment_and_AbCorrected.m`**
    - Status: Not called in pipeline
    - Calls: Not used

19. **`Code/estimate_and_apply_coregistration.m`**
    - Status: Not referenced
    - Calls: Not used

20. **`Code/run_ants_nonLinearRegistration.m`**
    - Status: Not used in main pipeline
    - Calls: Not referenced

21. **`Code/get_TPM_after_antsNonLinRegTemplate.m`**
    - Status: Not used
    - Calls: Not referenced

22. **`Code/get_inverseWarped_tpms.m`**
    - Status: Commented out in Fast_DataAnalysis_perBrain
    - Calls: Not actively used

23. **`Code/get_common_tissueClasses.m`**
    - Status: Not referenced
    - Calls: Not used

24. **`Code/get_volume_change.m`**
    - Status: Not referenced in current pipeline
    - Calls: Not used

25. **`Code/correlation_shrinkage_MPM.m`**
    - Status: Standalone analysis, not part of main pipeline
    - Calls: Not used by main code

26. **`Code/get_timescales_and_gradient_figure1.m`**
    - Status: Not called in main analysis
    - Calls: Not referenced

27. **`Code/get_jacobians_optAnts.m`**
    - Status: Not used in main pipeline
    - Calls: Not referenced

28. **`Code/get_figure_ranking_wLOOCV.m`**
    - Status: Commented out in run_tissue_stage_analysis_and_figures.m
    - Calls: Not actively used

29. **`Code/get_figure_nRMSE_tau_LOOCV.m`**
    - Status: Not used
    - Calls: Not referenced

30. **`Code/RenameNiiFiles_Brain6_200303_to_200304_ve.m`**
    - Status: Brain6-specific one-time rename operation
    - Calls: Not needed for current analysis

31. **`Code/RenameNiiFiles.m`**
    - Status: May be one-time utility
    - Calls: Not referenced

32. **`Code/CorrectXIndicesFixative.m`**
    - Status: Not referenced
    - Calls: Not used

33. **`Code/StandardDeviationParams_lsqnonlin.m`**
    - Status: Not referenced
    - Calls: Not used

34. **`Code/reload_volume.m`**
    - Status: Simple utility, may be used elsewhere but not in main pipeline
    - Calls: Not verified

35. **`Code/saveNii_from_analysis.m`**
    - Status: Not referenced in main code
    - Calls: Not used

36. **`Code/visualize_temporal_MPMs.m`**
    - Status: Standalone visualization tool
    - Calls: Not part of main pipeline

37. **`.asv` files** (backup files):
    - `Code/run_longitudinal_preprocessing_pipeline.asv`
    - `Code/get_segmentation_for_ANTsTemplate.asv`
    - `Code/get_spatial_figure_tissue_comparison.asv`
    - `Code/get_microstructure_from_pipeline.asv`
    - `Code/Thresholding_and_BiasCorrecting.asv`
    - `Code/apply_transform.asv`
    - **Recommendation**: Remove all .asv backup files

### 3.2 Functions Used Only in Standalone Scripts (Not Main Pipeline)

These functions are used but not in the main preprocessing/analysis pipeline:
- `Code/compare_spatial_temporal_models.m` - Used in separate comparison scripts
- `Code/voxelwise_corr_PFA_first_vs_day90.m` - Standalone correlation analysis
- `Code/voxelwise_corr_lastPFA_vs_PBS.m` - Standalone correlation analysis
- `Code/voxelwise_corr_insitu_vs_firstPFA.m` - Standalone correlation analysis
- `Code/create_template_and_correlate_across_brains.m` - Standalone analysis
- `Code/apply_y_deformations_and_correlate_invivo.m` - Standalone analysis
- `Code/compare_spatial_slopes_with_temporal_ratios.m` - Standalone analysis
- `Code/extract_tissue_class_slopes_from_correlations.m` - Standalone analysis
- `Code/run_spatial_temporal_comparison.m` - Standalone analysis

**Recommendation**: Keep these if they're part of separate analyses, but document their purpose.

---

## 4. CONSISTENCY CHECK WITH BRAIN1

### 4.1 Folder Structure Expectations

The preprocessing pipeline expects the following structure for Brain1:

```
Brain1/
├── Nii_MPM/              # Original NIfTI files for MPM calculation
│   ├── [timepoint1]/     # e.g., 180423
│   ├── [timepoint2]/     # e.g., 180526
│   └── ...
├── 250515_Analysis/      # Analysis results (created by pipeline)
├── tmp_preprocessing_folder/  # Temporary processing folder
├── timepoints_brain.mat  # Time point information
├── TissueFixativeNames.mat  # Fixative information
└── manual_transformation.mat  # Manual alignment matrices
```

### 4.2 Consistency Issues Found

#### 4.2.1 Missing Path Validation
- **Issue**: No validation that required folders exist before processing
- **Location**: `run_longitudinal_preprocessing_pipeline.m`
- **Impact**: Errors occur deep in pipeline rather than at start
- **Recommendation**: Add folder existence checks at pipeline start

#### 4.2.2 Hardcoded Date Prefixes
- **Issue**: Pipeline uses `'250515'` as analysis_date prefix for folders
- **Location**: Multiple locations
- **Impact**: If run on different date, creates inconsistent folder names
- **Recommendation**: Make date prefix consistent and configurable

#### 4.2.3 Step Dependencies Not Explicit
- **Issue**: Pipeline checks for previous step outputs but doesn't validate they're complete
- **Location**: Multiple steps check `if exist(folder, 'dir')`
- **Impact**: May proceed with incomplete data from previous steps
- **Recommendation**: Add validation checks for expected output files

#### 4.2.4 Inconsistent File Naming
- **Issue**: Files use various prefixes (th_, tr_, cleaned_, masked_, optAntsLR_, etc.)
- **Impact**: Hard to trace data flow and debug issues
- **Recommendation**: Document naming conventions or create constants

### 4.3 Brain1-Specific Hardcoded Values

#### In check_timepoints_to_realign.m:
```matlab
case 'Brain1'
    index_corrected = find(strcmp(folder_name, '180526'));
```
- **Issue**: Brain1 timepoint '180526' is hardcoded
- **Impact**: Must modify code for different timepoint naming
- **Recommendation**: Move to configuration file

---

## 5. EFFICIENCY IMPROVEMENTS

### 5.1 File I/O Optimization

1. **Reduce Compression/Decompression Cycles**
   - Current: Files compressed after each step, then decompressed for next
   - Improvement: Keep uncompressed during pipeline, compress only at end
   - Expected Speedup: 20-30% reduction in I/O time

2. **Parallel Processing Opportunities**
   - Current: Some steps use `parfor` but not consistently
   - Improvement: Identify more parallelizable operations
   - Location: MPM creation, thresholding, transformations

### 5.2 Memory Management

1. **Large Array Operations**
   - Issue: Loading entire 4D arrays into memory
   - Location: `summarize_tissuewise_mpm_metrics_in_template_space.m`, `get_BubbleMasks.m`
   - Improvement: Process in chunks or use memory mapping for large files

2. **Clear Variables**
   - Issue: Variables kept in memory longer than needed
   - Improvement: Explicit `clearvars` after large operations

### 5.3 Redundant Calculations

1. **Repeated File Searches**
   - Issue: `dir()` called multiple times for same folder
   - Improvement: Cache file lists when used multiple times

2. **Repeated Path Construction**
   - Issue: `fullfile()` called repeatedly with same arguments
   - Improvement: Build paths once and reuse

---

## 6. RECOMMENDATIONS SUMMARY

### High Priority (Must Fix)

1. **Remove all hardcoded SPM paths** - Use dynamic detection
2. **Remove hardcoded hMRI toolbox path** - Make configurable
3. **Fix all job file paths** - Use relative paths from script location
4. **Remove all .asv backup files**
5. **Remove unused functions** (list in section 3.1)

### Medium Priority (Should Fix)

1. **Implement path configuration system** - Central config file or environment variables
2. **Add folder validation** - Check required inputs exist before processing
3. **Optimize file compression** - Reduce compress/decompress cycles
4. **Document file naming conventions** - Create constants for prefixes
5. **Move brain-specific configs to files** - Remove hardcoded timepoint names

### Low Priority (Nice to Have)

1. **Remove commented-out code** - Clean up or implement properly
2. **Add progress indicators** - For long-running operations
3. **Improve error messages** - More descriptive failures
4. **Add unit tests** - For critical pipeline steps
5. **Optimize parallel processing** - More consistent use of parfor

---

## 7. PROPOSED PATH MANAGEMENT SOLUTION

### Option 1: Configuration File (Recommended)

Create `config/paths_config.m`:
```matlab
function paths = paths_config()
    % Get script location
    script_path = fileparts(mfilename('fullpath'));
    project_root = fileparts(script_path);
    
    % Detect SPM
    paths.spm_path = detect_spm_path();
    
    % Project paths (relative to project root)
    paths.code_folder = fullfile(project_root, 'Code');
    paths.job_folder = fullfile(paths.code_folder, 'JobFolder');
    paths.atlas_folder = fullfile(paths.code_folder, 'Atlases');
    paths.ants_script = fullfile(paths.code_folder, 'antsRegistrationSyN.sh');
    
    % SPM-related paths
    paths.spm_tpm = fullfile(paths.spm_path, 'tpm', 'TPM.nii');
    paths.spm_canonical = fullfile(paths.spm_path, 'canonical');
    
    % hMRI paths (relative to SPM)
    paths.hmri_config = fullfile(paths.spm_path, 'toolbox', 'hMRI-toolbox', ...
        'config', 'local', 'hmri_local_exvivo_defaults.m');
    paths.hmri_b1_config = fullfile(paths.spm_path, 'toolbox', 'hMRI-toolbox', ...
        'config', 'local', 'hmri_b1_local_exvivo_defaults.m');
end

function spm_path = detect_spm_path()
    % Try common locations or environment variable
    if ispc
        common_paths = {
            'C:\Program Files\MATLAB\spm12',
            'C:\spm12',
            getenv('SPM_PATH')
        };
    else
        common_paths = {
            '/usr/local/spm12',
            '/opt/spm12',
            getenv('SPM_PATH'),
            fullfile(getenv('HOME'), 'Documents', 'MATLAB', 'spm12')
        };
    end
    
    for i = 1:length(common_paths)
        if ~isempty(common_paths{i}) && exist(common_paths{i}, 'dir')
            if exist(fullfile(common_paths{i}, 'spm.m'), 'file')
                spm_path = common_paths{i};
                return;
            end
        end
    end
    
    error('SPM12 not found. Please set SPM_PATH environment variable or install SPM12.');
end
```

### Option 2: Environment Variables

Use environment variables for system-specific paths:
- `SPM_PATH` - Path to SPM12 installation
- `PROJECT_ROOT` - Optional override for project root

### Option 3: Symlinks (For Cross-Platform Compatibility)

Create symlinks for:
- SPM installation → standard location
- hMRI toolbox → standard location relative to SPM

**Note**: Symlinks work on Linux/Mac but require admin privileges on Windows.

---

## 8. NEXT STEPS

1. **Review and approve this analysis**
2. **Implement path configuration system** (choose Option 1, 2, or 3)
3. **Remove unused functions** (verify they're truly unused first)
4. **Update all hardcoded paths** to use configuration
5. **Test with Brain1** to ensure consistency
6. **Update documentation** with new path management approach

---

## 9. TESTING CHECKLIST

After refactoring, test:
- [ ] Pipeline runs on different machines (different SPM locations)
- [ ] Brain1 preprocessing completes successfully
- [ ] All expected output folders created
- [ ] All expected output files generated
- [ ] No hardcoded path errors
- [ ] Analysis functions work with preprocessed data
- [ ] Results match previous runs (if applicable)

---

**Report Generated**: Analysis of preprocessing pipeline and codebase
**Analysis Date**: Current
**Status**: Ready for review and implementation

