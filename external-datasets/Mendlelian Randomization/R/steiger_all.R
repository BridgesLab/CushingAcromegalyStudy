# steiger_all.R — Steiger-filtering SENSITIVITY for every univariable association (added 2026-11-29).
#
# For each association, instruments that explain more variance in the outcome than in the exposure
# (TwoSampleMR::steiger_filtering) are dropped and the estimate refit. This tests whether an
# estimate is carried by instruments that act on the outcome first (reverse causation through the
# instruments). It is a sensitivity analysis: filtering selects SNPs on their outcome association
# and is sensitive to measurement error and winner's curse, so the primary results stay unfiltered.
#
# Binary traits: R2 on the LIABILITY scale (log-OR, EAF, ncase, ncontrol, prevalence K; config
# steiger_all). Continuous traits: R2 from b, se, N (scale-free, so raw-unit stress betas are fine).
# Each filter is repeated at K x prevalence_multipliers. CAD has no EAF: the other trait's EAF for
# the same aligned effect allele is used. SNPs Steiger cannot score are kept and counted.
#
# Generalises the T2D -> BMI analysis in R/steiger.R, which is left untouched (its targets and CSVs
# stay as they are). Own file, maps and config block: no existing target is rebuilt.

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

# Trait spec for one side of a Steiger comparison.
steiger_trait <- function(key, cfg_sa) {
  b <- cfg_sa$binary[[key]]
  if (is.null(b)) list(key = key, binary = FALSE)
  else list(key = key, binary = TRUE, ncase = b$ncase, ncontrol = b$ncontrol, prevalence = b$prevalence)
}

# Variance explained by each SNP in one trait.
#   continuous: z^2 / (z^2 + N - 2), scale-free. NOT TwoSampleMR's "SD" route (2 b^2 f(1-f)), which
#     assumes per-SD betas and inflates raw-unit traits (neuroticism points: x ~10; tenseness: x ~0.4).
#   binary: liability scale, TwoSampleMR::get_r_from_lor(log-OR, EAF, ncase, ncontrol, K).
snp_rsq <- function(b, se, n, eaf, s, k_mult) {
  if (!s$binary) { z2 <- (b / se)^2; return(list(r2 = z2 / (z2 + n - 2), n = n)) }
  r <- suppressWarnings(TwoSampleMR::get_r_from_lor(b, eaf, s$ncase, s$ncontrol, min(s$prevalence * k_mult, 0.95)))
  list(r2 = r^2, n = s$ncase + s$ncontrol)
}

# Per-SNP Steiger table for a harmonised TwoSampleMR frame. k_mult scales every binary prevalence.
# Direction: r2_exposure > r2_outcome. Test: difference of Fisher-z transformed correlations
# (independent samples), as in TwoSampleMR::mr_steiger.
steiger_snps <- function(dat, exposure, outcome, cfg_sa, k_mult = 1) {
  d <- as.data.frame(dat)
  eaf_x <- dplyr::coalesce(d$eaf.exposure, d$eaf.outcome)
  eaf_y <- dplyr::coalesce(d$eaf.outcome, d$eaf.exposure)
  rx <- snp_rsq(d$beta.exposure, d$se.exposure, d$samplesize.exposure, eaf_x, steiger_trait(exposure, cfg_sa), k_mult)
  ry <- snp_rsq(d$beta.outcome, d$se.outcome, d$samplesize.outcome, eaf_y, steiger_trait(outcome, cfg_sa), k_mult)
  zx <- atanh(sqrt(rx$r2)); zy <- atanh(sqrt(ry$r2))
  zd <- (zx - zy) / sqrt(1 / (rx$n - 3) + 1 / (ry$n - 3))
  tibble(SNP = d$SNP, k_mult = k_mult, rsq_exposure = rx$r2, rsq_outcome = ry$r2,
         steiger_dir = rx$r2 > ry$r2, steiger_p = 2 * stats::pnorm(-abs(zd)))
}

# Drop sets per prevalence multiplier. Multipliers only matter when a side is binary.
steiger_drop_sets <- function(dat, exposure, outcome, cfg_sa) {
  any_bin <- !is.null(cfg_sa$binary[[exposure]]) || !is.null(cfg_sa$binary[[outcome]])
  mults <- if (any_bin) unlist(cfg_sa$prevalence_multipliers) else 1
  st <- bind_rows(lapply(mults, \(m) steiger_snps(dat, exposure, outcome, cfg_sa, m)))
  sets <- setNames(lapply(mults, \(m) st$SNP[st$k_mult == m & st$steiger_dir %in% FALSE]),
                   paste0("steiger_K", mults))
  list(st = st, sets = sets, n_untestable = sum(is.na(st$steiger_dir[st$k_mult == 1])))
}

