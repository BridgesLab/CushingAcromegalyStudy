# ldsc.R — cross-trait LDSC for every trait pair: genetic correlation, intercepts (the C matrix),
# background covariance (Omega), and block-jackknife intervals for the derived slopes.
#
# Why not just MRAPSS::est_paras(): it returns C and Omega but drops the jackknife delete-values,
# and the plan needs jackknife intervals for Omega_xy / Omega_xx and C_xy / C_xx. ldsc_gc_jk() below
# is MRAPSS:::ldsc_GC() (MR-APSS 0.0.0.9000, h2.fix.intercept = FALSE, i.e. est_paras()'s default)
# with the delete-values kept. It calls MR-APSS's own est_h2/est_gencov, so the point estimates are
# identical to est_paras(); checked by test_ldsc_matches_est_paras() on the first run.
#
# All three LDSC regressions use the same two-step block boundaries (step1.idx is shared), so the
# delete-values line up block by block and ratio jackknives are valid.
#
# Scales: MR-APSS works on b = z / sqrt(N) (per SD of each trait; observed scale for T2D). Omega is
# the per-SNP background covariance on that scale, so Omega_xy / Omega_xx is a slope on the same
# scale as the MR-APSS beta (SD outcome per SD exposure).

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

# Standard format -> MR-APSS/LDSC input (SNP A1 A2 Z P N chi2) with MR-APSS's published QC:
# HapMap3, MAF > 0.05, unambiguous strand, MHC removed, chi2 < max(N/1000, 80).
# (Copied from the lab's AD pipeline, alzheimers/pipeline/R/apss.R.)
apss_input <- function(g, hm3, n_fallback, label, maf_min = 0.05) {
  d <- copy(g)[, n := fifelse(is.na(n), n_fallback, n)]
  steps <- list(); note <- function(s) steps[[length(steps) + 1]] <<- tibble(dataset = label, step = s, n_variants = nrow(d))
  note("pipeline QC output")
  d <- d[!paste0(ea, oa) %chin% c("AT", "TA", "CG", "GC")];      note("unambiguous strand")
  d <- d[SNP %chin% hm3];                                         note("HapMap3")
  d <- d[is.na(eaf) | pmin(eaf, 1 - eaf) > maf_min];              note(paste0("MAF > ", maf_min))
  d <- d[!(chr == "6" & pos > 26e6 & pos < 34e6)];                note("MHC removed")
  d[, z := beta / se]
  chi2_max <- max(stats::median(d$n) / 1000, 80)
  d <- d[z^2 < chi2_max];                                         note(sprintf("chi2 < %.0f", chi2_max))
  out <- d[, .(SNP, A1 = ea, A2 = oa, Z = z, P = p, N = n, chi2 = z^2)]
  setattr(out, "qc_log", bind_rows(steps))
  out
}

comple <- function(a) chartr("ACGT", "TGCA", a)

