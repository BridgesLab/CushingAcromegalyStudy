suppressMessages({library(DESeq2); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(AnnotationDbi); library(org.Mm.eg.db)})
select <- dplyr::select
sc <- Sys.getenv("SC", "scratch")   # intermediate dir; see README; gs <- readRDS(file.path(sc,"genesets.rds"))
cts <- read_csv("data/GSE317086_fat_counts.csv.gz", show_col_types=FALSE)
colnames(cts)[1] <- "ensembl"; cts <- cts |> column_to_rownames("ensembl") |> as.matrix()
sym <- mapIds(org.Mm.eg.db, rownames(cts), keytype="ENSEMBL", column="SYMBOL", multiVals="first")
k <- !is.na(sym); m <- rowsum(cts[k,], sym[k]); cpm <- t(t(m)/colSums(m))*1e6
panc <- intersect(c("Prss1","Prss2","Cela1","Cela2a","Cela3b","Cpa1","Cpb1","Ctrb1","Clps","Pnlip",
  "Amy2a5","Try4","Try5","Sycn","Cel","Reg1","Reg2","Ins1","Ins2","Pnliprp1"), rownames(cpm))
pf <- colSums(cpm[panc,])/1e6
cd <- tibble(sample=colnames(m)) |> separate(sample,c("t","diet","treat","sex","rep"),sep="_",remove=FALSE) |>
  mutate(diet=factor(diet,c("LFD","HFD")), treat=factor(treat,c("IgG1","antiCRF")), sex=factor(sex),
         panc=pf[sample], lp=log((panc+.001)/(1-panc+.001))) |> column_to_rownames("sample")
dds <- DESeqDataSetFromMatrix(m, cd, ~ sex + lp + diet*treat); dds <- dds[rowSums(counts(dds)>=10)>=4,]
v <- assay(vst(dds, blind=FALSE))
z <- function(x) if (sd(x)==0) rep(0,length(x)) else (x-mean(x))/sd(x)
score <- function(genes){ g <- intersect(genes, rownames(v)); if(length(g)<4) return(NULL)
  list(n=length(g), s=colMeans(t(apply(v[g,,drop=FALSE],1,z)))) }

sets <- list(
  "Tier A: promoter GRE"            = gs$tierA,
  "Tier B: strong occupancy, no GRE"= gs$tierB,
  "Tier L: literature canon"        = gs$tierL,
  "HFD-resp GR-bound (|LFC|-matched)"= gs$hfd_resp_gr_bound_matched,
  "HFD-resp GR-UNBOUND (matched ref)"= gs$hfd_resp_gr_unbound,
  "HFD-resp GR-bound (all)"          = gs$hfd_resp_gr_bound_all,
  "ORIGINAL 5-gene set (circular)"   = gs$orig5)

cat(sprintf("%-34s %5s %9s %9s %9s %9s\n","set","n","HFDbeta","HFD p","inter","inter p"))
out <- list()
for (nm in names(sets)) {
  r <- score(sets[[nm]]); if (is.null(r)) next
  d <- cd |> rownames_to_column("sample") |> mutate(s = r$s[sample])
  co <- summary(lm(s ~ sex + lp + diet*treat, data=d))$coefficients
  cat(sprintf("%-34s %5d %+9.3f %9.4f %+9.3f %9.4f\n", nm, r$n,
      co["dietHFD","Estimate"], co["dietHFD","Pr(>|t|)"],
      co["dietHFD:treatantiCRF","Estimate"], co["dietHFD:treatantiCRF","Pr(>|t|)"]))
  out[[nm]] <- tibble(set=nm, n=r$n, hfd_beta=co["dietHFD","Estimate"], hfd_p=co["dietHFD","Pr(>|t|)"],
    anticrf_lfd_beta=co["treatantiCRF","Estimate"], anticrf_lfd_p=co["treatantiCRF","Pr(>|t|)"],
    interaction=co["dietHFD:treatantiCRF","Estimate"], interaction_p=co["dietHFD:treatantiCRF","Pr(>|t|)"])
  d$set <- nm; out[[paste0(nm,"_scores")]] <- d |> select(sample,diet,treat,sex,panc,s,set)
}
res <- bind_rows(out[names(sets)[names(sets) %in% names(out)]])
write_csv(res, "results/gr_set_reversal_tests.csv")
write_csv(bind_rows(out[grepl("_scores$", names(out))]), "results/gr_set_scores.csv")
