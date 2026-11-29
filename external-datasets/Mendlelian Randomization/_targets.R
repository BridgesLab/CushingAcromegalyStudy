# _targets.R — BMI -> T2D, latent confounding, and stress (Stages 0-4; Stage 5 is the report).
#
# Run from this folder:
#   targets::tar_make()                                   # everything (CAUSE needs Great Lakes)
#   targets::tar_make(names = !starts_with("cause_"))     # local, no CAUSE
#   targets::tar_visnetwork()
# On Great Lakes: sbatch greatlakes/run_greatlakes.sbatch  (sets PIPELINE_PROFILE=greatlakes)
# Reports (local): quarto render stages.qmd; quarto render decision_summary.qmd  (read results/ only)
#
# Standalone: everything this folder needs is in R/, config.yml and data/cache/ (fetched by
# scripts/fetch_reference.sh and the gwas_file targets).

library(targets)
library(tarchetypes)
library(crew)

tar_source("R")

cfg     <- yaml::read_yaml("config.yml")
ds      <- dataset_table(cfg)
assoc   <- association_table(cfg)
mvt     <- mvmr_table(cfg)
profile <- Sys.getenv("PIPELINE_PROFILE", "local")

# Stage 0-6 traits vs the Stage 7 outcome extension. The two get separate dataset maps so the
# original targets keep their exact commands (adding outcomes rebuilds nothing already run).
EXT_KEYS <- unlist(cfg$extension_outcomes)
ds_orig  <- ds |> dplyr::filter(!key %in% EXT_KEYS)
ds_ext   <- ds |> dplyr::filter(key %in% EXT_KEYS)

CFG_QC   <- cfg$qc
CFG_INST <- cfg$instruments$classical
CFG_METH <- cfg$methods
# EQUIV holds only the Stage 1-4 bounds (unchanged since 2026-10-07); EQUIV_EXT adds the Stage 7
# ext_* entries, so adding them does not invalidate the Stage 3 mediation targets.
EQUIV_EXT <- cfg$equivalence
EQUIV    <- EQUIV_EXT[!startsWith(names(EQUIV_EXT), "ext_")]
LD_BFILE <- cfg$paths$ld_bfile
GWAS_DIR <- cfg$paths$gwas_dir
# MR_RESULTS_DIR redirects the CSVs, e.g. a local preview (results_local/, gitignored) that must
# not overwrite results/ from the Great Lakes run, whose CAUSE rows the Mac cannot reproduce.
RES_DIR  <- Sys.getenv("MR_RESULTS_DIR", cfg$paths$results_dir)
HM3_PATH <- cfg$paths$hapmap3
LDSC_DIR <- cfg$paths$ldscores
PLINK2   <- cfg$paths$plink2
SEED     <- cfg$seed
STRESS   <- unlist(cfg$stress_traits)
# Method settings as separate globals: tar_map() renames any symbol that matches a target defined
# in the same map (so CFG_METH$ldsc / CFG_METH$cause would be rewritten inside those maps).
LDSC_BLOCKS <- cfg$methods$ldsc$n_blocks
CFG_CAUSE   <- cfg$methods$cause
CFG_APSS    <- cfg$methods$mrapss
CFG_STEIGER <- cfg$steiger
# CAUSE refits (config.yml cause_retry): pairs dropped from m_cause and fit in m_cause_retry.
CAUSE_RETRY_IDS    <- unlist(cfg$cause_retry$assoc_ids)
CAUSE_RETRY_N_ITER <- as.integer(cfg$cause_retry$n_iter)

