# Brain Config Analysis Integration

## Status
The analysis workflow can use `brain_config.mat` to keep table metadata consistent with preprocessing metadata.

## Integrated Pieces
- Config extension for analysis folders.
- Metadata extraction for time, fixative, and folder names.
- Table templates with standardized variables.
- Config/table cross-check support.

## Verification
Check one brain end-to-end: create config, run preprocessing, generate table, and compare table metadata with the config.