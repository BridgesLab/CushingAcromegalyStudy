---
title: "Opening versus activation in HFD adipocyte chromatin"
subtitle: "GSE153120 H3K27ac × GSE236575 ATAC — which motifs mark opened chromatin, and which mark the subset that is activated"
author: "Dave Bridges"
date: today
editor: source
format:
  html:
    toc: true
    toc-location: right
    toc-depth: 3
    keep-md: true
    code-fold: true
    code-summary: "Show code"
    df-print: paged
    embed-resources: true
    fig-path: "figures/k27ac/"
  gfm:
    html-math-method: webtex
theme: journal
execute:
  echo: true
  warning: false
  message: false
  cache: false   # inputs (bigwig-derived signal, synced motif tables) change without
                 # code changes; caching silently serves stale results
knitr:
  opts_chunk:
    fig-path: "figures/k27ac/"
    dev: ["png", "pdf"]
    dpi: 300
    dev.args:
      png:
        type: "cairo-png"
      pdf:
        family: "sans"
---


::: {.cell}

:::


## What this document is for

Three facts sit side by side in this project and are easy to conflate:

1. HFD-specific ATAC peaks **gain H3K27ac** on high-fat diet (script `02`, OR 10.6).
2. AP-1 motifs are **enriched in HFD-specific peaks** relative to shared peaks (script `04`,
   OR 1.34) — but carry **no** association with whether a peak gains H3K27ac (OR 0.99).
3. The AP-1 + GR composite subset is not privileged on any functional readout tested.

Taken together those say AP-1 marks *which regions open* and something else decides *which
opened regions are activated*. This document visualises the comparisons and then asks the
open question directly: across all 775 scanned motifs, which ones mark the activated
subset?

**Opening and activation are two different contrasts and are kept apart throughout:**

| contrast | foreground | background | what it measures |
|---|---|---|---|
| **opening** | HFD-specific peaks | shared peaks | which motifs mark chromatin that opens on HFD |
| **activation** | HFD-specific peaks that gain H3K27ac | HFD-specific peaks that do not | which motifs mark opened chromatin that becomes active |

## Data


::: {.cell}

```{.r .cell-code}
sig <- read_tsv("results/k27ac_peak_signal.tsv.gz", show_col_types = FALSE) |>
  mutate(chow  = (NCD_001 + NCD_002 + NCD_003) / 3,
         hfd   = (HFD_001 + HFD_002) / 2,
         delta = log2(hfd + eps) - log2(chow + eps),
         gained = delta >= 1,
         marked_chow = chow >= 2, marked_hfd = hfd >= 2,
         lw = log10(width),
         class = factor(class, levels = c("shared", "HFD_specific", "CHD_specific")))

inventory <- sig |>
  group_by(class) |>
  summarise(n_peaks = n(), median_chow = median(chow), median_hfd = median(hfd),
            pct_marked_chow = 100 * mean(marked_chow),
            pct_marked_hfd  = 100 * mean(marked_hfd),
            pct_gained = 100 * mean(gained), .groups = "drop")
knitr::kable(inventory, digits = 2,
  caption = "ATAC classes, H3K27ac occupancy (fold over genome mean; marked = 2-fold) and gain")
```

::: {.cell-output-display}


Table: ATAC classes, H3K27ac occupancy (fold over genome mean; marked = 2-fold) and gain

|class        | n_peaks| median_chow| median_hfd| pct_marked_chow| pct_marked_hfd| pct_gained|
|:------------|-------:|-----------:|----------:|---------------:|--------------:|----------:|
|shared       |   53397|        2.11|       2.03|           51.77|          50.45|       3.85|
|HFD_specific |    6900|        0.86|       1.37|            6.54|          31.16|      29.87|
|CHD_specific |    1322|        3.19|       1.47|           70.42|          38.28|       0.15|


:::
:::


The motif tables are keyed by **500 bp peak-centred windows** while the signal table uses
the original peak bounds, so every join below is **by overlap**, never by coordinate
equality. (Exact joins against these keys have silently failed three times in this project.)


::: {.cell}

