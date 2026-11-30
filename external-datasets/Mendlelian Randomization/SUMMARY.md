# Summary: BMI → T2D, latent confounding, and stress (MR, Stage 5 checkpoint)

*Status as of 2026-10-08. All stages through the Stage 5 review checkpoint are complete, including CAUSE (run on Great Lakes). **STOP:** no individual-level work has started. Numbers come from `results/`; full tables and figures are in `stages.html` and `decision_summary.html`.*

## Bottom line

1. **BMI causally increases T2D risk, and that effect is not explained by a heritable shared confounder.** Every method agrees. CAUSE strongly prefers a causal model over a shared-factor model, and its shared-factor term is essentially zero.
2. **Stress does not mediate BMI → T2D.** The indirect effect through tenseness or neuroticism is formally *equivalent to null*: below 5% of the total effect.
3. **Causal effects of stress on T2D or BMI are not established.** Point estimates are small and mostly positive. They can't be distinguished from shared pleiotropy, and the stress instruments are too weak to rule out modest effects. This is "not shown", not "shown absent".
4. **Effect modification by stress remains plausible but untested.** Summary-data MR can't test modification. These results remove the mediator explanation and don't support a common-cause role, which leaves modification as the open hypothesis for individual-level work.

## Question and design

The working hypothesis is that stress is an effect *modifier* of obesity → diabetes, not a mediator or a common cause. Stress was therefore treated as a negative-control mediator.

| Role | Trait | OpenGWAS ID | N | Instruments (p < 5×10⁻⁸) |
|---|---|---|---|---|
| Exposure | BMI (UKB) | ukb-b-2303 | 454,884 | 444 (mean F 64) |
| Outcome | T2D (Xue 2018; DIAGRAM+GERA+UKB) | ebi-a-GCST006867 | 655,666 | 118 (mean F 75) |
| Stress, primary | Tenseness/restlessness, last 2 weeks (UKB) | ukb-b-5664 | 445,194 | **17** (mean F 37) |
| Stress, sensitivity | Neuroticism score (UKB) | ukb-b-4630 | 374,323 | 115 (mean F 41) |

All four GWAS include UK Biobank, so sample overlap is substantial. It was handled with LDSC intercepts throughout. The methods that model overlap are MR-APSS and MRBEE (**co-primary**, decided 2026-11-30) and CAUSE (causal vs shared-factor test). GRAPPLE is not reported: it never ran on Great Lakes (README, Methods). The classical methods (IVW, Egger, weighted median/mode, MR-PRESSO) are reported as a reference suite that assumes no overlap.

**Units caveat.** OpenGWAS labels both stress traits "SD", but an empirical scale check shows their betas are in raw units. One tenseness category is about 0.61 SD and one neuroticism point is about 1/3.2 SD. CAUSE and MR-APSS work on standardised z-scores, so they're unaffected. Classical and MRBEE estimates for stress are per raw unit.

## Findings by stage

### Stage 1: BMI → T2D and latent confounding

| Method | Estimate (95% CI) | Scale |
|---|---|---|
| MRBEE | 1.113 (1.027, 1.198) → **OR ≈ 3.0 per SD BMI** | log-OR per SD BMI |
| IVW-MRE | 1.081 (1.003, 1.160) | log-OR per SD BMI |
| MR-APSS | 0.211 (0.174, 0.248) | SD/SD |
| CAUSE | 0.104 (0.091, 0.118); causal ≫ sharing (ΔELPD −7.3 ± 1.2, p 3×10⁻¹⁰) | SD/SD |

- **Shared-factor (latent) term.**
  - CAUSE q·η: ≈ 0 (−0.002, 0.001); fraction of the effect ≈ 0.
  - MR-APSS background slope Ω_xy/Ω_xx: 0.22 (0.20, 0.24). This is an *upper bound* that also absorbs causal signal from SNPs outside the instrument set. Given CAUSE, it most likely reflects polygenic causal signal rather than confounding.
- **Reverse direction (T2D liability → BMI), unfiltered.** Null or near-null for the core methods: MRBEE −0.006 (−0.031, 0.019); MR-APSS 0.10 (−0.02, 0.23); CAUSE 0.069 (−0.009, 0.143). CAUSE attributes about 63% (35–96%) of it to a shared factor, which is expected because many T2D loci are adiposity loci.

