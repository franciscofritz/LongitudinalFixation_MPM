function tf = is_tissue_shrinkage_step(step_number)
%IS_TISSUE_SHRINKAGE_STEP True for pipeline step 5.5 (tissue shrinkage tables).

    tf = abs(step_number - 5.5) < 1e-9;
end