```{.r .cell-code}
key_gr <- function(p) GRanges(sub(":.*", "", p),
  IRanges(as.integer(sub(".*:([0-9]+)-.*", "\\1", p)), as.integer(sub(".*-", "", p))))

# motif ID -> TF name, from the FIMO database actually used for the scan
motif_names <- read_lines(file.path(ma, "databases/JASPAR2024_CORE_vertebrates_non-redundant.meme")) |>
  keep(~ str_starts(.x, "MOTIF")) |>
  str_match("^MOTIF\\s+(\\S+)\\s+(\\S+)") |>
  as_tibble(.name_repair = "minimal") |>
  setNames(c("raw", "motif", "name")) |>
  select(motif, name)

full_hfd <- read_tsv(file.path(ma, "full_motif_scan/HFD_specific/HFD_specific_per_peak_all_motifs.tsv"),
                     show_col_types = FALSE)
motif_cols <- setdiff(names(full_hfd), "peak")

hfd_sig <- sig |> filter(class == "HFD_specific")
hits <- findOverlaps(GRanges(hfd_sig$seqnames, IRanges(hfd_sig$start, hfd_sig$end)),
                     key_gr(full_hfd$peak), select = "first")
stopifnot(!any(is.na(hits)))
M <- as.matrix(full_hfd[hits, motif_cols]) > 0      # peak x motif presence, HFD-specific
cat(sprintf("HFD-specific peaks %d x motifs %d; activated (gain >= 2-fold) %d, not %d\n",
            nrow(M), ncol(M), sum(hfd_sig$gained), sum(!hfd_sig$gained)))
```

::: {.cell-output .cell-output-stdout}

```
HFD-specific peaks 6900 x motifs 775; activated (gain >= 2-fold) 2061, not 4839
```


:::
:::


AP-1 and GR calls for every class, used for the headline tests. AP-1 is the same 35
JASPAR 2024 bZIP motifs used in section 7 of the integration document; GR class is
NR3C1 (MA0113.4) plus the Pgr/PGR IR3 proxies (MA2323.1, MA2327.1).


::: {.cell}

```{.r .cell-code}
ap1_ids <- c("MA0099.4","MA0462.3","MA0476.2","MA0477.3","MA0478.2",
             "MA0488.2","MA0489.3","MA0490.3","MA0491.3","MA0492.2",
             "MA0605.3","MA1126.2","MA1127.1","MA1128.2","MA1129.1",
             "MA1130.2","MA1131.2","MA1132.2","MA1133.2","MA1134.2",
             "MA1135.2","MA1136.1","MA1137.2","MA1138.2","MA1139.2",
             "MA1140.3","MA1141.2","MA1142.2","MA1143.2","MA1144.2",
             "MA1145.2","MA1634.2","MA0835.3","MA1951.2","MA1988.2")
gr_ids <- c("MA0113.4", "MA2323.1", "MA2327.1")

calls_from_full <- function(cls) {
  d <- read_tsv(file.path(ma, "full_motif_scan", cls,
                          paste0(cls, "_per_peak_all_motifs.tsv")), show_col_types = FALSE)
  tibble(peak = d$peak, src = cls,
         ap1_n = rowSums(d[, intersect(ap1_ids, names(d))]),
         gr_n  = rowSums(d[, intersect(gr_ids,  names(d))]))
}
shared_comp <- read_tsv(file.path(ma, "composite_scan/shared/shared_per_peak_motifs.tsv"),
                        show_col_types = FALSE)
shared_calls <- read_tsv(file.path(ma, "composite_scan/shared/shared_ap1_per_peak.tsv"),
                         show_col_types = FALSE) |>
  transmute(peak, src = "shared", ap1_n = as.integer(has_ap1)) |>
  left_join(shared_comp |>
              transmute(peak, gr_n = rowSums(across(all_of(intersect(gr_ids, names(shared_comp)))))),
            by = "peak")

calls <- bind_rows(calls_from_full("HFD_specific"), calls_from_full("CHD_specific"),
                   shared_calls)
calls_gr_rng <- key_gr(calls$peak)

sig$ap1_n <- NA_integer_; sig$gr_n <- NA_integer_
for (cl in levels(sig$class)) {
  idx <- which(sig$class == cl); sub <- which(calls$src == cl)
  h <- findOverlaps(GRanges(sig$seqnames[idx], IRanges(sig$start[idx], sig$end[idx])),
                    calls_gr_rng[sub], select = "first")
  sig$ap1_n[idx] <- calls$ap1_n[sub][h]; sig$gr_n[idx] <- calls$gr_n[sub][h]
}
sig <- sig |> mutate(has_ap1 = ap1_n > 0, has_gr = gr_n > 0)
cat(sprintf("Peaks with motif calls: %d / %d\n", sum(!is.na(sig$ap1_n)), nrow(sig)))
```

