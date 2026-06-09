# Figure 5 Enhancement: Adding Exemplary Spatial Correlation Maps

## Overview
Add 2-3 exemplary spatial correlation maps to Figure 5 to visualize correlation strength across the brain. This will strengthen the results section without overloading it with too many figures.

## Recommended Approach

### Option 1: Add Spatial Maps as Additional Panels (RECOMMENDED)
Add spatial correlation maps as a second row or additional panels showing:
- **Map 1**: R₁ correlation map for in situ vs. first PFA (shows strongest correlation)
- **Map 2**: R₁ correlation map for first PFA vs. day 30 (shows temporal evolution)
- **Map 3**: R₂* or MTsat correlation map for in situ vs. first PFA (shows parameter differences)

### Option 2: Create Separate Supplementary Figure
If Figure 5 becomes too crowded, create a supplementary figure with spatial maps for all comparisons.

## Implementation Strategy

### Step 1: Compute Voxel-wise Correlation Maps
For each comparison (in situ vs. first PFA, first PFA vs. day 30), compute correlation coefficients in a sliding window or compute local correlations.

**Recommended method**: Compute correlation in local neighborhoods (e.g., 5×5×5 voxel windows) to create smooth correlation maps.

### Step 2: Select Representative Slices
- Choose 2-3 representative axial slices (e.g., mid-brain level)
- Or create maximum intensity projections (MIP) across slices
- Ensure slices show clear anatomical features

### Step 3: Visualization
- Use a colormap that clearly shows correlation strength (e.g., hot/cool colormap, or red-blue diverging)
- Overlay on anatomical reference (e.g., T1-weighted or mean R1 map)
- Add colorbar with correlation coefficient scale (typically 0 to 1)
- Add brain outline or tissue class boundaries for context

## Code Structure Suggestion

```matlab
% Add to voxelwise_corr_insitu_vs_firstPFA.m or create new function

function create_spatial_correlation_maps(R1_insitu_vol, R1_firstPFA_vol, mask, output_path)
    % R1_insitu_vol: 3D volume of R1 in situ
    % R1_firstPFA_vol: 3D volume of R1 first PFA
    % mask: brain mask
    % output_path: where to save the map
    
    % Compute local correlation in sliding window
    window_size = [5, 5, 5]; % 5×5×5 voxel window
    correlation_map = compute_local_correlation(R1_insitu_vol, R1_firstPFA_vol, mask, window_size);
    
    % Select representative slice
    mid_slice = round(size(correlation_map, 3) / 2);
    corr_slice = correlation_map(:, :, mid_slice);
    
    % Create figure
    figure;
    imagesc(corr_slice, [0, 1]); % Correlation range 0-1
    colormap(hot); % or use diverging colormap
    colorbar;
    title('R₁ Spatial Correlation: In Situ vs First PFA');
    axis equal; axis off;
    
    % Save
    print(gcf, fullfile(output_path, 'SpatialCorrMap_R1_InSitu_vs_FirstPFA.png'), '-dpng', '-r300');
end

function corr_map = compute_local_correlation(vol1, vol2, mask, window_size)
    % Compute correlation in local neighborhoods
    % This is a simplified version - actual implementation should handle edges
    corr_map = zeros(size(vol1));
    
    half_window = floor(window_size / 2);
    
    for i = (1+half_window(1)):(size(vol1,1)-half_window(1))
        for j = (1+half_window(2)):(size(vol1,2)-half_window(2))
            for k = (1+half_window(3)):(size(vol1,3)-half_window(3))
                if mask(i, j, k)
                    % Extract local neighborhood
                    local1 = vol1(i-half_window(1):i+half_window(1), ...
                                 j-half_window(2):j+half_window(2), ...
                                 k-half_window(3):k+half_window(3));
                    local2 = vol2(i-half_window(1):i+half_window(1), ...
                                 j-half_window(2):j+half_window(2), ...
                                 k-half_window(3):k+half_window(3));
                    
                    % Compute correlation
                    local1_vec = local1(:);
                    local2_vec = local2(:);
                    valid = isfinite(local1_vec) & isfinite(local2_vec) & ...
                            (local1_vec ~= 0) & (local2_vec ~= 0);
                    
                    if sum(valid) > 10 % Need sufficient points
                        corr_coef = corrcoef(local1_vec(valid), local2_vec(valid));
                        corr_map(i, j, k) = corr_coef(1, 2);
                    end
                end
            end
        end
    end
end
```

## Alternative: Simpler Approach Using Existing Data

If computing local correlations is computationally intensive, use a simpler approach:

1. **Compute correlation per tissue class** (already done in supplementary)
2. **Create spatial maps showing**:
   - Mean correlation value per tissue class overlaid on anatomical reference
   - Or correlation strength at representative voxels

## Figure Layout Suggestion

### Current Figure 5 Structure:
- Row 1: Scatter plots (R₁, R₂*, MTsat) for in situ vs. first PFA
- Row 2: Scatter plots (R₁, R₂*, MTsat) for first PFA vs. day 30

### Enhanced Structure:
- **Option A**: Add spatial maps as Row 3
  - Row 3: Spatial correlation maps (2-3 maps showing key comparisons)
  
- **Option B**: Add spatial maps as additional columns
  - Keep scatter plots in first 3 columns
  - Add spatial maps in columns 4-5 (showing 2 key comparisons)

### Recommended: Option A (Row 3)
- Keeps scatter plots together
- Spatial maps provide visual summary
- Less cluttered than adding columns

## Specific Maps to Include

1. **R₁ In Situ vs. First PFA** (strongest correlation, r=0.882)
   - Shows excellent spatial preservation
   - Demonstrates uniform fixation effects

2. **R₁ First PFA vs. Day 30** (moderate correlation, r≈0.44)
   - Shows continued temporal evolution
   - Demonstrates that spatial patterns remain despite ongoing changes

3. **R₂* In Situ vs. First PFA** (moderate correlation, r=0.639)
   - Shows parameter-specific differences
   - Demonstrates that R₂* has lower spatial preservation than R₁

## Color Scheme Recommendations

- **For correlation maps**: Use diverging colormap (e.g., red-blue or hot-cool)
  - Red/hot = high correlation (strong spatial preservation)
  - Blue/cool = low correlation (poor spatial preservation)
  - White/neutral = moderate correlation

- **Alternative**: Use sequential colormap (e.g., hot or parula)
  - Dark = low correlation
  - Bright = high correlation

## Integration with Existing Code

The spatial maps should be generated in the same functions that create Figure 5:
- `voxelwise_corr_insitu_vs_firstPFA.m` - for in situ vs. first PFA maps
- `voxelwise_corr_PFA_first_vs_day90.m` - for first PFA vs. day 30 maps

Add a new function or section that:
1. Loads the registered volumes
2. Computes local correlations (or uses tissue-class correlations)
3. Creates spatial visualization
4. Integrates into Figure 5 layout

## Reference to Supplementary Material

In the figure caption and results text, clearly state:
- "Spatial correlation maps shown here are exemplary; detailed regional analyses for each tissue class and individual brains are provided in Supplementary Material (Figure SX)."

