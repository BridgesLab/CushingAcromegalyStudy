# Does adipocyte H3K27ac (GSE153120, chow vs HFD, eWAT Adipoq-NuTRAP, mm10) behave
# differently over the three GSE236575 ATAC classes?
#
# Two questions, kept separate:
#   Q1 (occupancy)  Are HFD-specific ATAC peaks acetylated at all, in either diet?
#                   This is what the GSE153934 comparison could not answer, because only
#                   12.8% of HFD-specific peaks fell inside a tested H3K27ac region there.
#   Q2 (response)   Do HFD-specific ATAC peaks GAIN acetylation on HFD relative to shared?
#                   This is the orthogonal validation of the HFD-specific class.
#
# Conventions match external-datasets/GR-ChIPseq and anti-CRF/scripts/07 so the ORs are
# comparable to measured GR (OR 0.09) and CORT-gained H3K27ac (OR 0.60):
# unit = ATAC peak, background = shared peaks, width adjustment by log10(peak width),
# beta-binomial posterior OR, plus a width-stratified label-permutation null.
suppressMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(purrr)
})
select <- dplyr::select
set.seed(1)

d <- readRDS("results/k27ac_peak_signal.rds")
sig <- d$signal

chow_cols <- c("NCD_001", "NCD_002", "NCD_003")
hfd_cols  <- c("HFD_001", "HFD_002")
eps <- 0.05                                  # pseudo-count on fold-over-genome units

dat <- sig |>
  mutate(
    chow  = rowMeans(across(all_of(chow_cols))),
    hfd   = rowMeans(across(all_of(hfd_cols))),
    l2chow = log2(chow + eps), l2hfd = log2(hfd + eps),
    delta = l2hfd - l2chow,                  # log2 HFD/chow H3K27ac
    ppar_delta = log2(PPARG_HFD + eps) - log2(PPARG_NCD + eps),
    lw = log10(width),
    class = relevel(factor(class), ref = "shared"))

# ---------------------------------------------------------------- Q1: occupancy
# "Acetylated" = fold-over-genome >= 2 in that diet (deliberately lenient; the sweep
# below shows the conclusion does not hinge on the cut).
occ <- dat |>
  group_by(class) |>
  summarise(n = n(),
            med_chow = median(chow), med_hfd = median(hfd),
            pct_ac_chow = 100 * mean(chow >= 2), pct_ac_hfd = 100 * mean(hfd >= 2),
            pct_ac_either = 100 * mean(chow >= 2 | hfd >= 2), .groups = "drop")
cat("\n== Q1  H3K27ac occupancy over ATAC classes (fold over genome mean) ==\n")
print(as.data.frame(occ), digits = 3)

sweep <- map_dfr(c(1, 1.5, 2, 3, 5), function(thr) {
  dat |> group_by(class) |>
    summarise(thr = thr, pct_chow = 100 * mean(chow >= thr),
              pct_hfd = 100 * mean(hfd >= thr), .groups = "drop")
})
cat("\nThreshold sweep (% of peaks acetylated):\n")
print(as.data.frame(pivot_wider(sweep, names_from = class,
                               values_from = c(pct_chow, pct_hfd))), digits = 3)

# ---------------------------------------------------------------- Q2: response
# Continuous: mean extra log2 gain vs shared, with and without width adjustment.
lm_raw <- lm(delta ~ class, dat)
lm_adj <- lm(delta ~ class + lw, dat)
ci <- function(m, term) {
  co <- summary(m)$coefficients[term, ]
  tibble(est = co[1], lo = co[1] - 1.96 * co[2], hi = co[1] + 1.96 * co[2], p = co[4])
}
cont <- bind_rows(
  bind_cols(tibble(model = "raw",          foreground = "HFD_specific"), ci(lm_raw, "classHFD_specific")),
  bind_cols(tibble(model = "width-adjusted", foreground = "HFD_specific"), ci(lm_adj, "classHFD_specific")),
  bind_cols(tibble(model = "raw",          foreground = "CHD_specific"), ci(lm_raw, "classCHD_specific")),
  bind_cols(tibble(model = "width-adjusted", foreground = "CHD_specific"), ci(lm_adj, "classCHD_specific")))
cat("\n== Q2a  log2 delta H3K27ac (HFD/chow), difference vs shared peaks ==\n")
cat(sprintf("shared mean delta = %+.3f  (n = %d)\n",
            mean(dat$delta[dat$class == "shared"]), sum(dat$class == "shared")))
