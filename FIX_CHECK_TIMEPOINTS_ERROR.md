# Fix: `check_timepoints_to_realign` Error

## Issue
Older server code may still call `check_timepoints_to_realign` from `threshold_mask_and_bias_correct_mpm_maps`.

## Fix
Use the updated `threshold_mask_and_bias_correct_mpm_maps.m`. Transform selection is no longer handled there; rigid transforms are applied earlier in the pipeline.

## Verify
Search the active code for `check_timepoints_to_realign`. It should not be part of the current preprocessing path.