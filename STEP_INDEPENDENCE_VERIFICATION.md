# Step Independence Verification

## Goal
Preprocessing steps should be runnable independently when their required inputs already exist.

## Current Step Outline
- Step 0: denoise raw MPM NIfTI series.
- Step 1: estimate MPM parameter maps.
- Step 2: apply rigid transforms.
- Step 3: threshold, mask, and bias-correct maps.
- Step 4: ANTs template/registration path.
- Step 5: SPM longitudinal registration and shrinkage path.
- Step 6: summarize analysis data.

## Minimal Test Pattern
```matlab
params = struct();
params.steps_to_execute = [3];
run_longitudinal_preprocessing_pipeline('Brain1', params);
```

## Check Before Running
Verify that the prior step outputs exist and that `brain_config.mat` is valid for the selected brain.