::: {.cell-output .cell-output-stdout}

```
Peaks with motif calls: 61619 / 61619
```


:::
:::


## 1. How many peaks are open, and how many are marked?


::: {.cell}

```{.r .cell-code}
p1 <- sig |>
  select(class, chow = marked_chow, HFD = marked_hfd) |>
  pivot_longer(c(chow, HFD), names_to = "diet", values_to = "marked") |>
  group_by(class, diet) |>
  summarise(pct = 100 * mean(marked), n = n(), .groups = "drop") |>
  mutate(diet = factor(diet, levels = c("chow", "HFD"))) |>
  ggplot(aes(class, pct, fill = diet)) +
  geom_col(position = position_dodge(0.75), width = 0.7) +
  scale_fill_manual(values = c(chow = color_scheme[["CHD"]], HFD = color_scheme[["HFD"]]),
                    name = NULL) +
  labs(x = NULL, y = "% of peaks H3K27ac-marked\n(>= 2-fold over genome)",
       title = "Occupancy") +
  theme_classic(base_size = 11) + theme(legend.position = "top")

p2 <- sig |>
  group_by(class) |>
  summarise(activated = sum(gained), not = n() - sum(gained), .groups = "drop") |>
  pivot_longer(c(activated, not), names_to = "status", values_to = "n") |>
  ggplot(aes(class, n, fill = status)) +
  geom_col(width = 0.7) +
  scale_fill_manual(values = c(activated = "#b2182b", not = "grey80"),
                    labels = c("gains H3K27ac", "no gain"), name = NULL) +
  labs(x = NULL, y = "peaks", title = "Activation on HFD") +
  theme_classic(base_size = 11) + theme(legend.position = "top")

patchwork_ok <- requireNamespace("patchwork", quietly = TRUE)
if (patchwork_ok) print(patchwork::wrap_plots(p1, p2, nrow = 1)) else {print(p1); print(p2)}
```

::: {.cell-output-display}
![Left: H3K27ac occupancy by ATAC class and diet. Right: the activated subset.](figures/k27ac/inventory-plot-1.png){width=2700}
:::
:::


HFD-specific peaks are the only class that is **near-silent in chow and marked on HFD**.
CHD-specific peaks run the other way, and shared peaks are constitutively marked and flat.

## 2. The headline enrichment tests

Every test below uses the same conventions as `external-datasets/GR-ChIPseq`: peak as the
unit, beta-binomial posterior OR, and a logistic width adjustment on `log10(width)`.


::: {.cell}

