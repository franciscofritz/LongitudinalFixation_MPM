# Testing SynthSeg Brain Masking

## Purpose
Use the test script to decide whether SynthSeg masks are suitable for the ex vivo preprocessing path.

## Basic Use
```matlab
test_mri_synthseg_brainmask('Brain1')
```

## What to Inspect
- Mask boundary quality.
- Missing cortex/cerebellum/brainstem regions.
- Mask volume consistency across timepoints.
- Processing time per timepoint.

## If It Fails
Check that FreeSurfer is available, the file pattern matches MTsat files, and the input NIfTI files are valid.