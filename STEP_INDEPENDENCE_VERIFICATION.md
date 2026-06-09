# Step Independence Verification

This document verifies that preprocessing pipeline steps can be run independently.

## Step Dependencies

### Step 0: Denoising
- **Requirements**: 
  - Input: `Nii_MPM/{timepoint}/` folders with raw NIfTI files
  - Files expected: `mfc*kMT*/*.nii`, `mfc*kPD*/*.nii`, `mfc*kT1*/*.nii`
- **Output**: `{date}_DenoisedNii/{timepoint}/` with denoised files
- **Can run independently**: ✅ YES (only needs Nii_MPM)
- **Test command**:
  ```matlab
  params_from_main_code.steps_to_execute = [0];
  run_longitudinal_preprocessing_pipeline('Brain1', params_from_main_code);
  ```

### Step 1: MPM Creation
- **Requirements**:
  - Input: Denoised files from step 0 OR existing `{date}_DenoisedNii/` folder
  - Also needs: B0/B1 maps from original `Nii_MPM/{timepoint}/` folders
- **Output**: `{date}_OriginalMPM/{timepoint}/Results/` with MPM maps
- **Can run independently**: ✅ YES (checks for denoised data, falls back to original if needed)
- **Test command**:
  ```matlab
  params_from_main_code.steps_to_execute = [1];
  run_longitudinal_preprocessing_pipeline('Brain1', params_from_main_code);
  ```

### Step 1.5: Threshold + Synthseg Masking + Bias Correction
- **Requirements**:
  - Input: MPM maps from step 1 OR existing `{date}_OriginalMPM/` folder
  - Also needs: `brain_config.mat` in brain folder (auto-created if missing)
  - Requires: `mri_synthseg` command available
- **Output**: 
  - `tmp_preprocessing_folder/{date}_ThresholdMPM/` (intermediate)
  - `tmp_preprocessing_folder/{date}_ManualRegistration/` (final output)
  - Files: `th_*MTsat.nii.gz`, `th_*A.nii.gz`, `masked_th_*MTsat.nii.gz`, `bc_th_*A.nii.gz`
  - Mask files: `brainMask_synthseg.nii.gz`, `synthseg_seg.nii.gz`
- **Can run independently**: ✅ YES (has fallback logic)
  - First checks: `tmp_preprocessing_folder/{date}_ThresholdMPM/` (if exists, uses it)
  - Then checks: `{date}_OriginalMPM/` (if exists, copies and unzips)
  - Error if neither exists
- **Test command**:
  ```matlab
  params_from_main_code.steps_to_execute = [1.5];
  run_longitudinal_preprocessing_pipeline('Brain1', params_from_main_code);
  ```

### Step 2: Manual Registration
- **Requirements**: Output from step 1.5
- **Can run independently**: ✅ YES (checks for step 1.5 output, falls back to step 0 output)

### Step 2.5: Auto Alignment
- **Requirements**: Output from step 2
- **Can run independently**: ✅ YES (checks for step 2 output)

### Step 3: Longitudinal Registration
- **Requirements**: Output from step 2.5
- **Can run independently**: ✅ YES (checks for previous step outputs)

### Step 4: Tissue Registration
- **Requirements**: Output from step 3
- **Can run independently**: ✅ YES (checks for previous step outputs)

### Step 5: Analysis
- **Requirements**: Output from step 4
- **Can run independently**: ✅ YES (checks for previous step outputs)

## Verification Tests

### Test 1: Run Step 1.5 Only (with existing MPM data)
```matlab
% Prerequisites: Step 1 must have been run previously
% This test verifies step 1.5 can use existing MPM data

brain_path = fullfile(pwd, 'Brain1');
params_from_main_code = struct();
params_from_main_code.steps_to_execute = [1.5];
params_from_main_code.analysis_date = '250515';
params_from_main_code.analyse_only = {};

% Verify MPM data exists
if exist(fullfile(brain_path, '250515_OriginalMPM'), 'dir')
    fprintf('MPM data found. Running step 1.5...\n');
    run_longitudinal_preprocessing_pipeline(brain_path, params_from_main_code);
    fprintf('Step 1.5 completed successfully.\n');
else
    fprintf('MPM data not found. Please run step 1 first.\n');
end
```

### Test 2: Run Steps 0, 1, 1.5 Sequentially (Independent Calls)
```matlab
% This test verifies each step can be run independently

brain_path = fullfile(pwd, 'Brain1');
params_base = struct();
params_base.analysis_date = '250515';
params_base.analyse_only = {};

% Step 0
fprintf('=== Running Step 0 ===\n');
params = params_base;
params.steps_to_execute = [0];
run_longitudinal_preprocessing_pipeline(brain_path, params);

% Step 1
fprintf('=== Running Step 1 ===\n');
params = params_base;
params.steps_to_execute = [1];
run_longitudinal_preprocessing_pipeline(brain_path, params);

% Step 1.5
fprintf('=== Running Step 1.5 ===\n');
params = params_base;
params.steps_to_execute = [1.5];
run_longitudinal_preprocessing_pipeline(brain_path, params);
```

### Test 3: Run All Steps Together
```matlab
% This test verifies steps work when run together

brain_path = fullfile(pwd, 'Brain1');
params_from_main_code = struct();
params_from_main_code.steps_to_execute = [0, 1, 1.5];
params_from_main_code.analysis_date = '250515';
params_from_main_code.analyse_only = {};

run_longitudinal_preprocessing_pipeline(brain_path, params_from_main_code);
```

## Configuration for Server

### Synthseg Command
If using a module system or custom path, modify in `build_preprocessing_step_options.m` case 1.5, or pass via:
```matlab
% After calling build_preprocessing_step_options, modify synthseg options:
params_struct_pipeline.synthseg_options.synthseg_cmd = 'netapp freesurfer --version=7.4.1 mri_synthseg';
```

### Default Synthseg Options (set in build_preprocessing_step_options.m:69-80)
- `synthseg_cmd`: 'mri_synthseg' (default)
- `exclude_csf`: true
- `num_threads`: 8
- `use_robust`: true
- `use_ct_mode`: false
- `verbose`: false
- `fill_cerebellum_gaps`: true (for ex vivo)
- `dilation_radius`: 4
- `intensity_range_expansion`: 0.2

## Debug Mode (Optional)

To enable debug logging:
```matlab
setenv('DEBUG_MODE', '1');  % Enable debug logging
% ... run pipeline ...
setenv('DEBUG_MODE', '0');  % Disable (or unsetenv('DEBUG_MODE'))
```

Logs will be written to: `.cursor/debug.log`
