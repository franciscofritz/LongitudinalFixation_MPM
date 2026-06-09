# Testing mri_synthseg for Brain Masking

## Purpose

This test script evaluates whether `mri_synthseg` (FreeSurfer) can produce good brain masks from MTsat images, potentially replacing the current segmentation-based masking approach used in the preprocessing pipeline.

## Requirements

- **FreeSurfer** must be installed and available in your system PATH
- **mri_synthseg** must be accessible from MATLAB
- MTsat images must exist in timepoint folders

## Usage

### Basic Usage (Test on MTsat After MPM Creation)

```matlab
% Test on Brain1 using MTsat images from ThresholdMPM folder (after step 1.5)
% This is where MTsat images are located after MPM estimation
test_mri_synthseg_brainmask('Brain1');
```

**Note**: The script defaults to `250515_ThresholdMPM` folder, which contains MTsat images after MPM creation (step 1). Ensure you have run at least step 1 (MPM estimation) before testing.

### Test on Different Folders

```matlab
% Test on OriginalMPM folder (if ThresholdMPM doesn't exist)
options = struct();
options.input_folder = '250515_OriginalMPM';
test_mri_synthseg_brainmask('Brain1', options);

% Test with different file pattern (if files have different naming)
options.prefix_pattern = 'LcpcaDenoised*MTsat*.nii';
test_mri_synthseg_brainmask('Brain1', options);
```

### Advanced Options

```matlab
options = struct();
options.input_folder = 'Nii_MPM';              % Folder with MTsat images
options.output_folder = 'test_synthseg_masks'; % Where to save results
options.prefix_pattern = '*MTsat*.nii';        % Pattern to find MTsat files
options.clean_existing = false;                % Don't delete existing output
options.verbose = true;                        % Print detailed info

test_mri_synthseg_brainmask('Brain1', options);
```

## Output

Results are saved in: `BrainX/test_synthseg_masks/`

For each timepoint:
- **synthseg_mask_\<timepoint>_\<filename>.nii** - Brain mask (binary, 0/1)
- **synthseg_seg_\<timepoint>_\<filename>.nii** - Full segmentation (tissue classes)
- **synthseg_summary_\<timepoint>_\<filename>.txt** - Volume statistics
- **synthseg_test_results.mat** - Summary of all results

## What to Check

1. **Visual Inspection**: 
   - Load masks in MRI viewer (FSLeyes, ITK-SNAP, etc.)
   - Compare with existing masks from current pipeline
   - Check mask quality: no holes, correct boundaries
   - Verify CSF/ventricles are excluded (if exclude_csf=true)

2. **Mask Coverage**:
   - Check mask volumes are reasonable
   - Compare volumes across timepoints (should be similar)
   - Verify mask is at original resolution (not 1mm)

3. **Processing Speed**:
   - Note processing time per timepoint
   - Compare with current segmentation approach

4. **Resolution**:
   - Verify mask matches original image resolution
   - Check mask dimensions match original MTsat image

## Example Output

```
========================================
Testing mri_synthseg for Brain Masking
========================================
Brain: Brain1
Input folder: Nii_MPM
Output folder: test_synthseg_masks

Found 15 timepoint folder(s)

[1/15] Processing: 180423
  MTsat file: Lcpca_s180423-182741-00001-00001-1_MTsat.nii
  Running: mri_synthseg
  ✓ Success!
    Mask volume: 1234.56 ml
    Mask saved: test_synthseg_masks/synthseg_mask_180423_*.nii

...

========================================
Summary
========================================
Successful: 15/15
Average mask volume: 1200.00 ml
Mask volume range: 1150.00 - 1250.00 ml
```

## Next Steps

If masks look good:
1. Report results to developer
2. Request integration into preprocessing pipeline
3. Replace current segmentation-based masking with synthseg

If masks need improvement:
1. Note specific issues (holes, incorrect boundaries, etc.)
2. Consider adjusting synthseg parameters
3. Test on different input images (thresholded vs original)

## Troubleshooting

**"mri_synthseg is not available"**
- Ensure FreeSurfer is installed: `recon-all -version`
- Add FreeSurfer to PATH: `setenv('PATH', [getenv('PATH') ':/path/to/freesurfer/bin'])`
- Or source FreeSurfer setup: `source /path/to/freesurfer/SetUpFreeSurfer.sh`

**"No MTsat image found"**
- Check pattern matches your file naming
- Try different prefix_pattern: `'*MTsat*.nii.gz'` or `'Lcpca*MTsat*.nii'`
- Verify images exist in timepoint folders

**"Mask file was not created"**
- Check synthseg error messages
- Verify input image is valid NIfTI format
- Check disk space in output folder

