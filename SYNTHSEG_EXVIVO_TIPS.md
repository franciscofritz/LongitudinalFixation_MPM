# mri_synthseg Tips for Ex Vivo Brain Data

## Overview

When using `mri_synthseg` for ex vivo brain data (whole brains removed from skull), you may need to adjust parameters for optimal results.

## Recommended Settings for Ex Vivo Data

### 1. Threads (Performance)

```matlab
options.num_threads = 8;  % Increase for faster processing
```

**Note**: More threads = faster processing, but check your server's CPU availability.

### 2. Robust Mode (Recommended for Ex Vivo)

```matlab
options.use_robust = true;  % Better handling of intensity variations
```

The `--robust` flag helps with:
- Intensity variations common in ex vivo data
- Better boundary detection
- More robust to contrast differences

### 3. Input Contrast Selection

**MTsat contrast** is generally good for ex vivo data because:
- High contrast between brain tissue and background
- Brain tissue has values > 0, background = 0
- Good for whole brain segmentation

**Alternative contrasts to try:**
- **T1-weighted**: Often good for tissue boundaries
- **T2-weighted**: Better for CSF/ventricle detection
- **PD-weighted**: More uniform signal

If MTsat works well, stick with it. If cerebellum/cortex issues persist, try T1-weighted images.

### 4. CT Mode (For CT-like Contrast)

```matlab
options.use_ct_mode = false;  % Usually not needed for MTsat
```

Only use `--ct` if your contrast is very different from typical MRI (e.g., CT scans).

### 5. Fixing Cerebellum/Cortex Masking Issues

If cerebellum and cortex are not masked properly, try:

#### Option A: Use Robust Mode (Recommended First)
```matlab
options.use_robust = true;
```

#### Option B: Try Different Input Contrast
```matlab
% Test with T1-weighted instead of MTsat
options.prefix_pattern = 'Lcpca*R1*.nii';  % Or T1-weighted pattern
```

#### Option C: Adjust Intensity Thresholds Pre-processing
- Ensure brain tissue has reasonable values
- Background should be near zero
- May need intensity normalization

#### Option D: Additional Flags
```matlab
% Try without --fast (more accurate but slower)
options.use_robust = true;
options.num_threads = 8;
% Remove --fast from command (edit code to remove it)
```

## Example Usage for Ex Vivo Data

```matlab
options = struct();
options.synthseg_cmd = 'netapp freesurfer --version=7.4.1 mri_synthseg';
options.num_threads = 8;           % Fast processing
options.use_robust = true;         % Better for ex vivo
options.use_ct_mode = false;       % Normal MRI mode
options.exclude_csf = true;        % Exclude CSF
options.prefix_pattern = 'Lcpca*MTsat*.nii';  % MTsat contrast

test_mri_synthseg_brainmask('Brain1', options);
```

## Troubleshooting Cerebellum/Cortex Issues

### Check Segmentation Output
1. Load `synthseg_seg_*.nii` in a viewer
2. Check which labels are assigned to cerebellum/cortex
3. Verify if the issue is:
   - Missing segmentation (voxels = 0)
   - Wrong labels assigned
   - Boundary issues

### Possible Solutions

1. **Pre-process MTsat image**:
   - Ensure good contrast between brain and background
   - Smooth if needed (FSL/fugue)
   - Normalize intensities

2. **Try T1-weighted instead**:
   - T1 often has better GM/WM contrast
   - May improve cerebellum detection

3. **Adjust synthseg parameters**:
   - Try without `--fast` (slower but more accurate)
   - Use `--robust` (already enabled by default)

4. **Post-processing**:
   - Fill small holes in mask
   - Morphological operations (dilation/erosion)
   - Manual editing if needed

## Recommended Workflow

1. **First attempt**: Use MTsat with robust mode (default settings)
2. **If cerebellum issues**: Try T1-weighted contrast
3. **If still issues**: Remove `--fast` flag or try additional preprocessing
4. **Visual inspection**: Check segmentation labels to understand what's happening

## Notes on mri_synthseg Parameters

- `--fast`: Faster processing, slightly less accurate
- `--robust`: Better for intensity variations (recommended for ex vivo)
- `--ct`: For CT-like contrast (usually not needed for MRI)
- `--threads N`: Number of threads (8 is good default)
- `--parc`: Include parcellation (useful for analysis)