#### Reverse direction with Steiger filtering (added 2026-10-22)

Many T2D instruments are adiposity loci, and they carry BMI's own effect into a T2D → BMI estimate. We removed SNPs explaining more variance in BMI than in T2D. T2D R² was put on the **liability scale** (case/control counts plus population prevalence K) so the comparison isn't biased against the binary trait. Results are in `results/t2d_bmi_steiger_*.csv` and `R/steiger.R`.

- **What was removed.** **7 of 115** T2D instruments are Steiger-flagged, identically at K = 0.05, 0.10 and 0.15. They include **FTO** (rs7185735; BMI R² 3× its T2D liability R²) and **MC4R** (rs12970134; 5×). The others sit at chr2:0.62 Mb, chr6:50.8 Mb and chr14:79.9 Mb, which by position are the known obesity loci TMEM18, TFAP2B and NRXN3 (not checked against gene annotation). A stricter filter, which also drops SNPs whose Steiger test isn't significant, removes 17. Dropping T2D instruments that are genome-wide significant for BMI removes 13.

  T2D liability → BMI by filter. Estimates are SD BMI per unit log-odds of T2D liability; MR-APSS is per SD/SD.

  | Filter | n SNPs | IVW-MRE | MRBEE | GRAPPLE | Weighted median | MR-APSS (SD/SD) |
  |---|---|---|---|---|---|---|
  | All instruments | 115 | 0.022 (−0.010, 0.054) | −0.006 (−0.031, 0.019) | −0.009 (−0.031, 0.014) | −0.038 (−0.050, −0.026) | 0.101 (−0.024, 0.226) |
  | **Steiger, K = 0.10** | 108 | −0.010 (−0.028, 0.007) | −0.011 (−0.034, 0.011) | −0.013 (−0.030, 0.004) | −0.038 (−0.050, −0.026) | **−0.158 (−0.233, −0.082)**, 391 of 441 SNPs kept |
  | Steiger, strict | 98 | −0.021 (−0.035, −0.006) | −0.022 (−0.040, −0.003) | −0.020 (−0.035, −0.005) | −0.038 (−0.050, −0.026) | — |
  | Drop BMI GW-significant | 102 | −0.007 (−0.024, 0.010) | −0.008 (−0.026, 0.009) | −0.009 (−0.026, 0.008) | −0.018 (−0.031, −0.005) | — |

- **Interpretation.**
  - **The positive reverse signal was driven by adiposity loci.** Without them, genetic liability to T2D does **not** raise BMI. If anything it slightly *lowers* it: the strict filter is significant across methods, and MR-APSS flips from +0.10 to −0.16.
  - **The negative effect is biologically plausible.** Diabetes can cause weight loss through catabolism, glycosuria or treatment, and some insulin-secretion T2D loci are known to associate with lower BMI.
  - **The effect is tiny.** About −0.01 to −0.02 SD BMI per unit log-odds (≈ −0.05 to −0.1 kg/m²). Heterogeneity remains large (Q p < 10⁻⁶⁹), consistent with the known biological heterogeneity among T2D loci (insulin resistance vs β-cell function).
- **Conclusion.** The BMI ↔ T2D relationship is **unidirectional from BMI**, and the apparent reverse association reflected shared adiposity loci.
- **Design implication for observational work.** Any T2D → weight-loss effect would bias measured-BMI analyses *toward the null*. That supports measuring BMI before diagnosis and excluding prevalent T2D. CAUSE wasn't refit on the filtered set (Great Lakes only).
- **Genetic correlation.** rg(BMI, T2D) = 0.53 (SE 0.03).

### Stage 2: collider-risk arms (do BMI or T2D affect stress?)

Verdicts are on MR-APSS against an equivalence bound of ±0.05 SD/SD.