# ---- controllers: local workers always; Slurm on Great Lakes ---------------------------------
local_ctl <- crew_controller_local(name = "local", workers = 2, seconds_idle = 60)
if (profile == "greatlakes") {
  gl <- cfg$greatlakes
  slurm_ctl <- crew.cluster::crew_controller_slurm(
    name = "slurm", workers = gl$workers, seconds_idle = 300,
    options_cluster = crew.cluster::crew_options_slurm(
      script_lines = c(sprintf("#SBATCH --account=%s", gl$account), gl$script_lines),
      memory_gigabytes_required = gl$memory_gb, cpus_per_task = gl$cpus,
      time_minutes = gl$time_minutes, partition = gl$partition,
      log_output = "logs/crew_%A.out", log_error = "logs/crew_%A.err"))
  controller <- crew_controller_group(local_ctl, slurm_ctl)
  heavy <- tar_resources(crew = tar_resources_crew(controller = "slurm"))
} else {
  controller <- local_ctl
  heavy <- tar_resources(crew = tar_resources_crew(controller = "local"))
}

tar_option_set(
  packages = c("data.table", "dplyr", "tidyr", "purrr", "tibble", "TwoSampleMR"),
  format = "qs", memory = "transient", garbage_collection = TRUE,
  controller = controller, seed = SEED)

# ---- static branching tables ------------------------------------------------------------------
sym <- function(x) rlang::syms(x)
traits <- ds$key
pair_name <- function(a, b) { o <- traits[sort(match(c(a, b), traits))]; paste(o, collapse = "_") }
pairs <- t(utils::combn(traits, 2))
# Every pair among the Stage 0-6 traits (as before), plus only the extension pairs some
# association or MVMR leg reads (needed_pairs, utils.R).
pairs <- pairs[(!pairs[, 1] %in% EXT_KEYS & !pairs[, 2] %in% EXT_KEYS) |
                 apply(pairs, 1, paste, collapse = "_") %in% needed_pairs(assoc, mvt, traits), , drop = FALSE]
v_pairs <- tibble::tibble(pair = apply(pairs, 1, paste, collapse = "_"), k1 = pairs[, 1], k2 = pairs[, 2],
                          g1 = sym(paste0("gwas_", pairs[, 1])), g2 = sym(paste0("gwas_", pairs[, 2])),
                          n1 = ds$n[match(pairs[, 1], traits)], n2 = ds$n[match(pairs[, 2], traits)])

v_assoc <- assoc |>
  dplyr::mutate(n_exp = ds$n[match(exposure, traits)], n_out = ds$n[match(outcome, traits)],
                g_exp = sym(paste0("gwas_", exposure)), g_out = sym(paste0("gwas_", outcome)),
                inst = sym(paste0("inst_", exposure)),
                pair = sym(paste0("ldsc_", purrr::map2_chr(exposure, outcome, pair_name)))) |>
  dplyr::select(assoc_id, exposure, outcome, n_exp, n_out, g_exp, g_out, inst, pair)

v_mv_all <- mvt |>
  dplyr::mutate(type_y = ds$type[match(outcome, traits)],g_x = sym(paste0("gwas_", exposure)), g_m = sym(paste0("gwas_", mediator)),
                g_y = sym(paste0("gwas_", outcome)),
                i_x = sym(paste0("inst_", exposure)), i_m = sym(paste0("inst_", mediator)),
                p_xm = sym(paste0("ldsc_", purrr::map2_chr(exposure, mediator, pair_name))),
                p_xy = sym(paste0("ldsc_", purrr::map2_chr(exposure, outcome, pair_name))),
                p_my = sym(paste0("ldsc_", purrr::map2_chr(mediator, outcome, pair_name))),
                cl_total = sym(paste0("classical_", exposure, "__", outcome)),
                cl_xm = sym(paste0("classical_", exposure, "__", mediator)),
                sc_m = sym(paste0("scale_", mediator))) |>
  dplyr::rename(x = exposure, m = mediator, y = outcome)
v_mv     <- v_mv_all |> dplyr::filter(stage == 3) |> dplyr::select(-stage, -type_y)
v_mv_ext <- v_mv_all |> dplyr::filter(stage == 7) |> dplyr::select(-stage)

