# Brain Config Summary

`brain_config.mat` consolidates per-brain metadata that used to be spread across several `.mat` files.

## Why It Exists
- One source of truth for timepoints, fixatives, and transformations.
- Easier consistency checks across Brain folders.
- Cleaner preprocessing and table generation code.

## Typical Commands
```matlab
create_brain_config_file('Brain1')
check_all_brains_config(pwd, true)
brain_config = load_brain_config('Brain1')
```

## Important
Keep raw and generated image data out of git. Commit only schematic folders and source/config code unless explicitly needed.