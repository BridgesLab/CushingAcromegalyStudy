# cause.R — CAUSE (Morrison et al. 2020, Nat Genet; PMID 32451458) plus its latent-confounding terms.
#
# Follows the lab's Great Lakes CAUSE runs (calcium-cholesterol, AD pipeline): HapMap3 input on a
# per-SD scale (z / sqrt(N)), nuisance parameters on up to 1M random variants, LD pruning at
# p < 1e-3 / r2 < 0.01 / 10 Mb, then the null/sharing/causal fits.
#
# CAUSE needs loo < 2.10 (cause 1.2.0 indexes loo_compare() positionally) and, on the lab Mac, does
# not load at all (RcppParallel TBB symbol error, 2026-10-07). These targets therefore run on
# Great Lakes, where loo 2.4.1 is pinned (greatlakes/setup_packages.sh).
#
# Latent terms (plan Stage 1), all from JOINT posterior draws of the causal model:
#   fit$causal$joint_post is CAUSE's posterior on its (gamma, eta, q) grid, with column `post` the
#   posterior mass of each grid point. Draws are grid points sampled with probability `post`, so
#   q*eta and the fraction q*eta / (gamma + q*eta) keep the joint dependence between parameters.
#   Flags: q median > q_max (shared factor dominates), and denominator interval spanning 0 (the
#   fraction is then not interpretable).
#   The draws are saved (results/cause_draws.csv.gz) for later Bayesian summaries.

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

to_cause_input <- function(g, hm3, n_fallback) {
  g[SNP %chin% hm3][, nn := fifelse(is.na(n), n_fallback, n)][
    , .(SNP, A1 = ea, A2 = oa, beta_hat = (beta / se) / sqrt(nn), se = 1 / sqrt(nn), pval = p)]
}

# Joint draws from the causal model's posterior grid. cause 1.2.0 (Great Lakes, 2026-10-07) returns
# fit$causal$joint_post with, per grid cell: Var1-3 (indices), <par>, <par>start, <par>stop,
# <par>width, <par>prior for par in gamma/eta/q, and log_lik, log_prior, log_volume, log_post,
# norm_log_post. Weights = exp(norm_log_post), the normalised posterior mass of each cell
# (log_lik alone is the likelihood and must NOT be used). Within the sampled cell each parameter is
# drawn uniformly between <par>start and <par>stop, as CAUSE's own marginal summaries assume, so the
# draws are continuous rather than stuck on grid points. Falls back to log_post, then post.
cause_joint_draws <- function(jp, n = 20000, seed = 1) {
  jp <- as.data.frame(jp)
  par <- c("gamma", "eta", "q")
  if (!all(par %in% names(jp)))
    stop("joint_post has columns [", paste(names(jp), collapse = ", "), "]; need gamma, eta, q")
  wcol <- intersect(c("norm_log_post", "log_post", "post"), names(jp))[1]
  if (is.na(wcol)) stop("no posterior column (norm_log_post/log_post/post) in joint_post [",
                        paste(names(jp), collapse = ", "), "]")
  w <- as.numeric(jp[[wcol]])
  if (wcol != "post") w <- exp(w - max(w, na.rm = TRUE))
  w[!is.finite(w)] <- 0
  set.seed(seed)
  i <- sample.int(nrow(jp), n, replace = TRUE, prob = w)
  within <- all(paste0(rep(par, each = 2), c("start", "stop")) %in% names(jp))
  draw <- function(p) if (within) stats::runif(n, jp[[paste0(p, "start")]][i], jp[[paste0(p, "stop")]][i]) else jp[[p]][i]
  out <- tibble(draw = seq_len(n), gamma = draw("gamma"), eta = draw("eta"), q = draw("q")) |>
    mutate(q_eta = q * eta, denom = gamma + q_eta, fraction_latent = q_eta / denom)
  attr(out, "weight_column") <- paste0("exp(", wcol, ")", if (within) ", uniform within cell" else ", cell midpoints")
  out
}

qsum <- function(x) c(med = stats::median(x), lo = unname(stats::quantile(x, 0.025)),
                      hi = unname(stats::quantile(x, 0.975)))

