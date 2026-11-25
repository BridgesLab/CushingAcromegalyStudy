suppressMessages({library(GenomicRanges); library(GenomeInfoDb); library(rtracklayer)
  library(dplyr); library(readr); library(tibble); library(tidyr)})
select <- dplyr::select
sc <- Sys.getenv("SC", "scratch"); set.seed(1)
chain <- import.chain(file.path(sc,"mm9ToMm10.over.chain"))

lift <- function(gr, label) {
  l <- unlist(liftOver(gr, chain))
  # keep only features that lift to a single contiguous block, to avoid fragments
  l <- GenomicRanges::reduce(l)
  cat(sprintf("  %-34s mm9 %6d -> mm10 %6d (%.1f%%)\n", label, length(gr), length(l),
              100*length(l)/length(gr)))
  l
}
rdiff <- function(f) {
  d <- read.table(gzfile(file.path(sc,"geo","gse153934","chrom",f)), header=TRUE, sep="\t")
  GRanges(d$seqnames, IRanges(d$start, d$end), fold=d$Fold, fdr=d$FDR)
}

marks <- list(
  "H3K27ac 5W"  = "GSE153934_H3K27ac_CORT5-VEH5_DPeaks_results.txt.gz",
  "H3K27ac 15W" = "GSE153934_H3K27ac_CORT15_2-VEH15_DPeaks_results.txt.gz",
  "H3K4me3 5W"  = "GSE153934_H3K4me3_CORT5-VEH5_DPeaks_results.txt.gz",
  "H3K27me3 5W" = "GSE153934_H3K27me3_CORT5-VEH5_DPeaks_results.txt.gz")

cat("CORT-responsive histone regions (FDR<0.05), lifted mm9->mm10:\n")
sets <- list()
for (nm in names(marks)) {
  g <- rdiff(marks[[nm]])
  sig <- g[!is.na(g$fdr) & g$fdr < 0.05]
  cat(sprintf("%-14s tested %6d  FDR<0.05 %6d (up %5d / down %5d)\n", nm, length(g),
              length(sig), sum(sig$fold>0), sum(sig$fold<0)))
  if (length(sig) > 0) sets[[paste(nm,"gained")]] <- lift(sig[sig$fold>0], paste(nm,"gained"))
  if (length(sig) > 0) sets[[paste(nm,"lost")]]   <- lift(sig[sig$fold<0], paste(nm,"lost"))
  sets[[paste(nm,"all tested")]] <- lift(g, paste(nm,"all tested (background)"))
}
saveRDS(sets, file.path(sc,"histone_sets.rds"))

# --- ATAC classes (mm10) ---------------------------------------------------
ad <- "../snATACseq/GSE236575/results/deseq2"
rbed <- function(f){ d <- read.table(file.path(ad,f)); GRanges(d$V1, IRanges(d$V2+1, d$V3)) }
atac <- list(HFD_specific=rbed("HFD_specific_peaks.bed"),
             CHD_specific=rbed("CHD_specific_peaks.bed"),
             shared=rbed("shared_peaks.bed"))
cat(sprintf("\nATAC classes (mm10): HFD %d, CHD %d, shared %d\n",
            length(atac$HFD_specific), length(atac$CHD_specific), length(atac$shared)))
saveRDS(atac, file.path(sc,"atac_sets.rds"))
