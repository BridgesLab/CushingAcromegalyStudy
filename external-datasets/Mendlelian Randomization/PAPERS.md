# Related literature

This file collects prior work found on 2026-11-29 while judging whether this analysis could stand as its own paper. It isn't a systematic review. The details come from web-search summaries and abstracts, so check effect sizes and methods against the full text before citing.

## Stress / neuroticism → cardiometabolic disease (MR)

| Paper | Design | Finding | Relevance here |
|---|---|---|---|
| Ma et al., *J Pers Med* 2022, "Dissecting the association of genetically predicted neuroticism with coronary artery disease" ([PMC8877774](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8877774/)) | Two-sample MR. Exposures: neuroticism and its 12 items (UKB). Outcome: CARDIoGRAMplusC4D CAD (60,801 cases, no UKB) | No genetic association of neuroticism with CAD | **Conflicts with our CAD result** (MR-APSS and MRBEE positive, CAUSE borderline). Our CAD GWAS (van der Harst 2017) includes UKB. A CARDIoGRAMplusC4D sensitivity run would address the difference. |
| *Front Cardiovasc Med* 2023, mental health disorders and hypertension ([fcvm.2023.1087251](https://public-pages-files-2025.frontiersin.org/journals/cardiovascular-medicine/articles/10.3389/fcvm.2023.1087251/xml)) | MR on FinnGen and UKB | Main result: depression liability → hypertension. Neuroticism → hypertension only suggestive (OR 1.16, 1.02–1.33) | The closest prior for our strongest result, neuroticism → hypertension, which survives CAUSE and FDR here. |
| *General Psychiatry* 2022, blood pressure and neuroticism ([gpsych e100877](https://gpsych.bmj.com/content/35/5/e100877.full)) | GSMR across 8 GWAS | Diastolic BP → neuroticism. SBP and hypertension not significant after correction | The **reverse direction**. We don't test hypertension → neuroticism; consider adding it as a Stage 8-style reverse arm. |
| Mood instability and CVD, medRxiv 2023 ([10.1101/2023.08.29.23294761](https://medrxiv.org/content/10.1101/2023.08.29.23294761v1.full.pdf)) | MR, UKB mood-swings GWAS (one neuroticism item) → CAD, MI, HF, AF; mediation | Mood instability → CVD, about 40% mediated by hypertension. No mediation by IL-6 or CRP | A mediation framing close to ours, but through hypertension rather than BMI. Preprint. |
| Neuroticism subclusters and coronary atherosclerosis, medRxiv 2025 ([10.1101/2025.02.19.25322578](https://www.medrxiv.org/content/10.1101/2025.02.19.25322578v1.full.pdf)) | MVMR adjusting for obesity, diabetes and hypertension | Neuroticism subclusters stay associated after adjustment. Lipids partly mediate | Supports "independent of BMI". Preprint. |
| Neuroticism and atrial fibrillation (UKB MR; seen only as a UKB publications listing) | MR | Neuroticism → AF, OR 1.06 (1.02–1.11) | Not one of our outcomes. Journal and methods not confirmed. |
| Personality traits and SCAD, *Front Cardiovasc Med* 2025 ([fcvm.2025.1384090](https://www.frontiersin.org/articles/10.3389/fcvm.2025.1384090/full)) | Bidirectional MR plus MVMR, Big Five, adjusted for hypertension | Trait effects on SCAD independent of hypertension | Methods precedent only. |

## Stress ↔ obesity (MR)

| Paper | Design | Finding | Relevance here |
|---|---|---|---|
| *Front Endocrinol* 2023, psychological stress and metabolic syndrome ([PMC10749192](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10749192/)) | Cross-sectional plus bidirectional two-sample MR | No association of stress with MetS, overweight/obesity, hyperglycaemia or dyslipidaemia | The closest prior for stress → BMI. Agrees with our null neuroticism → BMI. |
| Hung et al., *Sci Rep* 2016, BMI and psychiatric disorders ([srep32730](https://www.nature.com/articles/srep32730)) | MR | BMI ↔ psychiatric disorders. Notes that pleiotropic BMI loci threaten the exclusion restriction | Background for BMI → depression (we find a small causal effect, CAUSE γ 0.036). |
| *J Affect Disord* 2023, obesity and psychiatric disorders ([S0165032723008790](https://www.sciencedirect.com/science/article/abs/pii/S0165032723008790)) | Bidirectional MR | Bidirectional obesity ↔ MDD, ADHD, SCZ, ALZ; obesity → PTSD | Background. PTSD is the stress-related outcome. |

## Stress–obesity cycle models

| Paper | Design | Claim | Relevance here |
|---|---|---|---|
| Tomiyama AJ, "Weight stigma is stressful. A review of evidence for the Cyclic Obesity/Weight-Based Stigma (COBWEBS) model", *Appetite* 2014;82:8–15 (citation from memory; verify; DOI likely 10.1016/j.appet.2014.06.108) | Review, mostly experimental and observational evidence | Weight stigma → stress (cortisol, eating) → weight gain → more stigma, a self-reinforcing cycle | Our BMI ↔ stress arms test both legs at the population-average genetic level: no loop for neuroticism; small BMI → tenseness and uncertain tenseness → BMI (see SUMMARY.md, "Bearing on the COBWEBS model"). |

## Observational effect modification (the eventual question)

| Paper | Design | Finding | Relevance here |
|---|---|---|---|
| *Transl Psychiatry* 2021, comprehensive mental health and incident CVD ([s41398-021-01466-9](https://www.nature.com/articles/s41398-021-01466-9)) | UKB cohort, 339,616 people. Composite of depression, anxiety, loneliness and neuroticism | Each factor HR 1.03–1.44; top tier of the composite HR 1.56 | No BMI-stratified or interaction analysis reported in the abstract. |
| UKB 2022, psychological wellbeing and CVD (UKB publication page) | UKB cohort, 126,255 people | Women more susceptible (p-interaction 0.009). Not modified by genetic risk | Tests sex and genetic risk as modifiers, **not BMI**. |
| Batty et al., *Psychol Sci* 2017, neuroticism and mortality ([UCL repository](https://discovery-pp.ucl.ac.uk/1568400/8/Batty_0956797617709813.pdf)) | UKB cohort, 321,456 people | Neuroticism → mortality largely through self-rated health | Mediation by self-rated health, not BMI. |

**Gap:** we found no study, MR or observational, that tests whether obesity modifies the effect of neuroticism or stress on cardiometabolic disease.

## How this work differs

1. **A three-way decomposition on one set of instruments and outcomes:** stress → disease, BMI → stress → disease (Stages 3 and 7), and stress → BMI → disease (Stage 9). Prior studies test single arms.
2. **Methods that handle sample overlap and separate causal effects from shared genetics** (CAUSE, MR-APSS, MRBEE, with LDSC error correlations). Most prior work uses IVW on overlapping UKB samples. CAUSE matters here because neuroticism and MDD share most of their liability.
3. **Equivalence testing (TOST) with bounds set in advance**, so null mediation is a positive claim ("equivalent to null") rather than a failure to reject.
4. **A broad outcome panel:** CAD, stroke, hypertension, MASLD, T2D, depression, eBMD and fracture.
5. **Framing:** showing that stress and obesity act through separable paths is the precondition for testing effect modification by obesity, which no one has done yet.

## Follow-ups this literature suggests

- A **CAD sensitivity run with no UKB** (CARDIoGRAMplusC4D) to address the discordance with Ma et al. 2022.
- A **reverse arm, hypertension/BP → neuroticism** (the *General Psychiatry* 2022 direction).
- **COBWEBS tests:** nonlinear MR of BMI → tenseness, and MR stratified by sex and age, in UKB individual-level data.
- A proper search (PubMed: neuroticism OR "psychological stress" AND "Mendelian randomization" AND obesity OR BMI AND mediation/interaction) before writing the introduction.