# Steiger sensitivity for every association (R/steiger_all.R, config steiger_all).
CFG_SA <- cfg$steiger_all
v_sa <- v_assoc |>
  dplyr::mutate(cl = sym(paste0("classical_", assoc_id)), ap = sym(paste0("apss_", assoc_id)),
                rxy = sym(paste0("Rxy_", assoc_id))) |>
  dplyr::select(assoc_id, exposure, outcome, g_exp, g_out, pair, cl, ap, rxy)

# Stage 9: stress -> BMI -> outcome (R/stress_bmi.R). Same MVMR legs with X = stress, M = BMI.
CFG_SB <- cfg$stress_via_bmi
v_sb <- sb_table(cfg) |>
  dplyr::mutate(type_y = ds$type[match(outcome, traits)],
                g_x = sym(paste0("gwas_", exposure)), g_m = sym(paste0("gwas_", mediator)),
                g_y = sym(paste0("gwas_", outcome)),
                i_x = sym(paste0("inst_", exposure)), i_m = sym(paste0("inst_", mediator)),
                p_xm = sym(paste0("ldsc_", purrr::map2_chr(exposure, mediator, pair_name))),
                p_xy = sym(paste0("ldsc_", purrr::map2_chr(exposure, outcome, pair_name))),
                p_my = sym(paste0("ldsc_", purrr::map2_chr(mediator, outcome, pair_name))),
                cl_total = sym(paste0("classical_", exposure, "__", outcome)),
                cl_xm = sym(paste0("classical_", exposure, "__", mediator)),
                cl_bmi_y = sym(paste0("classical_bmi__", outcome)),
                sc_m = sym(paste0("scale_", mediator)), sc_x = sym(paste0("scale_", exposure))) |>
  dplyr::rename(x = exposure, m = mediator, y = outcome)

# ---- Stage 0: reference data, datasets, scale checks, instruments, LDSC ---------------------
t_reference <- list(
  tar_target(config_file, "config.yml", format = "file"),
  tar_target(bim_file, paste0(LD_BFILE, ".bim"), format = "file"),
  tar_target(ld_bim, read_bim(sub("\\.bim$", "", bim_file))),
  tar_target(hm3_file, HM3_PATH, format = "file"),
  tar_target(hm3, data.table::fread(hm3_file)$SNP),
  tar_target(ldsc_dir, LDSC_DIR, format = "file"),
  tar_target(ldscores, read_ldscores(ldsc_dir))
)

t_datasets <- tar_map(
  values = ds_orig |> dplyr::select(key, id, n, type), names = "key", unlist = FALSE,
  # Downloads need an OpenGWAS token: run these on the Mac and transfer (README).
  tar_target(gwas_file, fetch_opengwas_vcf(id, GWAS_DIR), format = "file", deployment = "main"),
  tar_target(gwas, load_gwas(gwas_file, key, n, ld_bim$SNP, CFG_QC)),
  tar_target(gwas_qc, attr(gwas, "qc_log")),
  tar_target(scale, scale_check(gwas, key, type)),
  tar_target(inst, select_classical(gwas, key, CFG_INST, LD_BFILE, resolve_plink2(PLINK2))),
  tar_target(inst_sum, instrument_summary(inst, key))
)

# Stage 7 outcomes: same steps; load_gwas_ext() also converts linear-scale binary betas to log-OR.
t_datasets_ext <- tar_map(
  values = ds_ext |> dplyr::select(key, id, n, type, mu = linear_to_logor_mu), names = "key", unlist = FALSE,
  tar_target(gwas_file, fetch_opengwas_vcf(id, GWAS_DIR), format = "file", deployment = "main"),
  tar_target(gwas, load_gwas_ext(gwas_file, key, n, ld_bim$SNP, CFG_QC, mu)),
  tar_target(gwas_qc, attr(gwas, "qc_log")),
  tar_target(scale, scale_check(gwas, key, type)),
  tar_target(inst, select_classical(gwas, key, CFG_INST, LD_BFILE, resolve_plink2(PLINK2))),
  tar_target(inst_sum, instrument_summary(inst, key))
)

