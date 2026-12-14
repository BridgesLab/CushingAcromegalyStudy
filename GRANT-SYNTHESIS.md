# Grant synthesis: the FKBP51 brake as the lever in HFD adipose

Written 2026-11-25, after the anti-CRF / GSE317086 / GSE153934 reanalyses. Pulls
together what this project's datasets support, what two walked-back results cost us, and
the aim structure that follows. Sources: `external-datasets/anti-CRF/`,
`external-datasets/GR-ChIPseq/`, `external-datasets/3D-Chromatin/`,
`external-datasets/snATACseq/GSE236575/`, `mgi-analysis/Cushing's Disease/`.

---

## 1. The model that now fits all the data

**HFD produces glucocorticoid hypersensitivity in adipocytes by releasing the FKBP51
brake, and this is a distinct state from chronic ligand excess, which desensitises.**

Evidence, in order of strength:

| observation | source | numbers |
|---|---|---|
| `Fkbp5` falls in HFD adipocytes | our TRAP-seq (GSE236578) | LFC −1.29, padj 0.0098 |
| and in an independent HFD adipose dataset, both sexes, never up | GSE317086, purity-adjusted | −0.71 (F −0.82, M −0.65) |
| `Fkbp5` locus chromatin closes on HFD | our ATAC (GSE236575) | 15/16 locus peaks CHD ≥ HFD, **7 significant**, LFC −0.67 to −1.16 (chr17:28.40–28.52 Mb; corrected 2026-12-14) |
| receptor abundance unchanged | our TRAP-seq | `Nr3c1` −0.30, ns |
| not local ligand regeneration | our TRAP-seq | `Hsd11b1` −0.93, p 0.021 (down) |
| canonical GR output rises | our TRAP-seq | `Cdkn1a` +4.14, `Lep` +2.01, `Angptl4` +1.95, `Sgk1` +1.77, `Dusp1` +1.13 |
| agonist challenge response is augmented after HFD | our dex/Cushing's work | — |
| chronic ligand excess does the **opposite** | GSE153934 VAT, chronic CORT | `Per1` −1.69, `Klf15` −1.23, `Sgk1` −1.52 (padj <1e-8), `Nr3c1` −0.55, `Fkbp5` not up |

The last row is the one that makes the model sharp. Chronic corticosterone *desensitises*
visceral adipose at steady state. HFD *sensitises*. So **Cushing's is not a model of HFD
adipose**, and "HFD = more glucocorticoid" is wrong. The shared feature is GC-dependent
pathology; the mechanism differs — ligand excess downstream of the receptor versus brake
removal upstream of it.

Two consequences:

1. **The lever is the brake, not the ligand.** Lowering ligand should fail to reverse the
   HFD programme — and it does (section 2). FKBP51 is the rational target.
2. **Challenge, not steady state, is the right readout.** A basal snapshot of a
   sensitised system can look normal or suppressed. This is the single most important
   design lesson from the reanalysis, and it is why GSE153934 initially looked
   contradictory.

## 2. What the anti-CRF paper gives us, and what it does not

Krumm et al., JCI Insight 2026;11(22):e210525 — anti-CRF monoclonal in middle-aged DIO
mice. See `external-datasets/anti-CRF/SUMMARY.md`.

**De-risks the pathway.** Lowering GC drive into *established* obesity gave preferential
visceral fat loss, lean mass preserved or increased, insulin/HOMA-IR/glucagon/Fgf21 down,
pAkt-S473 restored in liver and skeletal muscle where HFD controls showed essentially no
insulin response, and rescue of the stress-worsened glucose phenotype. An independent
group, in vivo, therapeutic dosing. That is the strongest available argument that
modulating this axis is metabolically consequential.

**Leaves our ground free.** They never manipulate `Fkbp5` — the intervention is upstream
ligand reduction. They have **no chromatin data at all** and name the epigenome as
unexamined. And CRHR1, GR and 11βHSD1 antagonists have all failed to give durable
suppression (their refs 21–23); FKBP51 is conspicuously absent from that graveyard.

**Does not support a reversal claim.** Three independent gene-set definitions, with
significance falling as selection gets cleaner:

