# Anchor the CTCF contrast with a proper background.
#
# Script 05 could only compare CHD-specific against HFD-specific peaks, because the full
# motif scan exists for those two classes alone. That cannot tell enrichment in the
# HFD-closing class from depletion in the HFD-opening class. Here all three classes --
# shared included -- are scanned with one FIMO command on identical 500 bp windows, so the
# comparison is internally consistent, and the HFD-specific result is checked against the
# pipeline's existing calls as a concordance test.
#
# Conventions copied from GSE236575_analysis.qmd: 500 bp peak-centred window, JASPAR 2024,
# FIMO, a motif counts as present at >= 1 occurrence at p < 1e-4.
#
# CTCFL (MA1102.3, BORIS) is a testis paralogue with a similar motif and is kept SEPARATE
# from the three true CTCF matrices. Script 05's "^CTCF" regex pooled it in with them.
suppressMessages({
  library(GenomicRanges); library(dplyr); library(readr); library(tibble); library(purrr)
  library(stringr); library(tidyr); library(Biostrings); library(BSgenome.Mmusculus.UCSC.mm10)
})
select <- dplyr::select
set.seed(1)

ma  <- "../snATACseq/GSE236575/results/motif_analysis"
db  <- file.path(ma, "databases/JASPAR2024_CORE_vertebrates_non-redundant.meme")
out <- "/private/tmp/claude-503/s/032148929098/scratchpad/ctcf_scan"
dir.create(out, showWarnings = FALSE, recursive = TRUE)
genome <- BSgenome.Mmusculus.UCSC.mm10
eps <- 0.05            # pseudo-count, fold-over-genome units (as scripts 01-05)

ctcf_ids  <- c("MA0139.2", "MA1929.2", "MA1930.2")   # CTCF
ctcfl_ids <- c("MA1102.3")                            # CTCFL / BORIS, reported apart

# ---- 1. the 500 bp windows each class was scanned on ----
peaks_of <- function(cls) {
  f <- if (cls == "shared") file.path(ma, "composite_scan/shared/shared_ap1_per_peak.tsv")
       else file.path(ma, "full_motif_scan", cls, paste0(cls, "_per_peak_all_motifs.tsv"))
  read_tsv(f, show_col_types = FALSE)$peak
}
classes <- c("shared", "HFD_specific", "CHD_specific")
peaks <- set_names(map(classes, peaks_of), classes)
cat(sprintf("Windows: %s\n", paste(sprintf("%s %d", classes, lengths(peaks)), collapse = ", ")))

# ---- 2. sequences -> FASTA ----
for (cls in classes) {
  p <- peaks[[cls]]
  gr <- GRanges(sub(":.*", "", p),
                IRanges(as.integer(sub(".*:([0-9]+)-.*", "\\1", p)),
                        as.integer(sub(".*-", "", p))))
  gr <- trim(GRanges(seqnames(gr), ranges(gr), seqinfo = seqinfo(genome)[seqlevels(gr)]))
  # opaque names: FIMO parses "chr:start-end" headers into genomic coordinates and
  # reports sequence_name as the bare chromosome, which loses the window identity
  s <- getSeq(genome, gr); names(s) <- paste0("w", seq_along(s))
  writeXStringSet(s, file.path(out, paste0(cls, ".fa")))
  cat(sprintf("  %s: %d sequences, median width %d\n", cls, length(s), median(width(s))))
}

# ---- 3. a small MEME file with just the CTCF matrices ----
lines <- read_lines(db)
starts <- which(str_starts(lines, "MOTIF"))
header <- lines[seq_len(starts[1] - 1)]
blocks <- map(seq_along(starts), function(i) {
  to <- if (i < length(starts)) starts[i + 1] - 1 else length(lines)
  lines[starts[i]:to]
})
ids <- str_match(lines[starts], "^MOTIF\\s+(\\S+)")[, 2]
keep <- which(ids %in% c(ctcf_ids, ctcfl_ids))
stopifnot(length(keep) == length(c(ctcf_ids, ctcfl_ids)))
write_lines(c(header, unlist(blocks[keep])), file.path(out, "ctcf.meme"))

# ---- 4. FIMO, one command per class, identical settings ----
fimo <- "/opt/miniconda3/bin/fimo"
counts <- map_dfr(classes, function(cls) {
  tsv <- file.path(out, paste0(cls, "_fimo.tsv"))
  if (!file.exists(tsv)) {
    system2(fimo, c("--text", "--thresh", "1e-4", "--verbosity", "1",
                    file.path(out, "ctcf.meme"), file.path(out, paste0(cls, ".fa"))),
            stdout = tsv)
  }
  d <- read_tsv(tsv, show_col_types = FALSE, progress = FALSE) |>
    filter(!is.na(motif_id), str_starts(sequence_name, "w"))
  stopifnot(nrow(d) > 0)
  tibble(class = cls, peak = peaks[[cls]], w = paste0("w", seq_along(peaks[[cls]]))) |>
    left_join(d |> filter(motif_id %in% ctcf_ids) |> count(w = sequence_name, name = "ctcf_n"),
              by = "w") |>
    left_join(d |> filter(motif_id %in% ctcfl_ids) |> count(w = sequence_name, name = "ctcfl_n"),
              by = "w") |>
    mutate(across(c(ctcf_n, ctcfl_n), ~ replace_na(.x, 0L)))
})
write_csv(counts, "results/ctcf_counts_all_classes.csv.gz")

# ---- 5. concordance with the pipeline's own scan ----
pipe <- read_tsv(file.path(ma, "full_motif_scan/HFD_specific/HFD_specific_per_peak_all_motifs.tsv"),
                 show_col_types = FALSE) |>
  transmute(peak, pipe_ctcf = rowSums(across(all_of(ctcf_ids))) > 0)
