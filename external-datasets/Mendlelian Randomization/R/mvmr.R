# mvmr.R — Stage 3 negative-control mediation (BMI -> stress -> T2D) and the Stage 4 direct effect
# of stress on T2D conditional on BMI.
#
# Estimands (Carter et al. 2021, Eur J Epidemiol; PMID 33961203), per method family:
#   total    = BMI -> T2D             univariable, BMI's classical instruments (Stage 1 fit)
#   xm       = BMI -> stress          univariable, BMI's classical instruments (Stage 2 fit)
#   direct   = BMI -> T2D | stress    MVMR on the re-clumped union set
#   my       = stress -> T2D | BMI    same MVMR fit  (= the Stage 4 direct effect)
#   indirect = xm * my                product of coefficients
#   alone    = BMI -> T2D on the union set, univariable (same method): the comparator for "how much
#              does the BMI coefficient move when stress is added" (Stage 4 latent-confounding link),
#              so the change is not confounded by the change of instrument set.
# Families: MRBEE (primary; overlap- and weak-instrument-aware, LDSC Rxy), MV-IVW (reference,
# multiplicative random effects), GRAPPLE (LDSC cor.mat). All legs within a family use that method.
#
# Uncertainty: legs are drawn jointly from MVN(mu, Sigma). Each leg keeps its own method's SE; the
# correlations between legs come from a parametric SNP bootstrap in which each SNP's noise in the
# BMI, stress and T2D GWAS is drawn CORRELATED by the LDSC error-correlation matrix (all three are
# UKB-heavy), with IVW-type refits. The delta-method SE is reported next to the Monte Carlo
# interval. Engine adapted from the lab's AD mediation helpers (alzheimers/R/mr_mediation_helpers.R).
#
# Bayesian hook: sample_legs_mvn() can be swapped for any function(mu, Sigma, n) returning draws
# with columns LEG_NAMES (e.g. brms posterior draws of each leg).

suppressPackageStartupMessages({ library(data.table); library(dplyr); library(tibble) })

LEG_NAMES <- c("total", "xm", "direct", "my", "alone")
MV_FAMILIES <- c(MRBEE = "MRBEE", `MV-IVW` = "IVW-MRE", GRAPPLE = "GRAPPLE")   # MV name -> UV row used

make_psd <- function(S, eps = 1e-12) {
  e <- eigen((S + t(S)) / 2, symmetric = TRUE)
  if (min(e$values) >= eps) return(S)
  out <- e$vectors %*% diag(pmax(e$values, eps)) %*% t(e$vectors); dimnames(out) <- dimnames(S); out
}

sample_legs_mvn <- function(mu, Sigma, n) {
  out <- MASS::mvrnorm(n, mu, Sigma); if (n == 1) out <- matrix(out, nrow = 1)
  colnames(out) <- names(mu); out
}

# ---- fits ---------------------------------------------------------------------------------------
fit_mv <- function(family, d, R3, grapple_loss) {
  BX <- cbind(direct = d$bx, my = d$bm); SX <- cbind(d$sx, d$sm)
  r <- switch(family,
    MRBEE = {
      f <- MRBEE::MRBEE.IMRP(by = d$by, bX = BX, byse = d$sy, bXse = SX, Rxy = R3)
      list(est = as.numeric(f$theta), vcov = as.matrix(f$covtheta),
           n_pleiotropic = if (!is.null(f$delta)) sum(abs(as.numeric(f$delta)) > 1e-8) else NA_integer_)
    },
    `MV-IVW` = { f <- ivw_core(BX, d$by, d$sy, "mre"); list(est = unname(f$est), vcov = unname(f$vcov), Q = f$Q) },
    GRAPPLE = fit_grapple(BX, SX, d$by, d$sy, d$p_sel, R3, grapple_loss))
  names(r$est) <- c("direct", "my"); dimnames(r$vcov) <- list(c("direct", "my"), c("direct", "my"))
  r
}