for (i in seq_len(nrow(cont))) with(cont[i, ], cat(sprintf(
  "  %-14s %-13s %+6.3f [%+.3f, %+.3f]  p = %.3g\n", model, foreground, est, lo, hi, p)))

# Binary, framework-matched: "K27ac-gained" = delta >= 1 (2-fold).
posterior_or <- function(k_fg, n_fg, k_bg, n_bg, a = .5, b = .5, ndraw = 2e5) {
  p_fg <- rbeta(ndraw, a + k_fg, b + n_fg - k_fg)
  p_bg <- rbeta(ndraw, a + k_bg, b + n_bg - k_bg)
  or <- (p_fg / (1 - p_fg)) / (p_bg / (1 - p_bg))
  tibble(or_post = median(or), cri_lo = unname(quantile(or, .025)),
         cri_hi = unname(quantile(or, .975)), p_or_gt1 = mean(or > 1))
}
# width-stratified label permutation: shuffle class within width decile, so a class
# difference driven purely by peak-width composition shows up in the null.
perm_null <- function(df, fg, nperm = 500) {
  df <- df |> filter(class %in% c(fg, "shared")) |>
    mutate(wd = ntile(width, 10), is_fg = class == fg)
  obs_or <- function(isfg) {
    k_fg <- sum(df$gained[isfg]); n_fg <- sum(isfg)
    k_bg <- sum(df$gained[!isfg]); n_bg <- sum(!isfg)
    (k_fg / max(n_fg - k_fg, 1)) / max(k_bg / max(n_bg - k_bg, 1), .Machine$double.eps)
  }
  obs <- obs_or(df$is_fg)
  perm <- vapply(seq_len(nperm), function(i)
    obs_or(ave(df$is_fg, df$wd, FUN = sample) == 1), numeric(1))
  tibble(or_obs = obs, null_median = median(perm),
         emp_p = (1 + sum(perm >= obs)) / (nperm + 1),
         z = (obs - mean(perm)) / sd(perm))
}

bin_res <- map_dfr(c("HFD_specific", "CHD_specific"), function(fg) {
  df <- dat |> mutate(gained = delta >= 1)
  k_fg <- sum(df$gained[df$class == fg]); n_fg <- sum(df$class == fg)
  k_bg <- sum(df$gained[df$class == "shared"]); n_bg <- sum(df$class == "shared")
  sub <- df |> filter(class %in% c(fg, "shared")) |>
    mutate(class = relevel(factor(class), ref = "shared"))
  co <- summary(glm(gained ~ class + lw, binomial, sub))$coefficients[paste0("class", fg), ]
  bind_cols(
    tibble(foreground = fg, pct_fg = 100 * k_fg / n_fg, pct_bg = 100 * k_bg / n_bg),
    posterior_or(k_fg, n_fg, k_bg, n_bg),
    tibble(or_adj = exp(co[1]), adj_lo = exp(co[1] - 1.96 * co[2]),
           adj_hi = exp(co[1] + 1.96 * co[2]), p_adj = co[4]),
    perm_null(df, fg))
})
cat("\n== Q2b  P(H3K27ac gained >= 2-fold), ATAC peak as unit, shared as background ==\n")
cat(sprintf("%-13s %7s %7s %8s %-16s %8s %-16s %8s %7s\n",
            "foreground", "%fg", "%bg", "postOR", "95% CrI", "adjOR", "95% CI",
            "permOR", "empP"))
for (i in seq_len(nrow(bin_res))) with(bin_res[i, ], cat(sprintf(
  "%-13s %6.1f%% %6.1f%% %8.2f [%5.2f, %5.2f] %8.2f [%5.2f, %5.2f] %8.2f %7.3f\n",
  foreground, pct_fg, pct_bg, or_post, cri_lo, cri_hi, or_adj, adj_lo, adj_hi,
  null_median, emp_p)))

# ---------------------------------------------------------------- PPARg (n = 1/diet)
ppar <- dat |> group_by(class) |>
  summarise(med_chow = median(PPARG_NCD), med_hfd = median(PPARG_HFD),
            med_delta = median(ppar_delta), .groups = "drop")
cat("\n== PPARg occupancy, exploratory (n = 1 per diet, no replication) ==\n")
print(as.data.frame(ppar), digits = 3)

write_csv(occ, "results/k27ac_occupancy_by_class.csv")
write_csv(cont, "results/k27ac_delta_continuous.csv")
write_csv(bin_res, "results/k27ac_gained_width_adjusted.csv")
write_csv(ppar, "results/pparg_by_class.csv")
saveRDS(dat, "results/k27ac_peak_table.rds")
cat("\nWrote results/*.csv\n")
