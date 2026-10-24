# steiger.R — reverse direction (T2D liability -> BMI) with Steiger filtering of instruments that
# act primarily on BMI (e.g. FTO, MC4R), added 2026-10-22.
#
# Why: many T2D loci are adiposity loci. Used as T2D instruments, they carry BMI's own effect into
# a "T2D -> BMI" estimate (reverse causation / horizontal pleiotropy through BMI). Steiger filtering
# removes SNPs that explain more variance in the outcome (BMI) than in the exposure (T2D).
#
# T2D is binary, so its R2 is put on the LIABILITY scale (TwoSampleMR::get_r_from_lor: log-OR, EAF,
# ncase, ncontrol, population prevalence K). Comparing observed-scale R2 would understate T2D's
# variance explained and over-flag SNPs. K = 0.10 is primary; 0.05 and 0.15 are sensitivity.
# BMI R2 = 2 b^2 f(1-f) on its per-SD betas (scale check: implied SD 0.95).
#
# Filters reported (each re-runs the full univariable method set on the remaining SNPs):
#   none                      all classical T2D instruments (= the Stage 1 reverse analysis)
#   steiger K                 drop SNPs with rsq(BMI) > rsq(T2D liability), for each K
#   steiger_strict            also drop SNPs whose Steiger test is not significant (p >= 0.05)
#   bmi_locus                 drop T2D instruments that are themselves genome-wide significant for BMI
#   steiger + bmi_locus       both (primary K)
# MR-APSS is refit on its own (p < 5e-5) instrument set minus the primary Steiger flags, keeping the
# LDSC C and Omega from the Stage 1 fit. CAUSE is not refit here (Great Lakes only).
#
# These are NEW targets writing NEW CSVs; nothing existing depends on this file, so the Stage 1-5
# tables (which carry the Great Lakes CAUSE rows) are not rebuilt.

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

# hg19 windows (OpenGWAS VCFs are GRCh37) around the two canonical monogenic/GWAS obesity loci.
OBESITY_LOCI <- tibble(locus = c("FTO", "MC4R"), chr = c("16", "18"),
                       start = c(53.5e6, 57.6e6), end = c(54.3e6, 58.3e6))

annotate_obesity_locus <- function(d) {
  d$obesity_locus <- NA_character_
  for (i in seq_len(nrow(OBESITY_LOCI))) {
    L <- OBESITY_LOCI[i, ]
    hit <- d$chr == L$chr & d$pos >= L$start & d$pos <= L$end
    d$obesity_locus[hit] <- L$locus
  }
  d
}

# Per-SNP Steiger table for T2D-exposure instruments against BMI, at one prevalence K.
# `dat` is a harmonise_pair() frame (exposure = T2D, outcome = BMI).
steiger_table <- function(dat, ncase, ncontrol, K) {
  d <- dat
  d$units.exposure <- "log odds"; d$ncase.exposure <- ncase; d$ncontrol.exposure <- ncontrol
  d$prevalence.exposure <- K
  d$units.outcome <- "SD"
  st <- suppressWarnings(suppressMessages(TwoSampleMR::steiger_filtering(d)))
  tibble(SNP = st$SNP, K = K, rsq_t2d_liability = st$rsq.exposure, rsq_bmi = st$rsq.outcome,
         steiger_dir = st$steiger_dir, steiger_p = st$steiger_pval)
}