t_ldsc <- list(
  tar_map(values = v_pairs, names = "pair", unlist = FALSE,
    tar_target(ldsc, ldsc_pair(g1, g2, k1, k2, hm3, ldscores, n1, n2, LDSC_BLOCKS),
               resources = heavy)),
  # One-off: the jackknife LDSC must reproduce MRAPSS::est_paras() (relative diff ~ 0).
  tar_target(ldsc_check, test_ldsc_matches_est_paras(gwas_bmi, gwas_t2d, hm3, ldscores, ds$n[ds$key == "bmi"],
                                                     ds$n[ds$key == "t2d"], LDSC_BLOCKS),
             resources = heavy)
)

# ---- Stages 1, 2, 4 (univariable): classical + MRBEE + GRAPPLE, MR-APSS, CAUSE ------------------
m_assoc <- tar_map(values = v_assoc, names = "assoc_id", unlist = FALSE,
  tar_target(Rxy, error_cor_matrix(list(pair), c(exposure, outcome))),
  tar_target(classical, analyse_classical(inst, g_exp, g_out, assoc_id, exposure, outcome, Rxy,
                                          CFG_METH$presso_nboot, CFG_METH$grapple_loss, SEED),
             resources = heavy),
  tar_target(apss, run_apss(pair, assoc_id, exposure, outcome, CFG_APSS, LD_BFILE,
                            resolve_plink2(PLINK2)), resources = heavy)
)

# CAUSE in its own map so pairs that need a refit (config.yml cause_retry) can be left out of it.
# The command is unchanged, so the existing fits keep their hashes.
m_cause <- tar_map(values = v_assoc |> dplyr::filter(!assoc_id %in% CAUSE_RETRY_IDS),
                   names = "assoc_id", unlist = FALSE,
  tar_target(cause, run_cause(g_exp, g_out, assoc_id, exposure, outcome, hm3, n_exp, n_out, LD_BFILE,
                              resolve_plink2(PLINK2), CFG_CAUSE, CFG_METH$latent_flags, SEED),
             resources = heavy,
             # Mac: CAUSE cannot run (loo >= 2.10, TBB load error); record and continue.
             # Great Lakes: "continue", so one failed fit never cancels the other CAUSE jobs.
             error = if (profile == "greatlakes") "continue" else "null")
)

# Pairs whose CAUSE parameter estimation did not converge: refit with more rounds (R/cause_retry.R).
m_cause_retry <- tar_map(values = v_assoc |> dplyr::filter(assoc_id %in% CAUSE_RETRY_IDS),
                         names = "assoc_id", unlist = FALSE,
  tar_target(cause_retry, run_cause_retry(g_exp, g_out, assoc_id, exposure, outcome, hm3, n_exp, n_out,
                                          LD_BFILE, resolve_plink2(PLINK2), CFG_CAUSE,
                                          CFG_METH$latent_flags, SEED, CAUSE_RETRY_N_ITER),
             resources = heavy,
             error = if (profile == "greatlakes") "continue" else "null")
)

# ---- Stage 3 (and Stage 4 direct | BMI): MVMR mediation ---------------------------------------
m_mv <- tar_map(values = v_mv, names = "id", unlist = FALSE,
  tar_target(R3, error_cor_matrix(list(p_xm, p_xy, p_my), c(x, m, y))),
  tar_target(mvsel, mv_union(i_x, i_m, g_x, g_m, g_y, id, CFG_INST, LD_BFILE, resolve_plink2(PLINK2))),
  tar_target(med, analyse_mediation(mvsel, cl_total, cl_xm, R3,
                                    list(id = id, exposure = x, mediator = m, outcome = y),
                                    CFG_METH$mediation, EQUIV, CFG_METH$grapple_loss, SEED,
                                    sd_m = sc_m$sd_y_hat),
             resources = heavy)
)

