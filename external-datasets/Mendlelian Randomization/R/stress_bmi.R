# stress_bmi.R — Stage 9 (added 2026-11-29): stress -> BMI -> outcome.
#
# The reverse decomposition of the Stage 3/7 MVMR. There, BMI is the exposure and stress the
# mediator (does obesity act through stress?). Here stress is the exposure and BMI the mediator
# (does stress act through obesity?). analyse_mediation() is generic in X and M, so with
# X = stress and M = BMI it returns:
#   total    stress -> Y                (classical_<stress>__<y>)
#   xm       stress -> BMI              (classical_<stress>__bmi, Stage 6)
#   direct   stress -> Y | BMI          (MVMR)
#   my       BMI -> Y | stress          (MVMR)
#   indirect xm * my = stress -> BMI -> Y
# All stress quantities are per raw stress unit in analyse_mediation(); the summary converts them
# to per SD of stress with the trait's implied SD (scale_check).
#
# Own file, maps and config block (config.yml stress_via_bmi), so no Stage 0-8 target rebuilds.

suppressPackageStartupMessages({ library(dplyr); library(tidyr) })

sb_table <- function(cfg) {
  tidyr::expand_grid(exposure = unlist(cfg$stress_traits), outcome = unlist(cfg$stress_via_bmi$outcomes)) |>
    transmute(id = paste0(exposure, "_bmi__", outcome), exposure, mediator = "bmi", outcome)
}

# Bound on stress -> BMI -> Y, per SD of stress:
#   max(arm_sd x |BMI -> Y| (MRBEE total), floor)
# i.e. the outcome effect carried by a stress -> BMI change of arm_sd SD/SD, the Stage 2 threshold
# below which a stress-BMI arm is too small to matter (R2 < 0.25%). Returned in raw stress units
# for analyse_mediation() (indirect), with the per-SD value kept for reporting. The stress-direct
# bound is deliberately not passed (that verdict is computed on the direct term in sb_row()).
sb_equiv <- function(cl_bmi_y, sb, equiv_ext, type_y, sd_x) {
  tot <- cl_bmi_y$rows |> filter(method == "MRBEE") |> slice(1)
  b <- if (nrow(tot)) tot$b else NA_real_
  binary <- identical(type_y, "binary")
  floor_ <- if (binary) sb$indirect_floor_binary else sb$indirect_floor_continuous
  per_sd <- max(sb$indirect_arm_sd * abs(b), floor_, na.rm = TRUE)
  list(alpha = equiv_ext$alpha, indirect = per_sd / sd_x, indirect_per_sd = per_sd,
       indirect_floor_used = isTRUE(per_sd == floor_), bmi_y_mrbee_b = b,
       sensitivity_multipliers = unlist(equiv_ext$sensitivity_multipliers),
       stress_direct_per_sd = NULL,
       direct_per_sd = if (binary) equiv_ext$ext_stress_direct_per_sd_binary
                       else equiv_ext$ext_stress_direct_per_sd_continuous)
}

# One summary row per stress trait x outcome (MRBEE family, primary), per SD of stress.
sb_row <- function(med, eqv, sd_x, cond_f_min) {
  r <- med$rows |> filter(family == "MRBEE") |> slice(1)
  ids <- r |> transmute(mvmr_id, stress_trait = exposure, outcome)
  if (!nrow(r) || r$status != "run") return(ids |> mutate(status = r$status))
  d <- med$draws |> filter(family == "MRBEE")
  qs <- function(x, k) stats::quantile(x, c(0.5, 0.025, 0.975), na.rm = TRUE) * k
  num <- function(x, nm, k = sd_x) { v <- qs(x, k); setNames(as.list(unname(v)), paste0(nm, c("", "_lo", "_hi"))) }
  sens <- vapply(eqv$sensitivity_multipliers, \(m) verdict_draws(d$indirect, eqv$indirect * m, eqv$alpha), "")
  ids |> mutate(
    status = "run", scale_y = if (is.finite(eqv$bmi_y_mrbee_b)) "log-OR or SD of outcome" else NA_character_,
    stress_sd = sd_x,
    !!!num(d$total, "total"), total_p = r$total_mc_p,
    !!!num(d$direct, "direct_given_bmi"), direct_p = r$direct_mc_p,
    direct_bound = eqv$direct_per_sd,
    direct_verdict = verdict_draws(d$direct, eqv$direct_per_sd / sd_x, eqv$alpha),
    !!!num(d$xm, "stress_to_bmi"), stress_to_bmi_p = r$xm_mc_p,
    !!!num(d$my, "bmi_given_stress", 1),
    !!!num(d$indirect, "via_bmi"), via_bmi_p = r$indirect_mc_p,
    via_bmi_bound = eqv$indirect_per_sd, via_bmi_bound_floor = eqv$indirect_floor_used,
    via_bmi_verdict = r$indirect_verdict,
    via_bmi_verdict_half = sens[eqv$sensitivity_multipliers == 0.5][1],
    via_bmi_verdict_double = sens[eqv$sensitivity_multipliers == 2][1],
    proportion_via_bmi = r$proportion_mc_median, gate_summary = r$gate_summary,
    cond_F_stress = r$cond_F_x, cond_F_bmi = r$cond_F_m,
    underpowered_stress = !isTRUE(r$cond_F_x > cond_f_min))
}

# BH-FDR across the Stage 9 tests (via-BMI and direct | BMI terms), its own family.
fdr_stress_bmi <- function(s) {
  s |> filter(status == "run") |>
    select(mvmr_id, stress_trait, outcome, via_bmi_p, direct_p) |>
    pivot_longer(c(via_bmi_p, direct_p), names_to = "term", values_to = "p") |>
    mutate(term = recode(term, via_bmi_p = "stress -> BMI -> Y", direct_p = "stress direct | BMI"),
           fdr_family = "stress via BMI (stage 9)", p_fdr = stats::p.adjust(p, "BH")) |>
    arrange(p)
}