| Arm | MR-APSS | CAUSE | Verdict |
|---|---|---|---|
| BMI → tenseness | 0.028 (0.006, 0.050) | 0.024 (0.010, 0.039) | **Detected but negligible**: real, but inside the bound |
| BMI → neuroticism | 0.014 (−0.016, 0.044) | 0.013 (−0.006, 0.033) | **Equivalent to null** |
| T2D → tenseness | 0.050 (0.012, 0.088) | 0.035 (0.003, 0.068); sharing not rejected | **Detected** |
| T2D → neuroticism | 0.022 (−0.033, 0.076) | 0.033 (−0.010, 0.075) | Inconclusive |

The collider risk for any stratification on stress comes mainly from **T2D liability → tenseness**, not from BMI.

### Stage 3: negative-control mediation (BMI → stress → T2D)

MRBEE MVMR on the re-clumped union instrument set. Effects are log-OR T2D per SD BMI, with Monte Carlo 95% intervals.

| Mediator | Total | Direct (BMI \| stress) | Indirect via stress | Verdict (bound 0.055 = 5% of total) |
|---|---|---|---|---|
| Tenseness | 1.113 (1.027, 1.197) | 1.102 (1.013, 1.189) | 0.010 (−0.013, 0.032) | **Equivalent to null** |
| Neuroticism | 1.113 (1.028, 1.199) | 1.112 (1.030, 1.196) | 0.004 (−0.003, 0.013) | **Equivalent to null** |

- **The BMI effect doesn't move when stress is added.** The direct effect ≈ the total effect, and the BMI coefficient changes by 0.010 (tenseness) and −0.003 (neuroticism). Stress explains essentially none of the BMI → T2D effect.
- **Why this is robust despite weak stress instruments.** The indirect effect is BMI → stress × stress → T2D, and BMI → stress is tiny (about 0.025 SD/SD). The product therefore stays negligible even if the stress → T2D term is inflated by weak instruments.
- **Sensitivity to the bound.** The verdict holds at 2× the bound for both traits. At ½× it holds for neuroticism; tenseness becomes inconclusive.

### Stage 4: stress → T2D

| | Univariable: MR-APSS (SD/SD) | Univariable: CAUSE (SD/SD) | MVMR, conditional on BMI (MRBEE, per raw unit) | Conditional F (stress) |
|---|---|---|---|---|
| Neuroticism | 0.047 (−0.007, 0.102) | 0.026 (0.002, 0.049); sharing not rejected (p 0.16) | 0.071 (0.012, 0.129) per point ≈ OR 1.25 per SD | 7.6 |
| Tenseness | 0.060 (−0.058, 0.179) | 0.036 (−0.009, 0.083) | 0.38 (−0.48, 1.22) per category | 2.6 |

- **Neuroticism → T2D** is small and consistently positive across methods. But CAUSE can't separate it from shared pleiotropy, and the MVMR term is weak-instrument-limited (conditional F < 10). The equivalence test against OR 1.05 per SD was *not* passed.
- **Tenseness → T2D** is uninformative: only 10 instruments survive harmonisation.

### Exploratory (outside the plan): stress → BMI

This was added on request and kept in a separate FDR family.

| | MR-APSS (SD/SD) | CAUSE (SD/SD) | MRBEE (per raw unit) |
|---|---|---|---|
| Tenseness → BMI | 0.347 (0.070, 0.624) | 0.089 (0.004, 0.174); sharing not rejected | 0.285 (−0.053, 0.623) |
| Neuroticism → BMI | 0.069 (−0.040, 0.178) | 0.034 (−0.008, 0.077) | −0.002 (−0.027, 0.023) |

- **Tenseness → BMI.** It looked causal under MR-APSS, but it shrinks fourfold under CAUSE, sharing isn't rejected, and its FDR is 0.30. It runs in both directions (BMI → tenseness was also detected), which is the signature of correlated pleiotropy. **Not established.**
- **Neuroticism → BMI.** Null.

## Stage 5 decision (interpretation matrix)

| Stress trait | Stress direct \| BMI | Indirect | Arms | Reading |
|---|---|---|---|---|
| Tenseness | Inconclusive | Equivalent to null | BMI: negligible; T2D: detected | **Underpowered** (conditional F 2.6) |
| Neuroticism | Point estimate non-zero, weak-instrument-limited | Equivalent to null | BMI: null; T2D: inconclusive | **Underpowered** (conditional F 7.6) |

