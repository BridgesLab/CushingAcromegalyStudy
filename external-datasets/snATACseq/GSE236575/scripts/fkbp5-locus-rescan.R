# Fkbp5 locus, re-done on the correct coordinates and at a defensible motif threshold.
#
# Section 6 of rnaseq-integration.qmd scans chr4:99,936,000-100,078,000 and calls it
# Fkbp5.  In mm10 that window is Pgm1 / Itgb3bp / Ror1; Fkbp5 is chr17:28,399,094-
# 28,517,524 (Entrez 14229, TxDb.Mmusculus.UCSC.mm10.knownGene).
#
# Two changes from section 6.2 besides the coordinates:
#   * threshold -- the qmd used min.score = "85%" over 45 name-matched PWMs, which calls
#     an AP-1 motif in every peak (2-106 hits per 500 bp) and so cannot discriminate.
#     Here the per-PWM score cut is set from p = 1e-4 via TFMPvalue, matching the FIMO
#     convention used in the project's composite scans.
#   * background -- AP-1 density at the locus is compared with randomly sampled shared
#     peaks scanned identically, so "AP-1-rich" means something relative to the genome.
#
# Run from external-datasets/snATACseq/GSE236575.
suppressPackageStartupMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(purrr); library(stringr)
  library(BSgenome.Mmusculus.UCSC.mm10); library(TFBSTools); library(TFMPvalue)
  library(TxDb.Mmusculus.UCSC.mm10.knownGene); library(org.Mm.eg.db)
})
select <- dplyr::select                      # AnnotationDbi masks it
set.seed(1)
outdir <- "results/fkbp5_locus"; dir.create(outdir, recursive = TRUE, showWarnings = FALSE)

flank <- 20000L
all_genes <- suppressMessages(genes(TxDb.Mmusculus.UCSC.mm10.knownGene))
gene_window <- function(symbol) {
  eg <- AnnotationDbi::select(org.Mm.eg.db, symbol, "ENTREZID", "SYMBOL")$ENTREZID[1]
  g <- all_genes[eg]
  GRanges(seqnames(g), IRanges(start(g) - flank, end(g) + flank), symbol = symbol,
          tss = ifelse(as.character(strand(g)) == "-", end(g), start(g)))
}
fkbp5 <- gene_window("Fkbp5")
cat(sprintf("Fkbp5 mm10: %s:%s-%s (+-%d kb window), TSS %s, minus strand\n",
            seqnames(fkbp5), format(start(fkbp5) + flank, big.mark = ","),
            format(end(fkbp5) - flank, big.mark = ","), flank / 1000,
            format(fkbp5$tss, big.mark = ",")))
og <- subsetByOverlaps(all_genes, GRanges("chr4", IRanges(99936000, 100078000)))
cat(sprintf("Old 'Fkbp5' window chr4:99,936,000-100,078,000 actually contains: %s\n\n",
            paste(unname(AnnotationDbi::mapIds(org.Mm.eg.db, names(og), "SYMBOL",
                                               "ENTREZID")), collapse = ", ")))

# --- ATAC peaks ------------------------------------------------------------
# NOTE: the class BED files carry the same 1-based starts as deseq2_results.txt
# (verified), so they join directly -- do not apply a BED 0-based correction.
res <- read.table("results/deseq2/deseq2_results.txt", header = TRUE, sep = "\t") |>
  as_tibble()
cls <- function(f, label) {
  d <- read.table(file.path("results/deseq2", f))
  tibble(chr = d$V1, start = d$V2, end = d$V3, class = label)
}
classes <- bind_rows(cls("HFD_specific_peaks.bed", "HFD_specific"),
                     cls("CHD_specific_peaks.bed", "CHD_specific"),
                     cls("shared_peaks.bed", "shared"))

res <- res |> left_join(classes, by = c("chr", "start", "end")) |>
  mutate(class = replace_na(class, "not_significant_not_shared"))

peaks <- res |>
  filter(chr == as.character(seqnames(fkbp5)),
         end >= start(fkbp5), start <= end(fkbp5)) |>
  mutate(mid = (start + end) / 2,
         dist_to_tss = mid - fkbp5$tss,           # minus strand: negative = downstream
         sig = !is.na(padj) & padj < 0.05) |>
  arrange(start)
cat(sprintf("ATAC peaks in the window: %d (closing %d, opening %d, padj<0.05 %d; %s)\n",
            nrow(peaks), sum(peaks$log2FoldChange < 0), sum(peaks$log2FoldChange > 0),
            sum(peaks$sig),
            paste(names(table(peaks$class)), table(peaks$class), collapse = ", ")))