run_cause <- function(g_exp, g_out, assoc_id, exposure, outcome, hm3, n_exp, n_out, bfile, plink2,
                      cfg, flags, seed) {
  if (utils::packageVersion("loo") >= "2.10")
    stop("CAUSE needs loo < 2.10 (installed: ", utils::packageVersion("loo"), "). Run on Great Lakes.")
  set.seed(seed)
  e <- to_cause_input(g_exp, hm3, n_exp); o <- to_cause_input(g_out, hm3, n_out)
  X <- cause::gwas_merge(e, o, snp_name_cols = c("SNP", "SNP"),
                         beta_hat_cols = c("beta_hat", "beta_hat"), se_cols = c("se", "se"),
                         A1_cols = c("A1", "A1"), A2_cols = c("A2", "A2"))
  att <- attr_row(assoc_id, "cause", "HapMap3, merged (gwas_merge drops ambiguous/mismatched)", nrow(X))
  params <- cause::est_cause_params(X, sample(X$snp, min(cfg$n_param_variants, nrow(X))))
  X$pval1 <- 2 * stats::pnorm(-abs(X$beta_hat_1 / X$seb1))
  cand <- data.table(SNP = X$snp, p = X$pval1)[p < cfg$prune_p]
  top <- plink_clump(cand, bfile, cfg$prune_p, cfg$prune_r2, cfg$prune_kb, plink2)
  att <- bind_rows(att,
    attr_row(assoc_id, "cause", paste0("p < ", cfg$prune_p), nrow(cand)),
    attr_row(assoc_id, "cause", sprintf("LD prune r2 < %s, %s kb", cfg$prune_r2, cfg$prune_kb),
             length(top), setdiff(cand$SNP, top)))
  fit <- cause::cause(X = X, variants = top, param_ests = params)

  # gamma / eta / q from CAUSE's own summary (lab-tested: quants[[2]] = causal model, rows
  # median / lower / upper). Independent of the joint-draw extraction below, so a problem there
  # never costs the fit.
  sq <- summary(fit, ci_size = 0.95)$quants[[2]]
  jp <- as.data.frame(fit$causal$joint_post)
  dr <- tryCatch(cause_joint_draws(jp, seed = seed), error = function(e) e)
  ok <- !inherits(dr, "error")
  el <- as.data.frame(fit$elpd)
  sc <- el[el$model1 == "sharing" & el$model2 == "causal", ]
  na3 <- c(med = NA_real_, lo = NA_real_, hi = NA_real_)
  qe <- if (ok) qsum(dr$q_eta) else na3; fr <- if (ok) qsum(dr$fraction_latent) else na3
  dn <- if (ok) qsum(dr$denom) else na3
  row <- tibble(
    method = "CAUSE", overlap_handling = "models overlap (rho)", scale = "SD(outcome) per SD(exposure)",
    b = as.numeric(sq[1, "gamma"]), se = NA_real_,
    ci_lo = as.numeric(sq[2, "gamma"]), ci_hi = as.numeric(sq[3, "gamma"]),
    # p for FDR: one-sided ELPD test of causal over sharing (CAUSE's own test), not a Wald p on gamma.
    p = stats::pnorm(as.numeric(sc$z)), p_type = "ELPD sharing vs causal (one-sided)",
    p_gamma_below_0 = if (ok) mean(dr$gamma < 0) else NA_real_, n_snp = length(top),
    elpd_sharing_vs_causal = as.numeric(sc$delta_elpd), elpd_se = as.numeric(sc$se_delta_elpd),
    cause_rho = params$rho, cause_eta_med = as.numeric(sq[1, "eta"]),
    cause_q_med = as.numeric(sq[1, "q"]), cause_q_lo = as.numeric(sq[2, "q"]),
    cause_q_hi = as.numeric(sq[3, "q"]),
    latent_label = "q*eta (shared-factor effect, causal-model joint posterior)",
    latent = qe[["med"]], latent_se = NA_real_, latent_lo = qe[["lo"]], latent_hi = qe[["hi"]],
    fraction_latent = fr[["med"]], fraction_latent_lo = fr[["lo"]], fraction_latent_hi = fr[["hi"]],
    denom_lo = dn[["lo"]], denom_hi = dn[["hi"]],
    flag_q_high = as.numeric(sq[1, "q"]) > flags$q_max,
    flag_denominator_spans_0 = isTRUE(dn[["lo"]] < 0 & dn[["hi"]] > 0),
    latent_note = if (ok) NA_character_ else paste("joint draws failed:", conditionMessage(dr)),
    # Check: the joint draws should reproduce CAUSE's own gamma median.
    draws_gamma_median = if (ok) stats::median(dr$gamma) else NA_real_,
    fields_extracted = paste0("summary(fit)$quants[[2]] (gamma, eta, q); causal$joint_post columns [",
                              paste(names(jp), collapse = ", "), "], weights = ",
                              if (ok) attr(dr, "weight_column") else "NA",
                              "; elpd (model1, model2, delta_elpd, se_delta_elpd, z); rho"))
  inst <- as.data.table(X)[snp %chin% top, .(SNP = snp, effect_allele = A1, other_allele = A2,
                                             beta_exposure = beta_hat_1, se_exposure = seb1,
                                             p_exposure = pval1, beta_outcome = beta_hat_2, se_outcome = seb2)]
  list(rows = bind_cols(meta_cols(assoc_id, exposure, outcome), row),
       instruments = as_tibble(inst) |> mutate(assoc_id = assoc_id, instrument_set = "cause", .before = 1),
       attrition = att, elpd = el |> mutate(assoc_id = assoc_id, .before = 1),
       draws = if (ok) dr |> mutate(assoc_id = assoc_id, .before = 1) else NULL,
       # Kept so the latent terms can be recomputed without refitting CAUSE.
       joint_post = jp |> mutate(assoc_id = assoc_id, .before = 1))
}