The pre-specified rule treats any stress term with conditional F ≤ 10 as underpowered rather than as evidence of a common cause. The matrix therefore points to: *decide whether to pursue better stress instruments before modification work.*

## Caveats

- **Weak stress instruments are the main limitation.** Tenseness has 17 genome-wide significant SNPs, and conditional F for stress is below 10 for both traits. Absence of a stress → T2D effect is *not* demonstrated.
- **The equivalence bounds were not blind.** They were set on 2026-10-07, *after* the local results had been viewed, and anchored to external quantities:
  - Arms: 0.05 SD/SD.
  - Indirect: 5% of the total effect.
  - Stress direct: OR 1.05 per SD.

  Every verdict is also reported at ½× and 2× the bound (`results/bound_sensitivity.csv`).
- **All-UKB exposures.** BMI and both stress GWAS are UKB-only, and T2D is partly UKB. Overlap is modelled (LDSC error correlations of 0.02–0.19), but the methods that assume no overlap should be read only as a reference.
- **Heterogeneity.** It is high for the BMI and neuroticism instrument sets (MVMR Q p < 10⁻¹⁸), which is part of why the robust and overlap-aware methods are primary.
- **T2D as an exposure** means genetic liability, and its observed-scale "SD" is not a clinical unit.

## What this means for next steps

- **The case for testing modification.** The data support moving to individual-level tests of *effect modification*: stress isn't a mediator, and a common-cause role isn't established.
- **Design implications.**
  - **Avoid naive phenotypic stratification on tenseness.** The detected T2D-liability → tenseness arm means stratifying on it risks collider bias.
  - **Prefer designs robust to that bias:** factorial MR (Rees et al., IJE 2020, PMID 31369124), or residual / doubly-ranked stratification in UKB.
  - **Same instrument limit.** Factorial MR inherits the weak stress instruments.
- **Stronger stress instruments (decided 2026-11-27).** The public Nagel et al. 2018 neuroticism release on OpenGWAS (ebi-a-GCST006940) has N = 380,506, not the ~449k quoted earlier; the larger figure includes 23andMe, which is not public. It is only ~2% larger than ukb-b-4630 and is mostly the same UKB sample, so Dave decided not to switch. Neuroticism (ukb-b-4630) stays the better-instrumented stress measure.

## Stage 7: outcome extension (added 2026-11-27, CAUSE from Great Lakes 2026-11-28)

The same design was run on the grant outcomes: CAD and stroke (MACE has no GWAS, so its components stand in), hypertension, MASLD, depression (positive control for the stress traits), heel eBMD and fractures. Datasets and scales are in README.md; the report is `outcomes.qmd`. Bounds were pre-specified on 2026-11-27, **before** any of these outcomes was analysed (unlike the T2D bounds):

- indirect: 5% of each outcome's total BMI effect, floor log(1.01) (0.01 SD for eBMD);
- stress direct | BMI: OR 1.05 per SD of stress (0.05 SD/SD for eBMD).

BH-FDR is applied across 273 Stage 7 tests, and separately across the 18 exploratory Stage 8 (MDD → stress) tests.

### BMI → each outcome

| Outcome | CAUSE γ (SD/SD) | MR-APSS (SD/SD) | MRBEE | Reading |
|---|---|---|---|---|
| Hypertension | 0.127 (0.110, 0.143) | 0.238 | log-OR 0.60 | causal; all methods agree |
| CAD | 0.065 (0.053, 0.079) | 0.104 | log-OR 0.47 | causal |
| Heel eBMD | 0.061 (0.036, 0.088) | 0.098 | +0.12 SD/SD | causal, higher BMI → higher BMD |
| Depression | 0.036 (0.020, 0.050) | 0.043 | log-OR 0.11 | causal, small |
| Stroke | 0.030 (0.017, 0.043) | 0.053 | log-OR 0.23 | causal |
| MASLD | 0.022 (0.009, 0.035) | 0.039 | log-OR 0.51 | MR-APSS/MRBEE causal; CAUSE does not prefer the causal model (ELPD p = 0.33), likely power (8,434 cases) |
| Fracture | 0.002 (−0.012, 0.015) | 0.005 | log-OR 0.03 | null |