fit_alone <- function(family, d, R2, grapple_loss) {
  switch(family,
    MRBEE = { f <- MRBEE::MRBEE.IMRP.UV(by = d$by, bx = d$bx, byse = d$sy, bxse = d$sx, Rxy = R2)
              c(b = as.numeric(f$theta)[1], se = sqrt(as.numeric(f$vartheta)[1])) },
    `MV-IVW` = { f <- ivw_core(d$bx, d$by, d$sy, "mre"); c(b = f$est[[1]], se = sqrt(f$vcov[1, 1])) },
    GRAPPLE = { f <- fit_grapple(d$bx, d$sx, d$by, d$sy, d$px, R2, grapple_loss)
                c(b = f$est[1], se = sqrt(f$vcov[1, 1])) })
}

# Sanderson-Windmeijer conditional F and MVMR Q with the overlap-aware covariance: for SNP j,
# Sigma_j = diag(sx_j, sm_j) R_xm diag(sx_j, sm_j), R_xm from LDSC.
mvmr_strength <- function(d, R3) {
  fd <- MVMR::format_mvmr(BXGs = cbind(d$bx, d$bm), BYG = d$by, seBXGs = cbind(d$sx, d$sm),
                          seBYG = d$sy, RSID = d$SNP)
  Rxm <- R3[1:2, 1:2]
  gencov <- lapply(seq_len(nrow(d)), \(j) { D <- diag(c(d$sx[j], d$sm[j])); D %*% Rxm %*% D })
  quiet <- function(expr) { utils::capture.output(r <- suppressWarnings(suppressMessages(expr))); r }
  sw <- tryCatch(quiet(MVMR::strength_mvmr(fd, gencov)), error = function(e) NULL)
  pq <- tryCatch(quiet(MVMR::pleiotropy_mvmr(fd, gencov)), error = function(e) NULL)
  tibble(cond_F_x = if (is.null(sw)) NA_real_ else as.numeric(sw[1, 1]),
         cond_F_m = if (is.null(sw)) NA_real_ else as.numeric(sw[1, 2]),
         mvmr_Q = if (is.null(pq)) NA_real_ else as.numeric(pq$Qstat),
         mvmr_Q_p = if (is.null(pq)) NA_real_ else as.numeric(pq$Qpval))
}

# ---- leg correlation ----------------------------------------------------------------------------
# uv: total table (bx sx by sy SNP); xm: (bx sx bm sm SNP); mv: union table. All aligned to the
# BMI effect allele (harmonise_pair keeps exposure alleles; mv_union aligns to BMI).
snp_bootstrap_cor <- function(uv, xm, mv, R3, n_boot = 300, seed = 1) {
  set.seed(seed)
  snps <- unique(c(uv$SNP, xm$SNP, mv$SNP)); L <- t(chol(make_psd(R3)))
  ix <- function(s) match(s, snps)
  draws <- replicate(n_boot, {
    z <- matrix(stats::rnorm(length(snps) * 3), ncol = 3) %*% t(L)   # columns x, m, y; cor = R3
    i <- ix(uv$SNP); tot <- ivw_core(uv$bx + uv$sx * z[i, 1], uv$by + uv$sy * z[i, 3], uv$sy)$est[[1]]
    i <- ix(xm$SNP); xmb <- ivw_core(xm$bx + xm$sx * z[i, 1], xm$bm + xm$sm * z[i, 2], xm$sm)$est[[1]]
    i <- ix(mv$SNP)
    bx <- mv$bx + mv$sx * z[i, 1]; by <- mv$by + mv$sy * z[i, 3]
    mvb <- ivw_core(cbind(bx, mv$bm + mv$sm * z[i, 2]), by, mv$sy)$est
    al <- ivw_core(bx, by, mv$sy)$est[[1]]
    c(tot, xmb, mvb, al)
  })
  R <- stats::cor(t(draws)); dimnames(R) <- list(LEG_NAMES, LEG_NAMES); R
}

