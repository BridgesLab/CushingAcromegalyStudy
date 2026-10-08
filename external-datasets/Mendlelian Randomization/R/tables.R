# tables.R — assemble per-stage results, Stage 2 arm verdicts, FDR across Stages 1-4, and the
# Stage 5 decision matrix.

suppressPackageStartupMessages({ library(dplyr); library(tidyr) })

CORE_METHODS <- c("CAUSE", "MR-APSS", "MRBEE")

# Columns some method families add; present (NA) even when that family has not run, e.g. CAUSE
# before the Great Lakes run.
ensure_cols <- function(d, chr = c("p_type", "latent_label", "note", "overlap_handling"),
                        num = c("ci_lo", "ci_hi", "latent", "latent_se", "latent_lo", "latent_hi",
                                "fraction_latent", "fraction_latent_lo", "fraction_latent_hi")) {
  for (c in setdiff(chr, names(d))) d[[c]] <- NA_character_
  for (c in setdiff(num, names(d))) d[[c]] <- NA_real_
  d
}

assemble_uv <- function(assoc, classical_rows, apss_rows, cause_rows) {
  bind_rows(classical_rows, apss_rows, cause_rows) |> ensure_cols() |> rename(method_note = note) |>
    left_join(assoc |> select(assoc_id, stage, note), by = "assoc_id") |>
    mutate(method_class = case_when(method %in% CORE_METHODS ~ "core (overlap-aware)",
                                    method == "GRAPPLE" ~ "sensitivity (overlap-aware)",
                                    TRUE ~ "reference (assumes no overlap)"),
           ci_lo = coalesce(ci_lo, b - 1.96 * se), ci_hi = coalesce(ci_hi, b + 1.96 * se),
           p_type = coalesce(p_type, "Wald / method's own")) |>
    relocate(stage, assoc_id, exposure, outcome, method, method_class, overlap_handling, scale, b, se,
             ci_lo, ci_hi, p, p_type, n_snp) |>
    arrange(stage, exposure, outcome, factor(method_class, c("core (overlap-aware)", "sensitivity (overlap-aware)",
                                                             "reference (assumes no overlap)")), method)
}

# Stage 2: each arm detected / equivalent to null / inconclusive. The verdict uses MR-APSS (SD/SD,
# the scale the bound is set on); every core method's detection is listed alongside.
arm_verdicts <- function(uv, equiv) {
  bound <- equiv$arm_sd_per_sd; z90 <- stats::qnorm(1 - equiv$alpha)
  uv |> filter(stage == 2) |>
    group_by(assoc_id, exposure, outcome) |>
    summarise(
      apss_b = b[method == "MR-APSS"][1], apss_se = se[method == "MR-APSS"][1],
      apss_lo = ci_lo[method == "MR-APSS"][1], apss_hi = ci_hi[method == "MR-APSS"][1],
      detected_by = paste(method[method %in% CORE_METHODS & (ci_lo > 0 | ci_hi < 0)], collapse = ", "),
      n_core_run = sum(method %in% CORE_METHODS & is.finite(b)), .groups = "drop") |>
    mutate(bound = bound %||% NA_real_,
           apss_lo90 = apss_b - z90 * apss_se, apss_hi90 = apss_b + z90 * apss_se,
           verdict = purrr::pmap_chr(list(apss_b, apss_lo, apss_hi, apss_lo90, apss_hi90, bound),
                                     \(b, l, h, l9, h9, bd) if (!is.finite(b)) "not run" else verdict_from(l, h, l9, h9, bd)))
}

# BH across every test in Stages 1-4: univariable rows with a p, plus the MVMR direct, stress|BMI
# and indirect terms (Monte Carlo p).
fdr_table <- function(uv, med) {
  a <- uv |> filter(is.finite(p)) |>
    transmute(stage, test = paste(exposure, "->", outcome), method, term = "univariable", p)
  m <- med |> filter(status == "run") |>
    select(mvmr_id, family, direct_mc_p, my_mc_p, indirect_mc_p) |>
    pivot_longer(ends_with("_mc_p"), names_to = "term", values_to = "p") |>
    transmute(stage = if_else(term == "my_mc_p", 4L, 3L), test = mvmr_id, method = family,
              term = recode(term, direct_mc_p = "BMI direct | stress", my_mc_p = "stress direct | BMI",
                            indirect_mc_p = "indirect via stress"), p)
  # Stages 1-4 are the plan's FDR family; exploratory stage-6 rows are corrected separately.
  bind_rows(a, m) |>
    mutate(fdr_family = if_else(stage <= 4, "plan (stages 1-4)", "exploratory (stage 6)")) |>
    group_by(fdr_family) |> mutate(p_fdr = stats::p.adjust(p, "BH")) |> ungroup() |> arrange(fdr_family, p)
}