CAUSE q is ≈ 0.03–0.11 for every pair (upper 95% ≤ 0.30), so a shared heritable factor explains almost none of these effects.

### Stress → each outcome

- **Neuroticism → hypertension: holds up under CAUSE.** γ = 0.063 SD/SD (0.031, 0.094), causal model preferred (one-sided ELPD p = 0.006, FDR 0.013), q ≈ 0.02. MR-APSS 0.125 and MRBEE OR ≈ 1.28 per SD agree.
- **Neuroticism → CAD: consistent but weaker under CAUSE.** γ = 0.041 (0.020, 0.063), ELPD p = 0.045 (FDR 0.083). MR-APSS 0.083 and MRBEE OR ≈ 1.38 per SD are both FDR < 0.001.
- **Neuroticism → MASLD:** nominal in MR-APSS and MRBEE (p ≈ 0.03–0.04), not under CAUSE (p = 0.20) and not FDR-significant.
- **Neuroticism → stroke, eBMD, fracture:** null in every core method.
- **Tenseness:** nothing survives CAUSE or FDR except MRBEE → hypertension (FDR 0.007), which CAUSE does not support (p = 0.12). With 13–17 genome-wide instruments, tenseness is too weak to read.

### Depression positive control

| Direction | CAUSE γ | ELPD p | q | Reading |
|---|---|---|---|---|
| Neuroticism → MDD | 0.156 (0.120, 0.189) | 0.003 | 0.04 | causal |
| MDD → neuroticism | 0.260 (0.189, 0.329) | 0.002 | 0.04 | causal |
| MDD → tenseness | 0.206 (0.156, 0.255) | 0.001 | 0.04 | causal |
| Tenseness → MDD | 0.117 (−0.003, 0.212) | 0.61 | 0.07, η = 0.48 | **shared factor**, not causal |

The positive control worked: neuroticism is strongly linked to MDD in every method. The two neuroticism ↔ MDD fits needed more CAUSE estimation rounds to converge (`R/cause_retry.R`, n_iter = 100). CAUSE favours causal effects in both directions there, which is more plausibly near-identical liability than true bidirectional causation; CAUSE cannot separate the two when rg ≈ 0.7. Tenseness → MDD is the one pair where CAUSE puts the signal on the shared factor.

### BMI + stress MVMR (MRBEE)

- **Indirect effect of BMI through neuroticism is equivalent to null** for CAD, stroke, hypertension, MASLD, eBMD and fracture, matching T2D. Depression is inconclusive.
- **BMI's direct effect is essentially the total effect** after conditioning on stress (CAD 0.47 → 0.45, hypertension 0.60 → 0.60, MASLD 0.51 → 0.51 log-OR).
- **Neuroticism direct | BMI** is detected for CAD, hypertension, MASLD and depression, but conditional F is 6.7–7.7 (< 10), so it is supportive, not decisive.
- **Tenseness "detected" indirect effects** (CAD, stroke, hypertension, depression) have conditional F ≈ 2.5–2.8 and implausibly large direct estimates; they are weak-instrument artefacts and are read as underpowered under the Stage 5 rule.

### What Stage 7 adds

Obesity causes hypertension, CAD, stroke, MASLD, depression and higher BMD, and none of that runs through stress. Neuroticism has a separate effect on hypertension that survives CAUSE and FDR, and a consistent but weaker one on CAD, independent of BMI. Those two outcomes are where both independent paths exist, so they are the natural targets for individual-level tests of whether obesity *modifies* the stress effect (factorial or stratified MR). Neither summary-statistic method can test that interaction.

## Stage 9: stress → BMI → outcome (added 2026-11-29)

This is the reverse decomposition of the Stage 3/7 MVMR: stress is the exposure and BMI the mediator. It asks whether stress acts on disease by raising BMI. Code: `R/stress_bmi.R`. Results: `results/stress_bmi_summary.csv`, `fdr_stress_bmi.csv`. This stage was built on the Mac, because it needs no CAUSE. Estimates are per SD of stress, MRBEE.

