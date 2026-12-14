# Does AP-1 motif content track H3K27ac ACTIVATION, or only chromatin opening?
#
# Section 7 of the GSE236575 integration shows AP-1 + GR co-occurrence is enriched in
# HFD-opened chromatin (OR 1.28).  Scripts 02/03 here show that HFD-specific peaks gain
# H3K27ac (OR 10.7) but that the AP-1 + GR composite subset gains no more than the rest of
# the class.  Those two facts leave the obvious question unasked: among the peaks that
# actually acquire the active mark, is AP-1 enriched at all?
#
# Four questions, in order:
#   Q1  Is AP-1 enriched in HFD-specific peaks vs shared peaks in the first place?
#   Q2  Within each class, does AP-1 presence predict H3K27ac gain?
#   Q3  Is any AP-1 effect on activation specific to HFD-opened chromatin (interaction)?
#   Q4  Is there a dose-response between AP-1 motif count and the size of the gain?
#
# AP-1 calls: the same 35 JASPAR 2024 bZIP motifs used in section 7 and in
# GSE236575_analysis.qmd, FIMO on 500 bp summit windows -- from the full motif scan for
# HFD/CHD-specific peaks and from shared_ap1_per_peak.tsv for shared peaks.
# Joins are BY OVERLAP: motif tables are keyed by 500 bp centred windows, the signal
# table by the original peak bounds.
suppressMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(purrr)
})
select <- dplyr::select
set.seed(1)

ma <- "../snATACseq/GSE236575/results/motif_analysis"
ap1_ids <- c(
  "MA0099.4","MA0462.3","MA0476.2","MA0477.3","MA0478.2",
  "MA0488.2","MA0489.3","MA0490.3","MA0491.3","MA0492.2",
  "MA0605.3","MA1126.2","MA1127.1","MA1128.2","MA1129.1",
  "MA1130.2","MA1131.2","MA1132.2","MA1133.2","MA1134.2",
  "MA1135.2","MA1136.1","MA1137.2","MA1138.2","MA1139.2",
  "MA1140.3","MA1141.2","MA1142.2","MA1143.2","MA1144.2",
  "MA1145.2","MA1634.2","MA0835.3","MA1951.2","MA1988.2")

key_to_gr <- function(peak) {
  GRanges(sub(":.*", "", peak),
          IRanges(as.integer(sub(".*:(\\d+)-.*", "\\1", peak)),
                  as.integer(sub(".*-", "", peak))))
}

# --- AP-1 calls per class -------------------------------------------------
full_calls <- function(cls) {
  f <- file.path(ma, "full_motif_scan", cls, paste0(cls, "_per_peak_all_motifs.tsv"))
  d <- read_tsv(f, show_col_types = FALSE)
  present <- intersect(ap1_ids, names(d))
  stopifnot(length(present) == length(ap1_ids))
  tibble(peak = d$peak, ap1_n = rowSums(d[, present]))
}
hfd_ap1 <- full_calls("HFD_specific")
chd_ap1 <- full_calls("CHD_specific")
shared_ap1 <- read_tsv(file.path(ma, "composite_scan/shared/shared_ap1_per_peak.tsv"),
                       show_col_types = FALSE) |>
  transmute(peak, ap1_n = as.integer(has_ap1))   # presence only; no counts stored
cat(sprintf("AP-1 calls loaded: HFD %d, CHD %d, shared %d\n",
            nrow(hfd_ap1), nrow(chd_ap1), nrow(shared_ap1)))

ap1_all <- bind_rows(
  hfd_ap1 |> mutate(src = "HFD_specific", counts_available = TRUE),
  chd_ap1 |> mutate(src = "CHD_specific", counts_available = TRUE),
  shared_ap1 |> mutate(src = "shared", counts_available = FALSE))
ap1_gr <- key_to_gr(ap1_all$peak)

# --- join onto the H3K27ac signal table -----------------------------------
sig <- read_tsv("results/k27ac_peak_signal.tsv.gz", show_col_types = FALSE)
eps <- 0.05
dat <- sig |>
  mutate(chow = (NCD_001 + NCD_002 + NCD_003) / 3,
         hfd  = (HFD_001 + HFD_002) / 2,
         delta = log2(hfd + eps) - log2(chow + eps),
         lw = log10(width))
dat_gr <- GRanges(dat$seqnames, IRanges(dat$start, dat$end))

# match each peak to a motif window of its OWN class, so classes cannot cross-match
dat$ap1_n <- NA_integer_
for (cl in c("HFD_specific", "CHD_specific", "shared")) {
  idx <- which(dat$class == cl)
  sub_ap1 <- which(ap1_all$src == cl)
  h <- findOverlaps(dat_gr[idx], ap1_gr[sub_ap1], select = "first")
  dat$ap1_n[idx] <- ap1_all$ap1_n[sub_ap1][h]
}
dat <- dat |> mutate(has_ap1 = ap1_n > 0, gained = delta >= 1)
cat(sprintf("Peaks matched to an AP-1 call: %d / %d (%.1f%%)\n",
            sum(!is.na(dat$ap1_n)), nrow(dat), 100 * mean(!is.na(dat$ap1_n))))
d <- dat |> filter(!is.na(ap1_n))

posterior_or <- function(k_fg, n_fg, k_bg, n_bg, a = .5, b = .5, ndraw = 2e5) {
  p_fg <- rbeta(ndraw, a + k_fg, b + n_fg - k_fg)
  p_bg <- rbeta(ndraw, a + k_bg, b + n_bg - k_bg)
  or <- (p_fg / (1 - p_fg)) / (p_bg / (1 - p_bg))
  tibble(or_post = median(or), cri_lo = unname(quantile(or, .025)),
         cri_hi = unname(quantile(or, .975)), p_or_gt1 = mean(or > 1))
}

