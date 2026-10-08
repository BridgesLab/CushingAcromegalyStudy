# classical.R — univariable methods on the classical instrument set (p < 5e-8, r2 < 0.001 / 10 Mb).
#
#   reference ("assumes no overlap"):  IVW-MRE, IVW-FE, MR-Egger (+ intercept), weighted median,
#                                       weighted mode, MR-PRESSO
#   overlap-aware:                      MRBEE (IMRP, UV) with the LDSC error correlation;
#                                       GRAPPLE with cor.mat from LDSC (RAPS analog)
# Estimates are per unit of each GWAS's own beta (SD for UKB traits, log-OR for T2D).
# Adapted from the lab's AD pipeline (alzheimers/pipeline/R/classical.R).

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

# Null-SNP z-score correlation (MRBEE's own estimator), kept ONLY as a diagnostic against the LDSC
# error correlation that the analyses use.
zcor_null <- function(g_exp, g_out, p_min = 0.05, max_n = 500000, seed = 1) {
  m <- merge(g_exp[, .(SNP, ea, oa, zx = beta / se, px = p)],
             g_out[, .(SNP, ea_o = ea, oa_o = oa, zy = beta / se, py = p)], by = "SNP")
  m <- m[(ea == ea_o & oa == oa_o) | (ea == oa_o & oa == ea_o)]
  m[ea != ea_o, zy := -zy]
  m <- m[px > p_min & py > p_min]
  if (nrow(m) > max_n) { set.seed(seed); m <- m[sample(.N, max_n)] }
  stats::cor(m$zx, m$zy)
}

instrument_diagnostics <- function(dat) {
  bx <- dat$beta.exposure; sx <- dat$se.exposure; by <- dat$beta.outcome; sy <- dat$se.outcome
  k <- nrow(dat); n <- stats::median(dat$samplesize.exposure, na.rm = TRUE)
  w <- 1 / sy^2; b_ivw <- sum(w * bx * by) / sum(w * bx^2)
  Q <- sum(w * (by - b_ivw * bx)^2)
  y <- abs(bx); ws <- 1 / sx^2; ybar <- sum(ws * y) / sum(ws); Qgx <- sum(ws * (y - ybar)^2)
  z2 <- (bx / sx)^2; r2 <- sum(z2 / (z2 + n - 2))
  tibble(Q = Q, Q_df = k - 1, Q_p = stats::pchisq(Q, k - 1, lower.tail = FALSE),
         I2 = max(0, (Q - (k - 1)) / Q), I2_GX = max(0, (Qgx - (k - 1)) / Qgx),
         R2 = r2, mean_F = mean(z2), total_F = r2 * (n - k - 1) / ((1 - r2) * k))
}

steiger_z <- function(dat) {
  r2 <- function(b, s, n) { z2 <- (b / s)^2; z2 / (z2 + n - 2) }
  rx <- r2(dat$beta.exposure, dat$se.exposure, dat$samplesize.exposure)
  ry <- r2(dat$beta.outcome, dat$se.outcome, dat$samplesize.outcome)
  tibble(steiger_r2_exposure = sum(rx, na.rm = TRUE), steiger_r2_outcome = sum(ry, na.rm = TRUE),
         steiger_correct_direction = sum(rx, na.rm = TRUE) > sum(ry, na.rm = TRUE),
         steiger_n_snp_wrong = sum(ry > rx, na.rm = TRUE))
}

method_row <- function(method, b = NA_real_, se = NA_real_, p = NA_real_, n = NA_integer_, ...)
  tibble(method = method, b = as.numeric(b), se = as.numeric(se),
         p = if (is.na(p) && is.finite(b) && is.finite(se) && se > 0) 2 * stats::pnorm(-abs(b / se)) else as.numeric(p),
         n_snp = as.integer(n), ...)