mc_summary <- function(x, prefix) {
  x <- x[is.finite(x)]
  p <- if (length(x)) max(2 * min(mean(x > 0), mean(x < 0)), 1 / length(x)) else NA_real_
  tibble(!!paste0(prefix, "_mc_median") := stats::median(x),
         !!paste0(prefix, "_mc_lo") := unname(stats::quantile(x, 0.025)),
         !!paste0(prefix, "_mc_hi") := unname(stats::quantile(x, 0.975)),
         !!paste0(prefix, "_mc_p") := p)
}

# Verdict from a 95% interval (detection) and a 90% interval (TOST at alpha = 0.05):
#   equivalent to null                      90% CI inside (-bound, +bound), 95% CI includes 0
#   detected                                95% CI excludes 0, 90% CI not inside the bound
#   detected but negligible (within bound)  both: non-zero but smaller than any effect of interest
#   inconclusive                            neither
verdict_from <- function(lo95, hi95, lo90, hi90, bound) {
  det <- isTRUE(lo95 > 0 || hi95 < 0)
  if (is.null(bound) || length(bound) == 0 || is.na(bound))
    return(if (det) "detected" else "inconclusive (bound not set)")
  inside <- isTRUE(lo90 > -bound && hi90 < bound)
  if (det && inside) "detected but negligible (within bound)"
  else if (det) "detected"
  else if (inside) "equivalent to null"
  else "inconclusive"
}

verdict_draws <- function(draws, bound, alpha = 0.05) {
  q <- stats::quantile(draws, c(0.025, 0.975, alpha, 1 - alpha), na.rm = TRUE)
  verdict_from(q[1], q[2], q[3], q[4], bound)
}

# Verdicts that count as "no meaningful effect" for the Stage 5 matrix.
NULL_LIKE <- c("equivalent to null", "detected but negligible (within bound)")