# --- H3K27ac (GSE153120) ---------------------------------------------------
k27_path <- "../../HFD-H3K27ac/results/k27ac_peak_signal.tsv.gz"
if (file.exists(k27_path)) {
  k27 <- read_tsv(k27_path, show_col_types = FALSE) |>
    transmute(chr = seqnames, start, end,
              k27_chow = (NCD_001 + NCD_002 + NCD_003) / 3,
              k27_hfd  = (HFD_001 + HFD_002) / 2,
              k27_delta = log2(k27_hfd + 0.05) - log2(k27_chow + 0.05))
  peaks <- peaks |> left_join(k27, by = c("chr", "start", "end"))
} else {
  peaks <- peaks |> mutate(k27_chow = NA_real_, k27_hfd = NA_real_, k27_delta = NA_real_)
}

# --- motif scanning at p < 1e-4 -------------------------------------------
db2020 <- system.file("extdata", "JASPAR2020.sqlite", package = "JASPAR2020")
pfm_all <- TFBSTools::getMatrixSet(db2020, opts = list(
  collection = "CORE", tax_group = "vertebrates", all_versions = FALSE))
nm <- vapply(pfm_all, function(x) x@name, character(1))

# canonical AP-1 (TGA(C/G)TCA-type): JUN/JUNB/JUND/FOS/FOSB/FOSL1/FOSL2/BATF and dimers
canon <- grepl("^(JUN|JUNB|JUND|FOS|FOSB|FOSL1|FOSL2|BATF|BATF3)([:]{2}.*)?$|^FOS::JUN",
               nm, ignore.case = TRUE)
# the broader set the qmd used, for comparison
broad <- grepl("JUN|FOS|ATF|BATF|NFE2|MAFK|MAFF", nm, ignore.case = TRUE)
grcls <- grepl("^(NR3C1|NR3C2|PGR|AR)$", nm, ignore.case = TRUE)
cat(sprintf("PWMs: canonical AP-1 %d, broad AP-1-like %d, GR-class %d\n",
            sum(canon), sum(broad), sum(grcls)))

bg <- c(A = 0.25, C = 0.25, G = 0.25, T = 0.25)
# TFBSTools in this version silently returns zero hits for a NUMERIC min.score -- only
# percentage strings are honoured -- so the p = 1e-4 score cut is converted to the
# equivalent percentage, pct = 100 * (score - minScore) / (maxScore - minScore).
make_set <- function(idx) {
  pwms <- toPWM(pfm_all[idx], type = "log2probratio", pseudocounts = 0.8)
  pct <- vapply(pwms, function(p) {
    m <- Matrix(p)
    thr <- TFMPvalue::TFMpv2sc(m, 1e-4, bg, type = "PWM")
    lo <- sum(apply(m, 2, min)); hi <- sum(apply(m, 2, max))
    sprintf("%.3f%%", 100 * (thr - lo) / (hi - lo))
  }, character(1))
  # what the qmd's "85%" cut actually corresponds to, in p-value terms
  pv85 <- vapply(pwms, function(p) {
    m <- Matrix(p)
    lo <- sum(apply(m, 2, min)); hi <- sum(apply(m, 2, max))
    TFMPvalue::TFMsc2pv(m, lo + 0.85 * (hi - lo), bg, type = "PWM")
  }, numeric(1))
  list(pwms = pwms, thr = pct, pv85 = pv85)
}
sets <- list(ap1_canonical = make_set(canon), ap1_broad = make_set(broad),
             gr_class = make_set(grcls))
cat(sprintf("p<1e-4 cut for canonical AP-1 PWMs: %s of max score range\n",
            paste(range(sets$ap1_canonical$thr), collapse = " to ")))
cat(sprintf("the qmd's 85%% cut corresponds to p = %.2g to %.2g (median %.2g)\n",
            min(sets$ap1_canonical$pv85), max(sets$ap1_canonical$pv85),
            median(sets$ap1_canonical$pv85)))

scan_set <- function(set, seqs) {
  vapply(seq_along(seqs), function(i) {
    n <- 0L
    for (id in names(set$pwms)) {
      ss <- searchSeq(set$pwms[[id]], seqs[i], seqname = "s",
                      min.score = set$thr[[id]], strand = "*")[[1]]
      n <- n + length(ss)
    }
    n
  }, integer(1))
}
get_seqs <- function(df) {
  s <- getSeq(BSgenome.Mmusculus.UCSC.mm10, GRanges(df$chr, IRanges(df$start, df$end)))
  names(s) <- df$peak_id; s
}

cat("Scanning locus peaks ...\n")
lseq <- get_seqs(peaks)
for (sn in names(sets)) peaks[[paste0(sn, "_hits")]] <- scan_set(sets[[sn]], lseq)
peaks <- peaks |>
  mutate(width_bp = end - start + 1,
         ap1_per_kb = 1000 * ap1_canonical_hits / width_bp,
         has_ap1 = ap1_canonical_hits > 0,
         has_gr = gr_class_hits > 0)