The **bound** is 0.05 × that outcome's BMI → Y effect: the effect a stress → BMI change at the Stage 2 "negligible" threshold (0.05 SD/SD) would carry. The Stage 7 floors apply. It is **not blind**, because a hand calculation of these products had been seen on 2026-11-28.

| Outcome | Neuroticism → BMI → Y | Verdict at 1× / 2× bound | Neuroticism direct \| BMI |
|---|---|---|---|
| CAD | −0.003 (−0.039, 0.032) | inconclusive / equivalent | 0.43 (0.26, 0.61), detected |
| Hypertension | −0.004 (−0.052, 0.044) | inconclusive / equivalent | 0.20 (0.04, 0.36), detected |
| MASLD | −0.003 (−0.045, 0.036) | inconclusive / equivalent | 0.55 (0.27, 0.83), detected |
| T2D | −0.008 (−0.096, 0.081) | inconclusive / equivalent | 0.23 (0.04, 0.42), detected |
| Stroke | −0.002 (−0.020, 0.017) | inconclusive / equivalent | 0.12 (−0.04, 0.29) |
| Depression | −0.001 (−0.009, 0.008) | equivalent / equivalent | 0.84 (0.70, 0.98), detected |
| eBMD | −0.001 (−0.011, 0.009) | equivalent / equivalent | −0.04 (−0.12, 0.04) |
| Fracture | −0.000 (−0.006, 0.004) | equivalent / equivalent | −0.08 (−0.33, 0.19) |

- **Neuroticism does not act through BMI.** Every point estimate is about 0, because neuroticism → BMI is null (−0.007 SD/SD, 95% CI −0.087 to 0.071). The path is equivalent to null at 2× the bound for every outcome. At 1× it is equivalent only for depression, eBMD and fracture. For the cardiometabolic outcomes the neuroticism → BMI interval (±0.08) is wider than the 0.05 SD/SD arm threshold, so a small BMI-mediated path can't be excluded at the strict bound.
- **Tenseness → BMI → Y is inconclusive everywhere** (p ≈ 0.10). The tenseness → BMI leg is 0.17 SD/SD (−0.03, 0.38), and conditional F for tenseness is 2.5–2.8. MRBEE's estimating equations did not converge for tenseness → MASLD and tenseness → T2D (warnings in the store).
- **Neuroticism's direct effect given BMI** passes FDR (stage 9 family) for CAD, MASLD, depression and hypertension (FDR 0.049). Its conditional F is 6.7–7.7. These Monte Carlo p-values are floored at 1/10,000 draws.

### All three frameworks together (neuroticism)

| Outcome | Stress → Y (CAUSE) | BMI → stress → Y | Stress → BMI → Y |
|---|---|---|---|
| Hypertension | **causal** (γ 0.063, FDR 0.013); **also hypertension → neuroticism** (γ 0.068) | equivalent to null | ≈ 0; equivalent at 2× |
| CAD | borderline (γ 0.041, FDR 0.083) | equivalent to null | ≈ 0; equivalent at 2× |
| MASLD | not supported by CAUSE; null after Steiger filtering | equivalent to null | ≈ 0; equivalent at 2× |
| T2D | not established | equivalent to null | ≈ 0; equivalent at 2× |
| Depression | causal / shared liability | inconclusive | equivalent to null |
| Stroke, eBMD, fracture | null | equivalent to null | ≈ 0 |

Neuroticism and obesity act through separate paths: neither mediates the other. That makes hypertension, and probably CAD, the place to test whether obesity *modifies* the effect of stress. Related literature is in `PAPERS.md`.

## Reverse direction: disease liability → stress (Stage 8, Great Lakes 2026-11-29)

Every Stage 7 outcome was also run as the exposure, with tenseness and neuroticism as outcomes (`outcomes.qmd`, "Reverse direction"). Estimates are SD/SD.

