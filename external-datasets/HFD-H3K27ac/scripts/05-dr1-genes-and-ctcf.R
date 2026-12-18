# Two follow-ups to the opening/activation split.
#
# (A) DR1 vs gene upregulation. Section 3 of the integration document tested whether
#     AP-1 / GR / VDR motif classes predict upregulation of the nearest TRAP-seq gene and
#     found none did. It never tested DR1, which is the family that actually tracks
#     H3K27ac activation. So: do DR1-positive HFD-opened peaks sit near HFD-upregulated
#     genes, and does requiring H3K27ac gain as well sharpen that?
#
# (B) CTCF and the "loss of TAD structure" reading. The volcano shows CTCF motifs DEPLETED
#     in activated peaks. That is a contrast between two sets of peaks measured in the same
#     animals, not a change in CTCF binding, so it cannot by itself mean TADs are lost.
#     The reading does make a testable prediction though: if HFD degrades CTCF-anchored
#     structure, chromatin carrying CTCF motifs should preferentially CLOSE on HFD --
#     i.e. CTCF motifs should be enriched in the CHD-specific (HFD-closing) class.
#     That is a different contrast and it is tested here.
suppressMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(purrr); library(stringr); library(ChIPseeker)
  library(TxDb.Mmusculus.UCSC.mm10.knownGene); library(org.Mm.eg.db)
})
select <- dplyr::select
set.seed(1)

gse <- "../snATACseq/GSE236575"
ma  <- file.path(gse, "results/motif_analysis")
eps <- 0.05

key_gr <- function(p) GRanges(sub(":.*", "", p),
  IRanges(as.integer(sub(".*:([0-9]+)-.*", "\\1", p)), as.integer(sub(".*-", "", p))))

posterior_or <- function(k_fg, n_fg, k_bg, n_bg, a = .5, b = .5, ndraw = 2e5) {
  p_fg <- rbeta(ndraw, a + k_fg, b + n_fg - k_fg)
  p_bg <- rbeta(ndraw, a + k_bg, b + n_bg - k_bg)
  or <- (p_fg / (1 - p_fg)) / (p_bg / (1 - p_bg))
  tibble(or_post = median(or), cri_lo = unname(quantile(or, .025)),
         cri_hi = unname(quantile(or, .975)))
}

# ---- motif names and family definitions (a priori, not taken from the screen) ----
motif_names <- read_lines(file.path(ma, "databases/JASPAR2024_CORE_vertebrates_non-redundant.meme")) |>
  keep(~ str_starts(.x, "MOTIF")) |>
  str_match("^MOTIF\\s+(\\S+)\\s+(\\S+)") |> as_tibble(.name_repair = "minimal") |>
  setNames(c("raw", "motif", "name")) |> select(motif, name)

ap1_ids <- c("MA0099.4","MA0462.3","MA0476.2","MA0477.3","MA0478.2","MA0488.2","MA0489.3",
             "MA0490.3","MA0491.3","MA0492.2","MA0605.3","MA1126.2","MA1127.1","MA1128.2",
             "MA1129.1","MA1130.2","MA1131.2","MA1132.2","MA1133.2","MA1134.2","MA1135.2",
             "MA1136.1","MA1137.2","MA1138.2","MA1139.2","MA1140.3","MA1141.2","MA1142.2",
             "MA1143.2","MA1144.2","MA1145.2","MA1634.2","MA0835.3","MA1951.2","MA1988.2")
gr_ids  <- c("MA0113.4", "MA2323.1", "MA2327.1")
dr1_ids <- motif_names |>
  filter(str_detect(name, regex("RXR|PPAR|NR2F|HNF4|THR", TRUE))) |> pull(motif)
# the nine DR1 motifs that reached BH<0.05 in script 04's activation screen
dr1_sig <- c("MA1148.2","MA1537.2","MA0065.3","MA0512.2","MA0677.2","MA1494.2",
             "MA1574.2","MA0856.1","MA0855.1")
ctcf_ids <- motif_names |> filter(str_detect(name, regex("^CTCF", TRUE))) |> pull(motif)
cat(sprintf("Motif sets: DR1 family %d, DR1 significant %d, AP-1 %d, GR %d, CTCF %d\n",
            length(dr1_ids), length(dr1_sig), length(ap1_ids), length(gr_ids), length(ctcf_ids)))

