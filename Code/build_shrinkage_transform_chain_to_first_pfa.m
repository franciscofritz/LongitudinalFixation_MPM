function chain = build_shrinkage_transform_chain_to_first_pfa(template_to_pfa_args, tp_wrp, tp_aff)
%BUILD_SHRINKAGE_TRANSFORM_CHAIN_TO_FIRST_PFA  ComposeMultiTransform token order.
%
%   ComposeMultiTransform -R firstPFA_MTsat (left-to-right after -R):
%     -i PFA_affine, PFA_InvWarp, TP_Warp, TP_Affine
%
%   This order is NOT the same as antsApplyTransforms -t order (see
%   build_shrinkage_ants_apply_chain for image-warp verification).

    chain = [template_to_pfa_args(:); {tp_wrp}; {tp_aff}];
end
