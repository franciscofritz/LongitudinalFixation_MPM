# Brain Config - Updated Requirements

## Changes Made

### 1. Analysis Folder Changed
- **OLD**: `250515_Analysis`
- **NEW**: `250515_TissueReg` 
- Tables are now saved in the TissueReg folder, not a separate Analysis folder

### 2. Absolute Paths in Config
- Config file now stores **absolute paths** instead of relative paths
- Enables reproducibility when sharing config files
- Paths stored in:
  - `brain_config.folder_paths` - Absolute paths to all folders
  - `brain_config.brain_path_absolute` - Absolute path to brain folder
  - `brain_config.nii_mpm_path_absolute` - Absolute path to Nii_MPM
  - `brain_config.analysis_folder_path` - Absolute path to TissueReg folder

### 3. Config File is REQUIRED
- **No fallback/legacy mode** - config file MUST exist
- `load_brain_config()` throws error if file doesn't exist
- `load_brain_config_or_legacy()` still exists but should not be used for new work
- Pipeline requires config file to run

## First Function to Run

**To create the brain config file for one brain:**
```matlab
create_brain_config_file('Brain1');
```

**To create config files for all brains:**
```matlab
check_all_brains_config(pwd, true);
```

## What `create_brain_config_file` Does

1. **Reads from Brain1 folder structure**:
   - Lists all folders in `Brain1/Nii_MPM/`
   - Finds folders in `Brain1/*_TissueReg/` (analysis folder)
   
2. **Loads existing .mat files**:
   - `Brain1/timepoints_brain.mat` → days_hh
   - `Brain1/TissueFixativeNames.mat` → fixative names
   - `Brain1/manual_transformation.mat` → transformation matrices

3. **Stores ABSOLUTE paths**:
   - All paths converted to absolute for reproducibility
   - Works when config file is shared/moved

4. **Marks folders**:
   - `in_nii_mpm`: Boolean array - folder exists in Nii_MPM?
   - `in_analysis`: Boolean array - folder used in analysis (from TissueReg)?

5. **Creates `Brain1/brain_config.mat`** with all this information

6. **Reports inconsistencies** (e.g., mismatch in array sizes)

## Structure Saved

The config file contains:
```matlab
brain_config.brain_name              % 'Brain1'
brain_config.folder_names            % All folder names
brain_config.folder_paths            % ABSOLUTE paths to folders
brain_config.in_nii_mpm              % Boolean: in Nii_MPM?
brain_config.in_analysis             % Boolean: in TissueReg analysis?
brain_config.fixative                % Fixative names
brain_config.days_hh                 % Days from first timepoint
brain_config.transformation_matrices % 4x4 transformation matrices
brain_config.has_transformations     % Boolean
brain_config.brain_path_absolute     % ABSOLUTE path to brain folder
brain_config.nii_mpm_path_absolute   % ABSOLUTE path to Nii_MPM
```

## Important Notes

1. **Config file is mandatory** - must be created before running pipeline
2. **Absolute paths** - ensures reproducibility when sharing
3. **TissueReg folder** - analysis tables are saved here
4. **No symlinks needed** - absolute paths make config portable (paths point to actual locations)

## Updated Files

- `create_brain_config_file.m` - Uses absolute paths, looks for *_TissueReg
- `load_brain_config.m` - REQUIRES file to exist (no auto-creation)
- `extend_brain_config_for_analysis.m` - Looks for *_TissueReg folder
- `MainCode_PreProcessing_Analysis_and_Figures.m` - Updated to use TissueReg
- `build_preprocessing_step_options.m` - Looks for tables in TissueReg folder
- `run_longitudinal_preprocessing_pipeline.m` - Saves tables in TissueReg

## Next Steps

1. **Create config files**:
   ```matlab
   create_brain_config_file('Brain1');
   ```

2. **Check for inconsistencies**:
   - Review output messages
   - Fix any data issues if reported

3. **Run pipeline**:
   - Config file will be loaded automatically
   - Pipeline REQUIRES config file to exist