| Exposure → stress | MR-APSS | MRBEE | CAUSE γ (ELPD p) | Reading |
|---|---|---|---|---|
| **Hypertension → neuroticism** | 0.061 (0.021, 0.10) | 0.087 | **0.068 (p 0.003, FDR 0.009)** | causal; all methods agree |
| **Hypertension → tenseness** | 0.040 (0.009, 0.071) | 0.009 | **0.055 (p 0.003, FDR 0.009)** | causal |
| **MDD → neuroticism** | 0.94 | 1.14 | 0.26 (p 0.002) | causal, but see Steiger |
| **MDD → tenseness** | 0.60 | 0.14 | 0.21 (p 0.001) | causal |
| eBMD → both stress traits | −0.016 to −0.018 | −0.01 to −0.05 | not preferred (p 0.12–0.17) | small, not supported by CAUSE |
| CAD → tenseness | 0.028 (ns) | 0.012 | 0.059 (p 0.044) | weak, inconsistent |
| Stroke, MASLD, fracture | null | — | null | null; MASLD has 4 instruments, fracture has none (MR-APSS and CAUSE only) |

**Hypertension ↔ neuroticism is bidirectional** (neuroticism → hypertension γ 0.063, hypertension → neuroticism γ 0.068), like MDD ↔ neuroticism. This agrees with the reported DBP → neuroticism effect (*General Psychiatry* 2022, PAPERS.md). Candidate explanations are genuine feedback, labelling or treatment effects of a hypertension diagnosis (testable with SBP/DBP GWAS), pleiotropic instruments (tested below with Steiger) and a shared factor CAUSE misses. CAUSE's q is ≈ 0.03–0.07 for every pair, including neuroticism ↔ MDD (rg ≈ 0.7), which looks like the prior rather than an estimate. So "causal preferred" may partly reflect CAUSE not detecting shared factors. LCV (genetic causality proportion) would be an independent check.

## Steiger sensitivity for every association (Great Lakes 2026-11-29)

Instruments explaining more variance in the outcome than in the exposure were dropped and each estimate refit (`R/steiger_all.R`, `results/steiger_all_summary.csv`). Binary traits use liability-scale R². Continuous traits use the scale-free z²/(z² + N − 2); TwoSampleMR's per-SD formula inflated neuroticism R² about 10×. **The prevalence choice does not matter:** 0.5×, 1× and 2× K drop identical SNP sets for every association. Of 174 core and IVW comparisons, 167 are unchanged, 5 lose significance and 2 gain it.

| Association | SNPs removed (MRBEE / MR-APSS) | MRBEE primary → filtered | MR-APSS primary → filtered |
|---|---|---|---|
| Neuroticism → hypertension | 1/114 / 3/638 | 0.078 → 0.078 | 0.125 → 0.126 |
| Hypertension → neuroticism | 2/187 / 25/686 | 0.087 → 0.082 | 0.061 → 0.064 |
| Neuroticism → CAD | 0/103 / 5/639 | unchanged | 0.083 → 0.080 |
| Neuroticism → MDD | 0 / 1/623 | unchanged | 0.435 → 0.432 |
| **MDD → neuroticism** | **19/45 / 113/371** | 1.14 → 0.87 | **0.94 → 0.31** (0.15, 0.47) |
| MDD → tenseness | 5/45 / 32/371 | 0.14 → 0.12 | 0.60 → 0.45 |
| **Neuroticism → MASLD** | 3/107 / 65/627 | 0.077 → 0.058 (**p 0.09**) | 0.027 → 0.014 (**p 0.23**) |
| Tenseness → BMI | — / 22/221 | — | 0.35 → 0.25 (p 0.016) |
| T2D → BMI | 8/115 / 54/441 | −0.006 → −0.013 | 0.10 → −0.157 (reproduces Stage 6: −0.158) |
| BMI → every outcome | 1–23 / 2–208 | all hold (BMI → MASLD 0.51 → 0.46) | all hold |

- **The hypertension bidirectionality is not carried by instruments acting on the other trait first.** Very few SNPs are flagged and the estimates do not move.
- **MDD ↔ neuroticism is asymmetric.** Neuroticism → MDD is untouched, while MDD → neuroticism shrinks sharply but stays non-zero. Much of the MDD → neuroticism signal runs through SNPs that act more on neuroticism, consistent with shared liability. Neuroticism → MDD is the more robust direction.
- **Neuroticism → MASLD is null.** It was nominal, CAUSE never supported it, and it does not survive filtering.

