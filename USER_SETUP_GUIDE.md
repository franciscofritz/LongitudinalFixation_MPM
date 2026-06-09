# User Setup Guide - Brain Config Files

## For New Users (After Cloning Repository)

When you clone/download this repository, the `brain_config.mat` files are already included. However, you need to ensure the paths are correctly resolved for your system.

### Quick Start

**One-time setup after cloning:**

```matlab
% Navigate to the repository root
cd('path/to/LongitudinalFixation_Paper/LongitudinalFixation_MPM');

% Validate all brain config files
validate_brain_config_paths('all');
```

This will:
1. Check that all `brain_config.mat` files can be loaded
2. Verify that paths resolve correctly based on where your brain folders are located
3. Report any issues

### Detailed Usage

#### Validate One Brain Folder

```matlab
validate_brain_config_paths('Brain1');
```

#### Validate and Auto-Fix Issues

```matlab
% Validate and update paths if needed
validate_brain_config_paths('Brain1', struct('update_if_needed', true));
```

#### Validate All Brains

```matlab
% Validate all brain folders in current directory
validate_brain_config_paths('all');
```

### What This Function Checks

1. **Config file exists** - Ensures `brain_config.mat` is present in brain folder
2. **Nii_MPM folder exists** - Verifies the base data folder exists
3. **Folder paths are valid** - Checks that referenced folders can be resolved
4. **Transformation files** - Checks if transformation files exist (optional)

### Important Notes

- **`*_TissueReg` folders don't need to exist** - These are created during preprocessing
- **Original `.mat` files not needed** - The config file contains all necessary metadata
- **Works with relative paths** - Paths are automatically resolved based on where your brain folders are located

### Example Workflow

```matlab
% 1. Clone repository
% git clone https://github.com/yourrepo/LongitudinalFixation_MPM.git

% 2. Navigate to repository
cd('LongitudinalFixation_MPM');

% 3. Validate all configs (one-time setup)
validate_brain_config_paths('all');

% 4. If issues found, fix them
validate_brain_config_paths('Brain1', struct('update_if_needed', true));

% 5. Run pipeline (configs will be loaded automatically)
run('MainCode_PreProcessing_Analysis_and_Figures.m');
```

### Troubleshooting

**Issue: "Nii_MPM folder not found"**
- Make sure your brain folders contain the `Nii_MPM` subfolder with your data
- The structure should be: `Brain1/Nii_MPM/timepoint_folders/`

**Issue: "Config file not found"**
- Ensure `brain_config.mat` exists in each brain folder
- If missing, contact the repository maintainer (config files should be included in the repo)

**Issue: "Paths don't resolve correctly"**
- Run with `update_if_needed: true` to auto-fix paths
- Or manually ensure your brain folders are in the expected location

### Function Details

**`validate_brain_config_paths`** is the main function users need to run. It:
- Does NOT require preprocessing folders (`*_TissueReg`) to exist
- Does NOT require original `.mat` files (`timepoints_brain.mat`, etc.)
- Works with config files that have relative paths (portable)
- Automatically resolves paths based on where config file is located

### After Validation

Once validation passes, you can:
1. Run the preprocessing pipeline
2. Config files will be loaded automatically by `load_brain_config()`
3. All paths will resolve correctly regardless of where you cloned the repo