# ---- Stage 7: BMI + stress MVMR for each extension outcome ------------------------------------
# Same analyse_mediation(); eqv carries that outcome's own bounds (ext_equiv, R/extension.R).
m_mv_ext <- tar_map(values = v_mv_ext, names = "id", unlist = FALSE,
  tar_target(R3, error_cor_matrix(list(p_xm, p_xy, p_my), c(x, m, y))),
  tar_target(mvsel, mv_union(i_x, i_m, g_x, g_m, g_y, id, CFG_INST, LD_BFILE, resolve_plink2(PLINK2))),
  tar_target(eqv, ext_equiv(cl_total, EQUIV_EXT, type_y)),
  tar_target(med, analyse_mediation(mvsel, cl_total, cl_xm, R3,
                                    list(id = id, exposure = x, mediator = m, outcome = y),
                                    CFG_METH$mediation, eqv, CFG_METH$grapple_loss, SEED,
                                    sd_m = sc_m$sd_y_hat),
             resources = heavy)
)

# ---- Steiger sensitivity (every association) -------------------------------------------------
m_sa <- tar_map(values = v_sa, names = "assoc_id", unlist = FALSE,
  tar_target(sa_cl, steiger_classical(cl, assoc_id, exposure, outcome, rxy, CFG_SA, CFG_METH$presso_nboot,
                                      CFG_METH$grapple_loss, SEED), resources = heavy),
  tar_target(sa_apss, steiger_mrapss(ap, pair, g_exp, g_out, assoc_id, exposure, outcome, CFG_SA, CFG_APSS),
             resources = heavy)
)

# ---- Stage 9: stress -> BMI -> outcome ---------------------------------------------------------
m_mv_sb <- tar_map(values = v_sb, names = "id", unlist = FALSE,
  tar_target(R3, error_cor_matrix(list(p_xm, p_xy, p_my), c(x, m, y))),
  tar_target(mvsel, mv_union(i_x, i_m, g_x, g_m, g_y, id, CFG_INST, LD_BFILE, resolve_plink2(PLINK2))),
  tar_target(eqv, sb_equiv(cl_bmi_y, CFG_SB, EQUIV_EXT, type_y, sc_x$sd_y_hat)),
  tar_target(med, analyse_mediation(mvsel, cl_total, cl_xm, R3,
                                    list(id = id, exposure = x, mediator = m, outcome = y),
                                    CFG_METH$mediation, eqv, CFG_METH$grapple_loss, SEED,
                                    sd_m = sc_m$sd_y_hat),
             resources = heavy),
  tar_target(sbrow, sb_row(med, eqv, sc_x$sd_y_hat, CFG_METH$mediation$cond_f_min))
)

# ---- tables and CSV outputs -------------------------------------------------------------------
pluck_all <- function(x, field) dplyr::bind_rows(purrr::map(purrr::compact(x), field))
csv <- function(name, expr) tar_target_raw(paste0("csv_", name),
  substitute(write_csv_target(E, file.path(RES_DIR, F)), list(E = expr, F = paste0(name, ".csv"))),
  format = "file")
csvgz <- function(name, expr) tar_target_raw(paste0("csv_", name),
  substitute(write_csv_target(E, file.path(RES_DIR, F)), list(E = expr, F = paste0(name, ".csv.gz"))),
  format = "file")