# Weighted regression through the origin (IVW / MV-IVW). se_mode "mre" floors the residual SE at 1
# (MendelianRandomization::mr_ivw(model = "random")); "fe" fixes it at 1; "presso" leaves it.
ivw_core <- function(bx, by, sy, se_mode = "mre") {
  bx <- as.matrix(bx); w <- 1 / sy^2
  fit <- stats::lm(by ~ 0 + bx, weights = w)
  est <- stats::coef(fit); names(est) <- colnames(bx) %||% paste0("b", seq_len(ncol(bx)))
  sigma <- if (nrow(bx) > ncol(bx)) summary(fit)$sigma else 1
  scale <- switch(se_mode, fe = 1 / sigma, mre = 1 / min(1, sigma), presso = 1)
  V <- stats::vcov(fit) * scale^2; dimnames(V) <- list(names(est), names(est))
  list(est = est, vcov = V, Q = sum(w * (by - bx %*% est)^2), Q_df = nrow(bx) - ncol(bx), sigma = sigma)
}

# GRAPPLE, univariable or multivariable. bx/sx are matrices (one column per exposure); cor.mat is
# (exposures..., outcome). Instruments are already selected, so p.thres = 1 keeps every row.
fit_grapple <- function(bx, sx, by, sy, sel_p, cor_mat, loss = "tukey") {
  bx <- as.matrix(bx); sx <- as.matrix(sx)
  gd <- data.frame(SNP = seq_len(nrow(bx)))
  for (j in seq_len(ncol(bx))) { gd[[paste0("gamma_exp", j)]] <- bx[, j]; gd[[paste0("se_exp", j)]] <- sx[, j] }
  gd$gamma_out1 <- by; gd$se_out1 <- sy; gd$selection_pvals <- sel_p
  g <- GRAPPLE::grappleRobustEst(gd, p.thres = 1, cor.mat = cor_mat, loss.function = loss,
                                 diagnosis = FALSE, plot.it = FALSE)
  V <- as.matrix(g$beta.var)
  list(est = as.numeric(g$beta.hat), vcov = V, tau2 = as.numeric(g$tau2.hat))
}

