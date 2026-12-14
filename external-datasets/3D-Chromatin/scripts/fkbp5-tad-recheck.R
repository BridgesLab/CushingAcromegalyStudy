# Re-check the "Fkbp5 sits in a GR-rich TAD" claim on the correct coordinates.
#
# SUMMARY.md reports the Fkbp5 TAD as chr4:99,877,434-100,527,395.  In mm10 that domain
# contains Pgm1/Itgb3bp/Ror1; Fkbp5 is chr17:28,399,094-28,517,524 (Entrez 14229).
# This recomputes the GR-peak content and percentile of the TAD that really contains
# Fkbp5, for both callers and the same GR sets, and reports the old chr4 domain beside it.
#
# Run from external-datasets/3D-Chromatin.
suppressPackageStartupMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(purrr)
  library(TxDb.Mmusculus.UCSC.mm10.knownGene); library(org.Mm.eg.db)
})
select <- dplyr::select
gp <- "../GR-ChIPseq/results/peaks"

rbed <- function(f, ...) {
  d <- read.table(f, sep = "\t", ...)
  GRanges(d$V1, IRanges(d$V2 + 1, d$V3))
}
gr_sets <- list(
  eWAT_repro = GenomicRanges::intersect(
    rbed(file.path(gp, "GSE64458_eWAT/GSE64458_129_eWAT_GR_peaks.narrowPeak")),
    rbed(file.path(gp, "GSE64458_eWAT/GSE64458_B6_eWAT_GR_peaks.narrowPeak"))),
  eWAT_union = GenomicRanges::reduce(c(
    rbed(file.path(gp, "GSE64458_eWAT/GSE64458_129_eWAT_GR_peaks.narrowPeak")),
    rbed(file.path(gp, "GSE64458_eWAT/GSE64458_B6_eWAT_GR_peaks.narrowPeak")))),
  iWAT_repro = GenomicRanges::intersect(
    rbed(file.path(gp, "GSE64458_iWAT/GSE64458_129_iWAT_GR_peaks.narrowPeak")),
    rbed(file.path(gp, "GSE64458_iWAT/GSE64458_B6_iWAT_GR_peaks.narrowPeak"))))
hs <- file.path(gp, "GSE163061_human/GSE163061_human_GR_consensus.mm10.bed")
if (file.exists(hs)) gr_sets$human_dex <- GenomicRanges::reduce(rbed(hs))

tad_files <- c(insulation = "results/tads/D2_insulation_tads.mm10.bed",
               hicexplorer = "results/tads/D2_hicexplorer_tads.mm10.bed")

genes <- suppressMessages(genes(TxDb.Mmusculus.UCSC.mm10.knownGene))
fkbp5 <- genes[AnnotationDbi::select(org.Mm.eg.db, "Fkbp5", "ENTREZID",
                                     "SYMBOL")$ENTREZID[1]]
old_dom <- GRanges("chr4", IRanges(99877434, 100527395))

out <- map_dfr(names(tad_files), function(caller) {
  tads <- rbed(tad_files[[caller]])
  map_dfr(names(gr_sets), function(gsn) {
    cnt <- countOverlaps(tads, gr_sets[[gsn]])
    hit <- which(overlapsAny(tads, fkbp5))
    oldhit <- which(overlapsAny(tads, old_dom))
    tibble(caller = caller, gr_set = gsn, n_tads = length(tads),
           median_gr = median(cnt),
           fkbp5_tad = paste0(seqnames(tads)[hit[1]], ":",
                              format(start(tads)[hit[1]], big.mark = ","), "-",
                              format(end(tads)[hit[1]], big.mark = ",")),
           fkbp5_tad_kb = round(width(tads)[hit[1]] / 1000),
           fkbp5_gr = cnt[hit[1]],
           fkbp5_pct = round(100 * mean(cnt <= cnt[hit[1]]), 1),
           chr4_gr = max(cnt[oldhit]),
           chr4_pct = round(100 * mean(cnt <= max(cnt[oldhit])), 1))
  })
})
cat("\n== TAD containing Fkbp5 (chr17) vs the chr4 domain previously reported ==\n")
print(as.data.frame(out), row.names = FALSE)
write_csv(out, "results/enrichment/fkbp5_tad_recheck.csv")

# ATAC class composition of the true Fkbp5 TAD
ad <- "../snATACseq/GSE236575/results/deseq2"
cls <- function(f, lab) { d <- read.table(file.path(ad, f))
  g <- GRanges(d$V1, IRanges(d$V2, d$V3)); g$class <- lab; g }
atac <- c(cls("HFD_specific_peaks.bed", "HFD_specific"),
          cls("CHD_specific_peaks.bed", "CHD_specific"),
          cls("shared_peaks.bed", "shared"))
tads <- rbed(tad_files[["insulation"]])
ft <- tads[overlapsAny(tads, fkbp5)][1]
inside <- atac[overlapsAny(atac, ft)]
cat(sprintf("\nATAC peaks inside the Fkbp5 TAD (%s:%s-%s, insulation caller): %d\n",
            seqnames(ft), format(start(ft), big.mark = ","),
            format(end(ft), big.mark = ","), length(inside)))
print(table(inside$class))
cat(sprintf("\nWrote results/enrichment/fkbp5_tad_recheck.csv\n"))