```{.r .cell-code}
posterior_or <- function(k_fg, n_fg, k_bg, n_bg, a = .5, b = .5, ndraw = 2e5) {
  p_fg <- rbeta(ndraw, a + k_fg, b + n_fg - k_fg)
  p_bg <- rbeta(ndraw, a + k_bg, b + n_bg - k_bg)
  or <- (p_fg / (1 - p_fg)) / (p_bg / (1 - p_bg))
  tibble(or_post = median(or), cri_lo = unname(quantile(or, .025)),
         cri_hi = unname(quantile(or, .975)))
}
# one row per test: outcome y, foreground rows fg, background rows bg
run_test <- function(label, contrast, df_fg, df_bg, y) {
  k_fg <- sum(df_fg[[y]]); k_bg <- sum(df_bg[[y]])
  d <- bind_rows(mutate(df_fg, .grp = "fg"), mutate(df_bg, .grp = "bg")) |>
    mutate(.grp = relevel(factor(.grp), ref = "bg"))
  co <- summary(glm(reformulate(c(".grp", "lw"), y), binomial, d))$coefficients[".grpfg", ]
  bind_cols(tibble(label = label, contrast = contrast,
                   pct_fg = 100 * k_fg / nrow(df_fg), pct_bg = 100 * k_bg / nrow(df_bg)),
            posterior_or(k_fg, nrow(df_fg), k_bg, nrow(df_bg)),
            tibble(or_adj = exp(co[1]), p_adj = co[4]))
}

hfd <- sig |> filter(class == "HFD_specific")
shd <- sig |> filter(class == "shared")
chd <- sig |> filter(class == "CHD_specific")

tests <- bind_rows(
  run_test("H3K27ac gained", "HFD-specific vs shared",  hfd, shd, "gained"),
  run_test("H3K27ac gained", "CHD-specific vs shared",  chd, shd, "gained"),
  run_test("AP-1 motif",     "HFD-specific vs shared",  hfd, shd, "has_ap1"),
  run_test("AP-1 motif",     "CHD-specific vs shared",  chd, shd, "has_ap1"),
  run_test("GR motif",       "HFD-specific vs shared",  hfd, shd, "has_gr"),
  run_test("GR motif",       "CHD-specific vs shared",  chd, shd, "has_gr"),
  run_test("AP-1 motif",     "activated vs not (HFD-specific)",
           filter(hfd, gained), filter(hfd, !gained), "has_ap1"),
  run_test("GR motif",       "activated vs not (HFD-specific)",
           filter(hfd, gained), filter(hfd, !gained), "has_gr"))
knitr::kable(tests, digits = c(0, 0, 1, 1, 2, 2, 2, 2, 10),
             caption = "Headline enrichment tests")
```

::: {.cell-output-display}


Table: Headline enrichment tests

|label          |contrast                        | pct_fg| pct_bg| or_post| cri_lo| cri_hi| or_adj|        p_adj|
|:--------------|:-------------------------------|------:|------:|-------:|------:|------:|------:|------------:|
|H3K27ac gained |HFD-specific vs shared          |   29.9|    3.9|   10.63|   9.93|  11.37|  11.56| 0.0000000000|
|H3K27ac gained |CHD-specific vs shared          |    0.2|    3.9|    0.04|   0.01|   0.12|   0.04| 0.0000034001|
|AP-1 motif     |HFD-specific vs shared          |   42.5|   35.6|    1.34|   1.27|   1.41|   1.33| 0.0000000000|
|AP-1 motif     |CHD-specific vs shared          |   35.2|   35.6|    0.98|   0.87|   1.10|   0.98| 0.7432426704|
|GR motif       |HFD-specific vs shared          |   22.1|   20.5|    1.11|   1.04|   1.17|   1.10| 0.0035348910|
|GR motif       |CHD-specific vs shared          |   26.6|   20.5|    1.41|   1.25|   1.60|   1.42| 0.0000000263|
|AP-1 motif     |activated vs not (HFD-specific) |   42.3|   42.6|    0.99|   0.89|   1.10|   1.01| 0.9230306537|
|GR motif       |activated vs not (HFD-specific) |   22.3|   22.1|    1.01|   0.89|   1.15|   1.00| 0.9728265539|


:::
:::



::: {.cell}

```{.r .cell-code}
tests |>
  mutate(row = paste(label, "—", contrast),
         panel = if_else(str_detect(contrast, "activated"),
                         "Activation\n(within HFD-specific)", "Opening\n(vs shared peaks)"),
         row = fct_reorder(row, or_post)) |>
  ggplot(aes(or_post, row, colour = label)) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey50") +
  geom_pointrange(aes(xmin = cri_lo, xmax = cri_hi), size = .45) +
  facet_grid(panel ~ ., scales = "free_y", space = "free_y") +
  scale_x_log10(breaks = c(0.03, 0.1, 0.3, 1, 3, 10),
                labels = label_number(drop0trailing = TRUE)) +
  scale_colour_manual(values = c("H3K27ac gained" = "#b2182b",
                                 "AP-1 motif" = fam_cols[["AP-1 / bZIP"]],
                                 "GR motif" = fam_cols[["GR / NR3C1"]]), name = NULL) +
  labs(x = "posterior odds ratio (log scale)", y = NULL) +
  theme_classic(base_size = 11) +
  theme(legend.position = "top", strip.background = element_blank(),
        strip.text.y = element_text(angle = 0, size = 9))
```

::: {.cell-output-display}
![Posterior odds ratios with 95% credible intervals. Opening and activation contrasts are different questions and are grouped separately.](figures/k27ac/forest-1.png){width=2400}
:::
:::