run_uv_methods <- function(dat, Rxy, presso_nboot, grapple_loss, seed) {
  set.seed(seed)
  tsm <- function(code, label) {
    r <- tryCatch(suppressMessages(TwoSampleMR::mr(dat, method_list = code)), error = function(e) e)
    if (inherits(r, "error") || !nrow(r)) return(method_row(label, note = paste("failed:", conditionMessage(r %||% simpleError("no result")))))
    method_row(label, r$b[1], r$se[1], r$pval[1], r$nsnp[1])
  }
  core <- ivw_core(dat$beta.exposure, dat$beta.outcome, dat$se.outcome, "mre")
  egg <- tryCatch(TwoSampleMR::mr_pleiotropy_test(dat), error = function(e) NULL)
  rows <- list(
    method_row("IVW-MRE", core$est[[1]], sqrt(core$vcov[1, 1]), NA, nrow(dat), ivw_residual_se = core$sigma),
    tsm("mr_ivw_fe", "IVW-FE"),
    tsm("mr_egger_regression", "MR-Egger") |>
      mutate(egger_intercept = egg$egger_intercept %||% NA_real_, egger_intercept_p = egg$pval %||% NA_real_),
    tsm("mr_weighted_median", "Weighted median"),
    tsm("mr_weighted_mode", "Weighted mode"))

  pr <- if (nrow(dat) >= 4) tryCatch(suppressWarnings(MRPRESSO::mr_presso(
    BetaOutcome = "beta.outcome", BetaExposure = "beta.exposure", SdOutcome = "se.outcome",
    SdExposure = "se.exposure", OUTLIERtest = TRUE, DISTORTIONtest = TRUE,
    data = as.data.frame(dat), NbDistribution = presso_nboot, SignifThreshold = 0.05)),
    error = function(e) e) else simpleError("fewer than 4 SNPs")
  rows[[length(rows) + 1]] <- if (inherits(pr, "error")) method_row("MR-PRESSO", note = paste("failed:", conditionMessage(pr))) else {
    num <- function(x) suppressWarnings(as.numeric(sub("^<", "", as.character(x))))
    mm <- pr$`Main MR results`; oc <- mm[mm$`MR Analysis` == "Outlier-corrected", ]
    use <- if (nrow(oc) && is.finite(num(oc$`Causal Estimate`))) oc else mm[mm$`MR Analysis` == "Raw", ]
    idx <- pr$`MR-PRESSO results`$`Distortion Test`$`Outliers Indices`
    method_row("MR-PRESSO", num(use$`Causal Estimate`), num(use$Sd), num(use$`P-value`),
               nrow(dat) - if (is.numeric(idx)) length(idx) else 0L,
               presso_global_p = num(pr$`MR-PRESSO results`$`Global Test`$Pvalue),
               presso_n_outlier = if (is.numeric(idx)) length(idx) else 0L)
  }
  ref <- bind_rows(rows) |> mutate(overlap_handling = "assumes no overlap")

  mb <- tryCatch(suppressWarnings(MRBEE::MRBEE.IMRP.UV(
    by = dat$beta.outcome, bx = dat$beta.exposure, byse = dat$se.outcome, bxse = dat$se.exposure,
    Rxy = Rxy)), error = function(e) e)
  mb_row <- if (inherits(mb, "error")) method_row("MRBEE", note = paste("failed:", conditionMessage(mb))) else
    method_row("MRBEE", as.numeric(mb$theta)[1], sqrt(as.numeric(mb$vartheta)[1]), NA, nrow(dat),
               mrbee_n_pleiotropic = if (!is.null(mb$delta)) sum(abs(as.numeric(mb$delta)) > 1e-8) else NA_integer_)
  gr <- tryCatch(fit_grapple(dat$beta.exposure, dat$se.exposure, dat$beta.outcome, dat$se.outcome,
                             dat$pval.exposure, Rxy, grapple_loss), error = function(e) e)
  gr_row <- if (inherits(gr, "error")) method_row("GRAPPLE", note = paste("failed:", conditionMessage(gr))) else
    method_row("GRAPPLE", gr$est[1], sqrt(gr$vcov[1, 1]), NA, nrow(dat), grapple_tau2 = gr$tau2)
  bind_rows(ref, bind_rows(mb_row, gr_row) |> mutate(overlap_handling = "models overlap (LDSC error cor)")) |>
    mutate(scale = "per unit of GWAS beta", error_cor_used = Rxy[1, 2], .after = method)
}

analyse_classical <- function(inst_sel, g_exp, g_out, assoc_id, exposure, outcome, Rxy,
                              presso_nboot, grapple_loss, seed) {
  h <- harmonise_pair(inst_sel$inst, g_out, assoc_id, "classical")
  att <- bind_rows(inst_sel$attrition |> mutate(association = assoc_id), h$attrition)
  if (is.null(h$dat) || nrow(h$dat) < 3)
    return(list(rows = bind_cols(meta_cols(assoc_id, exposure, outcome),
                                 tibble(method = "all", note = "not run: < 3 harmonised SNPs")),
                instruments = NULL, attrition = att, dat = NULL))
  diag <- bind_cols(instrument_diagnostics(h$dat), steiger_z(h$dat),
                    tibble(zcor_null_snps = zcor_null(g_exp, g_out)))
  rows <- run_uv_methods(h$dat, Rxy, presso_nboot, grapple_loss, seed)
  list(rows = bind_cols(meta_cols(assoc_id, exposure, outcome), rows, diag),
       instruments = as_tibble(h$dat) |>
         transmute(assoc_id = assoc_id, instrument_set = "classical", SNP,
                   effect_allele = effect_allele.exposure, other_allele = other_allele.exposure,
                   beta_exposure = beta.exposure, se_exposure = se.exposure, p_exposure = pval.exposure,
                   beta_outcome = beta.outcome, se_outcome = se.outcome, p_outcome = pval.outcome),
       attrition = att, dat = h$dat)
}
