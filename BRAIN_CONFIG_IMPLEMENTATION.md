# Brain Configuration File Implementation

## Overview

Created a consolidated configuration file system to replace multiple individual `.mat` files with a single `brain_config.mat` file per brain.

## Structure Format

**Recommendation: Structure** (implemented)

A structure is the best choice because:
- Can hold nested data (transformation matrices are 4x4 arrays)
- More flexible than tables
- Easy to extend with additional fields
- Compatible with existing code patterns

## Structure Fields

```matlab
brain_config.brain_name              % String: 'Brain1', 'Brain3', etc.
brain_config.folder_names            % Cell array: All folder names from Nii_MPM and analysis
brain_config.folder_paths            % Cell array: Full paths to each folder
brain_config.in_nii_mpm              % Logical array: True if folder in Nii_MPM
brain_config.in_analysis             % Logical array: True if folder used in analysis
brain_config.fixative                % Cell array: Fixative names (TissueFixative)
brain_config.days_hh                 % Numeric array: Days from first timepoint
brain_config.transformation_matrices % Cell array: 4x4 transformation matrices
brain_config.has_transformations     % Logical: True if transformations exist
brain_config.num_folders             % Scalar: Number of folders
brain_config.inconsistencies         % Cell array: Any detected inconsistencies
```

## Files Created

1. **`Code/create_brain_config_file.m`**
   - Creates consolidated config file from individual .mat files
   - Detects inconsistencies
   - Handles missing files gracefully

2. **`Code/load_brain_config.m`**
   - Loads config file
   - Creates it automatically if missing

3. **`Code/load_brain_config_or_legacy.m`**
   - Backward compatibility wrapper
   - Uses config file if available, falls back to individual files
   - Ensures smooth transition

4. **`Code/check_all_brains_config.m`**
   - Checks all brains for inconsistencies
   - Reports folder count mismatches
   - Can create config files for all brains

## Usage

### Create Config File for One Brain
```matlab
create_brain_config_file('Brain1');
```

### Create Config Files for All Brains
```matlab
check_all_brains_config(pwd, true);  % true = create if missing
```

### Load Config
```matlab
brain_config = load_brain_config('Brain1');
```

### Check All Brains for Inconsistencies
```matlab
inconsistencies = check_all_brains_config(pwd);
```

## Updated Functions

The following functions now use the consolidated config (with backward compatibility):

1. **`run_longitudinal_preprocessing_pipeline.m`**
   - Uses `load_brain_config_or_legacy()` for days_hh
   - Falls back to individual files if config doesn't exist

2. **`build_preprocessing_step_options.m`**
   - Uses config for transformation matrices
   - Uses config for days_hh and fixative names
   - Maintains compatibility with existing code

3. **`apply_transform.m`**
   - Updated to handle transformation matrices from config or legacy files
   - Better error handling for size mismatches

## Inconsistency Detection

The system automatically detects and reports:
- Mismatch between days_hh count and Nii_MPM folder count
- Mismatch between fixative count and Nii_MPM folder count
- Mismatch between transformation matrices count and folders
  - Note: Transformation matrices can be n, n-1, or n+1 (acceptable)

## Days Calculation

The `days_hh` field contains days from first timepoint:
- Automatically calculated from folder names (if dates in yymmdd format)
- Or loaded from `timepoints_brain.mat` if exists
- Special handling: If day 2 == day 1, adds 0.5 (for same-day acquisitions)

## Benefits

1. **Single source of truth**: All brain metadata in one file
2. **Inconsistency detection**: Automatic checking of data consistency
3. **Backward compatible**: Works with existing individual .mat files
4. **Easy to extend**: Add new fields without breaking existing code
5. **Validation**: Detects problems before pipeline runs

## Migration Path

1. Run `check_all_brains_config(pwd, true)` to create config files
2. Review any reported inconsistencies
3. Fix inconsistencies in original .mat files if needed
4. Code automatically uses config files when available
5. Old .mat files can remain for backup

## Next Steps

1. **Test with Brain1** to verify config creation works
2. **Review inconsistencies** reported by check function
3. **Fix any data issues** found
4. **Update other functions** that still use individual .mat files (if needed)

The system is designed to be non-breaking - it will use config files when available but fall back to individual files if needed.

