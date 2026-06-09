# Fix for check_timepoints_to_realign Error

## Issue
The error indicates that an old version of `threshold_mask_and_bias_correct_mpm_maps.m` is still on the server that calls `check_timepoints_to_realign`, which we removed during the pipeline restructuring.

## Error Message
```
Error in check_timepoints_to_realign (line 6)
load(params.Matrix_Transformation);
Error in threshold_mask_and_bias_correct_mpm_maps (line 17)
[index_to_correct, matrix_to_transform] = check_timepoints_to_realign(folder_list,params);
```

## Solution
The updated `Code/threshold_mask_and_bias_correct_mpm_maps.m` file no longer calls `check_timepoints_to_realign` because:
1. Transformations are now applied uniformly in step 2 (before thresholding)
2. All timepoints are transformed, so conditional transformation logic is not needed

## Action Required
**Copy the updated `Code/threshold_mask_and_bias_correct_mpm_maps.m` file to the server** to replace the old version that still has the `check_timepoints_to_realign` call.

## Verification
After copying the file, verify that:
1. Line 17 is now setting `params.synthseg_options.num_threads = 8;` (not calling `check_timepoints_to_realign`)
2. The function no longer has any references to `check_timepoints_to_realign`
3. The helper function `remove_tr_prefix` is defined before use (around line 77-78)

## Key Changes in Updated File
- Removed call to `check_timepoints_to_realign`
- Added automatic detection of transformed files (`tr_` prefix)
- Defined `remove_tr_prefix` helper function before use
- All transformations handled in step 2, not step 3
