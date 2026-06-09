# Brain Config Implementation

## Purpose
Each `BrainX` folder uses `brain_config.mat` as the metadata source for preprocessing and analysis.

## Main Fields
- `brain_name`
- `folder_names`
- `folder_paths`
- `fixative`
- `days_hh`
- `transformation_matrices`
- `has_transformations`

## Main Helpers
- `create_brain_config_file`
- `load_brain_config`
- `check_all_brains_config`
- `extend_brain_config_for_analysis`

## Expected Use
Create or validate config files before running preprocessing. The pipeline then loads the config and uses it for timepoints, fixatives, and transformations.