chk <- counts |> filter(class == "HFD_specific") |>
  transmute(peak, mine = ctcf_n > 0) |> inner_join(pipe, by = "peak")
cat(sprintf("\nConcordance with pipeline calls on HFD-specific peaks: %.1f%% agree (n=%d); mine %.1f%% vs pipeline %.1f%% positive\n",
            100 * mean(chk$mine == chk$pipe_ctcf), nrow(chk),
            100 * mean(chk$mine), 100 * mean(chk$pipe_ctcf)))

# ---- 6. the test, now with shared as the background ----
posterior_or <- function(k_fg, n_fg, k_bg, n_bg, a = .5, b = .5, ndraw = 2e5) {
  p_fg <- rbeta(ndraw, a + k_fg, b + n_fg - k_fg); p_bg <- rbeta(ndraw, a + k_bg, b + n_bg - k_bg)
  or <- (p_fg / (1 - p_fg)) / (p_bg / (1 - p_bg))
  tibble(or_post = median(or), cri_lo = unname(quantile(or, .025)), cri_hi = unname(quantile(or, .975)))
}
sig <- read_tsv("results/k27ac_peak_signal.tsv.gz", show_col_types = FALSE) |>
  mutate(lw = log10(width))
cnt_gr <- GRanges(sub(":.*", "", counts$peak),
                  IRanges(as.integer(sub(".*:([0-9]+)-.*", "\\1", counts$peak)),
                          as.integer(sub(".*-", "", counts$peak))))
sig$ctcf_n <- NA_integer_
for (cl in classes) {
  idx <- which(sig$class == cl); sub <- which(counts$class == cl)
  h <- findOverlaps(GRanges(sig$seqnames[idx], IRanges(sig$start[idx], sig$end[idx])),
                    cnt_gr[sub], select = "first")
  sig$ctcf_n[idx] <- counts$ctcf_n[sub][h]
}
sig <- sig |> filter(!is.na(ctcf_n)) |> mutate(has_ctcf = ctcf_n > 0)

cat("\n== CTCF motif presence by ATAC class (all three scanned identically) ==\n")
print(as.data.frame(sig |> group_by(class) |>
  summarise(n = n(), pct_ctcf = 100 * mean(has_ctcf), .groups = "drop")), digits = 3)

cat("\n== Against the shared background ==\n")
res <- map_dfr(c("HFD_specific", "CHD_specific"), function(cl) {
  fg <- sig |> filter(class == cl); bg <- sig |> filter(class == "shared")
  d <- bind_rows(fg, bg) |> mutate(class = relevel(factor(class), ref = "shared"))
  co <- summary(glm(has_ctcf ~ class + lw, binomial, d))$coefficients[paste0("class", cl), ]
  bind_cols(tibble(class = cl, pct_fg = 100 * mean(fg$has_ctcf), pct_bg = 100 * mean(bg$has_ctcf)),
            posterior_or(sum(fg$has_ctcf), nrow(fg), sum(bg$has_ctcf), nrow(bg)),
            tibble(or_adj = exp(co[1]), p_adj = co[4]))
})
for (i in seq_len(nrow(res))) with(res[i, ], cat(sprintf(
  "  %-13s CTCF+ %5.1f%% vs shared %5.1f%%   postOR %.2f [%.2f, %.2f]   width-adj %.2f  p=%.3g\n",
  class, pct_fg, pct_bg, or_post, cri_lo, cri_hi, or_adj, p_adj)))
write_csv(res, "results/ctcf_vs_shared.csv")
cat("\nWrote results/ctcf_vs_shared.csv and results/ctcf_counts_all_classes.csv.gz\n")

# ---- 7. where CTCF-motif peaks sit, and how acetylated they are ----
# Two distinct statements that are easy to run together:
#   between classes -- CTCF-motif chromatin does not move with diet;
#   within a class  -- CTCF-motif peaks are accessible but poorly acetylated.
cat("\n== Where CTCF-motif peaks sit ==\n")
where <- counts |> mutate(ctcf = ctcf_n > 0) |> group_by(class) |>
  summarise(peaks = n(), ctcf_pos = sum(ctcf), .groups = "drop") |>
  mutate(pct_of_class = 100 * ctcf_pos / peaks,
         pct_of_all_ctcf_peaks = 100 * ctcf_pos / sum(ctcf_pos),
         pct_of_all_peaks = 100 * peaks / sum(peaks))
print(as.data.frame(where), digits = 3)

cat("\n== H3K27ac by class and CTCF-motif status ==\n")
ac <- sig |>
  mutate(chow = (NCD_001 + NCD_002 + NCD_003) / 3, hfd = (HFD_001 + HFD_002) / 2,
         delta = log2(hfd + eps) - log2(chow + eps), gained = delta >= 1) |>
  group_by(class, has_ctcf) |>
  summarise(n = n(), median_chow = median(chow), median_hfd = median(hfd),
            median_delta = median(delta), pct_gained = 100 * mean(gained), .groups = "drop")
print(as.data.frame(ac), digits = 3)
for (cl in classes) {
  d <- sig |> filter(class == cl) |>
    mutate(chow = (NCD_001 + NCD_002 + NCD_003) / 3,
           delta = log2((HFD_001 + HFD_002) / 2 + eps) - log2(chow + eps))
  cat(sprintf("  %-13s chow level CTCF+ vs CTCF-: p = %.3g ; delta: p = %.3g\n", cl,
              wilcox.test(chow ~ has_ctcf, d)$p.value,
              wilcox.test(delta ~ has_ctcf, d)$p.value))
}
write_csv(where, "results/ctcf_where.csv")
write_csv(ac, "results/ctcf_acetylation.csv")
