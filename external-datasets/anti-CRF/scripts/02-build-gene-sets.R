suppressMessages({library(GenomicRanges); library(GenomeInfoDb); library(ChIPseeker)
  library(TxDb.Mmusculus.UCSC.mm10.knownGene); library(org.Mm.eg.db)
  library(dplyr); library(readr); library(tibble); library(tidyr)})
select <- dplyr::select
sc <- Sys.getenv("SC", "scratch")   # intermediate dir; see README
repro <- readRDS(file.path(sc,"repro.rds"))
gre.ids <- readLines(file.path(sc,"fimo","gre_seqs.txt"))
repro$id  <- sprintf("%s_%d_%d", seqnames(repro), start(repro), end(repro))
repro$gre <- repro$id %in% gre.ids
cat(sprintf("reproducible peaks %d, GRE-positive %d (%.1f%%)\n",
            length(repro), sum(repro$gre), 100*mean(repro$gre)))

an <- annotatePeak(repro, TxDb=TxDb.Mmusculus.UCSC.mm10.knownGene,
                   tssRegion=c(-5000,5000), annoDb="org.Mm.eg.db", verbose=FALSE)
pg <- as.data.frame(an) |> as_tibble() |> filter(!is.na(SYMBOL)) |> mutate(abs_tss=abs(distanceToTSS))
write_csv(pg |> select(seqnames,start,end,fe,qv,gre,SYMBOL,abs_tss,annotation),
          "results/gr_peaks_annotated.csv.gz")

trap <- read.table("../snATACseq/GSE236575/results/rnaseq/deseq2/rnaseq_deseq2_results.txt",
                   header=TRUE, row.names=1, sep="\t") |> rownames_to_column("SYMBOL") |> as_tibble()
expressed <- trap |> filter(baseMean >= 10) |> pull(SYMBOL)
fe90 <- quantile(repro$fe, 0.90)

g <- pg |> group_by(SYMBOL) |> summarise(
  tierA = any(gre & abs_tss <= 2000),               # direct GRE at a promoter
  tierB = any(fe >= fe90 & abs_tss <= 2000 & !gre), # strong occupancy, no GRE (tethered)
  any_gr_100kb = any(abs_tss <= 100000),
  any_gre      = any(gre),
  .groups="drop") |> filter(SYMBOL %in% expressed)

# literature canonical adipose GR targets (no diet or anti-CRF information used)
tierL <- intersect(c("Fkbp5","Tsc22d3","Per1","Klf15","Sgk1","Angptl4","Cdkn1a","Dusp1",
                     "Pck1","Lep","Scnn1a","Ddit4","Zbtb16","Sult1a1","Hif3a","Plin4",
                     "Pnpla2","Lipe","Mt1","Mt2","Sesn1","Irs2","Socs3","Nfkbia"), expressed)

setA <- g |> filter(tierA) |> pull(SYMBOL)
setB <- g |> filter(tierB) |> pull(SYMBOL)
cat(sprintf("\nTier A (promoter GRE, expressed):        %d genes\n", length(setA)))
cat(sprintf("Tier B (strong promoter occupancy, no GRE): %d genes\n", length(setB)))
cat(sprintf("Tier L (literature canon, expressed):      %d genes\n", length(tierL)))

# --- matched control: HFD-responsive in TRAP, GR-bound vs GR-unbound -------
resp <- trap |> filter(!is.na(padj), padj < 0.05, baseMean >= 10) |>
  left_join(g |> select(SYMBOL, any_gr_100kb, any_gre), by="SYMBOL") |>
  mutate(gr_bound = coalesce(any_gr_100kb, FALSE) | coalesce(any_gre, FALSE),
         abs_lfc = abs(log2FoldChange))
cat(sprintf("\nTRAP HFD-responsive (padj<0.05, baseMean>=10): %d  [GR-bound %d / unbound %d]\n",
            nrow(resp), sum(resp$gr_bound), sum(!resp$gr_bound)))
# nearest-neighbour match on |LFC| so the two sets differ only in GR binding
unb <- resp |> filter(!gr_bound) |> arrange(abs_lfc)
bnd <- resp |> filter(gr_bound)
matched <- unb |> rowwise() |> mutate(
  partner = bnd$SYMBOL[which.min(abs(bnd$abs_lfc - abs_lfc))]) |> ungroup()
ctrl   <- matched$partner |> unique()
cat(sprintf("matched GR-bound partners: %d  | GR-unbound set: %d\n", length(ctrl), nrow(unb)))
cat(sprintf("median |LFC|: GR-unbound %.2f vs matched GR-bound %.2f\n",
            median(unb$abs_lfc), median(bnd$abs_lfc[bnd$SYMBOL %in% ctrl])))

saveRDS(list(tierA=setA, tierB=setB, tierL=tierL,
             hfd_resp_gr_bound_all = bnd$SYMBOL,
             hfd_resp_gr_bound_matched = ctrl,
             hfd_resp_gr_unbound = unb$SYMBOL,
             orig5 = c("Cdkn1a","Lep","Angptl4","Sgk1","Dusp1")),
        file.path(sc,"genesets.rds"))
write_csv(g, "results/gr_target_tiers.csv")
write_csv(tibble(set=c(rep("tierA",length(setA)), rep("tierB",length(setB)), rep("tierL",length(tierL))),
                 gene=c(setA,setB,tierL)), "results/gr_target_sets.csv")
