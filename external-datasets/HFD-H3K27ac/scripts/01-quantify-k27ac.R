# Quantify GSE153120 adipocyte H3K27ac (and PPARg) bigwig signal over the GSE236575
# ATAC peak classes.  GSE153120 deposits bigwigs only -- no called peaks, no ChIP count
# matrix -- so the unit of analysis is the ATAC peak (as in GR-ChIPseq and in the
# width-adjusted CORT re-test) and the measurement is mean coverage over that peak.
#
# Both datasets are mm10 and both are Adipoq-driven NuTRAP adipocyte nuclei from
# epididymal WAT, so no liftOver and no cell-type mismatch.
suppressMessages({
  library(rtracklayer); library(GenomicRanges); library(GenomeInfoDb)
  library(dplyr); library(readr); library(tibble); library(purrr)
})
select <- dplyr::select                      # AnnotationDbi masks it in this project
set.seed(1)

bwdir <- "data/bigwig"
outdir <- "results"; dir.create(outdir, showWarnings = FALSE)

samples <- tribble(
  ~sample,      ~mark,     ~diet,  ~file,
  "NCD_001",    "H3K27ac", "chow", "GSM4634563_H3K27ac_EPI_NCD_001_deduplicated.bw",
  "NCD_002",    "H3K27ac", "chow", "GSM4634564_H3K27ac_EPI_NCD_002_deduplicated.bw",
  "NCD_003",    "H3K27ac", "chow", "GSM4634565_H3K27ac_EPI_NCD_003_deduplicated.bw",
  "HFD_001",    "H3K27ac", "HFD",  "GSM4634566_H3K27ac_EPI_HFD_001_deduplicated.bw",
  "HFD_002",    "H3K27ac", "HFD",  "GSM4634567_H3K27ac_EPI_HFD_002_deduplicated.bw",
  "PPARG_NCD",  "PPARG",   "chow", "GSM4634568_PPARG_EPI_NCD_003_deduplicated.bw",
  "PPARG_HFD",  "PPARG",   "HFD",  "GSM4634569_PPARG_EPI_HFD_002_deduplicated.bw"
) |> mutate(path = file.path(bwdir, file))

stopifnot(all(file.exists(samples$path)))

# --- ATAC classes (mm10, GSE236575) ---------------------------------------
ad <- "../snATACseq/GSE236575/results/deseq2"
rbed <- function(f) {
  # NOTE: these .bed files carry the same 1-based starts as deseq2_results.txt
  # (verified against the peak table) -- do NOT apply a 0-based BED correction, or the
  # coordinates stop joining to the DESeq2 results.
  d <- read.table(file.path(ad, f))
  GRanges(d$V1, IRanges(d$V2, d$V3))
}
atac <- list(HFD_specific = rbed("HFD_specific_peaks.bed"),
             CHD_specific = rbed("CHD_specific_peaks.bed"),
             shared       = rbed("shared_peaks.bed"))
cat(sprintf("ATAC classes (mm10): HFD %d, CHD %d, shared %d\n",
            length(atac$HFD_specific), length(atac$CHD_specific), length(atac$shared)))

peaks <- unlist(GRangesList(lapply(names(atac), function(n) {
  g <- atac[[n]]; g$class <- n; g
})), use.names = FALSE)
peaks$peak_key <- paste0(seqnames(peaks), "_", start(peaks), "_", end(peaks))

# --- per-sample genome-wide mean coverage, for depth scaling ----------------
# The bigwigs are deduplicated raw pileups, so they are NOT depth-matched.  Scale each
# sample by its own genome-wide mean coverage; peak values then read as fold-over-genome
# and are comparable across samples without needing an input track.
genome_mean <- function(path) {
  bwf <- BigWigFile(path)
  si <- seqinfo(bwf)
  keep <- paste0("chr", c(1:19, "X"))
  keep <- keep[keep %in% seqnames(si)]
  gr <- GRanges(keep, IRanges(1, seqlengths(si)[keep]))
  s <- unlist(summary(bwf, gr, type = "mean", size = 1L, as = "GRanges"))
  # length-weighted mean across chromosomes
  sum(as.numeric(s$score) * width(gr), na.rm = TRUE) / sum(as.numeric(width(gr)))
}

cat("\nGenome-wide mean coverage (scaling factors):\n")
samples$gmean <- vapply(samples$path, genome_mean, numeric(1))
for (i in seq_len(nrow(samples)))
  cat(sprintf("  %-10s %-8s %-5s %8.4f\n", samples$sample[i], samples$mark[i],
              samples$diet[i], samples$gmean[i]))

# --- mean coverage over every ATAC peak ------------------------------------
peak_signal <- function(path, gmean) {
  bwf <- BigWigFile(path)
  common <- intersect(seqlevels(peaks), seqnames(seqinfo(bwf)))
  v <- rep(NA_real_, length(peaks))
  idx <- which(as.character(seqnames(peaks)) %in% common)
  s <- unlist(summary(bwf, peaks[idx], type = "mean", size = 1L, as = "GRanges"))
  stopifnot(length(s) == length(idx))
  v[idx] <- as.numeric(s$score)
  v[is.na(v)] <- 0
  v / gmean                                   # fold over genome-wide mean
}

cat("\nQuantifying peak signal:\n")
mat <- vapply(seq_len(nrow(samples)), function(i) {
  cat(sprintf("  %s ...\n", samples$sample[i]))
  peak_signal(samples$path[i], samples$gmean[i])
}, numeric(length(peaks)))
colnames(mat) <- samples$sample

sig <- as_tibble(mat) |>
  mutate(peak_key = peaks$peak_key, class = peaks$class,
         width = width(peaks), seqnames = as.character(seqnames(peaks)),
         start = start(peaks), end = end(peaks), .before = 1)

saveRDS(list(signal = sig, samples = samples, peaks = peaks),
        file.path(outdir, "k27ac_peak_signal.rds"))
write_tsv(sig, file.path(outdir, "k27ac_peak_signal.tsv.gz"))

cat("\nMedian fold-over-genome signal by class:\n")
sig |>
  group_by(class) |>
  summarise(n = n(),
            chow_K27ac = median((NCD_001 + NCD_002 + NCD_003) / 3),
            HFD_K27ac  = median((HFD_001 + HFD_002) / 2),
            chow_PPARG = median(PPARG_NCD), HFD_PPARG = median(PPARG_HFD)) |>
  as.data.frame() |> print(digits = 3)
