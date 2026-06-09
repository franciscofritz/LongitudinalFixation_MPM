# User Setup Guide

## After Cloning
1. Put local input data under `Brain1` to `Brain6` using the expected `Nii_MPM/timepoint` structure.
2. Add MATLAB code to the path:
   ```matlab
   addpath(genpath(fullfile(pwd, 'Code')))
   ```
3. Validate or create brain configs before running the pipeline.

## Useful Commands
```matlab
create_brain_config_file('Brain1')
check_all_brains_config(pwd, true)
run('MainCode_PreProcessing_Analysis_and_Figures.m')
```

## Git Note
Brain folders are committed only as empty input-data schematics. Keep real data local unless explicitly requested.