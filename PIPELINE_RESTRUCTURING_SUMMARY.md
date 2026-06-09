# Pipeline Restructuring Summary

## Overview

The preprocessing pipeline has been restructured to apply rigid transformations to **ALL** timepoints uniformly, eliminating conditional transformation logic and simplifying the workflow.

## Key Changes

### 1. New Step 2: Apply Transformations to All MPM Maps

**What it does:**
- Applies rigid body transformation matrices to ALL timepoints after MPM creation (step 1)
- Transforms files in the `Results` folder of each timepoint in `OriginalMPM`
- Files are transformed in-place and get a `tr_` prefix (e.g., `tr_Lcpca*`)
- Handles both `Results` folder and `Results.zip` automatically

**When to run:**
- **After step 1** (MPM creation)
- **Before step 3** (thresholding)

**Benefits:**
- Ensures consistent orientation for all subsequent processing
- Simplifies step 3 (no conditional transformation logic)
- Makes step 4 unnecessary for transformations (just copies files)

### 2. Simplified Step 3: Thresholding and Masking

**What changed:**
- Removed conditional transformation logic (`check_timepoints_to_realign`)
- Automatically detects transformed files (`tr_` prefix) from step 2
- Falls back to non-transformed files if step 2 was skipped (backward compatible)
- Handles file compression/decompression automatically

**What it does:**
- Thresholds all MPM maps
- Runs `mri_synthseg` for brain masking
- Applies mask and performs bias correction on A maps

### 3. Simplified Step 4: Manual Registration

**What changed:**
- Since transformations are already applied in step 2, step 4 now mainly copies files
- Only applies transformations if step 2 was skipped (fallback mode)

**What it does:**
- Copies transformed files from step 3 output to step 4 output folder
- Prepares data for ANTs/SPM longitudinal registration

## Pipeline Flow

### Before (Old Structure):
```
Step 1: Create MPM maps
  ↓
Step 1.5: Threshold → Conditionally transform SOME → Synthseg → Mask
  ↓
Step 2: Transform ALL (redundant for some)
  ↓
Step 2.5: ANTs template OR Step 3: SPM longitudinal reg
```

### After (New Structure):
```
Step 0: Denoising
  ↓
Step 1: Create MPM maps
  ↓
Step 2 (NEW): Apply rigid transformations to ALL MPM maps
  ↓
Step 3: Threshold → Synthseg → Mask (no transformation logic)
  ↓
Step 4: Copy files (transformations already applied)
  ↓
Step 5: ANTs template creation OR Step 6: SPM longitudinal reg
  ↓
Step 7: Tissue registration
  ↓
Step 8: Analysis
```

## Files Modified

1. **`Code/apply_rigid_transforms_to_mpm_maps.m`** (NEW)
   - New function to apply transformations to all MPM maps
   - Handles Results folder and Results.zip

2. **`Code/threshold_mask_and_bias_correct_mpm_maps.m`**
   - Removed conditional transformation logic
   - Added automatic detection of transformed files (`tr_` prefix)
   - Added helper function `find_file_and_decompress`

3. **`Code/run_longitudinal_preprocessing_pipeline.m`**
   - Added step 2 execution block (apply transformations)
   - Updated step 3 file copying logic to handle transformed files
   - Simplified step 4 (copy instead of transform)
   - Renumbered all steps sequentially (0, 1, 2, 3, 4, 5, 6, 7, 8)

4. **`Code/build_preprocessing_step_options.m`**
   - Added case for step 2 parameters (transformations)
   - Renumbered all step cases sequentially

5. **`Code/run_pipeline_steps_example.m`**
   - Updated to include step 2 in available steps
   - Updated all step number references

## How to Use

### Recommended Execution Order

For a complete preprocessing run:
```matlab
steps_to_run = [0, 1, 2, 3, 4, 5];  % or step 6 for SPM
```

### Running on Server

1. **Update `run_pipeline_steps_example.m`:**
   ```matlab
   brain_folder_name = 'Brain1';  % Your brain folder
   steps_to_run = [0, 1, 2, 3];  % Run up to step 3
   synthseg_cmd = 'netapp freesurfer --version=7.4.1 mri_synthseg';  % Your command
   ```

2. **Run the script:**
   ```matlab
   run_pipeline_steps_example
   ```

### Running Individual Steps

Steps can be run independently (they check for required inputs):

```matlab
% Step 1 only
steps_to_run = 1;

% Steps 1, 2, and 3
steps_to_run = [1, 2, 3];

% Step 3 only (assumes step 2 already ran)
steps_to_run = 3;
```

### Backward Compatibility

- If step 2 is skipped, step 3 will automatically detect and use non-transformed files
- Step 4 has fallback logic to apply transformations if step 2 was skipped
- Existing data structures and file formats remain unchanged

## Important Notes

1. **File Prefixes:**
   - Files transformed in step 1.25 have `tr_` prefix (e.g., `tr_LcpcaDenoised_s180423_MTsat.nii`)
   - Thresholded files from step 1.5 have `th_` prefix (e.g., `th_LcpcaDenoised_s180423_MTsat.nii`)
   - The `tr_` prefix is removed from thresholded files (they're already transformed)

2. **Results.zip Handling:**
   - Step 1 creates `Results.zip` after MPM creation
   - Step 1.25 automatically unzips, transforms, and re-zips if needed
   - Step 1.5 handles both compressed and uncompressed files

3. **Transformation Matrices:**
   - Loaded from `brain_config.mat` (preferred)
   - Falls back to `manual_transformation.mat` if not in config
   - All timepoints are transformed (no conditional logic)

4. **Step Independence:**
   - Each step can be run independently
   - Steps check for required inputs and provide clear error messages if missing
   - Debug logging is available (set `DEBUG_MODE` environment variable)

## Verification

To verify the restructuring worked correctly:

1. **Check transformed files:**
   - After step 1.25, check that `OriginalMPM/{timepoint}/Results/tr_Lcpca*.nii.gz` files exist
   - All timepoints should have transformed files (not just some)

2. **Check step 1.5 output:**
   - Files should be thresholded and masked correctly
   - No transformation errors should occur

3. **Check step 2:**
   - Files should already be transformed (have consistent orientation)
   - No duplicate transformations should occur

## Troubleshooting

### Issue: Step 2 fails with "No MPM files found"
**Solution:** Ensure step 1 completed successfully and `Results` folder or `Results.zip` exists

### Issue: Step 3 can't find MPM files
**Solution:** 
- Check that step 2 ran successfully
- Verify that transformed files exist in `OriginalMPM/{timepoint}/Results/`
- Check file naming (should be `tr_Lcpca*`)

### Issue: Files are transformed twice
**Solution:** 
- Ensure step 2 is included in `steps_to_run`
- Don't run step 4 with transformation logic if step 2 already ran

### Issue: Step 4 fails
**Solution:**
- Check that step 3 completed successfully
- Verify output folder exists: `tmp_preprocessing_folder/{date}_ManualRegistration/`

## Next Steps

1. Test the new pipeline structure with Brain1 dataset
2. Verify that transformations are applied correctly to all timepoints
3. Confirm that step 1.5 works with transformed files
4. Check that ANTs/SPM longitudinal registration still works correctly

## Summary of Benefits

✅ **Consistent orientation** for all timepoints from the start  
✅ **Simpler code** - no conditional transformation logic  
✅ **Cleaner workflow** - transformations in one place  
✅ **Better for synthseg** - consistently oriented data  
✅ **Works for both ANTs and SPM** paths  
✅ **Backward compatible** - can skip step 1.25 if needed  
✅ **Easier to maintain** - less complex logic