| gene set | diet × anti-CRF interaction |
|---|---|
| curated 5-gene, selected on our own HFD axis (**circular**) | p = 0.042 |
| measured GR occupancy (Tier A / Tier B) | p = 0.090 / 0.054 |
| CORT-agonist responsive (GSE153934) | p = 0.19–0.81 |

Treat as unsupported. Under the model in section 1 this is the *expected* result, so it
is worth stating as a successful prediction rather than hiding.

**A usable methodological critique.** Their adipose libraries are median **20.6% exocrine
pancreas** (range 0–33%), `Adipoq` ~285 CPM, pancreas fraction anti-correlated with
`Adipoq` at −0.88, and unbalanced 3% vs 29% across the groups being compared. That is a
reviewer-grade caveat on their adipose conclusions and the cleanest justification for
adipocyte-specific TRAP/nuclear approaches in our own aims.

## 3. Where the AP-1 arm actually stands

Weaker than the brake arm, and it should be framed as a hypothesis, not a claim.

**For:** HFD opens 6,900 regions vs 1,322 for chow; 1,526 carry a GR-class motif and
1,078 carry both AP-1 and GR motifs (OR 1.28 vs shared, p 2.3e-8); `Junb` and `Fos` are
HFD-induced in the TRAP data; within HFD peaks an NR3C1 motif predicts measured GR
binding (OR ≈ 3.0, p 2.5e-19); and 151 motif-validated composite peaks are GR-bound even
in chow. `Sgk1` is a clean local example.

**Against, or unresolved:** measured GR is depleted at HFD-specific peaks (OR 0.09), and
depleted in GR-rich TADs (OR 0.31) — so the genome-wide and 3D-rescue versions are
rejected and must not be revived in the proposal. The only validated nearby canonical
target is `Sgk1`.

**But the depletion is largely an artefact, which is new as of this session.** The GR ChIP
(GSE64458) is **chow**, and HFD-specific peaks are **mostly closed in chow**: median
normalised chow count **13.1** vs 51.3 at shared peaks, with **84.7% below 25 counts**.
Measuring occupancy in chow at chromatin that is shut in chow is close to circular. So
OR 0.09 is substantially "nothing accessible to bind in the animal we assayed", not "GR
avoids these sites". It does not rescue the AP-1 model, but it is weak evidence against
it.

**Asymmetry worth stating explicitly:** brake release needs no new GR sites — it predicts
more output per unit ligand at the constitutive compartment where GR demonstrably *is*
(shared OR 1.88, chow-accessible up to 3.19). AP-1 priming requires recruitment to newly
opened sites. The depletion therefore costs the brake model nothing and the priming model
a great deal. Keep Aim 2's positive claim **local** (the 151 peaks), as the earlier
3D-chromatin work already concluded.

## 4. Proposed aim structure

### Aim 1 — Establish adipocyte GC hypersensitivity on HFD and show it is FKBP51-dependent

The core aim, and the one with the best preliminary data.

- **Dose–response to agonist challenge** (dex or CORT) in adipocytes from chow vs HFD.
  Challenge, not steady state. Our dex work already shows the direction.
- **Causality by genetic manipulation**, which is what no existing dataset provides:
  adipocyte-specific `Fkbp5` loss- and gain-of-function. Does restoring `Fkbp5` abolish
  the augmented response? Does lowering it on chow phenocopy HFD? This converts a
  correlation into a mechanism and is the single highest-value experiment in the proposal.
- **The 2×2 the anti-CRF paper could not do:** diet × chronic stress, **both sexes**, with
  circadian and stress-reactive corticosterone. Their HFD+stress arm was males-only with
  no chow+stress group, so no diet × stress interaction is estimable from it, and they
  list circadian HPA dynamics as a limitation. An unoccupied, clean niche that their own
  data motivates.

### Aim 2 — Define where the sensitised receptor acts

- **GR ChIP or CUT&RUN in HFD adipocytes, ±agonist.** This is the pivotal experiment: it
  fixes the accessibility confound and the agonist confound *simultaneously*, and nothing
  in the public domain does it (GSE64458 is chow-only; GSE163061 is dex-only human in
  vitro with no matched vehicle).