# Classical suite (IVW, Egger, median, mode, MR-PRESSO, MRBEE, GRAPPLE), refit on each filtered set.
# A filter that removes nothing copies the primary rows rather than refitting.
steiger_classical <- function(cl, assoc_id, exposure, outcome, Rxy, cfg_sa, presso_nboot, grapple_loss, seed) {
  ids <- tibble(assoc_id = assoc_id, exposure = exposure, outcome = outcome)
  dat <- cl$dat
  if (is.null(dat) || nrow(dat) < 3)
    return(list(rows = ids |> mutate(filter = "none", method = "all", note = "not run: < 3 primary SNPs"),
                flags = NULL))
  ds <- steiger_drop_sets(dat, exposure, outcome, cfg_sa)
  prim <- cl$rows |> filter(method != "all") |>
    select(any_of(c("method", "b", "se", "p", "n_snp")))
  rows <- bind_rows(lapply(names(ds$sets), \(nm) {
    drop <- ds$sets[[nm]]; keep <- dat[!dat$SNP %in% drop, ]
    base <- tibble(filter = nm, n_snp_primary = nrow(dat), n_snp_removed = length(drop),
                   n_snp_kept = nrow(keep), n_untestable = ds$n_untestable)
    if (!length(drop)) return(bind_cols(base, prim |> mutate(note = "no SNPs removed: equals primary")))
    if (nrow(keep) < 3) return(base |> mutate(method = "all", note = "not run: < 3 SNPs after filtering"))
    bind_cols(base, run_uv_methods(keep, Rxy, presso_nboot, grapple_loss, seed) |>
                select(any_of(c("method", "b", "se", "p", "n_snp", "note"))))
  }))
  if (!"note" %in% names(rows)) rows$note <- NA_character_
  rows <- rows |> left_join(prim |> transmute(method, b_primary = b, se_primary = se, p_primary = p), by = "method")
  list(rows = bind_cols(ids, rows), flags = ds$st |> mutate(assoc_id = assoc_id, .before = 1))
}

# MR-APSS refit on its own instrument set minus the primary-K Steiger flags, keeping the LDSC C and
# Omega from the primary fit (as apss_reverse_steiger in R/steiger.R).
steiger_mrapss <- function(apss_fit, pair, g_exp, g_out, assoc_id, exposure, outcome, cfg_sa, cfg_apss) {
  ids <- tibble(assoc_id = assoc_id, exposure = exposure, outcome = outcome, method = "MR-APSS",
                filter = "steiger_K1")
  snps <- apss_fit$instruments$SNP
  if (is.null(snps) || !length(snps)) return(ids |> mutate(note = "primary MR-APSS fit has no instruments"))
  h <- harmonise_pair(g_exp[SNP %chin% snps], g_out, assoc_id, "mrapss_steiger")
  st <- steiger_snps(h$dat, exposure, outcome, cfg_sa, 1)
  drop <- st$SNP[st$steiger_dir %in% FALSE]
  prim <- apss_fit$rows |> slice(1)
  base <- ids |> mutate(n_snp_primary = length(snps), n_snp_removed = length(drop),
                        n_untestable = sum(!snps %in% st$SNP) + sum(is.na(st$steiger_dir)),
                        b_primary = prim$b, se_primary = prim$se, p_primary = prim$p)
  if (!length(drop))
    return(base |> mutate(b = prim$b, se = prim$se, ci_lo = prim$ci_lo, ci_hi = prim$ci_hi, p = prim$p,
                          n_snp_kept = length(snps), note = "no SNPs removed: equals primary"))
  o <- orient_pair(pair, exposure)
  d <- as.data.table(o$dat)[SNP %chin% setdiff(snps, drop)]
  fit <- tryCatch({
    MRdat <- sanitise_mrdat(d, cfg_apss$iv_threshold)
    list(n = nrow(MRdat), f = MRAPSS::MRAPSS(MRdat, exposure = exposure, outcome = outcome, C = o$fit$C,
                                             Omega = o$fit$Omega,
                                             Cor.SelectionBias = isTRUE(cfg_apss$cor_selection_bias)))
  }, error = function(e) e)
  if (inherits(fit, "error")) return(base |> mutate(note = paste("refit failed:", conditionMessage(fit))))
  b <- pluck_num(fit$f, "beta"); se <- pluck_num(fit$f, "beta.se")
  base |> mutate(b = b, se = se, ci_lo = b - 1.96 * se, ci_hi = b + 1.96 * se, p = pluck_num(fit$f, "pvalue"),
                 n_snp_kept = fit$n, note = NA_character_)
}

# One row per association x method x filter, filtered estimate next to the primary one.
steiger_all_summary <- function(cl_rows, apss_rows, assoc) {
  bind_rows(cl_rows |> filter(method != "all"), apss_rows) |>
    left_join(assoc |> select(assoc_id, stage), by = "assoc_id") |>
    mutate(ci_lo = b - 1.96 * se, ci_hi = b + 1.96 * se,
           change = b - b_primary, sign_flip = sign(b) != sign(b_primary),
           status_change = case_when(p_primary < 0.05 & !(p < 0.05) ~ "lost significance",
                                     !(p_primary < 0.05) & p < 0.05 ~ "gained significance",
                                     is.na(b) ~ "not run",
                                     TRUE ~ "unchanged")) |>
    relocate(stage, assoc_id, exposure, outcome, method, filter, n_snp_primary, n_snp_removed, n_snp_kept,
             b_primary, b, change, ci_lo, ci_hi, p_primary, p, status_change) |>
    arrange(stage, assoc_id, method, filter)
}
