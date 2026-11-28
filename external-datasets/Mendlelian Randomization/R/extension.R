# extension.R — Stage 7 outcome extension (added 2026-11-27): BMI and stress -> CAD, stroke,
# hypertension, MASLD, depression, heel eBMD and fractures, using the Stage 1-4 machinery unchanged.
#
# Kept in its own file, with its own functions, so that the Stage 0-6 targets keep their exact
# commands and dependencies: adding outcomes rebuilds nothing that was already run (including the
# Great Lakes CAUSE fits).

suppressPackageStartupMessages({ library(data.table); library(dplyr); library(tidyr) })

# ---- read -------------------------------------------------------------------------------------
# load_gwas(), plus an optional linear -> log-OR conversion. mu: case fraction for a binary GWAS
# whose betas are on the 0/1 linear scale (BOLT-LMM, e.g. ieu-b-5144 "beta_bolt"). beta and se are
# multiplied by 1 / (mu (1 - mu)) (Lloyd-Jones et al. 2018, Genetics; accurate for the small per-SNP
# effects used here), so z and p are unchanged and z-based methods (MR-APSS, CAUSE) are unaffected.
load_gwas_ext <- function(path, key, n, ref_snps, qc_cfg, mu = NA_real_) {
  d <- load_gwas(path, key, n, ref_snps, qc_cfg)
  if (is.finite(mu)) {
    k <- 1 / (mu * (1 - mu)); qc <- attr(d, "qc_log")
    d[, `:=`(beta = beta * k, se = se * k)]
    setattr(d, "qc_log", qc |> mutate(note = paste(na.omit(c(note, sprintf(
      "beta/se converted linear -> log-OR (mu = %.4f, x %.3f)", mu, k))), collapse = "; ")))
  }
  d
}

# ---- outcome-specific equivalence bounds ------------------------------------------------------
# Set 2026-11-27, before any extension outcome was analysed (config.yml equivalence: ext_*).
#   indirect  = max(fraction x |total BMI -> Y| (MRBEE point estimate), floor)
#   stress direct | BMI = per SD of stress; analyse_mediation() converts it to raw stress units.
# Returns an `equiv` list for analyse_mediation() with these two entries replaced.
ext_equiv <- function(cl_total, equiv, type_y) {
  tot <- cl_total$rows |> filter(method == "MRBEE") |> slice(1)
  b <- if (nrow(tot)) tot$b else NA_real_
  binary <- identical(type_y, "binary")
  floor_ <- if (binary) equiv$ext_indirect_floor_binary else equiv$ext_indirect_floor_continuous
  e <- equiv
  e$indirect <- max(equiv$ext_indirect_fraction * abs(b), floor_, na.rm = TRUE)
  e$stress_direct_per_sd <- if (binary) equiv$ext_stress_direct_per_sd_binary
                            else equiv$ext_stress_direct_per_sd_continuous
  e$total_mrbee_b <- b
  e$indirect_floor_used <- isTRUE(e$indirect == floor_)
  e
}

