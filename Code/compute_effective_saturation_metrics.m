function metrics_table = compute_effective_saturation_metrics(preferred_mpm_models)
%COMPUTE_EFFECTIVE_SATURATION_METRICS Summary A_sat, S_eff, c_eff, t_eff (+ SDs).
%
% For preferred mono- or bi-exponential fits only (R_1, R_2*, MTsat × tissue).
% NULL / IY rows are omitted. Parameter SDs are propagated with first-order
% Gaussian error propagation assuming uncorrelated estimates.

    eligible_contrasts = ["R_1", "R_2*", "MTsat"];
    mono_model = "SES_M1_model";
    bi_model = "DES_M2_model";

    contrast_col = string(preferred_mpm_models.("MPM-Contrast"));
    model_col = string(preferred_mpm_models.Model);

    row_mask = ismember(contrast_col, eligible_contrasts) & ...
        ismember(model_col, [mono_model, bi_model]);
    fit_rows = preferred_mpm_models(row_mask, :);

    var_names = {'ROI', 'MPM-Contrast', 'Model', ...
        'A_sat', 'A_sat_sd', 'S_eff', 'S_eff_sd', ...
        'c_eff', 'c_eff_sd', 't_eff', 't_eff_sd'};

    if isempty(fit_rows)
        warning('compute_effective_saturation_metrics:NoEligibleRows', ...
            ['No mono/bi preferred models for R_1, R_2*, or MTsat. ', ...
             'Returning an empty EffectiveSaturation_Metrics table.']);
        metrics_table = empty_metrics_table(var_names);
        disp(metrics_table);
        return;
    end

    n_rows = height(fit_rows);
    roi = strings(n_rows, 1);
    mpm_contrast = strings(n_rows, 1);
    model_name = strings(n_rows, 1);
    A_sat = nan(n_rows, 1);
    A_sat_sd = nan(n_rows, 1);
    S_eff = nan(n_rows, 1);
    S_eff_sd = nan(n_rows, 1);
    c_eff = nan(n_rows, 1);
    c_eff_sd = nan(n_rows, 1);
    t_eff = nan(n_rows, 1);
    t_eff_sd = nan(n_rows, 1);

    for row_idx = 1:n_rows
        row = fit_rows(row_idx, :);
        roi(row_idx) = string(row.ROI);
        mpm_contrast(row_idx) = string(row.("MPM-Contrast"));
        model_name(row_idx) = string(row.Model);

        b0 = row.Model_offset;
        b0_sd = row.Model_offset_sd;
        A_s = row.Model_ShortRatio;
        A_s_sd = row.Model_ShortRatio_sd;
        tau_s = row.Model_ShortTime;
        tau_s_sd = row.Model_ShortTime_sd;

        switch string(row.Model)
            case mono_model
                [A_sat(row_idx), A_sat_sd(row_idx), S_eff(row_idx), S_eff_sd(row_idx), ...
                    c_eff(row_idx), c_eff_sd(row_idx), t_eff(row_idx), t_eff_sd(row_idx)] = ...
                    metrics_mono(b0, b0_sd, A_s, A_s_sd, tau_s, tau_s_sd);
            case bi_model
                A_l = row.Model_LongRatio;
                A_l_sd = row.Model_LongRatio_sd;
                tau_l = row.Model_LongTime;
                tau_l_sd = row.Model_LongTime_sd;
                [A_sat(row_idx), A_sat_sd(row_idx), S_eff(row_idx), S_eff_sd(row_idx), ...
                    c_eff(row_idx), c_eff_sd(row_idx), t_eff(row_idx), t_eff_sd(row_idx)] = ...
                    metrics_bi(b0, b0_sd, A_s, A_s_sd, tau_s, tau_s_sd, ...
                    A_l, A_l_sd, tau_l, tau_l_sd);
            otherwise
                % Should not occur after filtering; leave NaNs.
        end
    end

    metrics_table = table(roi, mpm_contrast, model_name, ...
        A_sat, A_sat_sd, S_eff, S_eff_sd, c_eff, c_eff_sd, t_eff, t_eff_sd, ...
        'VariableNames', var_names);
    disp(metrics_table);
end

function [A_sat, A_sat_sd, S_eff, S_eff_sd, c_eff, c_eff_sd, t_eff, t_eff_sd] = ...
    metrics_mono(b0, b0_sd, A_s, A_s_sd, tau_s, tau_s_sd)

    A_sat = A_s;
    A_sat_sd = A_s_sd;
    S_eff = b0 + A_sat;
    S_eff_sd = sqrt(b0_sd.^2 + A_sat_sd.^2);

    c_eff = 1 ./ tau_s;
    c_eff_sd = abs(tau_s_sd ./ (tau_s.^2));
    t_eff = tau_s;
    t_eff_sd = tau_s_sd;
end

function [A_sat, A_sat_sd, S_eff, S_eff_sd, c_eff, c_eff_sd, t_eff, t_eff_sd] = ...
    metrics_bi(b0, b0_sd, A_s, A_s_sd, tau_s, tau_s_sd, A_l, A_l_sd, tau_l, tau_l_sd)

    A_sat = A_s + A_l;
    A_sat_sd = sqrt(A_s_sd.^2 + A_l_sd.^2);
    S_eff = b0 + A_sat;
    S_eff_sd = sqrt(b0_sd.^2 + A_sat_sd.^2);

    u = A_s ./ tau_s + A_l ./ tau_l;
    c_eff = u ./ A_sat;

    dc_dAs = (A_sat ./ tau_s - u) ./ (A_sat.^2);
    dc_dAl = (A_sat ./ tau_l - u) ./ (A_sat.^2);
    dc_dtaus = -A_s ./ (tau_s.^2 .* A_sat);
    dc_dtaul = -A_l ./ (tau_l.^2 .* A_sat);

    c_eff_sd = sqrt( ...
        (dc_dAs .* A_s_sd).^2 + ...
        (dc_dAl .* A_l_sd).^2 + ...
        (dc_dtaus .* tau_s_sd).^2 + ...
        (dc_dtaul .* tau_l_sd).^2);

    t_eff = 1 ./ c_eff;
    t_eff_sd = abs(c_eff_sd ./ (c_eff.^2));
end

function metrics_table = empty_metrics_table(var_names)

    metrics_table = table( ...
        strings(0, 1), strings(0, 1), strings(0, 1), ...
        zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), ...
        zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), ...
        'VariableNames', var_names);
end