## Bearing on the COBWEBS model (added 2026-11-29)

COBWEBS (Cyclic Obesity/Weight-Based Stigma; Tomiyama, *Appetite* 2014) is a cycle: weight stigma raises stress (cortisol, eating), stress drives weight gain, and weight gain brings more stigma. The BMI ↔ stress arms (Stages 2 and 6) test both legs at the population-average, genetic level.

| COBWEBS leg | MR arm | Result |
|---|---|---|
| Obesity (→ stigma) → stress | BMI → neuroticism | equivalent to null: MR-APSS 0.014 SD/SD (90% CI −0.011, 0.040) |
| | BMI → tenseness | detected but negligible: 0.028 (95% CI 0.006, 0.050; 90% CI up to 0.047, inside the 0.05 bound). Detected by CAUSE, MR-APSS and MRBEE |
| Stress (→ eating) → weight gain | Neuroticism → BMI | null in every method: MRBEE −0.002, MR-APSS 0.069 (−0.040, 0.178), CAUSE 0.034 (p 0.33) |
| | Tenseness → BMI | positive but fragile: MR-APSS 0.35 (0.07, 0.62), MRBEE 0.29 (p 0.10), CAUSE 0.089 with the causal model not preferred (p 0.18). Conditional F ≈ 2.7 |

- **What it constrains.** A genetically predicted BMI → stress estimate is a total effect, so it includes any path through weight stigma. Higher BMI has at most a negligible effect on tenseness (< 0.05 SD per SD BMI) and none on neuroticism, and trait neuroticism does not raise BMI. That argues against a **strong, population-wide** stress–obesity cycle at the trait level.
- **What it does not exclude:**
  - **A weak state-level cycle.** Both tenseness arms are positive, and tenseness (2-week state) is closer to COBWEBS's construct than neuroticism.
  - **A cycle confined to subgroups or high BMI.** Stigma is plausibly concentrated at high BMI, in younger people and in women. Linear per-SD MR in a cohort aged 40–69 would dilute that. Nonlinear MR, or MR stratified by sex and age, would test it.
  - **Opposing responses.** Stress eating vs stress-related weight loss can average to about zero. COBWEBS predicts the effect mainly in stigmatised people, which is the effect-modification question.
  - **The model's own variables.** Experienced weight stigma, cortisol and eating behaviour are not in these GWAS. Neuroticism is a proxy for stress reactivity, not for stigma-induced stress.
- **Suggested framing:** "Genetic evidence constrains the population-average strength of a stress–obesity cycle, while leaving room for a cycle confined to subgroups or higher BMI ranges, as COBWEBS would predict."

## Where things are

| | |
|---|---|
| Pipeline | `_targets.R`, `R/`, `config.yml` (datasets, bounds, methods); README.md has the how-to |
| Results | `results/*.csv`: `results_univariable.csv`, `results_mediation.csv`, `arm_verdicts.csv`, `decision_matrix.csv`, `bound_sensitivity.csv`, `fdr.csv`, `ldsc_pairs.csv` |
| Reports | `stages.qmd` → stages.html (all stages, forest plots); `decision_summary.qmd` → decision_summary.html; `outcomes.qmd` → outcomes.html (Stage 7) |
| Posterior / MC draws | `results/cause_draws.csv.gz`, `results/mediation_draws.csv.gz` (for later Bayesian summaries) |
| Compute | CAUSE on Great Lakes (`greatlakes/`); everything else runs locally or on the cluster |

## References

CAUSE: Morrison et al., Nat Genet 2020 (PMID 32451458) · MR-APSS: Hu et al., PNAS 2022 (PMID 35787050) · MRBEE: Lorincz-Comi et al., HGG Adv 2024 (PMID 38582968) · MR mediation: Carter et al., Eur J Epidemiol 2021 (PMID 33961203) · Overlap bias: Burgess et al., Genet Epidemiol 2016 (PMID 27625185) · Factorial MR: Rees et al., IJE 2020 (PMID 31369124)
