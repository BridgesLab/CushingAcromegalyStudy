# instruments.R — instrument selection, harmonisation and the SNP attrition log.
#
# Adapted (copied, not sourced) from the lab's AD robust-MR pipeline
# (PrecisionNutrition, alzheimers/pipeline/R/instruments.R, 2026-10-04).
#
# Classical set = the prior univariable criteria: p < 5e-8, clump r2 < 0.001 / 10 Mb, on the
# 1000G EUR panel with local plink2 (same panel the OpenGWAS LD server uses). No LD proxies.
# Harmonisation: TwoSampleMR::harmonise_data(action = 2): infer palindromes from EAF, drop the
# ambiguous ones.

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

# plink2 clumping; returns index SNPs. p1 = p2 = threshold, as ieugwasr::ld_clump() does.
plink_clump <- function(d, bfile, p_thresh, r2, kb, plink2 = "plink2", work = tempdir()) {
  d <- d[p < p_thresh]
  if (!nrow(d)) return(character())
  f <- tempfile("clump_", tmpdir = work)
  fwrite(d[, .(ID = SNP, P = p)], paste0(f, ".tsv"), sep = "\t")
  # system2() does not quote arguments, and this folder's path contains a space.
  args <- c("--bfile", shQuote(bfile), "--clump", shQuote(paste0(f, ".tsv")),
            "--clump-id-field", "ID", "--clump-p-field", "P", "--clump-p1", p_thresh,
            "--clump-p2", p_thresh, "--clump-r2", r2, "--clump-kb", kb, "--out", shQuote(f),
            "--silent", "--threads", 2)
  status <- system2(plink2, args, stdout = FALSE, stderr = FALSE)
  out <- paste0(f, ".clumps")
  if (status != 0 || !file.exists(out)) stop("plink2 --clump failed (status ", status, ")")
  fread(out, select = "ID")$ID
}

select_classical <- function(g, key, cfg, bfile, plink2) {
  sig <- g[p < cfg$p]
  idx <- plink_clump(sig, bfile, cfg$p, cfg$r2, cfg$kb, plink2)
  inst <- sig[SNP %chin% idx]
  list(inst = inst,
       attrition = bind_rows(
         attr_row(key, "classical", paste0("p < ", cfg$p), nrow(sig)),
         attr_row(key, "classical", sprintf("clump r2 < %s, %s kb (local plink2, 1000G EUR)", cfg$r2, cfg$kb),
                  nrow(inst), setdiff(sig$SNP, idx))))
}

# Instrument count and strength per trait (plan Stage 0: "number of SNPs and F-statistics").
instrument_summary <- function(sel, key) {
  i <- sel$inst; z2 <- (i$beta / i$se)^2; n <- stats::median(i$n, na.rm = TRUE)
  r2 <- sum(z2 / (z2 + n - 2)); k <- nrow(i)
  tibble(dataset = key, n_snp = k, mean_F = mean(z2), min_F = if (k) min(z2) else NA_real_,
         R2 = r2, total_F = r2 * (n - k - 1) / ((1 - r2) * k), N = n)
}

# Exposure instruments x outcome through TwoSampleMR::harmonise_data(action = 2), logging
# "missing in outcome" and each harmonisation drop reason.
harmonise_pair <- function(inst, out, key, set, action = 2) {
  o <- out[SNP %chin% inst$SNP]
  att <- attr_row(key, set, "present in outcome GWAS", nrow(o), setdiff(inst$SNP, o$SNP))
  if (!nrow(o)) return(list(dat = NULL, attrition = att))
  ex <- data.frame(SNP = inst$SNP, beta.exposure = inst$beta, se.exposure = inst$se,
                   effect_allele.exposure = inst$ea, other_allele.exposure = inst$oa,
                   eaf.exposure = inst$eaf, pval.exposure = inst$p, samplesize.exposure = inst$n,
                   exposure = "exposure", id.exposure = "exposure", mr_keep.exposure = TRUE)
  ou <- data.frame(SNP = o$SNP, beta.outcome = o$beta, se.outcome = o$se,
                   effect_allele.outcome = o$ea, other_allele.outcome = o$oa,
                   eaf.outcome = o$eaf, pval.outcome = o$p, samplesize.outcome = o$n,
                   outcome = "outcome", id.outcome = "outcome", mr_keep.outcome = TRUE)
  h <- suppressMessages(TwoSampleMR::harmonise_data(ex, ou, action = action))
  kept <- h$SNP[h$mr_keep]
  pal <- h$SNP[!h$mr_keep & h$palindromic %in% TRUE & h$ambiguous %in% TRUE]
  other <- setdiff(o$SNP, c(kept, pal))
  h <- h[h$mr_keep, ]
  att <- bind_rows(att,
    attr_row(key, set, "harmonise: ambiguous palindromic dropped", nrow(o) - length(pal), pal),
    attr_row(key, set, "harmonise: allele mismatch dropped", nrow(h), other))
  list(dat = h, attrition = att)
}

