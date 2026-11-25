suppressMessages({library(GenomicRanges); library(GenomeInfoDb); library(readr); library(dplyr)
  library(BSgenome.Mmusculus.UCSC.mm10); library(Biostrings); library(TFBSTools); library(JASPAR2024)})
set.seed(1)
pk <- "../GR-ChIPseq/results/peaks/GSE64458_eWAT"
rd <- function(f){x <- read_tsv(file.path(pk,f), col_names=FALSE, show_col_types=FALSE)
  GRanges(x$X1, IRanges(x$X2+1,x$X3), fe=x$X7)}
b6 <- rd("GSE64458_B6_eWAT_GR_peaks.narrowPeak"); s129 <- rd("GSE64458_129_eWAT_GR_peaks.narrowPeak")
repro <- keepStandardChromosomes(subsetByOverlaps(b6,s129), pruning.mode="coarse")
saveRDS(repro, "../../../repro_tmp.rds")  # placeholder, removed below
bs <- BSgenome.Mmusculus.UCSC.mm10
idx <- sample(seq_along(repro), 12000)
real <- repro[idx]
# width/chromosome-matched background: shift each peak 50-150 kb away
off <- sample(c(-1,1), length(real), TRUE) * sample(50000:150000, length(real), TRUE)
bg <- GRanges(seqnames(real), IRanges(pmax(1, start(real)+off), width=width(real)))
sl <- seqlengths(bs)[as.character(seqnames(bg))]
bg <- bg[end(bg) < sl]
pwm <- as.matrix(toPWM(getMatrixByName(JASPAR2024::db(JASPAR2024::JASPAR2024()), "NR3C1")))
scan1 <- function(gr, thr){
  s <- suppressWarnings(getSeq(bs, gr)); rc <- reverseComplement(pwm)
  mean(vapply(seq_along(s), function(i){
    x <- s[[i]]; if (length(x) < ncol(pwm)) return(FALSE)
    suppressWarnings(countPWM(pwm, x, min.score=thr) + countPWM(rc, x, min.score=thr)) > 0
  }, logical(1)))
}
cat(sprintf("%-6s %-12s %-12s %s\n","thr","GR peaks","background","enrichment"))
for (thr in c("75%","80%","85%","90%")) {
  a <- scan1(real, thr); b <- scan1(bg, thr)
  cat(sprintf("%-6s %-12.3f %-12.3f %.2fx\n", thr, a, b, ifelse(b>0, a/b, NA)))
}