# ---- orchestration ------------------------------------------------------------------------------
# sd_m: the mediator's implied SD (scale_check); the per-SD stress-direct bound is divided by it to
# put it on the raw units the stress betas are reported in.
analyse_mediation <- function(mv_sel, cl_total, cl_xm, R3, spec, cfg_med, equiv, grapple_loss, seed, sd_m) {
  bound_my <- (equiv$stress_direct_per_sd %||% NA_real_) / sd_m
  d <- mv_sel$dat
  uv <- with(cl_total$dat, data.frame(SNP, bx = beta.exposure, sx = se.exposure, by = beta.outcome, sy = se.outcome))
  xm <- with(cl_xm$dat, data.frame(SNP, bx = beta.exposure, sx = se.exposure, bm = beta.outcome, sm = se.outcome))
  R_leg <- snp_bootstrap_cor(uv, xm, d, R3, cfg_med$n_boot_cor, seed)
  strength <- mvmr_strength(d, R3)
  R2xy <- R3[c(1, 3), c(1, 3)]
  ids <- tibble(mvmr_id = spec$id, exposure = spec$exposure, mediator = spec$mediator, outcome = spec$outcome)

  out <- lapply(names(MV_FAMILIES), \(fam) {
    uvm <- MV_FAMILIES[[fam]]
    pick <- function(rows) rows |> filter(method == uvm) |> slice(1)
    tr <- pick(cl_total$rows); xr <- pick(cl_xm$rows)
    mv <- tryCatch(fit_mv(fam, d, R3, grapple_loss), error = function(e) e)
    al <- tryCatch(fit_alone(fam, d, R2xy, grapple_loss), error = function(e) e)
    if (inherits(mv, "error") || inherits(al, "error") || !nrow(tr) || !nrow(xr) || !is.finite(tr$se) || !is.finite(xr$se))
      return(list(row = ids |> mutate(family = fam, status = paste("NOT RUN:",
        if (inherits(mv, "error")) conditionMessage(mv) else if (inherits(al, "error")) conditionMessage(al) else "missing UV leg")),
        draws = NULL))
    mu <- c(total = tr$b, xm = xr$b, mv$est, alone = al[["b"]])
    se <- c(tr$se, xr$se, sqrt(diag(mv$vcov)), al[["se"]])
    S <- diag(se) %*% R_leg %*% diag(se); S[3:4, 3:4] <- mv$vcov
    dimnames(S) <- list(LEG_NAMES, LEG_NAMES)
    set.seed(seed)
    dr <- as_tibble(sample_legs_mvn(mu, make_psd(S), cfg_med$n_draws)) |>
      mutate(indirect = xm * my, proportion = indirect / total, bmi_change = alone - direct,
             bmi_change_frac = (alone - direct) / alone)
    ind <- mu[["xm"]] * mu[["my"]]
    sm <- bind_cols(lapply(c("total", "xm", "direct", "my", "indirect", "proportion", "bmi_change", "bmi_change_frac"),
                           \(v) mc_summary(dr[[v]], v)))
    row <- ids |> mutate(
      family = fam, status = "run", primary = fam == "MRBEE",
      n_snp_mvmr = nrow(d), n_union_from_x = sum(d$in_x_inst), n_union_from_m = sum(d$in_m_inst),
      total_b = mu[["total"]], total_se = se[1], xm_b = mu[["xm"]], xm_se = se[2],
      direct_b = mu[["direct"]], direct_se = se[3], my_b = mu[["my"]], my_se = se[4],
      cov_direct_my = mv$vcov[1, 2], alone_b = mu[["alone"]], alone_se = se[5],
      indirect_b = ind, indirect_se_delta = sqrt(mu[["xm"]]^2 * se[4]^2 + mu[["my"]]^2 * se[2]^2),
      proportion_b = ind / mu[["total"]], bmi_change_b = mu[["alone"]] - mu[["direct"]],
      r_total_direct = R_leg["total", "direct"], r_alone_direct = R_leg["alone", "direct"],
      mrbee_n_pleiotropic = mv$n_pleiotropic %||% NA_integer_)
    row <- bind_cols(row, sm, strength)
    excl0 <- function(lo, hi) isTRUE(lo > 0 || hi < 0)
    g_F <- isTRUE(row$cond_F_x > cfg_med$cond_f_min) && isTRUE(row$cond_F_m > cfg_med$cond_f_min)
    g_total <- excl0(row$total_mc_lo, row$total_mc_hi)
    g_sign <- isTRUE(sign(ind) == sign(mu[["total"]]))
    dir_opp <- isTRUE(sign(mu[["direct"]]) != sign(mu[["total"]]))
    prop_ok <- isTRUE(row$proportion_b >= 0 && row$proportion_b <= 1)
    report_prop <- g_F && g_total && g_sign && !dir_opp && prop_ok
    row <- row |> mutate(
      gate_condF = g_F, gate_total_ci = g_total, gate_sign_concordant = g_sign,
      flag_direct_opposite = dir_opp, flag_prop_outside_01 = !prop_ok, report_proportion = report_prop,
      gate_summary = if (report_prop) "PASS" else paste(c(
        if (!g_F) sprintf("conditional F <= %s", cfg_med$cond_f_min), if (!g_total) "total CI includes 0",
        if (!g_sign) "indirect/total discordant", if (dir_opp) "direct opposite sign",
        if (!prop_ok) "proportion outside [0,1]"), collapse = "; "),
      indirect_bound = equiv$indirect %||% NA_real_,
      indirect_verdict = verdict_draws(dr$indirect, equiv$indirect, equiv$alpha),
      stress_sd_used = sd_m, stress_direct_bound_raw = bound_my,
      stress_direct_verdict = verdict_draws(dr$my, bound_my, equiv$alpha),
      across(starts_with("proportion_"), \(x) if (report_prop) x else NA_real_))
    list(row = row, draws = dr |> mutate(mvmr_id = spec$id, family = fam, draw = row_number(), .before = 1))
  })
  list(rows = bind_rows(lapply(out, `[[`, "row")),
       draws = bind_rows(lapply(out, `[[`, "draws")),
       leg_cor = as_tibble(R_leg, rownames = "leg") |> mutate(mvmr_id = spec$id, .before = 1),
       error_cor = as_tibble(R3, rownames = "trait") |> mutate(mvmr_id = spec$id, .before = 1),
       attrition = mv_sel$attrition)
}