t_tables <- list(
  tar_combine(classical_all, m_assoc[["classical"]], command = list(!!!.x)),
  tar_combine(apss_all, m_assoc[["apss"]], command = list(!!!.x)),
  tar_combine(cause_all, m_cause[["cause"]], m_cause_retry[["cause_retry"]], command = list(!!!.x)),
  tar_combine(med_all, m_mv[["med"]], command = list(!!!.x)),
  tar_combine(ldsc_all, t_ldsc[[1]][["ldsc"]], command = list(!!!.x)),
  tar_combine(scale_all, t_datasets[["scale"]], t_datasets_ext[["scale"]], command = dplyr::bind_rows(!!!.x)),
  tar_combine(inst_sum_all, t_datasets[["inst_sum"]], t_datasets_ext[["inst_sum"]], command = dplyr::bind_rows(!!!.x)),
  tar_combine(dataset_qc, t_datasets[["gwas_qc"]], t_datasets_ext[["gwas_qc"]], command = dplyr::bind_rows(!!!.x)),
  tar_combine(med_ext_all, m_mv_ext[["med"]], command = list(!!!.x)),

  tar_target(results_uv, assemble_uv(assoc, pluck_all(classical_all, "rows"), pluck_all(apss_all, "rows"),
                                     pluck_all(cause_all, "rows"))),
  tar_target(results_med, pluck_all(med_all, "rows")),
  tar_target(arms, arm_verdicts(results_uv, EQUIV)),
  # Stage 1-6 FDR families exactly as before; Stages 7-8 are corrected separately (fdr_ext).
  tar_target(fdr, fdr_table(results_uv |> dplyr::filter(stage <= 6), results_med)),
  tar_target(decision, decision_matrix(arms, results_med, STRESS, CFG_METH$mediation$cond_f_min)),
  tar_target(link, latent_link(results_uv, results_med)),
  tar_target(bound_sens, bound_sensitivity(results_uv, results_med, pluck_all(med_all, "draws"), EQUIV)),
  tar_target(ldsc_summary, dplyr::bind_rows(purrr::map(ldsc_all, "summary"))),
  tar_target(attrition, dplyr::bind_rows(
    dataset_qc |> dplyr::transmute(association = dataset, instrument_set = "dataset QC", step,
                                   n_after = as.integer(n_variants)),
    pluck_all(classical_all, "attrition"), pluck_all(apss_all, "attrition"),
    pluck_all(cause_all, "attrition"), pluck_all(med_all, "attrition"),
    pluck_all(med_ext_all, "attrition")) |> dplyr::distinct()),

  # Stage 7 outcome extension
  tar_target(results_med_ext, pluck_all(med_ext_all, "rows")),
  tar_target(outcome_sum, outcome_summary(results_uv, results_med_ext, ds)),
  tar_target(bound_sens_ext, bound_sensitivity_ext(results_med_ext, pluck_all(med_ext_all, "draws"), EQUIV_EXT)),
  tar_target(fdr_ext, fdr_extension(results_uv, results_med_ext)),
  tar_target(versions, package_versions(), cue = tar_cue(mode = "always")),   # log the machine that ran it
  tar_target(datasets_log, ds |> dplyr::left_join(inst_sum_all, by = c("key" = "dataset")) |>
                             dplyr::left_join(scale_all |> dplyr::select(dataset, sd_y_hat, verdict),
                                              by = c("key" = "dataset"))),
  tar_target(config_log, tibble::tibble(equivalence_set_on = EQUIV$set_on %||% NA_character_,
                                        arm_bound_sd_per_sd = EQUIV$arm_sd_per_sd %||% NA_real_,
                                        indirect_bound = EQUIV$indirect %||% NA_real_,
                                        stress_direct_bound_per_sd = EQUIV$stress_direct_per_sd %||% NA_real_,
                                        profile = profile, seed = SEED)),

  csv("results_univariable", quote(results_uv)),
  csv("results_mediation", quote(results_med)),
  csv("arm_verdicts", quote(arms)),
  csv("fdr", quote(fdr)),
  csv("bound_sensitivity", quote(bound_sens)),
  csv("decision_matrix", quote(decision)),
  csv("latent_stage1", quote(link$stage1_latent)),
  csv("latent_bmi_change", quote(link$bmi_change)),
  csv("ldsc_pairs", quote(ldsc_summary)),
  csv("ldsc_check", quote(ldsc_check)),
  csv("error_cor_mvmr", quote(pluck_all(med_all, "error_cor"))),
  csv("leg_correlations", quote(pluck_all(med_all, "leg_cor"))),
  csv("datasets", quote(datasets_log)),
  csv("scale_checks", quote(scale_all)),
  csv("package_versions", quote(versions)),
  csv("config_log", quote(config_log)),
  csv("instruments_classical", quote(pluck_all(classical_all, "instruments"))),
  csv("instruments_mrapss", quote(pluck_all(apss_all, "instruments"))),
  csv("cause_elpd", quote(pluck_all(cause_all, "elpd"))),
  csvgz("cause_draws", quote(pluck_all(cause_all, "draws"))),
  csvgz("mediation_draws", quote(pluck_all(med_all, "draws"))),
  csvgz("instrument_attrition", quote(attrition)),
  csv("results_mediation_extension", quote(results_med_ext)),
  csv("outcome_summary", quote(outcome_sum)),
  csv("bound_sensitivity_extension", quote(bound_sens_ext)),
  csv("fdr_extension", quote(fdr_ext)),
  csv("error_cor_mvmr_extension", quote(pluck_all(med_ext_all, "error_cor"))),
  csvgz("mediation_draws_extension", quote(pluck_all(med_ext_all, "draws")))
)

