# BMI → T2D, latent confounding, and stress (summary-statistic MR)

This is a reproducible `targets` pipeline for:
1. **BMI → T2D**, with latent residual heritable confounding (CAUSE q·η and MR-APSS background).
2. **Negative-control mediation**, BMI → stress → T2D. The working hypothesis is that stress is a modifier, not a mediator or common cause.
3. **Stress → T2D**, including the direct effect conditional on BMI.
4. A **STOP** at the Stage 5 review checkpoint, before any individual-level work.
5. **Stage 7 outcome extension** (added 2026-11-27): the same design for the grant outcomes CAD, stroke, hypertension, MASLD, depression, heel eBMD and fractures. Report: `outcomes.qmd`.
6. **Stage 8, disease → stress** (extended 2026-11-29): genetic liability to every Stage 7 outcome → tenseness and neuroticism, testing reverse causation directly (MDD → stress was the original Stage 8 arm). Fracture has no genome-wide instruments, so only MR-APSS and CAUSE run for it.
7. **Stage 9, stress → BMI → outcome** (added 2026-11-29): the reverse MVMR decomposition, with stress as the exposure and BMI as the mediator, for T2D and the Stage 7 outcomes (`R/stress_bmi.R`, config `stress_via_bmi`).
8. **Steiger sensitivity for every association** (added 2026-11-29, `R/steiger_all.R`, config `steiger_all`): drop instruments that explain more variance in the outcome than the exposure, refit the classical suite and MR-APSS, and compare with the primary estimate. Binary traits use liability-scale R² (prevalence K from config, repeated at 0.5× and 2× K); continuous traits use scale-free z²/(z² + N − 2). Primary results are unfiltered. Outputs: `steiger_all_summary.csv`, `steiger_all_flags.csv.gz`.

**Standalone.** All code is in this folder. Functions adapted from the lab's AD and calcium MR pipelines (`PrecisionNutrition`) are copied in, each with a provenance note, and are never sourced from there. Reference data and GWAS live in `data/cache/` (gitignored).

## Datasets (`config.yml`)

| Key | Trait | OpenGWAS ID | N |
|---|---|---|---|
| `bmi` | BMI (UKB, MRC-IEU) | ukb-b-2303 | 454,884 |
| `t2d` | Type 2 diabetes (Xue 2018; DIAGRAM+GERA+UKB) | ebi-a-GCST006867 | 655,666 |
| `tense` | Tenseness/restlessness, last 2 weeks (primary stress) | ukb-b-5664 | 445,194 |
| `neuro` | Neuroticism score (sensitivity) | ukb-b-4630 | 374,323 |

BMI and T2D IDs were confirmed by Dave on 2026-10-07.

**Stage 7 outcomes** were chosen with Dave on 2026-11-27. UKB overlap was accepted in favour of the largest well-powered GWAS, because the core methods model overlap. No MACE GWAS exists, so CAD and stroke stand in as its components.

| Key | Trait | OpenGWAS ID | Cases / N | Note |
|---|---|---|---|---|
| `cad` | Coronary artery disease (van der Harst 2017) | ebi-a-GCST005195 | 122,733 / 547,261 | no AF field: palindromic SNPs dropped, no scale check |
| `stroke` | Any stroke (Malik 2018, MEGASTROKE) | ebi-a-GCST005838 | 40,585 / 446,696 | no UKB |
| `htn` | Hypertension (Tang 2024, UKB) | ieu-b-5144 | 133,680 / 462,826 | BOLT linear betas → log-OR |
| `masld` | NAFLD/MASLD (Ghodsian 2021) | ebi-a-GCST90091033 | 8,434 / 778,614 | larger than Fairfield 2021 (UKB-only), which it contains |
| `mdd` | Major depression (Howard 2019, excl. 23andMe) | ieu-b-102 | 170,756 / 500,199 | positive control for the stress traits |
| `ebmd` | Heel eBMD (Morris 2019, UKB) | ebi-a-GCST006979 | 426,824 | ≈ per SD (implied SD 0.85) |
| `fracture` | Fractures (Dönertaş 2021, UKB) | ebi-a-GCST90038703 | 8,844 / 484,598 | linear betas → log-OR |

Linear-scale binary betas are converted with b / (μ(1 − μ)), where μ is the case fraction (Lloyd-Jones et al. 2018). The conversion is done in `load_gwas_ext()` (`R/extension.R`). It leaves z and p unchanged, so MR-APSS and CAUSE are unaffected.

Stage 7 code lives in `R/extension.R` with its own target maps (`t_datasets_ext`, `m_mv_ext`). As a result, adding outcomes rebuilds nothing from Stages 0–6, including the Great Lakes CAUSE fits. To add another outcome, add a dataset entry and its key to `extension_outcomes` in `config.yml`.

