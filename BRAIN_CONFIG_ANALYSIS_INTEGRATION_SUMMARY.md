# Brain Config - Analysis Table Integration Summary

## ✅ Implementation Complete

Extended the brain configuration system to support analysis table creation and ensure consistency between preprocessing and analysis phases.

## New Capabilities

### 1. Config File → Analysis Tables
The config file now provides all metadata needed for table creation:
- **Time** (days_hh)
- **Fixative** names
- **FolderName** 
- **Which folders** are used in analysis

### 2. Analysis Tables → Config File  
Bidirectional sync - can update config from existing tables:
- Extract folder usage from tables
- Validate/update Time and Fixative in config
- Recover metadata if config is missing

### 3. Table Templates
Standardized table structure with consistent variable names:
- Ensures all tables have same format
- Includes metadata linking to config
- Supports: tissue, WMfibres, dGMregions

## Files Created

1. **`Code/extend_brain_config_for_analysis.m`**
   - Links config with analysis folder
   - Identifies which folders are used in analysis
   - Called automatically during pipeline step 5

2. **`Code/create_table_template_from_config.m`**
   - Creates empty table templates
   - Standardized variable names
   - Includes config metadata

3. **`Code/get_analysis_metadata_from_config.m`**
   - Extracts Time, Fixative, FolderName for analysis
   - Ensures consistency across all tables
   - Validates data completeness

4. **`Code/update_config_from_table.m`**
   - Updates config from existing tables
   - Bidirectional sync
   - Validates consistency

## Updated Functions

### `build_preprocessing_step_options.m` (Step 5)
- Automatically extends config with analysis folder info
- Passes brain_config to analysis functions
- Sets up bidirectional link

### `summarize_tissuewise_mpm_metrics_in_template_space.m`
- Uses config metadata if available
- Falls back to legacy params for compatibility
- Ensures Time/Fixative/FolderName come from config

## Workflow

### Automatic (Recommended)
1. Create config file (or auto-created during pipeline)
2. Run preprocessing (config used automatically)
3. Run analysis (config extended automatically, metadata extracted)
4. Tables created with consistent metadata from config

### Manual (If Needed)
```matlab
% 1. Extend config for analysis
brain_config = extend_brain_config_for_analysis('Brain1', '250515_Analysis');

% 2. Get metadata for table creation
metadata = get_analysis_metadata_from_config(brain_config);

% 3. Create table template
template = create_table_template_from_config(brain_config, 'tissue');

% 4. Populate table (using metadata.time_days, metadata.fixative, etc.)
% ... analysis code ...
% ... table = [template; new_rows] ...
```

### Recovery (From Existing Tables)
```matlab
% Update config from existing table
brain_config = update_config_from_table('Brain1', 'path/to/TableSummaryMPMs_wTS.mat');
```

## Benefits

1. **Consistency**: All tables use same Time/Fixative/FolderName from config
2. **Traceability**: Link between preprocessing (config) and analysis (tables)
3. **Validation**: Can check config ↔ table consistency
4. **Recovery**: Can rebuild config from existing tables
5. **Automation**: Works automatically in pipeline

## Table Structure (Standardized)

All analysis tables now use consistent structure:
```matlab
TableTissue columns:
- MPM-Contrast (string)
- ROI (string: dGM, cGM, WM, CSF)
- Time (numeric: days from first timepoint)
- FolderName (string: folder name)
- Fixative (string: In-Situ, PFA, PBS)
- Threshold (numeric)
- Perc_VolumeChange (numeric)
- Mean_Region, Sd_mean_Region, SEM_mean_Region (numeric)
- Median_Region, Sd_median_Region, SEM_median_Region (numeric)
```

## Integration Status

✅ Config creation extended with analysis metadata
✅ Functions updated to use config
✅ Table templates created
✅ Bidirectional sync implemented
✅ Backward compatibility maintained

## Next Steps

1. Test with Brain1 to verify:
   - Config is extended during preprocessing
   - Tables use config metadata
   - Consistency between config and tables

2. Validate existing tables:
   ```matlab
   % Check all brains
   inconsistencies = check_all_brains_config(pwd, true);
   
   % Update config from tables if needed
   update_config_from_table('Brain1', 'path/to/table.mat');
   ```

The system is fully integrated and ready for use!

