# Refactoring Implementation Summary

## Completed Tasks

### 1. ✅ SPM and hMRI Toolbox Detection
- **Created**: `Code/check_spm_hmri_installation.m`
  - Automatically detects SPM12 installation (MATLAB path, environment variable, or common locations)
  - Verifies hMRI toolbox is installed
  - Returns all necessary paths
  - Provides clear error messages if tools are missing

### 2. ✅ Path Configuration System
- **Created**: `Code/paths_config.m`
  - Central configuration for all paths
  - Uses `check_spm_hmri_installation()` for SPM/hMRI paths
  - Builds all project paths relative to script location (not `pwd`)
  - Provides: spm_path, hmri_config, hmri_b1_config, spm_tpm, project_root, code_folder, job_folder, atlas_folder, ants_script

### 3. ✅ Updated Main Functions
- **Updated**: `Code/build_preprocessing_step_options.m`
  - Now uses `paths_config()` instead of hardcoded paths
  - Passes paths structure to functions that need them

- **Updated**: `Code/create_MPM.m`
  - Uses `paths_config()` for hMRI config path
  - Integrates with job file path fixing

### 4. ✅ Job File Path Management
- **Created**: `Code/load_and_fix_job_paths.m`
  - Function that loads SPM job files and replaces hardcoded paths dynamically
  - Recursively searches through batch structure to replace paths
  - Works with any job file without modifying source files

- **Updated**: `Code/JobFolder/create_MPM_job.m` (example)
  - Now uses `paths` variable from calling function
  - Falls back to `paths_config()` if paths not provided

### 5. ✅ Data Version Control Solution
- **Created**: `Code/create_data_version_control.m`
  - Creates timestamped output folders to prevent data reuse issues
  - Addresses problem where SPM modifies headers, making files different from originals
  - Optionally cleans previous versions to ensure fresh processing
  - Prevents contamination from previous analysis runs

### 6. ✅ File Compression Management
- **Created**: `Code/manage_file_compression.m`
  - Intelligently manages compression/decompression cycles
  - Tracks file states to avoid redundant operations
  - Decompresses only when needed for SPM processing
  - Compresses only final outputs for storage
  - Uses file modification times to optimize operations

### 7. ✅ Moved Unused Functions
- **Created**: `Code/FunctionsToRemove/` folder
- **Moved**: 42 unused functions including:
  - Old/obsolete versions (Complete_DataAnalysis_perBrain, old FittingModels versions, etc.)
  - Backup .asv files
  - One-time utility scripts
  - Standalone analysis tools not part of main pipeline

## Remaining Tasks

### Job Files Still Need Path Updates
The following job files still contain hardcoded paths that should be updated:
- `Code/JobFolder/get_AmapBiasCorrected_and_BrainMasked_job.m` (TPM paths)
- `Code/JobFolder/get_segments_and_AbiasCorrected_job.m` (TPM paths)
- `Code/JobFolder/get_segmentation_for_ANTsTemplate_job.m` (TPM paths)
- `Code/JobFolder/batch_autoaligne_job.m` (canonical path)
- `Code/JobFolder/Thresholding_and_BiasCorrecting_job.m` (TPM paths)
- `Code/JobFolder/apply_transform_wMasking_job.m` (TPM paths)

**Solution**: The `load_and_fix_job_paths()` function handles this automatically, but you may want to update the job files directly for clarity. Each job file should:
1. Check if `paths` variable exists, if not call `paths_config()`
2. Replace hardcoded paths with references to `paths.spm_tpm`, `paths.spm_canonical`, etc.

### Integration Recommendations

1. **Update functions that use job files** to call `load_and_fix_job_paths()` before `spm_jobman('run', ...)`
   - Example pattern (already implemented in `create_MPM.m`):
   ```matlab
   paths = paths_config();
   job_batch = load_and_fix_job_paths(jobs{indx_job});
   spm_jobman('run', job_batch, inputs{:,indx_job});
   ```

2. **Use data version control** in preprocessing pipeline:
   ```matlab
   [output_folder, ~] = create_data_version_control(base_folder, step_name, true);
   ```

3. **Use compression management** around SPM operations:
   ```matlab
   % Before SPM processing
   files_to_process = manage_file_compression(input_files, output_folder, 'decompress');
   % ... run SPM ...
   % After SPM processing (if final output)
   manage_file_compression(files_to_process, output_folder, 'compress');
   ```

## Testing Checklist

Before running full pipeline:
- [ ] Run `check_spm_hmri_installation()` to verify SPM/hMRI detection works
- [ ] Run `paths_config()` to verify all paths are correct
- [ ] Test `load_and_fix_job_paths()` with one job file
- [ ] Verify moved functions are not needed (check for any broken references)
- [ ] Test with Brain1 folder to ensure consistency

## Notes

1. **SPM Path Detection**: The function searches in this order:
   - MATLAB path (`which('spm')`)
   - `SPM_PATH` environment variable
   - Common installation locations (OS-specific)

2. **Job Files**: Two approaches are available:
   - **Automatic**: Use `load_and_fix_job_paths()` to fix paths at runtime
   - **Manual**: Update job files directly to use `paths_config()` (recommended for long-term maintenance)

3. **Data Versioning**: The timestamp approach ensures each pipeline run creates fresh outputs, preventing issues with header modifications and data reuse.

4. **Compression**: The management function reduces I/O overhead by tracking file states and avoiding redundant compress/decompress operations.