**Units.** OpenGWAS labels both stress traits "SD", but the empirical scale check (`results/scale_checks.csv`) gives an implied SD of 0.61 for tenseness and 3.20 for neuroticism. Their betas are therefore in raw category or score units. Classical, MRBEE and GRAPPLE estimates involving stress are per raw unit. MR-APSS and CAUSE work on z/√N, so they're unaffected. Sample overlap is expected: every dataset includes UKB. Overlap is handled with LDSC intercepts, not by cohort lists.

## Equivalence bounds (set 2026-10-07)

The bounds were agreed with Dave **after** the local Stage 1–4 results had been viewed, so they are not blind. Each one is anchored to an external quantity rather than to the data's precision. `results/bound_sensitivity.csv` shows every verdict at ½× and 2× each bound.

| Term | Bound | Anchor |
|---|---|---|
| Stage 2 arms (MR-APSS) | 0.05 SD/SD | R² < 0.25%: too small to open a material collider path |
| Stage 3 indirect (MRBEE) | 0.055 log-OR per SD BMI | 5% of the total BMI → T2D effect (1.11) |
| Stage 4 stress direct \| BMI | log(1.05) per SD of stress | below any meaningful common-cause effect; ÷ each trait's implied SD for raw units |

Verdicts are:
- **equivalent to null**: the 90% CI lies inside ±bound.
- **detected**: the 95% CI excludes 0 and the 90% CI is not inside the bound.
- **detected but negligible (within bound)**: both. The Stage 5 matrix treats this like null.
- **inconclusive**: neither.

## Methods

| Role | Method | Overlap handling |
|---|---|---|
| **co-primary** | **MR-APSS**: β, background slope Ω_xy/Ω_xx, sample-structure slope C_xy/C_xx (block jackknife) | LDSC C |
| **co-primary** | **MRBEE** (IMRP, UV and MV; the MVMR family for mediation) | LDSC error correlation |
| core | **CAUSE**: causal vs shared-factor model comparison, γ/η/q, q·η from joint grid draws | ρ |
| not reported | GRAPPLE (`cor.mat` from LDSC) | LDSC error correlation |
| reference | IVW-MRE, IVW-FE, MR-Egger, weighted median, weighted mode, MR-PRESSO | assumes no overlap |

**Primary methods (decided 2026-11-30).** MR-APSS and MRBEE are co-primary for every estimate. CAUSE is the test of causal effect vs shared heritable factor. GRAPPLE is dropped from reporting: it was never installed on Great Lakes (the archived haploR dependency), so every Stage 7–9 GRAPPLE row reads "failed: there is no package called 'GRAPPLE'"; only the Stage 1–6 rows, run on the Mac, have values. The code still calls GRAPPLE, because removing it would invalidate every classical and MVMR fit. Its rows are filtered out of the reports.

- **Instruments.** The classical set uses the prior univariable criteria: p < 5×10⁻⁸, clumped at r² < 0.001 / 10 Mb with local plink2 on the 1000G EUR panel. There are no LD proxies, and harmonisation uses action = 2.
- **Method-specific sets.**
  - MR-APSS: p < 5×10⁻⁵ with winner's-curse correction, clumped at r² < 0.001 / 1 Mb.
  - CAUSE: p < 10⁻³, pruned at r² < 0.01 / 10 Mb.
  - MVMR: the union of exposure and mediator instruments, re-clumped on min(p).
- **LDSC.** `R/ldsc.R` runs MR-APSS's own LDSC regressions but keeps the jackknife delete-values that `est_paras()` discards. That gives jackknife intervals for the Ω and C slopes and for the error correlation C12/√(C11·C22). Target `ldsc_check` verifies that the point estimates equal `est_paras()`.
- **Mediation.** Indirect = β(BMI→stress) × β(stress→T2D | BMI), reported with both a delta-method SE and Monte Carlo draws. The leg correlations come from a SNP bootstrap whose noise is correlated across the three GWAS by the LDSC error-correlation matrix. Percent mediated is reported only when every gate passes.
- **Decision gate.** The Stage 5 matrix reads a stress trait as underpowered whenever its MVMR conditional F is ≤ 10, whatever the interval, because those terms are weak-instrument-biased.
- **Multiplicity.** BH-FDR is applied across all tests in Stages 1–4 (`results/fdr.csv`).

## Where things run

| Step | Where | Why |
|---|---|---|
| OpenGWAS downloads (`gwas_file_*`) | **Mac** | need an OpenGWAS token |
| Read/QC, instruments, classical suite, MRBEE, GRAPPLE, MR-APSS, LDSC, mediation | Mac **or** Great Lakes | Mac can run everything except CAUSE (slow: VCF reads, 6 LDSC pairs, MR-PRESSO) |
| **CAUSE** | **Great Lakes only** | needs `loo` 2.4.1 (cause 1.2.0 breaks on ≥ 2.10); on the Mac `cause` also fails to load (TBB symbol error) |
| Reports (`stages.qmd`, `decision_summary.qmd`) | Mac | read only `results/*.csv` |

