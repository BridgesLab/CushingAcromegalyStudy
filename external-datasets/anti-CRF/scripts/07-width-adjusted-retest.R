# Width-adjusted and shuffled-background re-test of the CORT-histone / ATAC overlap,
# using the same conventions as external-datasets/GR-ChIPseq/gr-enrichment.qmd so the
# ORs are directly comparable to the measured-GR result (OR 0.09 at HFD-specific peaks).
#
# Unit of analysis is the ATAC PEAK (as in GR-ChIPseq), not the histone region: for each
# peak, is it overlapped by a CORT-gained histone region?  Width is then the ATAC peak
# width, which also removes the "gained histone regions are wider" confound entirely.
suppressMessages({library(GenomicRanges); library(GenomeInfoDb); library(dplyr)
  library(readr); library(tibble); library(tidyr); library(purrr)
  library(BSgenome.Mmusculus.UCSC.mm10)})
sc <- Sys.getenv("SC", "scratch"); set.seed(1)
hist <- readRDS(file.path(sc,"histone_sets.rds"))
atac <- readRDS(file.path(sc,"atac_sets.rds"))
repro <- GenomicRanges::reduce(readRDS(file.path(sc,"repro.rds")))

posterior_or <- function(k_fg, n_fg, k_bg, n_bg, a = 0.5, b = 0.5, ndraw = 2e5) {
  p_fg <- rbeta(ndraw, a + k_fg, b + n_fg - k_fg)
  p_bg <- rbeta(ndraw, a + k_bg, b + n_bg - k_bg)
  or <- (p_fg/(1-p_fg)) / (p_bg/(1-p_bg))
  tibble(or_post = median(or), cri_lo = unname(quantile(or,.025)),
         cri_hi = unname(quantile(or,.975)), p_or_gt1 = mean(or > 1))
}

# width-adjusted class term, foreground vs shared, logistic on log10(peak width)
adjusted_or <- function(mark_gr, fg_name) {
  df <- bind_rows(
    tibble(class = fg_name, width = width(atac[[fg_name]]),
           hit = overlapsAny(atac[[fg_name]], mark_gr)),
    tibble(class = "shared", width = width(atac$shared),
           hit = overlapsAny(atac$shared, mark_gr))) |>
    mutate(class = relevel(factor(class), ref = "shared"), lw = log10(width))
  co <- summary(glm(hit ~ class + lw, binomial, df))$coefficients[paste0("class",fg_name), ]
  tibble(or_adj = exp(co[1]), adj_lo = exp(co[1]-1.96*co[2]),
         adj_hi = exp(co[1]+1.96*co[2]), p_adj = co[4])
}

# shuffled background: relocate the gained regions within chromosome, preserving widths
sl <- seqlengths(BSgenome.Mmusculus.UCSC.mm10)
shuffle_null <- function(mark_gr, fg_name, nperm = 200) {
  obs_fun <- function(g) {
    k_fg <- sum(overlapsAny(atac[[fg_name]], g)); n_fg <- length(atac[[fg_name]])
    k_bg <- sum(overlapsAny(atac$shared, g));     n_bg <- length(atac$shared)
    (k_fg/(n_fg-k_fg)) / max(k_bg/(n_bg-k_bg), .Machine$double.eps)
  }
  obs <- obs_fun(mark_gr)
  chrs <- as.character(seqnames(mark_gr)); w <- width(mark_gr)
  ok <- chrs %in% names(sl); chrs <- chrs[ok]; w <- w[ok]
  perm <- vapply(seq_len(nperm), function(i) {
    st <- floor(runif(length(w), 1, pmax(sl[chrs] - w, 2)))
    obs_fun(GRanges(chrs, IRanges(st, width = w)))
  }, numeric(1))
  tibble(or_obs = obs, null_median = median(perm), null_q95 = quantile(perm,.95),
         emp_p = (1 + sum(perm >= obs)) / (nperm + 1),
         z = (obs - mean(perm)) / sd(perm))
}

marks <- c("H3K27ac 5W","H3K27ac 15W","H3K4me3 5W","H3K27me3 5W")
grid <- expand_grid(mark = marks, fg = c("HFD_specific","CHD_specific"))
res <- pmap_dfr(grid, function(mark, fg) {
  g <- hist[[paste(mark,"gained")]]; if (is.null(g) || length(g) < 20) return(NULL)
  k_fg <- sum(overlapsAny(atac[[fg]], g)); n_fg <- length(atac[[fg]])
  k_bg <- sum(overlapsAny(atac$shared, g)); n_bg <- length(atac$shared)
  ft <- fisher.test(matrix(c(k_fg, n_fg-k_fg, k_bg, n_bg-k_bg), 2))
  bind_cols(tibble(mark = mark, foreground = fg, pct_fg = 100*k_fg/n_fg,
                   pct_bg = 100*k_bg/n_bg, or_fisher = unname(ft$estimate)),
            posterior_or(k_fg, n_fg, k_bg, n_bg),
            adjusted_or(g, fg), shuffle_null(g, fg))
})
# measured GR, same framework, as the reference line
gr_ref <- pmap_dfr(tibble(fg = c("HFD_specific","CHD_specific")), function(fg) {
  k_fg <- sum(overlapsAny(atac[[fg]], repro)); n_fg <- length(atac[[fg]])
  k_bg <- sum(overlapsAny(atac$shared, repro)); n_bg <- length(atac$shared)
  bind_cols(tibble(mark = "measured GR (reference)", foreground = fg,
                   pct_fg = 100*k_fg/n_fg, pct_bg = 100*k_bg/n_bg,
                   or_fisher = NA_real_),
            posterior_or(k_fg, n_fg, k_bg, n_bg), adjusted_or(repro, fg),
            shuffle_null(repro, fg))
})
out <- bind_rows(res, gr_ref)
write_csv(out, "results/cort_histone_width_adjusted.csv")
cat(sprintf("%-23s %-13s %6s %6s %7s %-14s %7s %-14s %7s %6s\n",
    "mark","foreground","%fg","%bg","postOR","95% CrI","adjOR","95% CI","shufOR","empP"))
for (i in seq_len(nrow(out))) with(out[i,], cat(sprintf(
  "%-23s %-13s %5.1f%% %5.1f%% %7.2f [%5.2f,%5.2f] %7.2f [%5.2f,%5.2f] %7.2f %6.3f\n",
  mark, foreground, pct_fg, pct_bg, or_post, cri_lo, cri_hi, or_adj, adj_lo, adj_hi,
  null_median, emp_p)))
