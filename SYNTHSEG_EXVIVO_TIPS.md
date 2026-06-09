# SynthSeg Tips for Ex Vivo Data

## Recommended Defaults
```matlab
options.synthseg_cmd = 'mri_synthseg';
options.num_threads = 8;
options.use_robust = true;
options.exclude_csf = true;
options.use_ct_mode = false;
```

## Practical Guidance
- Start with MTsat input if contrast is good.
- Use robust mode for ex vivo intensity variability.
- Inspect cerebellum, cortex, and brainstem masks visually.
- If masking fails, try a different contrast or adjust preprocessing before SynthSeg.

## Output to Check
- Brain mask.
- Full SynthSeg segmentation.
- Masked MTsat and bias-corrected A maps.