- **H3K27ac ±GC in HFD adipocytes** for the enhancer-activation half. The published
  chronic-GC histone data cannot substitute: GSE153934 has no HFD arm, its marks are
  measured in chow mice, and its DiffBind calls are near-exclusively one-directional in
  every mark including repressive H3K27me3 — a global spike-in scaling shift, not
  locus-specific remodelling.
- Frame the positive claim as local (the 151 GR-bound composite peaks), with the
  genome-wide and TAD-level versions explicitly set aside as tested and rejected. Showing
  you killed your own hypotheses is a strength in front of a study section.

### Aim 3 — Human anchoring

- The MGI Cushing's propensity-matched cohort (`mgi-analysis/Cushing's Disease/`) and the
  stress/T2D Mendelian randomisation pipeline (`external-datasets/Mendlelian Randomization/`).
- **Frame as descriptive and hypothesis-generating, not confirmatory.** After the control
  pool expanded to 15 merged pulls the interaction estimates are no longer significant,
  and the MR equivalence bounds are set. Overclaiming here is the easiest way to lose
  credibility earned in Aims 1–2.

## 5. Claim / avoid list

**Claim:**
- `Fkbp5` down on HFD in adipocytes, two independent datasets, same direction, both sexes
- locus-level chromatin closure at `Fkbp5`, so the transcript change is a cis regulatory event
  — and the losing elements are distal: the promoter-proximal peak holds its H3K27ac while
  enhancers at −70 to −105 kb close and deacetylate (GSE153120)
- receptor abundance and local ligand regeneration unchanged, so the change is brake-specific
- augmented agonist response after HFD (our dex data)
- chronic ligand excess is a **distinct, desensitised** state (GSE153934)
- pathway de-risked in vivo by anti-CRF, with FKBP51 untested and unlike the failed
  CRHR1/GR/11βHSD1 antagonists
- that the anti-CRF ligand-lowering intervention fails to reverse the HFD GR programme —
  as our model predicts

**Avoid:**
- the anti-CRF GR-target reversal interaction (p = 0.042; circular, does not replicate)
- the H3K27ac "convergence" with HFD-opened chromatin (OR 2.87; reversed to 0.60 on
  width-adjusted re-test, and the comparison cannot answer the question anyway)
- any genome-wide or 3D AP-1/GR claim (rejected: OR 0.09, OR 0.31)
- the HFD-vs-chronic-CORT global concordance (rho +0.130 to +0.302) as evidence of GC
  mimicry — it is plausibly shared obesity biology, with `Lep` +3.76 vs +2.01 as the
  exemplar
- presenting GR depletion at HFD peaks as clean biology without the chow-accessibility caveat

## 6. Risks and mitigations

| risk | mitigation |
|---|---|
| `Fkbp5` down is a consequence, not a cause | the Aim 1 genetic manipulation is designed exactly for this; it is the aim's load-bearing experiment |
| adipocyte-specific effects do not reach whole-body physiology | the anti-CRF precedent shows GC-axis modulation yields systemic metabolic benefit, so the axis is proven consequential even though the lever differs |
| GR ChIP in HFD adipose fails technically (low cell number, high lipid) | CUT&RUN as the primary route; the 151-peak local claim is testable by targeted assay if genome-wide fails |
| Aim 3 human data stays null | pre-framed as hypothesis-generating; Aims 1–2 do not depend on it |

## 7. Immediate to-dos

1. Confirm the **sex** of the Hinte GSE236575/GSE236578 animals — unresolved, and it
   determines how the sex arm of Aim 1 is pitched. Their HFD males responded more than
   females.
2. Re-run the retracted chromatin overlap restricted to the 1,078 composite and 151
   GR-bound composite peaks, with the chow-only caveat stated.
3. Render `cases/prior_lab_results.qmd` on Armis2 (`render-prior-labs.slurm`) to confirm
   the GAM fixes and see which analytes fall into the sparse path.
4. Consider GSE198535 (CORT vs vehicle in WAT, GR floxed vs mKO, n = 12) as the cleanest
   published GR-dependence design, if a second agonist set is wanted.