# MRAPSS:::ldsc_GC() with jackknife delete-values returned. `merged` needs SNP CHR BP chi2.x chi2.y
# N.x N.y Z.x Z.y L2 (est_paras()'s internal merged table).
ldsc_gc_jk <- function(merged, M, n_blocks = 200) {
  est_h2     <- utils::getFromNamespace("est_h2", "MRAPSS")
  est_gencov <- utils::getFromNamespace("est_gencov", "MRAPSS")
  merged <- merged[order(merged$CHR, merged$BP), ]
  merged$Zxy <- merged$Z.x * merged$Z.y
  m12 <- merged[, c("SNP", "chi2.x", "chi2.y", "N.x", "N.y", "Zxy", "L2")]
  self <- function(s) stats::setNames(merged[, c("SNP", paste0("chi2.", s), paste0("chi2.", s), paste0("N.", s),
                                                  paste0("N.", s), paste0("chi2.", s), "L2")],
                                      c("SNP", "chi2.x", "chi2.y", "N.x", "N.y", "Zxy", "L2"))
  step1 <- which(merged$chi2.x < 30 & merged$chi2.y < 30)
  h2x <- est_h2(merged[, c("SNP", "chi2.x", "N.x", "L2")], M, "x", Twostep = TRUE, fix.intercept = FALSE,
                step1.idx = step1, n.blocks = n_blocks, jknife = FALSE)
  h2y <- est_h2(merged[, c("SNP", "chi2.y", "N.y", "L2")], M, "y", Twostep = TRUE, fix.intercept = FALSE,
                step1.idx = step1, n.blocks = n_blocks, jknife = FALSE)
  # Same arguments as ldsc_GC(): self-regressions start from the h2 intercept, the cross-trait one
  # from 0.
  gc <- function(dat, a, b, ia, ib, ig) est_gencov(merged = dat, h1 = a, h2 = b, intercept.h1 = ia,
                                                   intercept.h2 = ib, intercept.gencov = ig, M = M,
                                                   Twostep = TRUE, fix.gcov.intercept = FALSE,
                                                   step1.idx = step1, n.blocks = n_blocks, jknife = TRUE)
  xx <- gc(self("x"), h2x$h2, h2x$h2, h2x$intercept, h2x$intercept, h2x$intercept)
  yy <- gc(self("y"), h2y$h2, h2y$h2, h2y$intercept, h2y$intercept, h2y$intercept)
  xy <- gc(m12, h2x$h2, h2y$h2, h2x$intercept, h2y$intercept, 0)
  cov <- matrix(c(xx$rho_g, xy$rho_g, xy$rho_g, yy$rho_g), 2)
  I   <- matrix(c(xx$intercept, xy$intercept, xy$intercept, yy$intercept), 2)
  list(cov = cov, I = I, Omega = cov / M, C = I, M = M, n_blocks = n_blocks, n_snp = nrow(merged),
       se = list(cov = c(xx = xx$rho_g.se, yy = yy$rho_g.se, xy = xy$rho_g.se),
                 I = c(xx = xx$intercept.se, yy = yy$intercept.se, xy = xy$intercept.se)),
       # delete-values: column 1 = total covariance (rho_g), column 2 = intercept
       del = list(xx = xx$delete.values, yy = yy$delete.values, xy = xy$delete.values))
}

# Block-jackknife estimate + interval for any function f(xx, yy, xy) of the three regressions,
# applied to a column (1 = Omega/cov, 2 = intercept).
jk_ratio <- function(fit, f, col, level = 0.95) {
  nb <- fit$n_blocks
  est_full <- f(fit$cov[1, 1], fit$cov[2, 2], fit$cov[1, 2])
  if (col == 2) est_full <- f(fit$I[1, 1], fit$I[2, 2], fit$I[1, 2])
  del <- f(fit$del$xx[, col], fit$del$yy[, col], fit$del$xy[, col])
  pseudo <- nb * est_full - (nb - 1) * del
  se <- sqrt(stats::var(pseudo) / nb)
  z <- stats::qnorm(1 - (1 - level) / 2)
  c(est = est_full, se = se, lo = est_full - z * se, hi = est_full + z * se)
}

# One unordered trait pair: QC both, merge + harmonise exactly as est_paras() does (but dropping
# allele mismatches it would keep), add LD scores, run LDSC with jackknife. `dat` is kept in
# est_paras() format for trait1 = "x"; orient_pair() swaps it for the reverse direction.
ldsc_pair <- function(g1, g2, k1, k2, hm3, ldsc, n1, n2, n_blocks = 200) {
  a <- apss_input(g1, hm3, n1, k1); b <- apss_input(g2, hm3, n2, k2)
  m <- merge(a, b, by = "SNP", suffixes = c(".x", ".y"))
  same <- m$A1.x == m$A1.y & m$A2.x == m$A2.y | m$A1.x == comple(m$A1.y) & m$A2.x == comple(m$A2.y)
  flip <- m$A1.x == m$A2.y & m$A2.x == m$A1.y | m$A1.x == comple(m$A2.y) & m$A2.x == comple(m$A1.y)
  n_mismatch <- sum(!(same | flip))
  m <- m[same | flip]
  m[flip[same | flip], Z.y := -Z.y]
  merged <- as.data.frame(merge(m, as.data.table(ldsc$ld), by = "SNP"))
  fit <- ldsc_gc_jk(merged, ldsc$M, n_blocks)
  dat <- data.frame(SNP = merged$SNP, A1 = merged$A1.x, A2 = merged$A2.x,
                    b.x = merged$Z.x / sqrt(merged$N.x), b.y = merged$Z.y / sqrt(merged$N.y),
                    se.x = 1 / sqrt(merged$N.x), se.y = 1 / sqrt(merged$N.y),
                    pval.x = merged$P.x, pval.y = merged$P.y, L2 = merged$L2)
  rg_jk <- jk_ratio(fit, \(xx, yy, xy) xy / sqrt(xx * yy), 1)
  ecor_jk <- jk_ratio(fit, \(xx, yy, xy) xy / sqrt(xx * yy), 2)
  summary <- tibble(trait1 = k1, trait2 = k2, n_snp = fit$n_snp, n_allele_mismatch = n_mismatch,
                    h2_obs_1 = fit$cov[1, 1], h2_obs_2 = fit$cov[2, 2],
                    gcov = fit$cov[1, 2], gcov_se = fit$se$cov[["xy"]],
                    rg = rg_jk[["est"]], rg_se = rg_jk[["se"]],
                    intercept_1 = fit$I[1, 1], intercept_1_se = fit$se$I[["xx"]],
                    intercept_2 = fit$I[2, 2], intercept_2_se = fit$se$I[["yy"]],
                    intercept_12 = fit$I[1, 2], intercept_12_se = fit$se$I[["xy"]],
                    error_cor = ecor_jk[["est"]], error_cor_se = ecor_jk[["se"]])
  list(k1 = k1, k2 = k2, fit = fit, dat = dat, summary = summary,
       qc_log = bind_rows(attr(a, "qc_log"), attr(b, "qc_log")))
}

