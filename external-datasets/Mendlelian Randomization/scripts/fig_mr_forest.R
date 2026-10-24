# fig_mr_forest.R — forest plot of IVW-MRE, MRBEE and MR-Egger for BMI -> T2D and T2D liability -> BMI
# on a common SD-per-SD scale.
#
# Reads only results/. Run from the project folder:  Rscript scripts/fig_mr_forest.R
# Writes figures/mr_forest_bmi_t2d.{pdf,png}.
#
# Common scale: T2D is put on its LIABILITY scale using the logistic latent-variable SD, pi/sqrt(3)
# (~1.81): a log-OR divided by 1.81 is a shift in SD of liability. So
#   forward  (log-OR T2D per SD BMI)           / 1.81 -> SD T2D liability per SD BMI
#   reverse  (SD BMI per unit log-odds T2D)     * 1.81 -> SD BMI per SD T2D liability
# This is an approximation (logistic model, no ascertainment correction) but puts both directions
# on one axis. The right-hand column gives each estimate in clinical units, using SD(BMI) ~ 4.8
# kg/m2 (UK Biobank; approximate).

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(ggplot2); library(patchwork)
})

res <- function(f) read_csv(file.path("results", f), show_col_types = FALSE)
pal <- c("IVW-MRE" = "#2a78d6", "MRBEE" = "#eb6834", "MR-Egger" = "#1baf7a")
ink <- c(primary = "#0b0b0b", secondary = "#52514e", muted = "#8a8984", grid = "#e6e5e0")
LIAB <- pi / sqrt(3)      # SD of the logistic latent variable
SD_BMI <- 4.8             # kg/m2, approximate UK Biobank SD
meth <- c("IVW-MRE", "MRBEE", "MR-Egger")

uv <- res("results_univariable.csv")
st <- res("t2d_bmi_steiger_results.csv")

fwd <- uv |> filter(assoc_id == "bmi__t2d", method %in% meth) |>
  transmute(group = "BMI → T2D", set = "All instruments", method, n = n_snp,
            b_std = b / LIAB, se_std = se / LIAB,
            clinical = sprintf("OR %.2f (%.2f, %.2f) per kg/m²",
                               exp(b / SD_BMI), exp((b - 1.96 * se) / SD_BMI), exp((b + 1.96 * se) / SD_BMI)))
rev <- st |> filter(filter %in% c("steiger_K0.1", "none"), method %in% meth) |>
  transmute(group = "T2D liability → BMI",
            set = if_else(filter == "none", "All instruments", "Steiger-filtered"), method, n = n_snp_kept,
            b_std = b * LIAB, se_std = se * LIAB,
            clinical = sprintf("%+.2f (%+.2f, %+.2f) kg/m² per unit log-odds",
                               b * SD_BMI, (b - 1.96 * se) * SD_BMI, (b + 1.96 * se) * SD_BMI))

d <- bind_rows(fwd, rev) |>
  mutate(lo = b_std - 1.96 * se_std, hi = b_std + 1.96 * se_std,
         group = factor(group, c("BMI → T2D", "T2D liability → BMI")),
         set = factor(set, c("All instruments", "Steiger-filtered")),
         method = factor(method, meth),
         row = sprintf("%s  (n = %d)", method, n),
         sub = if_else(group == "BMI → T2D", "All instruments", as.character(set)),
         sub = factor(sub, c("All instruments", "Steiger-filtered")),
         key = paste(group, sub, method),
         primary = !(group == "T2D liability → BMI" & set == "All instruments")) |>
  arrange(group, desc(sub), method)
# Facet rows: forward; reverse filtered (primary); reverse unfiltered (reference).
d <- d |> mutate(panel = case_when(group == "BMI → T2D" ~ "BMI → T2D",
                                   sub == "Steiger-filtered" ~ "T2D liability → BMI\nSteiger-filtered",
                                   TRUE ~ "T2D liability → BMI\nall instruments (reference)"),
                  panel = factor(panel, c("BMI → T2D", "T2D liability → BMI\nSteiger-filtered",
                                          "T2D liability → BMI\nall instruments (reference)")),
                  row = factor(row, rev(unique(row))))

theme_f <- theme_classic(base_size = 10) +
  theme(axis.line.y = element_blank(), axis.ticks.y = element_blank(),
        axis.line.x = element_line(colour = ink[["muted"]], linewidth = 0.3),
        axis.ticks.x = element_line(colour = ink[["muted"]], linewidth = 0.3),
        axis.text = element_text(colour = ink[["secondary"]]),
        axis.title = element_text(colour = ink[["primary"]]),
        strip.background = element_blank(),
        strip.text.y.left = element_text(angle = 0, hjust = 0, colour = ink[["primary"]], face = "bold", size = 9),
        strip.placement = "outside", panel.spacing.y = unit(0.8, "lines"),
        legend.position = "none")

pF <- ggplot(d, aes(x = b_std, y = row)) +
  geom_vline(xintercept = 0, colour = ink[["muted"]], linewidth = 0.4, linetype = "22") +
  geom_errorbar(aes(xmin = lo, xmax = hi, colour = method, alpha = primary),
                width = 0, linewidth = 0.8, orientation = "y") +
  geom_point(aes(fill = method, alpha = primary), shape = 21, colour = "white", size = 3, stroke = 0.6) +
  scale_colour_manual(values = pal) + scale_fill_manual(values = pal) +
  scale_alpha_manual(values = c(`TRUE` = 1, `FALSE` = 0.35)) +
  facet_grid(panel ~ ., scales = "free_y", space = "free_y", switch = "y") +
  labs(x = "Effect, SD of outcome per SD of exposure\n(T2D on the liability scale)", y = NULL) +
  theme_f

pT <- ggplot(d, aes(x = 0, y = row, label = clinical)) +
  geom_text(aes(alpha = primary), hjust = 0, size = 3, colour = ink[["secondary"]]) +
  scale_alpha_manual(values = c(`TRUE` = 1, `FALSE` = 0.5)) +
  scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
  facet_grid(panel ~ ., scales = "free_y", space = "free_y") +
  labs(title = "Clinical units (SD BMI ≈ 4.8 kg/m²)", x = NULL, y = NULL) +
  theme_void(base_size = 10) +
  theme(strip.text = element_blank(), panel.spacing.y = unit(0.8, "lines"), legend.position = "none",
        plot.title = element_text(colour = ink[["primary"]], size = 9, face = "bold", hjust = 0))

fig <- (pF | pT) + plot_layout(widths = c(1.35, 1)) +
  plot_annotation(
    title = "BMI and type 2 diabetes: Mendelian randomization in both directions",
    subtitle = "Three methods per direction; reverse direction shown after Steiger filtering (7 adiposity-acting SNPs incl. FTO, MC4R removed), with unfiltered estimates faded for reference",
    theme = theme(plot.title = element_text(face = "bold", size = 11, colour = ink[["primary"]]),
                  plot.subtitle = element_text(size = 8.5, colour = ink[["secondary"]])))
dir.create("figures", showWarnings = FALSE)
ggsave("figures/mr_forest_bmi_t2d.pdf", fig, width = 10, height = 4.6, device = cairo_pdf)
ggsave("figures/mr_forest_bmi_t2d.png", fig, width = 10, height = 4.6, dpi = 300, bg = "white")
print(d |> select(panel, method, b_std, lo, hi, clinical) |> mutate(across(where(is.numeric), \(x) round(x, 3))), n = 20)
