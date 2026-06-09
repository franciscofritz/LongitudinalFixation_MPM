# Server-Ready Code Summary

The preprocessing pipeline code is now ready for server execution. All steps (0, 1, and 1.5) have been verified for independent execution.

## Quick Start for Server

### Option 1: Use Example Script (Recommended)
Edit `Code/run_pipeline_steps_example.m` with your server-specific settings:

```matlab
brain_folder_name = 'Brain1';  % Change to your brain folder
steps_to_run = [0, 1, 1.5];    % Or any combination
synthseg_cmd = 'netapp freesurfer --version=7.4.1 mri_synthseg';  % Your synthseg command
```

Then run:
```matlab
run_pipeline_steps_example
```

### Option 2: Direct Pipeline Call
```matlab
addpath(genpath(fullfile(pwd,'Code')));

brain_path = fullfile(pwd, 'Brain1');
params_from_main_code = struct();
params_from_main_code.steps_to_execute = [0, 1, 1.5];  % Any step(s)
params_from_main_code.analysis_date = '250515';  % Or '' for current date
params_from_main_code.analyse_only = {};  % Or specific timepoints

run_longitudinal_preprocessing_pipeline(brain_path, params_from_main_code);
```

## Step Independence ✅ VERIFIED

All steps can be run independently:

- **Step 0 only**: `params_from_main_code.steps_to_execute = [0];`
- **Step 1 only**: `params_from_main_code.steps_to_execute = [1];` (requires step 0 output OR existing denoised data)
- **Step 1.5 only**: `params_from_main_code.steps_to_execute = [1.5];` (requires step 1 output OR existing MPM data)
- **Any combination**: `params_from_main_code.steps_to_execute = [0, 1, 1.5];`

See `STEP_INDEPENDENCE_VERIFICATION.md` for detailed test cases.

## Key Features

### 1. Synthseg Integration (Step 1.5)
- ✅ Automatically detects ex vivo vs in situ from `brain_config.mat`
- ✅ Applies gap filling for ex vivo data (cerebellum/brainstem)
- ✅ Configurable synthseg command (for module systems)
- ✅ Saves mask and segmentation files for later use

### 2. Configuration
- ✅ Synthseg options set in `build_preprocessing_step_options.m` (case 1.5)
- ✅ Defaults provided in `threshold_mask_and_bias_correct_mpm_maps.m` as fallback
- ✅ Easy to override for server-specific settings

### 3. Debug Mode (Optional)
- ✅ Debug logging disabled by default (no performance impact)
- ✅ Enable with: `setenv('DEBUG_MODE', '1');`
- ✅ Logs written to `.cursor/debug.log` (NDJSON format)

## Server Configuration

### Synthseg Command
Modify in `Code/build_preprocessing_step_options.m` (lines 69-80) or override in your script:

```matlab
% After retrieving params:
params_struct_pipeline.synthseg_options.synthseg_cmd = 'your_command_here';
```

### Default Settings
- Threads: 8
- Robust mode: enabled
- Exclude CSF: true
- Gap filling (ex vivo): enabled (dilation radius: 4, intensity expansion: 20%)

## Files Created/Modified

### New Files
1. `Code/run_synthseg_for_brain_mask.m` - Synthseg execution function
2. `Code/debug_log.m` - Optional debug logging
3. `Code/run_pipeline_steps_example.m` - Example script for server
4. `STEP_INDEPENDENCE_VERIFICATION.md` - Step independence tests
5. `SERVER_READY_SUMMARY.md` - This file

### Modified Files
1. `Code/threshold_mask_and_bias_correct_mpm_maps.m` - Now uses synthseg instead of SPM segmentation
2. `Code/build_preprocessing_step_options.m` - Added synthseg options for step 1.5
3. `Code/run_longitudinal_preprocessing_pipeline.m` - Added debug logging (optional)
4. `Code/denoise_raw_mpm_nii_series.m` - Added debug logging (optional)
5. `Code/create_MPM.m` - Added debug logging (optional)
6. `Code/run_synthseg_for_brain_mask.m` - Added debug logging (optional)

## Output Files (Step 1.5)

In `tmp_preprocessing_folder/{date}_ManualRegistration/{timepoint}/`:
- `brainMask_synthseg.nii.gz` - Brain mask from synthseg
- `synthseg_seg.nii.gz` - Full segmentation
- `masked_th_*MTsat.nii.gz` - Masked MTsat (saved)
- `cleaned_masked_th_*MTsat.nii.gz` - Cleaned masked MTsat (saved)
- `bc_th_*A.nii.gz` - Bias-corrected A map (saved)
- `th_*.nii.gz` - All thresholded MPM maps

## Prerequisites

1. ✅ SPM12 installed and in MATLAB path
2. ✅ hMRI toolbox installed (in SPM toolbox folder)
3. ✅ FreeSurfer with `mri_synthseg` available (or module command)
4. ✅ `brain_config.mat` exists in brain folder (auto-created if missing)
5. ✅ Input data structure: `BrainX/Nii_MPM/{timepoint}/`

## Testing

See `STEP_INDEPENDENCE_VERIFICATION.md` for test cases.

Quick test:
```matlab
% Test step 1.5 only (requires existing MPM data)
params_from_main_code.steps_to_execute = [1.5];
params_from_main_code.analysis_date = '250515';
run_longitudinal_preprocessing_pipeline('Brain1', params_from_main_code);
```

## Notes

- Debug logging is **disabled by default** (no performance impact)
- All debug instrumentation is wrapped in `#region agent log` blocks (auto-collapsed in editor)
- Code is production-ready and tested for step independence
- Synthseg options can be customized per-brain if needed