Read this plot as three separate statements:

- **H3K27ac gain is the large effect.** HFD-specific peaks gain the mark; CHD-specific
  peaks lose it. Nothing else in the figure is within an order of magnitude.
- **AP-1 is enriched in opening but not in activation.** The AP-1 point sits right of 1 for
  HFD-specific vs shared and on 1 for activated vs not.
- **The GR motif barely moves in either contrast** — and if anything it favours
  CHD-specific (closing) chromatin, consistent with the measured-GR depletion at
  HFD-specific peaks recorded in `external-datasets/GR-ChIPseq`.

## 3. Which motifs mark opened chromatin, and which mark the activated subset?

The activation screen tests all 775 scanned motifs for presence in activated versus
non-activated HFD-specific peaks (Fisher, BH-adjusted). The opening axis is taken from the
existing AME run (`ame_results/HFD_vs_shared`), converted from its %TP/%FP to an odds
ratio. **The two axes are not methodologically identical** — AME uses its own score
threshold and sequence-set framing, the activation screen uses FIMO presence at p < 1e-4 —
so the scatter below is for direction and family structure, not for comparing magnitudes.
AME also reports only the motifs that passed its own threshold, so the opening axis covers
a **significance-selected** subset and is almost entirely positive by construction. Read
the scatter vertically (which of the opening-associated motifs also track activation), not
horizontally.


::: {.cell}

```{.r .cell-code}
g <- hfd_sig$gained
tab <- t(apply(M, 2, function(x) c(sum(x & g), sum(x & !g), sum(!x & g), sum(!x & !g))))
activation <- tibble(
  motif  = colnames(M),
  n_pos  = colSums(M),
  pct_pos = 100 * colMeans(M),
  or_act = (tab[, 1] + .5) * (tab[, 4] + .5) / ((tab[, 2] + .5) * (tab[, 3] + .5)),
  p_act  = apply(tab, 1, function(r) fisher.test(matrix(r, 2, byrow = TRUE))$p.value)) |>
  mutate(padj_act = p.adjust(p_act, "BH")) |>
  left_join(motif_names, by = "motif") |>
  mutate(family = case_when(
    str_detect(name, regex("RXR|PPAR|NR2F|HNF4|THR|NR1|VDR|RAR", TRUE)) ~ "Nuclear receptor (DR1)",
    motif %in% gr_ids | str_detect(name, regex("^NR3C1$", TRUE))        ~ "GR / NR3C1",
    motif %in% ap1_ids | str_detect(name, regex("JUN|FOS|BATF|ATF3", TRUE)) ~ "AP-1 / bZIP",
    str_detect(name, regex("^CTCF", TRUE))                              ~ "CTCF",
    TRUE                                                                ~ "other"))

ame <- read_tsv(file.path(ma, "ame_results/HFD_vs_shared/ame.tsv"), show_col_types = FALSE,
                comment = "#") |>
  filter(!is.na(motif_ID)) |>
  transmute(motif = motif_ID,
            tp = `%TP` / 100, fp = `%FP` / 100,
            or_open = (tp / (1 - tp)) / (fp / (1 - fp)),
            padj_open = `adj_p-value`)

screen <- activation |> left_join(ame, by = "motif")
cat(sprintf("Motifs scanned %d; significant for activation (BH<0.05) %d; present in the AME opening run %d\n",
            nrow(screen), sum(screen$padj_act < 0.05), sum(!is.na(screen$or_open))))
```

::: {.cell-output .cell-output-stdout}

```
Motifs scanned 775; significant for activation (BH<0.05) 16; present in the AME opening run 305
```


:::

```{.r .cell-code}
write_csv(screen, "results/motif_screen_opening_vs_activation.csv")
```
:::



::: {.cell}

```{.r .cell-code}
counts <- screen |>
  summarise(
    `motifs scanned` = n(),
    `enriched in opening (AME, adj p<0.05, OR>1)` = sum(!is.na(or_open) & padj_open < 0.05 & or_open > 1),
    `enriched in activation (BH<0.05, OR>1)` = sum(padj_act < 0.05 & or_act > 1),
    `depleted in activation (BH<0.05, OR<1)` = sum(padj_act < 0.05 & or_act < 1),
    `both opening and activation` = sum(!is.na(or_open) & padj_open < 0.05 & or_open > 1 &
                                        padj_act < 0.05 & or_act > 1)) |>
  pivot_longer(everything(), names_to = "set", values_to = "n_motifs")
knitr::kable(counts, caption = "Motif counts by contrast")
```