# --- Q1: AP-1 presence by ATAC class --------------------------------------
cat("\n== Q1  AP-1 motif presence by ATAC class (shared = background) ==\n")
q1 <- map_dfr(c("HFD_specific", "CHD_specific"), function(cl) {
  fg <- d |> filter(class == cl); bg <- d |> filter(class == "shared")
  co <- summary(glm(has_ap1 ~ class + lw, binomial,
                    bind_rows(fg, bg) |>
                      mutate(class = relevel(factor(class), ref = "shared")))
                )$coefficients[paste0("class", cl), ]
  bind_cols(tibble(class = cl, pct_fg = 100 * mean(fg$has_ap1),
                   pct_bg = 100 * mean(bg$has_ap1)),
            posterior_or(sum(fg$has_ap1), nrow(fg), sum(bg$has_ap1), nrow(bg)),
            tibble(or_adj = exp(co[1]), adj_lo = exp(co[1] - 1.96 * co[2]),
                   adj_hi = exp(co[1] + 1.96 * co[2]), p_adj = co[4]))
})
for (i in seq_len(nrow(q1))) with(q1[i, ], cat(sprintf(
  "  %-13s AP-1+ %5.1f%% vs shared %5.1f%%   postOR %.2f [%.2f, %.2f]   width-adj %.2f [%.2f, %.2f] p=%.2g\n",
  class, pct_fg, pct_bg, or_post, cri_lo, cri_hi, or_adj, adj_lo, adj_hi, p_adj)))

# --- Q2: does AP-1 predict H3K27ac gain, within class? ---------------------
cat("\n== Q2  Within each class: does AP-1 presence predict H3K27ac gain? ==\n")
q2 <- map_dfr(c("HFD_specific", "shared", "CHD_specific"), function(cl) {
  x <- d |> filter(class == cl)
  if (length(unique(x$has_ap1)) < 2) return(NULL)
  co <- summary(glm(gained ~ has_ap1 + lw, binomial, x))$coefficients["has_ap1TRUE", ]
  lmc <- summary(lm(delta ~ has_ap1 + lw, x))$coefficients["has_ap1TRUE", ]
  bind_cols(
    tibble(class = cl, n = nrow(x),
           pct_gained_ap1 = 100 * mean(x$gained[x$has_ap1]),
           pct_gained_no  = 100 * mean(x$gained[!x$has_ap1])),
    posterior_or(sum(x$gained & x$has_ap1), sum(x$has_ap1),
                 sum(x$gained & !x$has_ap1), sum(!x$has_ap1)),
    tibble(or_adj = exp(co[1]), adj_lo = exp(co[1] - 1.96 * co[2]),
           adj_hi = exp(co[1] + 1.96 * co[2]), p_adj = co[4],
           delta_diff = lmc[1], delta_p = lmc[4]))
})
for (i in seq_len(nrow(q2))) with(q2[i, ], cat(sprintf(
  "  %-13s n=%5d  gained: AP-1+ %5.1f%% vs AP-1- %5.1f%%   postOR %.2f [%.2f, %.2f]  adj %.2f p=%.2g   delta diff %+.3f (p=%.2g)\n",
  class, n, pct_gained_ap1, pct_gained_no, or_post, cri_lo, cri_hi, or_adj, p_adj,
  delta_diff, delta_p)))

# --- Q3: interaction -- is the AP-1 effect specific to HFD-opened chromatin? --
cat("\n== Q3  Interaction: class x AP-1 on P(gained), shared as reference ==\n")
dd <- d |> filter(class %in% c("HFD_specific", "shared")) |>
  mutate(class = relevel(factor(class), ref = "shared"))
m <- glm(gained ~ class * has_ap1 + lw, binomial, dd)
co <- summary(m)$coefficients
for (term in c("classHFD_specific", "has_ap1TRUE", "classHFD_specific:has_ap1TRUE")) {
  r <- co[term, ]
  cat(sprintf("  %-32s OR %.2f [%.2f, %.2f]  p = %.3g\n", term, exp(r[1]),
              exp(r[1] - 1.96 * r[2]), exp(r[1] + 1.96 * r[2]), r[4]))
}

# --- Q4: dose-response (HFD/CHD only; shared stores presence, not counts) ---
cat("\n== Q4  AP-1 motif count vs H3K27ac gain, HFD-specific peaks ==\n")
q4 <- d |> filter(class == "HFD_specific") |>
  mutate(ap1_bin = cut(ap1_n, c(-1, 0, 1, 2, 4, Inf),
                       labels = c("0", "1", "2", "3-4", "5+"))) |>
  group_by(ap1_bin) |>
  summarise(n = n(), median_delta = median(delta), pct_gained = 100 * mean(gained),
            median_chow = median(chow), median_hfd = median(hfd), .groups = "drop")
print(as.data.frame(q4), digits = 3)
ct <- cor.test(d$ap1_n[d$class == "HFD_specific"], d$delta[d$class == "HFD_specific"],
               method = "spearman")
cat(sprintf("  Spearman(AP-1 count, delta) = %+.3f, p = %.3g\n", ct$estimate, ct$p.value))

write_csv(q1, "results/ap1_presence_by_class.csv")
write_csv(q2, "results/ap1_vs_k27ac_gain.csv")
write_csv(q4, "results/ap1_dose_response.csv")
write_csv(d |> select(seqnames, start, end, class, width, ap1_n, has_ap1,
                      chow, hfd, delta, gained), "results/k27ac_with_ap1.csv.gz")
cat("\nWrote results/ap1_*.csv\n")
