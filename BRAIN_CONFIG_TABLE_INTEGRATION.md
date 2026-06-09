# Brain Config Table Integration

## Purpose
Analysis tables should use timepoint, fixative, and folder metadata from `brain_config.mat`.

## Helper Functions
- `extend_brain_config_for_analysis`
- `create_table_template_from_config`
- `get_analysis_metadata_from_config`
- `update_config_from_table`

## Table Convention
Key variables include `MPM-Contrast`, `ROI`, `Time`, `FolderName`, `Fixative`, `Mean_Region`, `Median_Region`, and `rV_SPM`.

## Current Rule
Use config metadata for table context; use analysis functions for measured statistics.