suppressMessages({library(GenomicRanges); library(dplyr); library(readr); library(tibble)})
sc <- Sys.getenv("SC", "scratch")
sets <- readRDS(file.path(sc,"histone_sets.rds")); atac <- readRDS(file.path(sc,"atac_sets.rds"))
repro <- readRDS(file.path(sc,"repro.rds"))                      # measured GR, mm10
targets <- c(atac, list(GR_reproducible = GenomicRanges::reduce(repro)))

marks <- c("H3K27ac 5W","H3K27ac 15W","H3K4me3 5W","H3K27me3 5W")
out <- list()
for (mk in marks) {
  bg <- sets[[paste(mk,"all tested")]]; gn <- sets[[paste(mk,"gained")]]
  if (is.null(bg) || is.null(gn) || length(gn) < 20) next
  is.gained <- bg %over% gn        # which tested regions are in the gained set
  for (tn in names(targets)) {
    hit <- bg %over% targets[[tn]]
    tb <- table(gained = is.gained, target = hit)
    if (any(dim(tb) < 2)) next
    ft <- fisher.test(tb)
    out[[paste(mk,tn)]] <- tibble(mark = mk, target = tn,
      n_tested = length(bg), pct_target_gained = 100*mean(is.gained[hit]),
      pct_target_bg = 100*mean(is.gained[!hit]),
      OR = unname(ft$estimate), lo = ft$conf.int[1], hi = ft$conf.int[2], p = ft$p.value)
  }
}
res <- bind_rows(out)
cat(sprintf("%-13s %-16s %8s %8s %7s %-16s %s\n","mark","target","%gain|t","%gain|bg","OR","95% CI","p"))
for (i in seq_len(nrow(res))) with(res[i,],
  cat(sprintf("%-13s %-16s %7.1f%% %7.1f%% %7.2f [%5.2f, %5.2f] %9.2g\n",
      mark, target, pct_target_gained, pct_target_bg, OR, lo, hi, p)))
write_csv(res, "results/cort_histone_vs_atac_enrichment.csv")