# ---- signal table + per-class motif calls, joined BY OVERLAP ----
sig <- read_tsv("results/k27ac_peak_signal.tsv.gz", show_col_types = FALSE) |>
  mutate(delta = log2((HFD_001 + HFD_002) / 2 + eps) -
                 log2((NCD_001 + NCD_002 + NCD_003) / 3 + eps),
         gained = delta >= 1, lw = log10(width))

calls_from_full <- function(cls) {
  d <- read_tsv(file.path(ma, "full_motif_scan", cls, paste0(cls, "_per_peak_all_motifs.tsv")),
                show_col_types = FALSE)
  grab <- function(ids) { k <- intersect(ids, names(d)); if (!length(k)) 0L else rowSums(d[, k]) }
  tibble(peak = d$peak, src = cls, dr1_n = grab(dr1_ids), dr1s_n = grab(dr1_sig),
         ap1_n = grab(ap1_ids), gr_n = grab(gr_ids), ctcf_n = grab(ctcf_ids))
}
calls <- bind_rows(calls_from_full("HFD_specific"), calls_from_full("CHD_specific"))
# shared peaks: only the composite scan exists (AP-1 presence + GR/VDR), no DR1 or CTCF
shared_comp <- read_tsv(file.path(ma, "composite_scan/shared/shared_per_peak_motifs.tsv"),
                        show_col_types = FALSE)
shared_calls <- read_tsv(file.path(ma, "composite_scan/shared/shared_ap1_per_peak.tsv"),
                         show_col_types = FALSE) |>
  transmute(peak, src = "shared", ap1_n = as.integer(has_ap1)) |>
  left_join(shared_comp |> transmute(peak,
              gr_n = rowSums(across(all_of(intersect(gr_ids, names(shared_comp)))))), by = "peak") |>
  mutate(dr1_n = NA_integer_, dr1s_n = NA_integer_, ctcf_n = NA_integer_)
calls <- bind_rows(calls, shared_calls)
calls_rng <- key_gr(calls$peak)

for (v in c("dr1_n","dr1s_n","ap1_n","gr_n","ctcf_n")) sig[[v]] <- NA_integer_
for (cl in unique(sig$class)) {
  idx <- which(sig$class == cl); sub <- which(calls$src == cl)
  if (!length(sub)) next
  h <- findOverlaps(GRanges(sig$seqnames[idx], IRanges(sig$start[idx], sig$end[idx])),
                    calls_rng[sub], select = "first")
  for (v in c("dr1_n","dr1s_n","ap1_n","gr_n","ctcf_n")) sig[[v]][idx] <- calls[[v]][sub][h]
}
sig <- sig |> mutate(has_dr1 = dr1_n > 0, has_dr1s = dr1s_n > 0,
                     has_ap1 = ap1_n > 0, has_gr = gr_n > 0, has_ctcf = ctcf_n > 0)

# ---- nearest-gene annotation + TRAP-seq, same conventions as the integration document ----
atac <- read_tsv(file.path(gse, "results/deseq2/deseq2_results.txt"), show_col_types = FALSE) |>
  mutate(.row = row_number())
ann <- annotatePeak(GRanges(atac$chr, IRanges(atac$start, atac$end), .row = atac$.row),
                    TxDb = TxDb.Mmusculus.UCSC.mm10.knownGene, tssRegion = c(-5000, 500),
                    annoDb = "org.Mm.eg.db", verbose = FALSE) |> as.data.frame()
atac_ann <- atac |> left_join(ann |> select(.row, SYMBOL, distanceToTSS), by = ".row")

deseq <- read_tsv(file.path(gse, "results/rnaseq/deseq2/rnaseq_deseq2_results.txt"),
                  skip = 1, show_col_types = FALSE,
                  col_names = c("gene","baseMean","log2FoldChange","lfcSE","stat","pvalue","padj"))
stopifnot(is.numeric(deseq$log2FoldChange), is.numeric(deseq$padj))
hfd_up <- deseq |> filter(!is.na(padj), padj < 0.05, log2FoldChange > 0) |> pull(gene)
cat(sprintf("TRAP-seq HFD-up genes: %d\n", length(hfd_up)))

