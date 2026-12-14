# Follow-ups to 02:
#   (a) replicate consistency -- is the HFD-specific H3K27ac gain carried by one of the
#       two HFD ChIP replicates?  (GSE153120 has chow n = 3, HFD n = 2.)
#   (b) do the 1,078 AP-1 + GR composite HFD-specific peaks gain MORE acetylation than
#       the other HFD-specific peaks?  Background here is the rest of the HFD-specific
#       class, not shared, so this asks about the composite subset specifically.
#   (c) signal at the loci the project argues about: Fkbp5, Sgk1, Angptl4, Lep.
suppressMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(tidyr)
  library(purrr)
})
select <- dplyr::select
set.seed(1)

dat <- readRDS("results/k27ac_peak_table.rds")
eps <- 0.05

# ---------------------------------------------------------------- (a) replicates
reps <- expand_grid(h = c("HFD_001", "HFD_002"),
                    c = c("NCD_001", "NCD_002", "NCD_003")) |>
  pmap_dfr(function(h, c) {
    lab <- paste(h, "vs", c)
    dat |> mutate(dl = log2(.data[[h]] + eps) - log2(.data[[c]] + eps)) |>
      group_by(class) |>
      summarise(median_delta = median(dl), pct_gained = 100 * mean(dl >= 1),
                .groups = "drop") |>
      mutate(pair = lab, .before = 1)
  })
cat("== (a) Every HFD-vs-chow replicate pair, median log2 delta H3K27ac ==\n")
print(as.data.frame(pivot_wider(reps, names_from = class,
                               values_from = c(median_delta, pct_gained))), digits = 3)

# ---------------------------------------------------------------- (b) composite subset
cs <- "../snATACseq/GSE236575/results/motif_analysis/composite_scan"
comp <- read_tsv(file.path(cs, "HFD_specific_ap1_gr_nearest_genes.tsv"),
                 show_col_types = FALSE)
comp_gr <- GRanges(comp$seqnames, IRanges(comp$start, comp$end))
dat_gr <- GRanges(dat$seqnames, IRanges(dat$start, dat$end))
dat <- dat |> mutate(composite = overlapsAny(dat_gr, comp_gr) & class == "HFD_specific")
cat(sprintf("\n== (b) AP-1+GR composite peaks matched into the signal table: %d of %d ==\n",
            sum(dat$composite), nrow(comp)))

hfd_only <- dat |> filter(class == "HFD_specific")
m <- lm(delta ~ composite + lw, hfd_only)
co <- summary(m)$coefficients["compositeTRUE", ]
cat(sprintf("  median delta  composite %+.3f  vs other HFD-specific %+.3f\n",
            median(hfd_only$delta[hfd_only$composite]),
            median(hfd_only$delta[!hfd_only$composite])))
cat(sprintf("  width-adjusted difference %+.3f [%+.3f, %+.3f]  p = %.3g\n",
            co[1], co[1] - 1.96 * co[2], co[1] + 1.96 * co[2], co[4]))
cat(sprintf("  %% gained >= 2-fold: composite %.1f%%  other %.1f%%\n",
            100 * mean(hfd_only$delta[hfd_only$composite] >= 1),
            100 * mean(hfd_only$delta[!hfd_only$composite] >= 1)))
wt <- wilcox.test(delta ~ composite, hfd_only)
cat(sprintf("  Wilcoxon p = %.3g\n", wt$p.value))

# ---------------------------------------------------------------- (c) named loci
loci <- tribble(
  ~gene,      ~chr,    ~from,       ~to,
  # Fkbp5 is chr17:28,399,094-28,517,524 in mm10 (TxDb.Mmusculus.UCSC.mm10.knownGene,
  # Entrez 14229).  The chr4:99.9-100.07 Mb window used elsewhere in this project is a
  # DIFFERENT locus; both are reported here so the two can be compared directly.
  "Fkbp5",     "chr17", 28390000,   28540000,
  "chr4_window","chr4",  99900000,  100080000,
  "Sgk1",      "chr10", 21870000,   22010000,
  "Angptl4",  "chr17", 33770000,    33790000,
  "Lep",      "chr6",  29060000,    29080000)
loc_gr <- GRanges(loci$chr, IRanges(loci$from, loci$to))
loc_tab <- map_dfr(seq_len(nrow(loci)), function(i) {
  hit <- overlapsAny(dat_gr, loc_gr[i])
  d <- dat[hit, ]
  if (!nrow(d)) return(tibble(gene = loci$gene[i], n_peaks = 0))
  d |> group_by(class) |>
    summarise(gene = loci$gene[i], n_peaks = n(), med_chow = median(chow),
              med_hfd = median(hfd), med_delta = median(delta), .groups = "drop")
})
cat("\n== (c) H3K27ac at project loci, by ATAC class within the window ==\n")
print(as.data.frame(loc_tab), digits = 3)

write_csv(reps, "results/k27ac_replicate_pairs.csv")
write_csv(hfd_only |> select(peak_key, seqnames, start, end, width, composite,
                             chow, hfd, delta), "results/k27ac_hfd_specific_peaks.csv")
write_csv(loc_tab, "results/k27ac_named_loci.csv")
cat("\nWrote results/*.csv\n")