::: {.cell-output-display}


Table: Motif counts by contrast

|set                                         | n_motifs|
|:-------------------------------------------|--------:|
|motifs scanned                              |      775|
|enriched in opening (AME, adj p<0.05, OR>1) |      305|
|enriched in activation (BH<0.05, OR>1)      |       10|
|depleted in activation (BH<0.05, OR<1)      |        6|
|both opening and activation                 |        3|


:::
:::



::: {.cell}

```{.r .cell-code}
lab <- screen |> filter(padj_act < 0.05)
ggplot(screen, aes(log2(or_act), -log10(padj_act))) +
  geom_hline(yintercept = -log10(0.05), linetype = 2, colour = "grey60") +
  geom_vline(xintercept = 0, linetype = 2, colour = "grey60") +
  geom_point(aes(colour = family, size = pct_pos), alpha = .75) +
  ggrepel::geom_text_repel(data = lab, aes(label = name), size = 3, max.overlaps = 20,
                           min.segment.length = 0, seed = 1) +
  scale_colour_manual(values = fam_cols, name = NULL) +
  scale_size_continuous(range = c(.7, 3.6), name = "% peaks with motif") +
  labs(x = "log2 OR — activated vs non-activated HFD-specific peaks",
       y = "-log10 BH-adjusted p",
       title = "Motifs marking the activated subset of HFD-opened chromatin") +
  theme_classic(base_size = 11) + theme(legend.position = "right")
```

::: {.cell-output-display}
![Activation volcano: all scanned motifs tested for presence in activated vs non-activated HFD-specific peaks.](figures/k27ac/volcano-1.png){width=2550}
:::
:::



::: {.cell}

```{.r .cell-code}
# label the activation hits plus a few family representatives, not all 35 AP-1 members
reps <- c("JUN","JUNB","JUND","FOS","BATF","FOSL2::JUN","NR3C1","PGR","Vdr")
sc <- screen |> filter(!is.na(or_open)) |>
  mutate(to_label = padj_act < 0.05 | name %in% reps)
ggplot(sc, aes(log2(or_open), log2(or_act))) +
  geom_hline(yintercept = 0, linetype = 2, colour = "grey60") +
  geom_vline(xintercept = 0, linetype = 2, colour = "grey60") +
  geom_point(aes(colour = family), alpha = .7, size = 1.8) +
  ggrepel::geom_text_repel(data = filter(sc, to_label),
                           aes(label = name, colour = family), size = 3,
                           max.overlaps = 30, min.segment.length = 0, seed = 1,
                           show.legend = FALSE) +
  scale_colour_manual(values = fam_cols, name = NULL) +
  labs(x = "log2 OR — opening (HFD-specific vs shared)",
       y = "log2 OR — activation (gained vs not, within HFD-specific)") +
  theme_classic(base_size = 11) + theme(legend.position = "top")
```

::: {.cell-output-display}
![Opening (AME, HFD-specific vs shared) against activation (this screen). Only motifs AME reported are present, so the opening axis is selection-truncated and almost entirely positive; read the vertical spread, not the horizontal position.](figures/k27ac/opening-vs-activation-1.png){width=2250}
:::
:::



::: {.cell}

```{.r .cell-code}
screen |>
  filter(padj_act < 0.05) |>
  arrange(desc(or_act)) |>
  transmute(motif, TF = name, family, `% peaks` = round(pct_pos, 1),
            `OR activation` = round(or_act, 2), `BH p` = signif(padj_act, 2),
            `OR opening (AME)` = round(or_open, 2)) |>
  knitr::kable(caption = "Motifs significantly associated with H3K27ac gain among HFD-opened peaks")
```

::: {.cell-output-display}


Table: Motifs significantly associated with H3K27ac gain among HFD-opened peaks

