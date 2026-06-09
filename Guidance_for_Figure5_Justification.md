# Guidance for Figure 5: Spatial Voxel-wise Correlation Analysis

## Overview
Figure 5 examines the **spatial preservation** of MPM parameter patterns across critical tissue condition transitions using voxel-wise correlations. This complements the mean changes (Figure 1) and temporal dynamics (Figure 2) by addressing whether the **spatial organization** of MPM parameters is maintained during these transitions.

---

## 1. Justification of Figure 5 in the Results Section

### Positioning in the Narrative Flow

**Suggested text for introducing Figure 5:**

"While Figures 1 and 2 characterized the magnitude and temporal dynamics of MPM parameter changes during fixation, they did not address whether the **spatial patterns** of these parameters are preserved across tissue condition transitions. Understanding spatial preservation is critical for determining whether ex vivo MPM maps can reliably reflect in vivo tissue microstructure organization. To address this, we performed voxel-wise correlation analyses between key transition points: (1) in situ versus first PFA (day 0), and (2) first PFA versus day 30 PFA (Figure 5)."

### Key Justifications:

1. **Spatial vs. Mean Changes**: 
   - Figure 1 shows **what** changes occur (mean values)
   - Figure 5 shows **where** these changes occur and whether spatial relationships are preserved
   - A strong correlation indicates that regions with high/low values in one condition maintain their relative ordering in another condition

2. **Complementary to Temporal Modeling**:
   - Figure 2 models **how** parameters change over time (temporal dynamics)
   - Figure 5 assesses **spatial consistency** at specific transition points
   - Together, they provide a complete picture: temporal evolution AND spatial preservation

3. **Clinical/Research Relevance**:
   - If spatial patterns are preserved, ex vivo maps can be used to validate in vivo findings
   - Strong correlations suggest that tissue microstructure signatures are maintained despite fixation-induced changes
   - Weak correlations would indicate that fixation introduces spatial artifacts or non-uniform changes

---

## 2. Comparison with Figures 1 and 2

### Figure 1 vs. Figure 5

| Aspect | Figure 1 | Figure 5 |
|--------|----------|----------|
| **What it shows** | Mean changes across tissue conditions | Spatial preservation of parameter patterns |
| **Level of analysis** | Regional/group means | Voxel-wise (whole-brain) |
| **Question answered** | "How much do parameters change?" | "Are spatial patterns preserved?" |
| **Interpretation** | Magnitude of change | Consistency of spatial organization |

**Suggested comparison text:**

"Figure 1 demonstrated substantial mean increases in R₁ and R₂* during the in situ to first PFA transition (e.g., R₁ increased by ~50-200% depending on tissue type). Figure 5 reveals that despite these large magnitude changes, the **spatial patterns** of R₁ values are strongly preserved (r = 0.882 for in situ vs. first PFA), indicating that regions with high R₁ in situ maintain relatively high R₁ after initial fixation. This suggests that fixation-induced changes, while substantial in magnitude, occur in a spatially consistent manner."

### Figure 2 vs. Figure 5

| Aspect | Figure 2 | Figure 5 |
|--------|----------|----------|
| **What it shows** | Temporal dynamics during fixation | Spatial consistency at specific timepoints |
| **Time scale** | Continuous (0-150 days) | Discrete transitions (in situ→PFA, PFA day 0→day 30) |
| **Question answered** | "How do parameters evolve over time?" | "Are spatial patterns stable across transitions?" |
| **Modeling** | Saturation models (mono-/bi-exponential) | Linear correlation (ODR) |

**Suggested comparison text:**

"Figure 2 revealed that R₁ and R₂* follow saturation kinetics during fixation, with rapid initial changes followed by gradual approach to a plateau. The voxel-wise correlations in Figure 5 complement this by showing that the **spatial organization** established early in fixation (in situ → first PFA) remains stable during continued fixation (first PFA → day 30). For R₁, the correlation between first PFA and day 30 (r ≈ 0.44) is lower than in situ to first PFA (r = 0.882), which may reflect the continued temporal evolution shown in Figure 2, where R₁ values continue to increase between day 0 and day 30."

### Integrated Interpretation

**Suggested integrated text:**

"Together, Figures 1, 2, and 5 provide a comprehensive characterization of MPM parameter changes during fixation: Figure 1 quantifies the **magnitude** of changes, Figure 2 describes the **temporal dynamics**, and Figure 5 demonstrates the **spatial preservation** of parameter patterns. The strong correlations observed in Figure 5, particularly for the in situ to first PFA transition, indicate that despite substantial mean changes (Figure 1), the relative spatial organization of MPM parameters is largely maintained, suggesting that fixation-induced alterations occur uniformly across tissue types."

---

## 3. Introduction Section

### Suggested Text for Introduction

**Place this in the paragraph discussing the importance of understanding fixation effects:**

"While previous studies have characterized the magnitude and temporal dynamics of fixation-induced changes in quantitative MRI parameters [references], less attention has been paid to whether the **spatial patterns** of these parameters are preserved across tissue condition transitions. Understanding spatial preservation is critical for several reasons: (1) it determines whether ex vivo maps can reliably reflect in vivo tissue microstructure organization, (2) it indicates whether fixation-induced changes occur uniformly or introduce spatial artifacts, and (3) it validates the use of ex vivo data for validating in vivo findings. To address this gap, we performed voxel-wise correlation analyses between key transition points—in situ versus first PFA, and first PFA versus day 30—to assess the spatial consistency of MPM parameter patterns across these critical transitions."