ann_gr <- GRanges(atac_ann$chr, IRanges(atac_ann$start, atac_ann$end))
h <- findOverlaps(GRanges(sig$seqnames, IRanges(sig$start, sig$end)), ann_gr, select = "first")
sig <- sig |> mutate(SYMBOL = atac_ann$SYMBOL[h], dist_tss = atac_ann$distanceToTSS[h],
                     near_up = !is.na(SYMBOL) & SYMBOL %in% hfd_up)
cat(sprintf("Peaks annotated to a gene: %d / %d; near an HFD-up gene: %.1f%%\n",
            sum(!is.na(sig$SYMBOL)), nrow(sig), 100 * mean(sig$near_up)))

hfd <- sig |> filter(class == "HFD_specific", !is.na(dr1_n))

# ================= (A) DR1 and gene upregulation =================
cat("\n== A1  Does motif content predict an HFD-up nearest gene? (HFD-specific peaks) ==\n")
motif_vs_gene <- function(v, lab, d = hfd) {
  fg <- d |> filter(.data[[v]]); bg <- d |> filter(!.data[[v]])
  co <- summary(glm(reformulate(c(v, "lw"), "near_up"), binomial, d))$coefficients[paste0(v, "TRUE"), ]
  bind_cols(tibble(motif_set = lab, n_pos = nrow(fg),
                   pct_up_pos = 100 * mean(fg$near_up), pct_up_neg = 100 * mean(bg$near_up)),
            posterior_or(sum(fg$near_up), nrow(fg), sum(bg$near_up), nrow(bg)),
            tibble(or_adj = exp(co[1]), p_adj = co[4]))
}
a1 <- bind_rows(
  motif_vs_gene("has_dr1",  "DR1 family (any)"),
  motif_vs_gene("has_dr1s", "DR1, the 9 activation hits"),
  motif_vs_gene("has_ap1",  "AP-1 (reference)"),
  motif_vs_gene("has_gr",   "GR (reference)"))
for (i in seq_len(nrow(a1))) with(a1[i, ], cat(sprintf(
  "  %-28s n=%4d  near HFD-up gene: %4.1f%% vs %4.1f%%   postOR %.2f [%.2f, %.2f]  adj %.2f p=%.3g\n",
  motif_set, n_pos, pct_up_pos, pct_up_neg, or_post, cri_lo, cri_hi, or_adj, p_adj)))

cat("\n== A2  Four-way: does DR1 + actual H3K27ac gain do better than either alone? ==\n")
a2 <- hfd |>
  mutate(grp = paste0(if_else(has_dr1, "DR1+", "DR1-"), " / ",
                      if_else(gained, "K27ac gained", "no gain"))) |>
  group_by(grp) |>
  summarise(n = n(), pct_near_up = 100 * mean(near_up), .groups = "drop") |>
  arrange(desc(pct_near_up))
print(as.data.frame(a2), digits = 3)
m <- glm(near_up ~ has_dr1 * gained + lw, binomial, hfd)
co <- summary(m)$coefficients
for (t in c("has_dr1TRUE", "gainedTRUE", "has_dr1TRUE:gainedTRUE")) {
  r <- co[t, ]; cat(sprintf("  %-24s OR %.2f [%.2f, %.2f]  p = %.3g\n", t, exp(r[1]),
                            exp(r[1] - 1.96 * r[2]), exp(r[1] + 1.96 * r[2]), r[4]))
}

cat("\n== A3  Continuous: nearest-gene RNA log2FC by DR1 and gain ==\n")
rna <- hfd |> left_join(deseq |> select(SYMBOL = gene, rna_lfc = log2FoldChange), by = "SYMBOL") |>
  filter(!is.na(rna_lfc))
print(as.data.frame(rna |> group_by(has_dr1, gained) |>
  summarise(n = n(), median_rna_lfc = median(rna_lfc), .groups = "drop")), digits = 3)
cat(sprintf("  lm(rna_lfc ~ has_dr1 + gained + lw): DR1 %+.3f (p=%.3g), gained %+.3f (p=%.3g)\n",
            coef(summary(lm(rna_lfc ~ has_dr1 + gained + lw, rna)))["has_dr1TRUE", 1],
            coef(summary(lm(rna_lfc ~ has_dr1 + gained + lw, rna)))["has_dr1TRUE", 4],
            coef(summary(lm(rna_lfc ~ has_dr1 + gained + lw, rna)))["gainedTRUE", 1],
            coef(summary(lm(rna_lfc ~ has_dr1 + gained + lw, rna)))["gainedTRUE", 4]))