# ---- tables -----------------------------------------------------------------------------------
# One row per outcome x stress trait: BMI -> Y (core methods), stress -> Y univariable (MR-APSS,
# CAUSE), and the BMI + stress MVMR (MRBEE, primary family) with its verdicts.
outcome_summary <- function(uv, med, ds) {
  get_row <- function(a, m) uv |> filter(assoc_id == !!a, method == !!m) |> slice(1)
  fmt <- function(r) if (!nrow(r) || !is.finite(r$b)) NA_character_ else
    sprintf("%.3f (%.3f, %.3f)", r$b, r$ci_lo, r$ci_hi)
  med |> filter(family == "MRBEE") |>
    rowwise() |>
    mutate(
      outcome_label = ds$label[ds$key == outcome], outcome_type = ds$type[ds$key == outcome],
      bmi_y_MRBEE = fmt(get_row(paste0("bmi__", outcome), "MRBEE")),
      bmi_y_MRAPSS = fmt(get_row(paste0("bmi__", outcome), "MR-APSS")),
      bmi_y_CAUSE = fmt(get_row(paste0("bmi__", outcome), "CAUSE")),
      stress_y_MRAPSS = fmt(get_row(paste0(mediator, "__", outcome), "MR-APSS")),
      stress_y_CAUSE = fmt(get_row(paste0(mediator, "__", outcome), "CAUSE")),
      stress_y_MRBEE_raw = fmt(get_row(paste0(mediator, "__", outcome), "MRBEE"))) |>
    ungroup() |>
    transmute(outcome, outcome_label, outcome_type, stress_trait = mediator, status,
              bmi_y_MRBEE, bmi_y_MRAPSS, bmi_y_CAUSE, stress_y_MRAPSS, stress_y_CAUSE, stress_y_MRBEE_raw,
              mvmr_direct = sprintf("%.3f (%.3f, %.3f)", direct_mc_median, direct_mc_lo, direct_mc_hi),
              mvmr_indirect = sprintf("%.4f (%.4f, %.4f)", indirect_mc_median, indirect_mc_lo, indirect_mc_hi),
              indirect_bound, indirect_verdict,
              stress_direct_raw = sprintf("%.3f (%.3f, %.3f)", my_mc_median, my_mc_lo, my_mc_hi),
              stress_direct_bound_raw, stress_direct_verdict, cond_F_x, cond_F_m,
              underpowered_stress = !(cond_F_m > 10), mvmr_Q_p, n_snp_mvmr)
}

# Verdicts at multiples of each row's own bounds (indirect, stress direct), from the MRBEE draws.
bound_sensitivity_ext <- function(med, draws, equiv) {
  mult <- unlist(equiv$sensitivity_multipliers %||% c(0.5, 1, 2))
  b <- med |> filter(family == "MRBEE", status == "run") |>
    select(mvmr_id, indirect_bound, stress_direct_bound_raw)
  d <- draws |> filter(family == "MRBEE")
  tidyr::expand_grid(b, multiplier = mult, term = c("indirect via stress", "stress direct | BMI (raw units)")) |>
    mutate(bound = if_else(term == "indirect via stress", indirect_bound, stress_direct_bound_raw) * multiplier,
           verdict = purrr::pmap_chr(list(mvmr_id, term, bound), \(id, t, bd) {
             x <- d[d$mvmr_id == id, ]
             verdict_draws(if (t == "indirect via stress") x$indirect else x$my, bd, equiv$alpha)
           })) |>
    transmute(term, test = mvmr_id, multiplier, bound, verdict)
}

# BH-FDR for the extension families, kept apart from the Stage 1-4 plan family so the T2D
# results are unchanged: stage 7 (outcome extension: univariable + MVMR terms) and stage 8
# (exploratory reverse direction).
fdr_extension <- function(uv, med) {
  a <- uv |> filter(stage %in% c(7, 8), is.finite(p)) |>
    transmute(stage, test = paste(exposure, "->", outcome), method, term = "univariable", p)
  m <- med |> filter(status == "run") |>
    select(mvmr_id, family, direct_mc_p, my_mc_p, indirect_mc_p) |>
    pivot_longer(ends_with("_mc_p"), names_to = "term", values_to = "p") |>
    transmute(stage = 7L, test = mvmr_id, method = family,
              term = recode(term, direct_mc_p = "BMI direct | stress", my_mc_p = "stress direct | BMI",
                            indirect_mc_p = "indirect via stress"), p)
  bind_rows(a, m) |>
    mutate(fdr_family = if_else(stage == 7, "outcome extension (stage 7)", "exploratory reverse (stage 8)")) |>
    group_by(fdr_family) |> mutate(p_fdr = stats::p.adjust(p, "BH")) |> ungroup() |> arrange(fdr_family, p)
}