### Key Points to Emphasize:

1. **Gap in literature**: Most studies focus on mean changes, not spatial preservation
2. **Clinical relevance**: Spatial preservation is essential for using ex vivo data to validate in vivo findings
3. **Methodological importance**: Understanding whether fixation introduces spatial artifacts
4. **Novel contribution**: First comprehensive spatial analysis of MPM parameters across fixation transitions

---

## 4. Discussion Section

### Key Points to Emphasize

#### A. Spatial Preservation Despite Large Magnitude Changes

**Suggested text:**

"The strong voxel-wise correlations observed between in situ and first PFA (r = 0.882 for R₁, r = 0.639 for R₂*) are particularly noteworthy given the substantial mean changes demonstrated in Figure 1. This indicates that fixation-induced alterations, while large in magnitude, occur in a **spatially consistent manner**. Regions with high R₁ or R₂* values in situ maintain relatively high values after initial fixation, suggesting that the underlying tissue microstructure differences that give rise to these spatial patterns are preserved despite the chemical and structural changes induced by fixation."

#### B. Implications for Ex Vivo Validation Studies

**Suggested text:**

"The preservation of spatial patterns has important implications for the use of ex vivo MPM data. Strong correlations indicate that ex vivo maps can be used to validate in vivo findings, as the relative spatial organization of tissue properties is maintained. This is particularly relevant for studies comparing in vivo and ex vivo data, where spatial correspondence is essential for meaningful comparisons."

#### C. Differences Between Parameters

**Suggested text:**

"The varying correlation strengths across MPM parameters (strongest for R₁, moderate for R₂*, weakest for MTsat) may reflect differences in the underlying biophysical mechanisms. R₁, which shows the strongest spatial preservation, is primarily influenced by water content and macromolecular density, which may be altered more uniformly by fixation. In contrast, R₂* and MTsat, which show lower correlations, may be more sensitive to spatially heterogeneous effects of fixation, such as differential tissue composition or microstructural preservation."

#### D. Temporal Evolution and Spatial Stability

**Suggested text:**

"The lower correlation between first PFA and day 30 (r ≈ 0.44 for R₁) compared to in situ to first PFA (r = 0.882) aligns with the temporal dynamics shown in Figure 2, where R₁ continues to increase during the first 30 days of fixation. This suggests that while the initial transition (in situ → first PFA) establishes a spatially consistent pattern, continued fixation introduces additional changes that may alter spatial relationships. However, the moderate correlation (r ≈ 0.44) still indicates substantial spatial preservation, suggesting that the core spatial organization remains stable despite ongoing temporal evolution."

#### E. Comparison with Tissue Shrinkage (Figure 4)

**Suggested text:**

"The spatial preservation observed in Figure 5 contrasts with the tissue shrinkage patterns shown in Figure 3, where substantial volume changes occur over time. This dissociation suggests that while tissue geometry changes during fixation, the **relative spatial organization** of MPM parameters is maintained. This finding is consistent with Figure 4, which showed correlations between MPM changes and volume changes, indicating that both processes occur but may be partially independent."

#### F. Limitations and Future Directions

**Suggested text:**

"Several limitations should be considered when interpreting these spatial correlation analyses. First, the correlations are computed across all brain voxels, which may mask region-specific differences in spatial preservation. Future studies could examine correlations within specific tissue classes or brain regions. Second, the use of orthogonal distance regression (ODR) assumes errors in both variables, which is appropriate for comparing registered maps, but the correlation strength may be influenced by registration quality. Third, the analysis focuses on specific transition points; a more comprehensive analysis could examine spatial preservation across the entire fixation time course."

---

## 5. Suggested Figure Caption Structure

**For Figure 5:**

"**Figure 5. Voxel-wise spatial correlations of MPM parameters across tissue condition transitions.** (A-C) Scatter plots showing the relationship between in situ and first PFA (day 0) for R₁ (A), R₂* (B), and MTsat (C). Each point represents a single voxel, with color intensity indicating probability density. The red line shows the orthogonal distance regression (ODR) fit, and the dashed black line indicates the line of identity. (D-F) Scatter plots showing the relationship between first PFA (day 0) and day 30 PFA for R₁ (D), R₂* (E), and MTsat (F). Correlation coefficients (r), slopes (m), intercepts (b), and sample sizes (n) are indicated in each panel. Strong correlations indicate that spatial patterns of MPM parameters are preserved across these transitions, despite substantial mean changes (Figure 1)."

---

## 6. Summary: Key Messages

1. **Figure 5 addresses spatial preservation**, complementing the magnitude (Figure 1) and temporal (Figure 2) analyses
2. **Strong correlations indicate spatially consistent changes**, despite large magnitude alterations
3. **Spatial preservation validates the use of ex vivo data** for validating in vivo findings
4. **Differences between parameters** reflect underlying biophysical mechanisms
5. **Temporal evolution** (Figure 2) and **spatial stability** (Figure 5) together provide a complete picture

---

## 7. Suggested Order of Presentation in Results

1. **Figure 1**: Mean changes (establishes magnitude)
2. **Figure 2**: Temporal dynamics (establishes kinetics)
3. **Figure 3**: Tissue shrinkage (establishes geometric changes)
4. **Figure 4**: MPM-shrinkage correlations (links MPM changes to geometry)
5. **Figure 5**: Spatial preservation (addresses spatial consistency)

This order builds logically: magnitude → dynamics → geometry → relationships → spatial preservation.

