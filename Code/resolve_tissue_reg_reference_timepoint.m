function ref_tp = resolve_tissue_reg_reference_timepoint(brain_config)
%RESOLVE_TISSUE_REG_REFERENCE_TIMEPOINT In-situ folder, or first PFA (Brain5).
%
%   Step 4-N warps all timepoints into this reference timepoint's native grid.
%   Step 6 tissue_classes live under TissueReg/{ref_tp}/tissue_classes.

    shrinkage_ctx = resolve_shrinkage_timepoints(brain_config);
    if ~isempty(shrinkage_ctx.insitu_folder)
        ref_tp = shrinkage_ctx.insitu_folder;
    else
        ref_tp = shrinkage_ctx.first_pfa_folder;
    end
end
