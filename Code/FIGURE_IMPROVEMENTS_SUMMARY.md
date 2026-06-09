# Summary of Figure Improvements for compare_spatial_temporal_models.m

## Changes Made

### 1. **Color and Marker Scheme Clarification**

**Figure 1 (All Brains):**
- **Filled circles (○)**: Difference between spatial slope and temporal median ratio
- **Hollow squares (□)**: Difference between spatial slope and temporal model prediction (only for day30/day90 comparisons)
- **Colors**: Darker BuGn scheme - each color represents a contrast (R₁, R₂*, MTsat)
  - Colors are 30% darker than original for better visibility

**Figure 2 (Per Brain):**
- **Filled circles (○)**: Each brain's difference (spatial slope vs temporal median ratio)
- **Colors**: Dark2 scheme with consistent brain_name-color mapping
  - Brain1, Brain2, Brain3, Brain5, Brain6 map to the same colors as in shrinkage correlation figures

### 2. **Error Bars Removed**

- Error bars have been **removed** from both figures
- **Rationale**: 
  - The original error bars showed standard deviation across brains, which is not proper error propagation
  - Proper error propagation would require:
    - Slope standard errors from correlation analysis (slope_SE)
    - Temporal ratio uncertainties
    - Assumption of Gaussian error distributions (which may not be justified)
  - Since we're not performing proper error propagation, error bars were misleading
  - The code now extracts `slope_SE` from correlation results (stored in `spatial_slope_SEs`) for potential future use

### 3. **Figure Properties Consistency**

- Both figures now use `get_default_figure_settings()` for consistency with other figures
- Font sizes and weights match other figures:
  - Axis labels: FontSize 16, FontWeight 'bold'
  - Titles: FontSize 16-18, FontWeight 'bold'
  - Legend: FontSize 12

### 4. **Improved Marker Visibility**

- **Figure 1**: 
  - Marker size increased to 14 (from 12)
  - Line width increased to 2.5 (from 2)
  - Colors darkened by 30% for better contrast
  
- **Figure 2**:
  - Marker size increased to 12 (from 10)
  - Line width increased to 2.5 (from 1.5)
  - All markers use filled circles for consistency

### 5. **Consistent Brain Color Mapping**

- Brain colors in Figure 2 now use the same mapping as shrinkage correlation figures
- Mapping: Brain1, Brain2, Brain3, Brain5, Brain6 → Dark2 color scheme positions 1-5
- This ensures visual consistency across all figures in the paper

## Legend Improvements

**Figure 1:**
- Shows contrast labels with filled circles: "R₁ (vs median)", "R₂* (vs median)", "MT_{sat} (vs median)"
- If model comparisons exist, adds "Model prediction" with hollow square

**Figure 2:**
- Shows brain names with colored markers matching the plot

## Technical Notes

1. **Slope Error Extraction**: The code now extracts `slope_SE` from correlation results, stored in `spatial_slope_SEs` structure. This is available for future error propagation if needed.

2. **Error Propagation Considerations**: 
   - To properly propagate errors, we would need:
     - Slope SE from ODR regression
     - Temporal ratio uncertainties (from median calculations)
     - Assumption that errors are Gaussian and independent
   - Current approach: Report mean differences across brains without error bars, as the error structure is complex and may not be Gaussian

3. **Color Scheme**: 
   - BuGn (Blue-Green) for contrasts in Figure 1
   - Dark2 (qualitative) for brains in Figure 2
   - Both schemes are from ColorBrewer for colorblind-friendly visualization