# Align a GWAS to reference alleles (ref_ea/ref_oa per SNP); returns beta/se on the reference
# effect allele. Palindromic SNPs whose frequencies disagree on strand (|eaf - ref_eaf| > 0.3 after
# flipping, or eaf in 0.42-0.58 with no way to tell) are dropped, matching action = 2.
align_to <- function(g, ref) {
  m <- merge(ref[, .(SNP, ref_ea = ea, ref_oa = oa, ref_eaf = eaf)],
             g[, .(SNP, ea, oa, eaf, beta, se, p, n)], by = "SNP")
  same <- m$ea == m$ref_ea & m$oa == m$ref_oa
  flip <- m$ea == m$ref_oa & m$oa == m$ref_ea
  m <- m[same | flip]
  m[ea != ref_ea, `:=`(beta = -beta, eaf = 1 - eaf)]
  pal <- paste0(m$ref_ea, m$ref_oa) %chin% c("AT", "TA", "CG", "GC")
  amb <- pal & (is.na(m$eaf) | is.na(m$ref_eaf) | (m$eaf > 0.42 & m$eaf < 0.58) |
                  abs(m$eaf - m$ref_eaf) > 0.3)
  m[!amb, .(SNP, beta, se, p, n)]
}

# ---- multivariable union set ------------------------------------------------------------------
# Union of the exposure's and the mediator's classical instruments, re-clumped on min(p_x, p_m)
# (plan Stage 3: "union instrument set re-clumped"), then all three GWAS aligned to the exposure's
# effect allele. Returns a frame with bx sx bm sm by sy and the selection p.
mv_union <- function(inst_x, inst_m, g_x, g_m, g_y, key, cfg, bfile, plink2) {
  u <- unique(c(inst_x$inst$SNP, inst_m$inst$SNP))
  ref <- g_x[SNP %chin% u]
  am <- align_to(g_m, ref); ay <- align_to(g_y, ref)
  d <- merge(merge(ref[, .(SNP, ea, oa, bx = beta, sx = se, px = p, nx = n)],
                   am[, .(SNP, bm = beta, sm = se, pm = p, nm = n)], by = "SNP"),
             ay[, .(SNP, by = beta, sy = se, py = p, ny = n)], by = "SNP")
  d[, p_sel := pmin(px, pm)]
  idx <- plink_clump(d[, .(SNP, p = p_sel)], bfile, cfg$p, cfg$r2, cfg$kb, plink2)
  out <- d[SNP %chin% idx][, `:=`(in_x_inst = SNP %chin% inst_x$inst$SNP,
                                  in_m_inst = SNP %chin% inst_m$inst$SNP)]
  att <- bind_rows(
    attr_row(key, "mvmr_union", "union of exposure + mediator instruments", length(u)),
    attr_row(key, "mvmr_union", "present + aligned in all three GWAS (ambiguous palindromes dropped)",
             nrow(d), setdiff(u, d$SNP)),
    attr_row(key, "mvmr_union", sprintf("re-clump on min(p_x, p_m), r2 < %s, %s kb", cfg$r2, cfg$kb),
             nrow(out), setdiff(d$SNP, idx)))
  list(dat = out[], attrition = att)
}
