suppressMessages({library(GenomicRanges); library(GenomeInfoDb); library(readr); library(dplyr)
  library(BSgenome.Mmusculus.UCSC.mm10); library(Biostrings); library(TFBSTools); library(JASPAR2024)})
sc <- Sys.getenv("SC", "scratch")   # intermediate dir; see README
pk <- "../GR-ChIPseq/results/peaks/GSE64458_eWAT"
rd <- function(f){x <- read_tsv(file.path(pk,f), col_names=FALSE, show_col_types=FALSE)
  GRanges(x$X1, IRanges(x$X2+1,x$X3), fe=x$X7, qv=x$X9)}
b6 <- rd("GSE64458_B6_eWAT_GR_peaks.narrowPeak"); s129 <- rd("GSE64458_129_eWAT_GR_peaks.narrowPeak")
repro <- keepStandardChromosomes(subsetByOverlaps(b6,s129), pruning.mode="coarse")
saveRDS(repro, file.path(sc,"repro.rds"))
s <- suppressWarnings(getSeq(BSgenome.Mmusculus.UCSC.mm10, repro))
# underscores in headers, never colons: FIMO otherwise auto-parses genomic coords (see MEMORY)
names(s) <- sprintf("%s_%d_%d", seqnames(repro), start(repro), end(repro))
writeXStringSet(s, file.path(sc,"fimo","repro.fa"))
cat("wrote", length(s), "sequences,", sum(width(s)), "bp\n")

pfm <- getMatrixByName(JASPAR2024::db(JASPAR2024::JASPAR2024()), "NR3C1")
m <- Matrix(pfm); m <- sweep(m, 2, colSums(m), "/")
con <- file(file.path(sc,"fimo","nr3c1.meme"), "w")
writeLines(c("MEME version 4","","ALPHABET= ACGT","","strands: + -","",
             "Background letter frequencies","A 0.29 C 0.21 G 0.21 T 0.29","",
             sprintf("MOTIF %s %s", ID(pfm), name(pfm)),
             sprintf("letter-probability matrix: alength= 4 w= %d nsites= 20 E= 0", ncol(m))), con)
for (j in seq_len(ncol(m))) writeLines(sprintf(" %.6f %.6f %.6f %.6f", m["A",j],m["C",j],m["G",j],m["T",j]), con)
close(con)
cat("motif:", ID(pfm), name(pfm), "width", ncol(m), "\n")
