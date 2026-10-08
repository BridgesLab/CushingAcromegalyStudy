# apss.R — MR-APSS (Hu et al. 2022, PNAS; PMID 35787050) plus its latent-confounding terms.
#
# Uses the LDSC pair from ldsc.R (C and Omega identical to est_paras(), with jackknife). Instruments
# p < 5e-5 with Cor.SelectionBias = TRUE (winner's-curse correction), clumped r2 < 0.001 / 1 Mb.
# sanitise_mrdat()/tidy_apss() are copied from the lab's calcium-cholesterol robust_mr_helpers.R.
#
# Latent terms (plan Stage 1):
#   background slope  Omega_xy / Omega_xx  -> "upper-bound residual heritable confounding (may
#                     include causal signal from non-IV SNPs)", block-jackknife 95% CI
#   sample structure  C_xy / C_xx           -> reported separately; NOT a confounding estimate
# Same scale as the MR-APSS beta (SD outcome per SD exposure; see ldsc.R).

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

pluck_num <- function(x, ...) {
  for (nm in c(...)) {
    v <- x[[nm]]
    if (!is.null(v) && length(v) >= 1) {
      out <- suppressWarnings(as.numeric(v[1]))
      if (!is.na(out)) return(out)
    }
  }
  NA_real_
}

# MRAPSS() reads the threshold as unique(MRdat$Threshold) with no coercion; set it explicitly and
# coerce the numeric columns the EM relies on.
sanitise_mrdat <- function(MRdat, iv_threshold) {
  MRdat <- as.data.frame(MRdat)
  MRdat$Threshold <- as.numeric(iv_threshold)
  for (nm in intersect(c("b.exp", "b.out", "se.exp", "se.out", "pval.exp", "pval.out", "L2"), names(MRdat)))
    MRdat[[nm]] <- as.numeric(MRdat[[nm]])
  MRdat <- MRdat[stats::complete.cases(MRdat[, c("b.exp", "b.out", "se.exp", "se.out", "L2")]), , drop = FALSE]
  if (nrow(MRdat) < 4) stop("fewer than 4 instruments after sanitising; MRAPSS needs >= 4")
  MRdat
}

run_apss <- function(pair, assoc_id, exposure, outcome, cfg, bfile, plink2) {
  o <- orient_pair(pair, exposure)
  d <- as.data.table(o$dat)
  cand <- d[pval.exp < cfg$iv_threshold]
  idx <- plink_clump(data.table(SNP = cand$SNP, p = cand$pval.exp), bfile, cfg$iv_threshold,
                     cfg$clump_r2, cfg$clump_kb, plink2)
  att <- bind_rows(
    attr_row(assoc_id, "mrapss", "HapMap3 QC, merged with outcome, LD scores", nrow(d)),
    attr_row(assoc_id, "mrapss", paste0("p < ", cfg$iv_threshold), nrow(cand)),
    attr_row(assoc_id, "mrapss", sprintf("clump r2 < %s, %s kb", cfg$clump_r2, cfg$clump_kb),
             length(idx), setdiff(cand$SNP, idx)))
  MRdat <- sanitise_mrdat(cand[SNP %chin% idx], cfg$iv_threshold)
  fit <- MRAPSS::MRAPSS(MRdat, exposure = exposure, outcome = outcome, C = o$fit$C,
                        Omega = o$fit$Omega, Cor.SelectionBias = isTRUE(cfg$cor_selection_bias))
  b <- pluck_num(fit, "beta"); se <- pluck_num(fit, "beta.se")
  om <- jk_ratio(o$fit, \(xx, yy, xy) xy / xx, 1)
  cs <- jk_ratio(o$fit, \(xx, yy, xy) xy / xx, 2)
  row <- tibble(
    method = "MR-APSS", overlap_handling = "models overlap (LDSC C)",
    scale = "SD(outcome) per SD(exposure)",
    b = b, se = se, ci_lo = b - 1.96 * se, ci_hi = b + 1.96 * se, p = pluck_num(fit, "pvalue"),
    n_snp = nrow(MRdat),
    apss_n_valid_iv = if (!is.null(fit$post$Pi)) sum(as.numeric(fit$post$Pi)) else NA_real_,
    apss_pi0 = pluck_num(fit, "pi0"), apss_tau2 = pluck_num(fit, "tau.sq"),
    latent_label = "Omega_xy/Omega_xx: upper-bound residual heritable confounding (may include causal signal from non-IV SNPs)",
    latent = om[["est"]], latent_se = om[["se"]], latent_lo = om[["lo"]], latent_hi = om[["hi"]],
    sample_structure_slope = cs[["est"]], sample_structure_slope_lo = cs[["lo"]],
    sample_structure_slope_hi = cs[["hi"]],
    C11 = o$fit$C[1, 1], C22 = o$fit$C[2, 2], C12 = o$fit$C[1, 2],
    Omega11 = o$fit$Omega[1, 1], Omega22 = o$fit$Omega[2, 2], Omega12 = o$fit$Omega[1, 2],
    # The fields extracted from the MRAPSS object, for the log (plan: "exact object fields").
    fields_extracted = "beta, beta.se, pvalue, pi0, tau.sq, post$Pi; C/Omega from ldsc_gc_jk()")
  inst <- as_tibble(MRdat) |> transmute(SNP, effect_allele = A1, other_allele = A2, beta_exposure = b.exp,
                                        se_exposure = se.exp, p_exposure = pval.exp,
                                        beta_outcome = b.out, se_outcome = se.out)
  list(rows = bind_cols(meta_cols(assoc_id, exposure, outcome), row),
       instruments = inst |> mutate(assoc_id = assoc_id, instrument_set = "mrapss", .before = 1),
       attrition = att)
}
