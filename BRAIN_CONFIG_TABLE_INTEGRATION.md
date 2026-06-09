# Brain Config - Analysis Table Integration

## Overview

Extended the brain configuration system to support analysis table creation and management. The config file now serves as the single source of truth for both preprocessing and analysis metadata.

## New Functions Created

### 1. `extend_brain_config_for_analysis.m`
- Links config file with analysis folder
- Identifies which folders are used in analysis (from existing tables)
- Stores analysis folder metadata

### 2. `create_table_template_from_config.m`
- Creates empty table templates with correct structure
- Ensures consistent variable names across all tables
- Includes metadata linking table to config

### 3. `get_analysis_metadata_from_config.m`
- Extracts Time, Fixative, FolderName for analysis
- Ensures all tables use same metadata from config
- Validates data completeness

### 4. `update_config_from_table.m`
- Updates config from existing analysis tables
- Bidirectional sync: config ↔ table
- Validates consistency between config and tables

## How It Works

### Config → Table (Forward)

When creating analysis tables:
1. Config provides: Time, Fixative, FolderName
2. Analysis calculates: Statistics (Mean, Median, etc.)
3. Table combines both using template from config
4. Ensures consistency: same metadata for all tables

### Table → Config (Backward)

When updating config:
1. Load existing table
2. Extract folder usage information
3. Validate/update Time and Fixative in config
4. Mark folders as used in analysis

## Extended Config Structure

The config now includes:
```matlab
brain_config.analysis_folder_path       % Path to analysis folder
brain_config.analysis_folders_used      % Which folders are in analysis
brain_config.analysis_subfolders        % Timepoint folders in analysis
brain_config.table_info                 % Metadata about tables
brain_config.table_info.table_files_found
brain_config.table_info.last_table_date
brain_config.ready_for_analysis         % Boolean flag
```

## Usage Examples

### Creating Tables with Config Metadata

```matlab
% Load config
brain_config = load_brain_config('Brain1');

% Extend with analysis info
brain_config = extend_brain_config_for_analysis('Brain1', '250515_Analysis');

% Get metadata for analysis
metadata = get_analysis_metadata_from_config(brain_config);

% Use in table creation
time_in_days = metadata.time_days;
fixative_info = metadata.fixative;
folder_info = metadata.folder_names;
```

### Creating Table Templates

```matlab
% Create template
template = create_table_template_from_config(brain_config, 'tissue');

% Template has correct structure and metadata
% Populate with analysis results, ensuring Time/Fixative/FolderName
% match the config
```

### Updating Config from Existing Tables

```matlab
% If you have an existing table, update config from it
table_file = 'Brain1/250515_Analysis/250515_TableSummaryMPMs_wTS.mat';
brain_config = update_config_from_table('Brain1', table_file);
```

## Integration Points

### Updated Functions

1. **`summarize_tissuewise_mpm_metrics_in_template_space.m`**
   - Now uses `get_analysis_metadata_from_config()` if brain_config is available
   - Falls back to legacy params structure for compatibility
   - Ensures Time, Fixative, FolderName come from config

2. **`build_preprocessing_step_options.m`** (step 5)
   - Extends config with analysis folder information
   - Passes brain_config to analysis functions
   - Sets up bidirectional link

## Benefits

1. **Single Source of Truth**: Config file contains all metadata
2. **Consistency**: All tables use same Time/Fixative/FolderName values
3. **Validation**: Config and tables can be cross-validated
4. **Recovery**: Can rebuild config from existing tables
5. **Traceability**: Links between preprocessing and analysis

## Table Variable Names (Standardized)

All tables use consistent variable names:
- **Common**: `MPM-Contrast`, `ROI`, `Time`, `FolderName`, `Fixative`, `Threshold`
- **Statistics**: `Mean_Region`, `Sd_mean_Region`, `SEM_mean_Region`, 
                 `Median_Region`, `Sd_median_Region`, `SEM_median_Region`
- **Tissue-specific**: `Perc_VolumeChange`
- **ROI-specific**: `AnalysisSpace`, `Number_voxels`

## Workflow

### Standard Workflow

1. **Create config** (before preprocessing)
   ```matlab
   create_brain_config_file('Brain1');
   ```

2. **Run preprocessing** (config used automatically)

3. **Extend config for analysis** (after preprocessing)
   ```matlab
   extend_brain_config_for_analysis('Brain1', '250515_Analysis');
   ```

4. **Create tables** (uses config metadata)
   - `summarize_tissuewise_mpm_metrics_in_template_space()` now uses config automatically

5. **Validate consistency**
   ```matlab
   % Check that config and table match
   update_config_from_table('Brain1', 'path/to/table.mat');
   ```

### Recovery Workflow

If config is missing but tables exist:
1. Create basic config from folder structure
2. Update from existing tables
3. Config now contains all metadata from tables

## Next Steps

1. Test with Brain1 to verify table creation uses config
2. Validate that existing tables match config structure
3. Use `update_config_from_table()` to sync existing tables with config
4. Ensure all analysis functions use config metadata

The system is now fully integrated: config file → preprocessing → analysis tables → config file (bidirectional).