# ---- Reverse direction with Steiger filtering (R/steiger.R) -----------------------------------
# Separate targets and CSVs: nothing in t_tables depends on these, so adding them never rebuilds
# the Stage 1-5 tables (whose CAUSE rows exist only in the Great Lakes store).
t_steiger <- list(
  tar_target(steiger_t2d_bmi, analyse_reverse_steiger(classical_t2d__bmi, gwas_t2d, gwas_bmi, Rxy_t2d__bmi,
                                                      CFG_STEIGER, CFG_METH$presso_nboot,
                                                      CFG_METH$grapple_loss, SEED), resources = heavy),
  tar_target(steiger_apss_t2d_bmi, apss_reverse_steiger(apss_t2d__bmi, ldsc_bmi_t2d, gwas_t2d, gwas_bmi,
                                                        CFG_STEIGER, CFG_APSS), resources = heavy),
  csv("t2d_bmi_steiger_results", quote(steiger_t2d_bmi$rows)),
  csv("t2d_bmi_steiger_flags", quote(steiger_t2d_bmi$flags)),
  csv("t2d_bmi_steiger_mrapss", quote(steiger_apss_t2d_bmi))
)

# Stage 9 tables: separate CSVs, nothing here depends on CAUSE, so they can be built on the Mac.
t_sb <- list(
  tar_combine(sb_all, m_mv_sb[["med"]], command = list(!!!.x)),
  tar_combine(sb_summary, m_mv_sb[["sbrow"]], command = dplyr::bind_rows(!!!.x)),
  tar_target(sb_fdr, fdr_stress_bmi(sb_summary)),
  csv("stress_bmi_summary", quote(sb_summary)),
  csv("results_mediation_stress_bmi", quote(pluck_all(sb_all, "rows"))),
  csv("fdr_stress_bmi", quote(sb_fdr)),
  csv("error_cor_mvmr_stress_bmi", quote(pluck_all(sb_all, "error_cor"))),
  csvgz("mediation_draws_stress_bmi", quote(pluck_all(sb_all, "draws") |> dplyr::filter(family == "MRBEE")))
)

# Steiger sensitivity tables: separate CSVs; nothing depends on CAUSE.
t_sa <- list(
  tar_combine(sa_cl_all, m_sa[["sa_cl"]], command = list(!!!.x)),
  tar_combine(sa_apss_all, m_sa[["sa_apss"]], command = dplyr::bind_rows(!!!.x)),
  tar_target(sa_summary, steiger_all_summary(pluck_all(sa_cl_all, "rows"), sa_apss_all, assoc)),
  csv("steiger_all_summary", quote(sa_summary)),
  csvgz("steiger_all_flags", quote(pluck_all(sa_cl_all, "flags")))
)

list(t_reference, t_datasets, t_datasets_ext, t_ldsc, m_assoc, m_cause, m_cause_retry, m_mv, m_mv_ext,
     m_mv_sb, m_sa, t_tables, t_steiger, t_sb, t_sa)
