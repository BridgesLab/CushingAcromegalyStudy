suppressMessages({library(DESeq2); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(AnnotationDbi); library(org.Mm.eg.db)})
select <- dplyr::select
sc <- Sys.getenv("SC", "scratch")
rd <- function(f) read.table(gzfile(file.path(sc,"geo","gse153934",f)), header=TRUE, sep="\t") |>
  rownames_to_column("SYMBOL") |> as_tibble()
w5  <- rd("GSE153934_CORT-VEH_5W_results.txt.gz")
w15 <- rd("GSE153934_CORT-VEH_15W_results.txt.gz")
cat(sprintf("GSE153934 VAT CORT-vs-VEH: 5W %d DEGs, 15W %d DEGs (padj<0.05)\n",
            sum(w5$padj<0.05, na.rm=TRUE), sum(w15$padj<0.05, na.rm=TRUE)))

trap <- read.table("../snATACseq/GSE236575/results/rnaseq/deseq2/rnaseq_deseq2_results.txt",
                   header=TRUE, row.names=1, sep="\t") |> rownames_to_column("SYMBOL") |> as_tibble()
expressed <- trap |> filter(baseMean>=10) |> pull(SYMBOL)

# agonist-responsive sets, split by direction; reproducible = significant at BOTH timepoints
up  <- function(d) d |> filter(!is.na(padj), padj<0.05, log2FoldChange>0.3) |> pull(SYMBOL)
dn  <- function(d) d |> filter(!is.na(padj), padj<0.05, log2FoldChange< -0.3) |> pull(SYMBOL)
sets <- list(
  "CORT-up, 5W+15W (persistent)"  = intersect(intersect(up(w5), up(w15)), expressed),
  "CORT-down, 5W+15W (persistent)"= intersect(intersect(dn(w5), dn(w15)), expressed),
  "CORT-up, 15W only"             = intersect(setdiff(up(w15), up(w5)), expressed),
  "CORT-up, 5W (any)"             = intersect(up(w5), expressed))
for (nm in names(sets)) cat(sprintf("  %-32s %d genes\n", nm, length(sets[[nm]])))

# does HFD mimic chronic GC in adipocytes?  (our TRAP diet axis vs their CORT axis)
j <- inner_join(trap |> select(SYMBOL, trap_lfc=log2FoldChange, trap_padj=padj),
                w15 |> select(SYMBOL, cort_lfc=log2FoldChange, cort_padj=padj), by="SYMBOL") |>
     filter(!is.na(trap_lfc), !is.na(cort_lfc))
ct <- function(d) { x <- suppressWarnings(cor.test(d$trap_lfc, d$cort_lfc, method="spearman"))
  sprintf("rho=%+.3f p=%.3g n=%d", x$estimate, x$p.value, nrow(d)) }
cat("\nHFD (TRAP) vs chronic CORT (VAT 15W) concordance:\n")
cat("  all shared      :", ct(j), "\n")
cat("  CORT padj<0.05  :", ct(filter(j, cort_padj<0.05)), "\n")
cat("  both padj<0.05  :", ct(filter(j, cort_padj<0.05, trap_padj<0.05)), "\n")

# --- reversal test on GSE317086 -------------------------------------------
cts <- read_csv("data/GSE317086_fat_counts.csv.gz", show_col_types=FALSE)
colnames(cts)[1] <- "ensembl"; cts <- cts |> column_to_rownames("ensembl") |> as.matrix()
sym <- mapIds(org.Mm.eg.db, rownames(cts), keytype="ENSEMBL", column="SYMBOL", multiVals="first")
k <- !is.na(sym); m <- rowsum(cts[k,], sym[k]); cpm <- t(t(m)/colSums(m))*1e6
panc <- intersect(c("Prss1","Prss2","Cela1","Cela2a","Cela3b","Cpa1","Cpb1","Ctrb1","Clps","Pnlip",
  "Amy2a5","Try4","Try5","Sycn","Cel","Reg1","Reg2","Ins1","Ins2","Pnliprp1"), rownames(cpm))
pfr <- colSums(cpm[panc,])/1e6
cd <- tibble(sample=colnames(m)) |> separate(sample,c("t","diet","treat","sex","rep"),sep="_",remove=FALSE) |>
  mutate(diet=factor(diet,c("LFD","HFD")), treat=factor(treat,c("IgG1","antiCRF")), sex=factor(sex),
         lp=log((pfr[sample]+.001)/(1-pfr[sample]+.001))) |> column_to_rownames("sample")
dds <- DESeqDataSetFromMatrix(m, cd, ~ sex + lp + diet*treat); dds <- dds[rowSums(counts(dds)>=10)>=4,]
v <- assay(vst(dds, blind=FALSE)); z <- function(x) if (sd(x)==0) rep(0,length(x)) else (x-mean(x))/sd(x)

cat(sprintf("\n%-32s %5s %9s %8s %9s %8s\n","set","n","HFDbeta","HFD p","inter","inter p"))
res <- list()
for (nm in names(sets)) {
  g <- intersect(sets[[nm]], rownames(v)); if (length(g)<5) next
  d <- cd |> rownames_to_column("sample") |> mutate(s = colMeans(t(apply(v[g,,drop=FALSE],1,z)))[sample])
  co <- summary(lm(s ~ sex + lp + diet*treat, data=d))$coefficients
  cat(sprintf("%-32s %5d %+9.3f %8.4f %+9.3f %8.4f\n", nm, length(g),
     co["dietHFD","Estimate"], co["dietHFD","Pr(>|t|)"],
     co["dietHFD:treatantiCRF","Estimate"], co["dietHFD:treatantiCRF","Pr(>|t|)"]))
  res[[nm]] <- tibble(set=nm, n=length(g), hfd_beta=co["dietHFD","Estimate"], hfd_p=co["dietHFD","Pr(>|t|)"],
    anticrf_lfd_p=co["treatantiCRF","Pr(>|t|)"],
    interaction=co["dietHFD:treatantiCRF","Estimate"], interaction_p=co["dietHFD:treatantiCRF","Pr(>|t|)"])
}
write_csv(bind_rows(res), "results/cort_responsive_reversal_tests.csv")