analyse_reverse_steiger <- function(cl, g_t2d, g_bmi, Rxy, cfg, presso_nboot, grapple_loss, seed) {
  dat <- cl$dat
  if (is.null(dat) || nrow(dat) < 3) stop("no harmonised T2D -> BMI instruments")
  pos <- g_t2d[SNP %chin% dat$SNP, .(SNP, chr, pos)]
  bmi_p <- g_bmi[SNP %chin% dat$SNP, .(SNP, p_bmi = p)]
  Ks <- unlist(cfg$prevalence)
  st <- bind_rows(lapply(Ks, \(k) steiger_table(dat, cfg$ncase, cfg$ncontrol, k)))
  prim <- st |> filter(K == cfg$prevalence_primary)
  flags <- prim |>
    left_join(as_tibble(pos), by = "SNP") |> left_join(as_tibble(bmi_p), by = "SNP") |>
    annotate_obesity_locus() |>
    left_join(st |> select(SNP, K, steiger_dir) |>
                tidyr::pivot_wider(names_from = K, values_from = steiger_dir, names_prefix = "steiger_dir_K"),
              by = "SNP") |>
    mutate(bmi_gw_sig = p_bmi < cfg$bmi_locus_p,
           drop_steiger = !steiger_dir,
           drop_steiger_strict = !steiger_dir | steiger_p >= 0.05,
           beta_t2d = dat$beta.exposure[match(SNP, dat$SNP)],
           beta_bmi = dat$beta.outcome[match(SNP, dat$SNP)]) |>
    arrange(desc(rsq_bmi / rsq_t2d_liability))

  sets <- c(list(none = character()),
            setNames(lapply(Ks, \(k) st$SNP[st$K == k & !st$steiger_dir]), paste0("steiger_K", Ks)),
            list(steiger_strict = flags$SNP[flags$drop_steiger_strict],
                 bmi_locus = flags$SNP[flags$bmi_gw_sig %in% TRUE],
                 steiger_plus_bmi_locus = flags$SNP[flags$drop_steiger | flags$bmi_gw_sig %in% TRUE]))
  rows <- bind_rows(lapply(names(sets), \(nm) {
    keep <- dat[!dat$SNP %in% sets[[nm]], ]
    drop_loci <- flags$obesity_locus[flags$SNP %in% sets[[nm]] & !is.na(flags$obesity_locus)]
    base <- tibble(filter = nm, n_snp_kept = nrow(keep), n_snp_removed = length(sets[[nm]]),
                   obesity_loci_removed = if (length(drop_loci)) paste(sort(unique(drop_loci)), collapse = ";") else "none")
    if (nrow(keep) < 3) return(base |> mutate(method = "all", note = "not run: < 3 SNPs"))
    bind_cols(base, run_uv_methods(keep, Rxy, presso_nboot, grapple_loss, seed),
              instrument_diagnostics(keep), steiger_z(keep))
  }))
  list(rows = rows |> mutate(exposure = "t2d", outcome = "bmi", .before = 1),
       flags = flags, steiger_all_K = st)
}

# MR-APSS refit on the Stage 1 MR-APSS instrument set minus SNPs whose liability-scale Steiger test
# (primary K) says they act more on BMI. Harmonised to T2D alleles for the Steiger step.
apss_reverse_steiger <- function(apss_fit, pair, g_t2d, g_bmi, cfg, cfg_apss) {
  snps <- apss_fit$instruments$SNP
  inst <- g_t2d[SNP %chin% snps]
  h <- harmonise_pair(inst, g_bmi, "t2d__bmi", "mrapss_steiger")
  st <- steiger_table(h$dat, cfg$ncase, cfg$ncontrol, cfg$prevalence_primary)
  drop <- st$SNP[!st$steiger_dir]
  o <- orient_pair(pair, "t2d")
  d <- as.data.table(o$dat)[SNP %chin% setdiff(snps, drop)]
  MRdat <- sanitise_mrdat(d, cfg_apss$iv_threshold)
  fit <- MRAPSS::MRAPSS(MRdat, exposure = "t2d", outcome = "bmi", C = o$fit$C, Omega = o$fit$Omega,
                        Cor.SelectionBias = isTRUE(cfg_apss$cor_selection_bias))
  b <- pluck_num(fit, "beta"); se <- pluck_num(fit, "beta.se")
  pos <- annotate_obesity_locus(as.data.frame(g_t2d[SNP %chin% drop, .(SNP, chr, pos)]))
  tibble(exposure = "t2d", outcome = "bmi", method = "MR-APSS",
         filter = paste0("steiger_K", cfg$prevalence_primary), scale = "SD(BMI) per SD(T2D liability, observed)",
         b = b, se = se, ci_lo = b - 1.96 * se, ci_hi = b + 1.96 * se, p = pluck_num(fit, "pvalue"),
         n_snp_kept = nrow(MRdat), n_snp_removed = length(drop),
         n_steiger_untestable = sum(!snps %in% st$SNP),
         obesity_loci_removed = if (any(!is.na(pos$obesity_locus))) paste(sort(unique(na.omit(pos$obesity_locus))), collapse = ";") else "none",
         b_unfiltered = apss_fit$rows$b, ci_lo_unfiltered = apss_fit$rows$ci_lo, ci_hi_unfiltered = apss_fit$rows$ci_hi)
}
