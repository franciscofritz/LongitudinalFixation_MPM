function chain = build_shrinkage_ants_apply_chain(template_to_pfa_compose, tp_wrp, tp_aff)
%BUILD_SHRINKAGE_ANTS_APPLY_CHAIN  antsApplyTransforms -t order for Step 4 parity.
%
%   List: [PFA_affine,1], PFA_InvWarp, TP_Warp, TP_Affine (reference-side first).
%   Application on moving image: TP_Affine -> TP_Warp -> PFA_InvWarp -> [PFA_affine,1].

    apply_template = template_compose_leg_to_ants_apply(template_to_pfa_compose);
    chain = [apply_template(:); {tp_wrp}; {tp_aff}];
end

function apply_leg = template_compose_leg_to_ants_apply(template_to_pfa_compose)
    apply_leg = cell(1, numel(template_to_pfa_compose));
    for k = 1:numel(template_to_pfa_compose)
        entry = template_to_pfa_compose{k};
        if isstruct(entry) && isfield(entry, 'inverse') && entry.inverse
            apply_leg{k} = sprintf('[%s,1]', entry.path);
            continue;
        end
        apply_leg{k} = char(entry);
    end
end