### Mac

```bash
bash scripts/fetch_reference.sh --from <dir with EUR.*, w_hm3.snplist, eur_w_ld_chr/>
```

```r
targets::tar_make(names = starts_with("gwas_file_"))   # downloads (token required)
targets::tar_make(names = !starts_with("cause_"))       # everything except CAUSE
```

On the Mac, CAUSE targets fail with `error = "null"`. The rest of the pipeline completes, and the CAUSE rows stay empty.

A local run would overwrite the tracked `results/`, whose CAUSE rows only Great Lakes can produce. So redirect a local preview:

```bash
MR_RESULTS_DIR=results_local Rscript -e 'targets::tar_make(names = !starts_with("cause_"))'
```

```bash
MR_RESULTS_DIR=results_local quarto render outcomes.qmd
```

### Great Lakes

One-time setup:

```bash
bash greatlakes/setup_packages.sh
```

That installs the R packages (loo 2.4.1, haploR from the CRAN archive, GRAPPLE, CAUSE, MR-APSS, MRBEE). GRAPPLE's install has failed on the cluster; it is not reported (see Methods), so this is harmless. You also need plink2 with `--clump` in `~/bin`.

Each run:

```bash
bash greatlakes/make_transfer_check.sh
```

Run that on the Mac, then upload the folder, including `data/cache/` and `greatlakes/check_transfer.sh`. On the cluster:

```bash
bash greatlakes/check_transfer.sh
```

```bash
mkdir -p ~/logs logs && sbatch greatlakes/run_greatlakes.sbatch
```

The sbatch job is a light controller. Heavy targets go to Slurm workers through `crew.cluster`, with resources set in `config.yml → greatlakes:`. When it finishes, copy `results/` back to the Mac and render:

```bash
quarto render stages.qmd
```

```bash
quarto render decision_summary.qmd
```

## Outputs (`results/`)

| File | Contents |
|---|---|
| `results_univariable.csv` | one row per association × method: estimate + CI, latent term + CI, diagnostics (Q, I², I²_GX, F, Steiger), flags |
| `arm_verdicts.csv` | Stage 2: detected / equivalent to null / inconclusive |
| `results_mediation.csv` | Stage 3/4 per MVMR × family: total, X→M, direct, stress\|BMI, indirect (delta + MC), conditional F, MVMR Q, gates, verdicts |
| `decision_matrix.csv` | Stage 5 interpretation-matrix reading per stress trait |
| `latent_stage1.csv`, `latent_bmi_change.csv` | Stage 4 latent-confounding link |
| `ldsc_pairs.csv`, `ldsc_check.csv`, `error_cor_mvmr.csv`, `leg_correlations.csv` | LDSC rg, intercepts, error correlations |
| `fdr.csv` | BH-FDR across Stages 1–4 |
| `datasets.csv`, `scale_checks.csv`, `instrument_attrition.csv.gz` | dataset log, effect-scale check, every SNP dropped and why |
| `cause_draws.csv.gz`, `mediation_draws.csv.gz`, `cause_elpd.csv` | posterior / Monte Carlo draws, kept for later Bayesian summaries |
| `package_versions.csv`, `config_log.csv` | versions and the bounds used in the run |
| `outcome_summary.csv` | Stage 7: one row per outcome × stress trait (BMI → Y, stress → Y, MVMR direct / indirect / stress direct, verdicts, conditional F) |
| `results_mediation_extension.csv`, `mediation_draws_extension.csv.gz`, `error_cor_mvmr_extension.csv` | Stage 7 MVMR, same columns as the Stage 3 files |
| `bound_sensitivity_extension.csv`, `fdr_extension.csv` | Stage 7 verdicts at 0.5× and 2× each outcome's bounds; BH-FDR for stage 7, and separately for stage 8 (depression → stress) |
| `stress_bmi_summary.csv`, `results_mediation_stress_bmi.csv`, `fdr_stress_bmi.csv`, `mediation_draws_stress_bmi.csv.gz`, `error_cor_mvmr_stress_bmi.csv` | Stage 9: stress → BMI → Y per SD of stress (total, direct \| BMI, stress → BMI, BMI \| stress, indirect), verdicts at 0.5×/1×/2× the bound, its own BH-FDR family |

`renv.lock` pins the Mac's package versions. It was written with `renv::lockfile_create()`, so renv is not activated.

## References

- CAUSE: Morrison et al., Nat Genet 2020 (PMID 32451458)
- MR-APSS: Hu et al., PNAS 2022 (PMID 35787050)
- MRBEE: Lorincz-Comi et al., HGG Adv 2024 (PMID 38582968)
- MR mediation: Carter et al., Eur J Epidemiol 2021 (PMID 33961203)
- Overlap bias: Burgess et al., Genet Epidemiol 2016 (PMID 27625185)
- Factorial MR (after the checkpoint): Rees et al., IJE 2020 (PMID 31369124)