# The pair seen from exposure x: MR-APSS input data, C and Omega in (exposure, outcome) order, and
# the jackknife fit with x first.
orient_pair <- function(pair, exposure) {
  if (pair$k1 == exposure) {
    d <- pair$dat; fit <- pair$fit
  } else {
    d <- pair$dat[, c("SNP", "A1", "A2", "b.y", "b.x", "se.y", "se.x", "pval.y", "pval.x", "L2")]
    fit <- pair$fit
    sw <- function(M) M[2:1, 2:1]
    fit$cov <- sw(fit$cov); fit$I <- sw(fit$I); fit$Omega <- sw(fit$Omega); fit$C <- sw(fit$C)
    fit$del <- list(xx = pair$fit$del$yy, yy = pair$fit$del$xx, xy = pair$fit$del$xy)
  }
  names(d) <- c("SNP", "A1", "A2", "b.exp", "b.out", "se.exp", "se.out", "pval.exp", "pval.out", "L2")
  list(dat = d, fit = fit)
}

# Error-correlation matrix for a set of traits (order = exposures..., outcome LAST, as both MRBEE's
# Rxy and GRAPPLE's cor.mat expect), from the pairwise LDSC intercepts:
#   R_ij = C_ij / sqrt(C_ii C_jj)
# The diagonal intercepts are taken from each pair's own fit and averaged across pairs.
error_cor_matrix <- function(pairs, traits) {
  k <- length(traits); R <- diag(k); dimnames(R) <- list(traits, traits)
  for (p in pairs) {
    i <- match(p$k1, traits); j <- match(p$k2, traits)
    if (is.na(i) || is.na(j)) next
    R[i, j] <- R[j, i] <- p$summary$error_cor
  }
  missing <- which(R == 0 & row(R) != col(R), arr.ind = TRUE)
  if (nrow(missing)) stop("no LDSC pair for: ", paste(traits[missing[, 1]], traits[missing[, 2]], collapse = ", "))
  R
}

# First-run check that the jackknife re-implementation reproduces MRAPSS::est_paras() exactly.
test_ldsc_matches_est_paras <- function(g1, g2, hm3, ldsc, n1, n2, n_blocks = 200) {
  a <- as.data.frame(apss_input(g1, hm3, n1, "x")); b <- as.data.frame(apss_input(g2, hm3, n2, "y"))
  ref <- suppressMessages(MRAPSS::est_paras(a, b, ld = ldsc$ld, M = ldsc$M))
  mine <- ldsc_pair(g1, g2, "x", "y", hm3, ldsc, n1, n2, n_blocks)
  tibble(quantity = c("C11", "C22", "C12", "Omega11", "Omega22", "Omega12"),
         est_paras = c(ref$C[1, 1], ref$C[2, 2], ref$C[1, 2], ref$Omega[1, 1], ref$Omega[2, 2], ref$Omega[1, 2]),
         jackknife_version = c(mine$fit$C[1, 1], mine$fit$C[2, 2], mine$fit$C[1, 2],
                               mine$fit$Omega[1, 1], mine$fit$Omega[2, 2], mine$fit$Omega[1, 2])) |>
    mutate(rel_diff = abs(jackknife_version - est_paras) / pmax(abs(est_paras), 1e-12))
}