# background: randomly sampled shared peaks, scanned identically
nbg <- 500L
bgp <- res |> filter(class == "shared", chr != "chrY") |> slice_sample(n = nbg)
cat(sprintf("Scanning %d background shared peaks ...\n", nbg))
bseq <- get_seqs(bgp)
bgp$ap1_canonical_hits <- scan_set(sets$ap1_canonical, bseq)
bgp <- bgp |> mutate(width_bp = end - start + 1,
                     ap1_per_kb = 1000 * ap1_canonical_hits / width_bp,
                     has_ap1 = ap1_canonical_hits > 0)

# --- report ---------------------------------------------------------------
tab <- peaks |>
  transmute(peak_id, pos = sprintf("%s:%s-%s", chr, format(start, big.mark = ","),
                                   format(end, big.mark = ",")),
            width_bp, kb_from_tss = round(dist_to_tss / 1000, 1), class,
            atac_lfc = round(log2FoldChange, 2), padj = signif(padj, 2),
            ap1 = ap1_canonical_hits, ap1_per_kb = round(ap1_per_kb, 2),
            ap1_broad = ap1_broad_hits, gr = gr_class_hits,
            k27_chow = round(k27_chow, 2), k27_hfd = round(k27_hfd, 2),
            k27_delta = round(k27_delta, 2))
cat("\n== Fkbp5 locus ATAC peaks (mm10 chr17), motifs at p < 1e-4 ==\n")
print(as.data.frame(tab), row.names = FALSE)
write_csv(tab, file.path(outdir, "fkbp5_locus_peaks.csv"))

cat("\n== Is the locus AP-1-rich relative to shared peaks? ==\n")
cat(sprintf("  AP-1-positive: locus %d/%d (%.0f%%)   background shared %d/%d (%.0f%%)\n",
            sum(peaks$has_ap1), nrow(peaks), 100 * mean(peaks$has_ap1),
            sum(bgp$has_ap1), nrow(bgp), 100 * mean(bgp$has_ap1)))
ft <- fisher.test(matrix(c(sum(peaks$has_ap1), sum(!peaks$has_ap1),
                           sum(bgp$has_ap1), sum(!bgp$has_ap1)), 2))
cat(sprintf("  Fisher OR = %.2f [%.2f, %.2f], p = %.3f\n",
            ft$estimate, ft$conf.int[1], ft$conf.int[2], ft$p.value))
cat(sprintf("  median AP-1 per kb: locus %.2f   background %.2f  (Wilcoxon p = %.3f)\n",
            median(peaks$ap1_per_kb), median(bgp$ap1_per_kb),
            suppressWarnings(wilcox.test(peaks$ap1_per_kb, bgp$ap1_per_kb))$p.value))

cat("\n== Does AP-1 presence track closure within the locus? ==\n")
if (length(unique(peaks$has_ap1)) == 2) {
  cat(sprintf("  median ATAC LFC  AP-1+ %+.3f (n = %d)   AP-1- %+.3f (n = %d)\n",
              median(peaks$log2FoldChange[peaks$has_ap1]), sum(peaks$has_ap1),
              median(peaks$log2FoldChange[!peaks$has_ap1]), sum(!peaks$has_ap1)))
  cat(sprintf("  Wilcoxon p = %.3f   Spearman(AP-1 per kb, LFC) rho = %+.3f, p = %.3f\n",
              suppressWarnings(wilcox.test(log2FoldChange ~ has_ap1, peaks))$p.value,
              suppressWarnings(cor.test(peaks$ap1_per_kb, peaks$log2FoldChange,
                                        method = "spearman"))$estimate,
              suppressWarnings(cor.test(peaks$ap1_per_kb, peaks$log2FoldChange,
                                        method = "spearman"))$p.value))
} else {
  cat(sprintf("  All %d locus peaks are AP-1-%s; no within-locus contrast possible.\n",
              nrow(peaks), ifelse(peaks$has_ap1[1], "positive", "negative")))
}
sigp <- peaks |> filter(sig)
cat(sprintf("  Of %d significantly closing peaks, %d carry a canonical AP-1 motif: %s\n",
            nrow(sigp), sum(sigp$has_ap1),
            paste(sigp$peak_id[sigp$has_ap1], collapse = ", ")))

saveRDS(list(peaks = peaks, background = bgp), file.path(outdir, "fkbp5_locus_scan.rds"))
write_csv(bgp |> select(peak_id, chr, start, end, width_bp, log2FoldChange, padj,
                        ap1_canonical_hits, ap1_per_kb, has_ap1),
          file.path(outdir, "background_shared_peaks_scan.csv"))
cat(sprintf("\nWrote %s/\n", outdir))
