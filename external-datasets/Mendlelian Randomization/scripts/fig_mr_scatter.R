# fig_mr_scatter.R — SNP-level MR scatter plots for BMI -> T2D and T2D liability -> BMI.
#
# Reads only results/ (no targets store needed), so it works after a Great Lakes run.
# Run from the project folder:  Rscript scripts/fig_mr_scatter.R
# Writes figures/mr_scatter_bmi_t2d.{pdf,png}.
#
# Panel A  BMI -> T2D: each point is one BMI instrument (SNP effect on BMI vs on T2D), aligned to
#          the BMI-raising allele, with 95% CIs. Lines: IVW-MRE, MRBEE, MR-Egger (with intercept).
# Panel B  T2D liability -> BMI: each point is one T2D instrument, aligned to the T2D-raising allele.
#          Steiger-flagged SNPs (more variance in BMI than in T2D liability, K = 0.10) are
#          highlighted; FTO and MC4R are labelled. Lines: the same three methods as panel A
#          (IVW-MRE, MRBEE, MR-Egger with intercept) on the Steiger-filtered instruments, plus IVW on
#          all instruments (grey dashed) as the unfiltered reference. MR-APSS is on a standardised
#          scale, so it goes in the caption.
# Colours: first three slots of the validated categorical palette (all-pairs safe); points neutral.

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(ggplot2); library(ggrepel); library(patchwork)
})

res <- function(f) read_csv(file.path("results", f), show_col_types = FALSE)
pal <- c(blue = "#2a78d6", orange = "#eb6834", aqua = "#1baf7a")
ink <- c(primary = "#0b0b0b", secondary = "#52514e", muted = "#8a8984", grid = "#e6e5e0")

inst <- res("instruments_classical.csv")
uv   <- res("results_univariable.csv")
st   <- res("t2d_bmi_steiger_results.csv")
fl   <- res("t2d_bmi_steiger_flags.csv")

# Align each SNP to the exposure-raising allele (standard MR scatter convention).
align <- function(d) d |>
  mutate(s = sign(beta_exposure), bx = beta_exposure * s, by = beta_outcome * s,
         sx = se_exposure, sy = se_outcome)

theme_mr <- theme_classic(base_size = 10) +
  theme(axis.line = element_line(colour = ink[["muted"]], linewidth = 0.3),
        axis.ticks = element_line(colour = ink[["muted"]], linewidth = 0.3),
        axis.text = element_text(colour = ink[["secondary"]]),
        axis.title = element_text(colour = ink[["primary"]]),
        plot.title = element_text(colour = ink[["primary"]], face = "bold", size = 11),
        plot.subtitle = element_text(colour = ink[["secondary"]], size = 8.5),
        legend.position = "bottom", legend.title = element_blank(),
        legend.text = element_text(colour = ink[["secondary"]], size = 8.5),
        legend.key.width = unit(1.4, "lines"), legend.box = "vertical",
        legend.spacing.y = unit(0.1, "lines"), legend.margin = margin(0, 0, 0, 0))

fmt <- function(b, se, d = 2) sprintf(paste0("%.", d, "f (%.", d, "f, %.", d, "f)"), b, b - 1.96 * se, b + 1.96 * se)

# ---- Panel A: BMI -> T2D ------------------------------------------------------------------------
a <- inst |> filter(assoc_id == "bmi__t2d") |> align()
ma <- uv |> filter(assoc_id == "bmi__t2d", method %in% c("IVW-MRE", "MRBEE", "MR-Egger"))
lines_a <- tibble(
  method = c("IVW-MRE", "MRBEE", "MR-Egger"),
  slope = ma$b[match(c("IVW-MRE", "MRBEE", "MR-Egger"), ma$method)],
  intercept = c(0, 0, ma$egger_intercept[ma$method == "MR-Egger"]))
lines_a$label <- sprintf("%s: %s", lines_a$method,
                         fmt(lines_a$slope, ma$se[match(lines_a$method, ma$method)]))
lines_a$label <- factor(lines_a$label, lines_a$label)

pA <- ggplot(a, aes(bx, by)) +
  geom_hline(yintercept = 0, colour = ink[["grid"]], linewidth = 0.3) +
  geom_vline(xintercept = 0, colour = ink[["grid"]], linewidth = 0.3) +
  geom_errorbar(aes(ymin = by - 1.96 * sy, ymax = by + 1.96 * sy), colour = ink[["muted"]],
                alpha = 0.35, linewidth = 0.25, width = 0) +
  geom_errorbarh(aes(xmin = bx - 1.96 * sx, xmax = bx + 1.96 * sx), colour = ink[["muted"]],
                 alpha = 0.35, linewidth = 0.25, height = 0) +
  geom_point(colour = ink[["secondary"]], fill = "white", shape = 21, size = 1.4, stroke = 0.4) +
  geom_abline(data = lines_a, aes(slope = slope, intercept = intercept, colour = label,
                                  linetype = label), linewidth = 0.7) +
  scale_colour_manual(values = unname(pal)) +
  scale_linetype_manual(values = c("solid", "solid", "22")) +
  labs(title = "A. BMI → T2D",
       subtitle = sprintf("%d BMI instruments (p < 5×10⁻⁸); log-OR T2D per SD BMI", nrow(a)),
       x = "SNP effect on BMI (SD)", y = "SNP effect on T2D (log-OR)") +
  guides(colour = guide_legend(ncol = 1), linetype = guide_legend(ncol = 1)) +
  theme_mr