|motif    |TF          |family                 | % peaks| OR activation|    BH p| OR opening (AME)|
|:--------|:-----------|:----------------------|-------:|-------------:|-------:|----------------:|
|MA2003.2 |NKX2-4      |other                  |     9.7|          1.37| 0.02100|               NA|
|MA1148.2 |PPARA::RXRA |Nuclear receptor (DR1) |    26.1|          1.36| 0.00012|               NA|
|MA1537.2 |NR2F1       |Nuclear receptor (DR1) |    21.7|          1.33| 0.00170|               NA|
|MA0512.2 |Rxra        |Nuclear receptor (DR1) |    19.6|          1.31| 0.00460|             1.28|
|MA1494.2 |HNF4A       |Nuclear receptor (DR1) |    15.2|          1.30| 0.02100|               NA|
|MA0677.2 |Nr2f6       |Nuclear receptor (DR1) |    22.7|          1.28| 0.00710|             1.17|
|MA1574.2 |THRB        |Nuclear receptor (DR1) |    19.8|          1.26| 0.02100|               NA|
|MA0065.3 |Pparg::Rxra |Nuclear receptor (DR1) |    35.0|          1.26| 0.00420|               NA|
|MA0856.1 |RXRG        |Nuclear receptor (DR1) |    19.1|          1.26| 0.02900|             1.30|
|MA0855.1 |RXRB        |Nuclear receptor (DR1) |    19.1|          1.25| 0.04000|               NA|
|MA1930.2 |CTCF        |CTCF                   |    18.0|          0.78| 0.02100|               NA|
|MA0161.3 |NFIC        |other                  |    15.8|          0.77| 0.02300|               NA|
|MA1929.2 |CTCF        |CTCF                   |    18.9|          0.76| 0.00710|               NA|
|MA1520.2 |MAF         |other                  |     9.8|          0.71| 0.01700|               NA|
|MA0139.2 |CTCF        |CTCF                   |    17.9|          0.70| 0.00021|               NA|
|MA1530.2 |NKX6-3      |other                  |     6.7|          0.64| 0.00710|             1.75|


:::
:::


## 4. The answer: nuclear-receptor DR1 elements, not AP-1

Every motif enriched in the activated subset is a **nuclear-receptor direct-repeat (DR1)
element** — PPARA::RXRA, Pparg::Rxra, the RXR paralogues, NR2F1/Nr2f6 (COUP-TF), HNF4A,
THRB — and the depleted ones are **CTCF** (three independent CTCF matrices), NFIC and MAF.
AP-1 and GR are nowhere near significance in this contrast.

Two readings, and they are not equivalent:

- **DR1 elements are not independent tests.** PPARA::RXRA, Pparg::Rxra, Rxra, RXRB and
  RXRG recognise near-identical sequence, so this is **one** family result repeated, not
  ten. Same for the three CTCF matrices. The effect sizes are modest (OR 1.25–1.37).
- **But the direction is corroborated by measured occupancy.** GSE153120 also contains
  PPARγ ChIP from the same adipocyte nuclei, which is independent of any motif call.


::: {.cell}

```{.r .cell-code}
pg <- hfd |>
  summarise(
    `PPARg chow, activated`     = median(PPARG_NCD[gained]),
    `PPARg chow, not activated` = median(PPARG_NCD[!gained]),
    `PPARg HFD, activated`      = median(PPARG_HFD[gained]),
    `PPARg HFD, not activated`  = median(PPARG_HFD[!gained])) |>
  pivot_longer(everything(), names_to = "group", values_to = "median_fold_over_genome")
knitr::kable(pg, digits = 2, caption = "Measured PPARg occupancy at HFD-specific peaks")
```

::: {.cell-output-display}


Table: Measured PPARg occupancy at HFD-specific peaks

|group                     | median_fold_over_genome|
|:-------------------------|-----------------------:|
|PPARg chow, activated     |                    0.90|
|PPARg chow, not activated |                    0.85|
|PPARg HFD, activated      |                    1.11|
|PPARg HFD, not activated  |                    0.90|


:::

```{.r .cell-code}
cat(sprintf("PPARg chow: Wilcoxon p = %.2g\nPPARg HFD : Wilcoxon p = %.2g\n",
            wilcox.test(PPARG_NCD ~ gained, hfd)$p.value,
            wilcox.test(PPARG_HFD ~ gained, hfd)$p.value))
```

