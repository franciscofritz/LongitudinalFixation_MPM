# Server Ready Summary

## Requirements
- MATLAB with SPM12 and hMRI toolbox.
- FreeSurfer `mri_synthseg` for masking.
- ANTs/FSL where the selected registration path requires them.
- Valid local Brain input folders.

## Quick Start
```matlab
addpath(genpath(fullfile(pwd, 'Code')))
params = struct();
params.steps_to_execute = [0 1 2 3];
run_longitudinal_preprocessing_pipeline(fullfile(pwd, 'Brain1'), params)
```

## Server Notes
- Override SynthSeg command in `synthseg_options` if using modules.
- Keep debug logging disabled unless diagnosing a failure.
- Do not commit generated outputs.