# ---- Panel B: T2D liability -> BMI, Steiger-flagged highlighted ------------------------------------
b <- inst |> filter(assoc_id == "t2d__bmi") |> align() |>
  left_join(fl |> select(SNP, drop_steiger, obesity_locus), by = "SNP") |>
  mutate(status = if_else(drop_steiger %in% TRUE, "Steiger-flagged (removed)", "Retained"),
         status = factor(status, c("Retained", "Steiger-flagged (removed)")))
# Same three methods as panel A, fitted on the Steiger-filtered instruments, plus unfiltered IVW as a
# grey dashed reference. MR-Egger keeps its intercept (residual directional pleiotropy).
meth <- c("IVW-MRE", "MRBEE", "MR-Egger")
mf <- st |> filter(filter == "steiger_K0.1", method %in% meth)
m0 <- st |> filter(filter == "none", method == "IVW-MRE")
lines_b <- bind_rows(
  tibble(method = meth, slope = mf$b[match(meth, mf$method)], se = mf$se[match(meth, mf$method)],
         intercept = c(0, 0, mf$egger_intercept[mf$method == "MR-Egger"]),
         label = sprintf("%s, filtered: %s", meth, fmt(slope, se, 3))),
  tibble(method = "ref", slope = m0$b, se = m0$se, intercept = 0,
         label = sprintf("IVW, all instruments: %s", fmt(m0$b, m0$se, 3)))) |>
  mutate(label = factor(label, label))
egg_int <- mf |> filter(method == "MR-Egger")

pB <- ggplot(b, aes(bx, by)) +
  geom_hline(yintercept = 0, colour = ink[["grid"]], linewidth = 0.3) +
  geom_vline(xintercept = 0, colour = ink[["grid"]], linewidth = 0.3) +
  geom_errorbar(aes(ymin = by - 1.96 * sy, ymax = by + 1.96 * sy), colour = ink[["muted"]],
                alpha = 0.35, linewidth = 0.25, width = 0) +
  geom_errorbarh(aes(xmin = bx - 1.96 * sx, xmax = bx + 1.96 * sx), colour = ink[["muted"]],
                 alpha = 0.35, linewidth = 0.25, height = 0) +
  geom_abline(data = lines_b, aes(slope = slope, intercept = intercept, colour = label,
                                  linetype = label), linewidth = 0.7) +
  geom_point(aes(fill = status, size = status), shape = 21, colour = "white", stroke = 0.5) +
  geom_text_repel(data = b |> filter(!is.na(obesity_locus)), aes(label = obesity_locus),
                  colour = ink[["primary"]], size = 3, fontface = "italic", min.segment.length = 0,
                  segment.colour = ink[["muted"]], segment.size = 0.3, box.padding = 0.5, seed = 1) +
  scale_fill_manual(values = c(ink[["muted"]], pal[["orange"]])) +
  scale_size_manual(values = c(1.6, 2.6), guide = "none") +
  scale_colour_manual(values = c(unname(pal), ink[["secondary"]])) +
  scale_linetype_manual(values = c("solid", "solid", "22", "42")) +
  labs(title = "B. T2D liability → BMI",
       subtitle = sprintf("%d T2D instruments; %d Steiger-flagged (liability-scale R², K = 0.10)",
                          nrow(b), sum(b$status != "Retained")),
       x = "SNP effect on T2D (log-OR)", y = "SNP effect on BMI (SD)") +
  guides(fill = guide_legend(nrow = 1, override.aes = list(size = 2.6)),
         colour = guide_legend(ncol = 1), linetype = guide_legend(ncol = 1)) +
  theme_mr

fig <- pA + pB + plot_layout(ncol = 2)
dir.create("figures", showWarnings = FALSE)
ggsave("figures/mr_scatter_bmi_t2d.pdf", fig, width = 10, height = 5.2, device = cairo_pdf)
ggsave("figures/mr_scatter_bmi_t2d.png", fig, width = 10, height = 5.2, dpi = 300, bg = "white")
cat("wrote figures/mr_scatter_bmi_t2d.{pdf,png}\n")