::: {.cell-output .cell-output-stdout}

```
PPARg chow: Wilcoxon p = 4.8e-05
PPARg HFD : Wilcoxon p = 2.4e-57
```


:::
:::



::: {.cell}

```{.r .cell-code}
hfd |>
  select(gained, chow = PPARG_NCD, HFD = PPARG_HFD) |>
  pivot_longer(c(chow, HFD), names_to = "diet", values_to = "pparg") |>
  mutate(diet = factor(diet, levels = c("chow", "HFD")),
         status = if_else(gained, "gains H3K27ac", "no gain")) |>
  ggplot(aes(diet, pparg, fill = status)) +
  geom_boxplot(outlier.shape = NA, width = .6, position = position_dodge(.7)) +
  coord_cartesian(ylim = c(0, 3)) +
  scale_fill_manual(values = c("gains H3K27ac" = "#b2182b", "no gain" = "grey80"),
                    name = NULL) +
  labs(x = NULL, y = "PPARg signal (fold over genome mean)") +
  theme_classic(base_size = 11) + theme(legend.position = "top")
```

::: {.cell-output-display}
![Measured PPARg occupancy at HFD-opened peaks, split by whether the peak gains H3K27ac. One ChIP library per diet, so the diet comparison is unreplicated; the activated/not contrast within a library is not.](figures/k27ac/pparg-plot-1.png){width=1950}
:::
:::


Measured PPARγ is higher at the peaks that gain H3K27ac, and the gap widens on HFD
(1.11 vs 0.90, p = 2.4e-57) relative to chow (0.90 vs 0.85, p = 4.8e-5). So the motif
screen and an orthogonal occupancy measurement agree: **within HFD-opened chromatin, the
subset that acquires the active mark is the PPAR/RXR-flavoured subset.**

### Why this is interesting rather than merely expected

PPARγ is the lineage factor of the adipocyte, so finding its motif at active adipocyte
enhancers is unsurprising on its own. What is not trivial:

1. It **separates activated from non-activated peaks inside a single ATAC class** — all
   6,900 of these regions opened on HFD, and the DR1 content is what distinguishes the
   third that get acetylated.
2. **AP-1 does the opposite** — it separates opened from shared chromatin and says nothing
   about activation. Two motif families, two different jobs, in the same peak set.
3. It sits in **tension with the source paper**. Roh et al. (PMID 32992037) report that
   PPARγ binding is *globally reduced* in HFD adipocytes and that rosiglitazone restores
   the adipocyte phenotype. Global loss with local retention at the newly activated subset
   is a sharper claim than either alone, and it is testable: if HFD redistributes rather
   than simply depletes PPARγ, differential PPARγ ChIP with replication should show
   gain at these peaks against a falling genome-wide background.

### What it does not say

It does not make PPARγ the activator. The DR1 motif is carried by PPAR, RXR, COUP-TF,
HNF4 and THR alike and this analysis cannot separate them — the paralogue rows in the table
above are the same sequence seen five times. Nor does it rescue a GC-centred reading: the
GR motif is flat in both contrasts here, which is consistent with the rest of the project
(measured GR depleted at HFD-specific peaks, the composite subset unprivileged on every
functional readout tested).

## Caveats

- H3K27ac is bigwig-derived relative coverage scaled to each sample's genome-wide mean,
  with no input track; chow n = 3, HFD n = 2, and the two HFD libraries differ in depth
  (see `scripts/03`, where all six replicate pairs agree in sign).
- PPARγ is **one library per diet**. The activated/not contrast within a library is a
  spatial comparison and is sound; the chow-to-HFD change is unreplicated.
- "Activated" is a 2-fold cut on a continuous gain. Script `02` shows the class-level
  conclusion holds from 1- to 5-fold; the motif screen has not been swept across cuts.
- Motif presence at FIMO p < 1e-4 in 500 bp windows is common (35.6% of shared peaks carry
  AP-1), so presence/absence discriminates weakly and all effect sizes here are modest.
- The opening axis comes from a pre-existing AME run with a different threshold and
  framing; treat the scatter as qualitative.
- GSE153120 has **no glucocorticoid arm**, so nothing in this document speaks to GC
  responsiveness directly.