# Stage 5 interpretation matrix, per stress trait, on the primary (MRBEE MVMR) family.
# A stress term from an MVMR whose conditional F for stress is <= f_min is weak-instrument-biased
# (towards the confounded association), so it cannot support a "non-null" reading: it is read as
# underpowered, whatever its interval.
decision_matrix <- function(arms, med, stress_traits, f_min = 10) {
  lapply(stress_traits, \(s) {
    r <- med |> filter(mediator == s, family == "MRBEE")
    a <- arms |> filter(outcome == s)
    sd <- r$stress_direct_verdict %||% NA_character_; iv <- r$indirect_verdict %||% NA_character_
    weak <- !isTRUE(r$cond_F_m > f_min)
    # "detected but negligible" counts as no meaningful effect (NULL_LIKE, mvmr.R).
    sd_null <- isTRUE(sd %in% NULL_LIKE); iv_null <- isTRUE(iv %in% NULL_LIKE)
    arm_det <- any(a$verdict == "detected"); arm_null <- all(a$verdict %in% NULL_LIKE)
    reading <- case_when(
      length(sd) == 0 || is.na(sd) ~ "not run",
      weak ~ sprintf("Inconclusive / underpowered: conditional F for stress = %.1f (<= %s), so stress terms are weak-instrument-limited; decide whether to pursue better stress instruments first",
                     r$cond_F_m, f_min),
      sd == "detected" ~ "Stress acts as common cause/mediator; revisit hypothesis before modification work",
      sd_null & iv_null & !arm_det & arm_null ~
        "Consistent with modifier (or irrelevant); stratification relatively safe -> consider factorial MR + residual stratification in UKB",
      sd_null & iv_null & arm_det ~
        "Modifier still possible; stratification needs residual/doubly-ranked methods because of collider risk",
      TRUE ~ "Inconclusive / underpowered; decide whether to pursue better stress instruments first")
    tibble(stress_trait = s, stress_direct = sd, indirect = iv,
           arms = paste(paste0(a$exposure, "->", a$outcome, ": ", a$verdict), collapse = "; "),
           cond_F_stress = r$cond_F_m %||% NA_real_, reading = reading)
  }) |> bind_rows()
}

# Stage 4 latent-confounding link: BMI -> T2D latent terms (Stage 1) next to the change in the BMI
# coefficient when stress enters the MVMR. Compared on the scale-free fraction.
latent_link <- function(uv, med) {
  s1 <- uv |> filter(assoc_id == "bmi__t2d", method %in% c("CAUSE", "MR-APSS")) |>
    transmute(method, latent, latent_lo, latent_hi,
              latent_fraction = if_else(method == "CAUSE", fraction_latent, latent / (b + latent)),
              b)
  m <- med |> filter(status == "run") |>
    select(mvmr_id, mediator, family, alone_b, direct_b, bmi_change_b, bmi_change_mc_lo, bmi_change_mc_hi,
           bmi_change_frac_mc_median, bmi_change_frac_mc_lo, bmi_change_frac_mc_hi)
  list(stage1_latent = s1, bmi_change = m)
}

# Verdicts at multiples of every bound (config equivalence$sensitivity_multipliers), so no verdict
# rests on the exact bound chosen. Arms from the MR-APSS normal approximation; indirect and stress
# direct from the MRBEE Monte Carlo draws, with the stress bound converted to raw units per trait.
bound_sensitivity <- function(uv, med, draws, equiv) {
  mult <- unlist(equiv$sensitivity_multipliers %||% c(0.5, 1, 2)); z90 <- stats::qnorm(1 - equiv$alpha)
  arms <- uv |> filter(stage == 2, method == "MR-APSS")
  a <- tidyr::expand_grid(arms |> select(assoc_id, b, se, ci_lo, ci_hi), multiplier = mult) |>
    mutate(term = "Stage 2 arm (MR-APSS, SD/SD)", test = assoc_id, bound = equiv$arm_sd_per_sd * multiplier,
           verdict = purrr::pmap_chr(list(ci_lo, ci_hi, b - z90 * se, b + z90 * se, bound), verdict_from)) |>
    select(term, test, multiplier, bound, verdict)
  sdm <- med |> filter(family == "MRBEE", status == "run") |> select(mvmr_id, stress_sd_used)
  d <- draws |> filter(family == "MRBEE") |> left_join(sdm, by = "mvmr_id")
  m <- tidyr::expand_grid(mvmr_id = unique(d$mvmr_id), multiplier = mult,
                          term = c("Stage 3 indirect (log-OR/SD BMI)", "Stage 4 stress direct | BMI (raw units)")) |>
    mutate(bound = purrr::pmap_dbl(list(mvmr_id, multiplier, term), \(id, k, t)
             if (startsWith(t, "Stage 3")) equiv$indirect * k
             else equiv$stress_direct_per_sd * k / sdm$stress_sd_used[sdm$mvmr_id == id]),
           verdict = purrr::pmap_chr(list(mvmr_id, term, bound), \(id, t, bd) {
             x <- d[d$mvmr_id == id, ]
             verdict_draws(if (startsWith(t, "Stage 3")) x$indirect else x$my, bd, equiv$alpha)
           }), test = mvmr_id) |>
    select(term, test, multiplier, bound, verdict)
  bind_rows(a, m)
}
