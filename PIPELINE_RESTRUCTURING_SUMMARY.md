# Pipeline Restructuring Summary

## Main Change
Rigid transforms are applied as an explicit preprocessing step before thresholding and masking.

## Current Flow
1. Denoise raw NIfTI files.
2. Estimate MPM maps.
3. Apply rigid transforms.
4. Threshold, mask, and bias-correct maps.
5. Run ANTs or SPM longitudinal registration path.
6. Summarize data for analysis and figures.

## Benefit
The workflow is easier to reason about because orientation correction happens once, before downstream masking and registration.