# ================= (B) CTCF: does HFD close CTCF-motif chromatin? =================
cat("\n== B1  CTCF motif frequency by ATAC class (full scan exists for the two specific classes) ==\n")
ctcf_by_class <- sig |> filter(!is.na(ctcf_n)) |> group_by(class) |>
  summarise(n = n(), pct_ctcf = 100 * mean(has_ctcf), median_ctcf_n = median(ctcf_n), .groups = "drop")
print(as.data.frame(ctcf_by_class), digits = 3)
fg <- sig |> filter(class == "CHD_specific", !is.na(ctcf_n))
bg <- sig |> filter(class == "HFD_specific", !is.na(ctcf_n))
co <- summary(glm(has_ctcf ~ class + lw, binomial,
                  bind_rows(fg, bg) |> mutate(class = relevel(factor(class), ref = "HFD_specific"))
                  ))$coefficients["classCHD_specific", ]
b1 <- bind_cols(posterior_or(sum(fg$has_ctcf), nrow(fg), sum(bg$has_ctcf), nrow(bg)),
                tibble(or_adj = exp(co[1]), p_adj = co[4]))
cat(sprintf("  CHD-specific (closes on HFD) vs HFD-specific: postOR %.2f [%.2f, %.2f], width-adj %.2f, p=%.3g\n",
            b1$or_post, b1$cri_lo, b1$cri_hi, b1$or_adj, b1$p_adj))

cat("\n== B2  Within HFD-specific peaks: CTCF motif vs H3K27ac and vs ATAC effect size ==\n")
atac_lfc <- atac_ann$log2FoldChange[h][sig$class == "HFD_specific" & !is.na(sig$ctcf_n)]
hb <- sig |> filter(class == "HFD_specific", !is.na(ctcf_n)) |> mutate(atac_lfc = atac_lfc)
print(as.data.frame(hb |> group_by(has_ctcf) |>
  summarise(n = n(), median_k27_delta = median(delta), pct_gained = 100 * mean(gained),
            median_atac_lfc = median(atac_lfc), .groups = "drop")), digits = 3)
cat(sprintf("  Wilcoxon K27ac delta p = %.3g;  ATAC log2FC p = %.3g\n",
            wilcox.test(delta ~ has_ctcf, hb)$p.value,
            wilcox.test(atac_lfc ~ has_ctcf, hb)$p.value))

write_csv(a1, "results/dr1_vs_gene_upregulation.csv")
write_csv(a2, "results/dr1_by_gain_gene_upregulation.csv")
write_csv(ctcf_by_class, "results/ctcf_by_class.csv")
cat("\nWrote results/dr1_*.csv and results/ctcf_by_class.csv\n")

# ---- A4: the sequential model, AP-1 opens then DR1 activates ----
# If that ordering is right, AP-1 should help only where DR1 is present.
cat("\n== A4  AP-1 x DR1 on P(H3K27ac gained), HFD-specific peaks ==\n")
a4 <- hfd |> group_by(has_ap1, has_dr1) |>
  summarise(n = n(), pct_gained = 100 * mean(gained), median_delta = median(delta),
            .groups = "drop") |>
  arrange(desc(pct_gained))
print(as.data.frame(a4), digits = 3)
co <- summary(glm(gained ~ has_ap1 * has_dr1 + lw, binomial, hfd))$coefficients
for (t in c("has_ap1TRUE", "has_dr1TRUE", "has_ap1TRUE:has_dr1TRUE")) {
  r <- co[t, ]
  cat(sprintf("  %-26s OR %.2f [%.2f, %.2f]  p = %.3g\n", t, exp(r[1]),
              exp(r[1] - 1.96 * r[2]), exp(r[1] + 1.96 * r[2]), r[4]))
}
cat("  (directionally as the model predicts, but the AP-1+/DR1- cell is small: not evidence)\n")
write_csv(a4, "results/ap1_by_dr1_activation.csv")
