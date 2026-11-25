# The agonist-responsive test: GSE153934 (Cushing syndrome VAT)

**Two results. The anti-CRF reversal is dead. But HFD and chronic GC excess turn out to
be opposite states on the canonical GC axis, which is a sharper claim for Aim 1 than
the one we were chasing.**

Scripts: `scripts/04-cort-responsive-sets.R`. Data: `data/GSE153934/`.
Results: `results/cort_responsive_reversal_tests.csv`.

---

## The dataset

**GSE153934** — "Transcriptomic and epigenetic analysis of adipose tissue in Cushing
Syndrome [mouse]", n = 46, mouse **visceral adipose tissue (VAT)**, chronic
corticosterone vs vehicle at **5 and 15 weeks**, with active and cured arms. Authors'
stated aim is to correlate persistent expression changes after remission with
GC-induced histone modifications.

This is the agonist-responsive dataset the GR-ChIPseq work has been waiting for, and it
is a better fit than a 3T3-L1 dex time course: in vivo, visceral depot, chronic exposure,
and the disease this project is actually about.

GEO ships processed DESeq2 results keyed by **gene symbol** — directly joinable to our
TRAP-seq — plus H3K27ac and H3K27me3 differential peaks (see "Not yet done").

DEG counts (padj < 0.05): **7,542 at 5W**, **2,213 at 15W**.

## Result 1: the anti-CRF reversal is null on an agonist-defined set

CORT-responsive sets (padj < 0.05, |log2FC| > 0.3), restricted to adipocyte-expressed
genes, scored on GSE317086 with the same
`lm(score ~ sex + pancreas + diet * treat)`:

| set | n | HFD beta | HFD p | interaction | interaction p |
|---|---|---|---|---|---|
| CORT-up, 5W+15W (persistent) | 526 | +0.168 | 0.267 | −0.125 | 0.562 |
| CORT-down, 5W+15W (persistent) | 539 | −0.190 | 0.072 | −0.049 | 0.740 |
| CORT-up, 15W only | 329 | +0.143 | 0.143 | −0.034 | 0.808 |
| CORT-up, 5W (any) | 3051 | +0.091 | 0.329 | −0.176 | 0.190 |

Interactions are all the right sign but p = 0.19 to 0.81. **Nothing.**

That is now three independent ways of defining the target set:

| definition | interaction p |
|---|---|
| curated 5-gene, selected on our HFD axis (**circular**) | 0.042 |
| measured GR occupancy (Tier A / Tier B) | 0.090 / 0.054 |
| **CORT-agonist responsive (this file)** | **0.19–0.81** |

Only the circular one was significant, and significance *decreases* as the selection
gets cleaner. The anti-CRF reversal should be treated as unsupported, not merely
underpowered. See `GR-TARGET-SETS.md` for the occupancy analysis.

One directional crumb: CORT-**down** genes also go down on HFD (−0.190, p = 0.072),
which is consistent in sign but not significant.

## Result 2: HFD and chronic GC excess are OPPOSITE on the canonical GC axis

This is the finding worth keeping.

| gene | chronic CORT 5W | chronic CORT 15W | our HFD TRAP |
|---|---|---|---|
| **Fkbp5** | −0.11 (0.74) | −0.42 (0.25) | **−1.29 (0.0098)** |
| **Nr3c1** | **−0.55 (2.4e-4)** | −0.20 (0.48) | −0.30 (0.74) |
| **Per1** | **−1.69 (7.1e-10)** | −0.38 (0.26) | −0.32 (0.72) |
| **Klf15** | **−1.23 (2.9e-11)** | −0.59 (0.067) | −0.77 (0.41) |
| **Sgk1** | **−1.52 (2.4e-9)** | −0.63 (0.057) | **+1.77 (0.0011)** |
| **Cdkn1a** | −0.15 (0.70) | **−1.04 (3.6e-5)** | **+4.14 (2.9e-9)** |
| **Dusp1** | −0.02 (0.96) | −0.36 (0.44) | **+1.13 (0.029)** |
| Angptl4 | **+0.65 (2.4e-9)** | +0.03 (0.96) | **+1.95 (0.0017)** |
| Lep | **+3.76 (1.7e-6)** | **+2.72 (7.3e-4)** | **+2.01 (0.014)** |
| Hsd11b1 | **+1.37 (3.0e-7)** | −0.18 (0.79) | −0.93 (0.11) |

Chronic corticosterone in VAT gives: `Nr3c1` **down**, and canonical GC-*induced* genes
`Per1`, `Klf15`, `Sgk1` strongly **down** — and `Fkbp5` **not up at all**, despite
`Fkbp5` being the textbook GC-induced gene and the ligand being administered
continuously. That is the transcriptional signature of **GC desensitisation**, i.e.
exactly the "chronic GC excess causes GC resistance" framing the anti-CRF authors used.
Their model appears to be right — for chronic ligand excess.

Our HFD adipocytes do the opposite: `Fkbp5` **down** (brake off), `Nr3c1` flat, and
canonical targets `Sgk1`, `Cdkn1a`, `Dusp1` **up**.

So `Sgk1`, `Cdkn1a`, `Dusp1`, `Klf15` and `Per1` move in **opposite directions** between
HFD and chronic CORT.

### Which kills a claim I was about to make

Global concordance between the two axes is positive — Spearman rho **+0.130** across
15,929 shared genes (p = 2.2e-61), **+0.287** among CORT-significant genes, **+0.302**
among genes significant in both (n = 355). Taken alone that reads as "HFD mimics chronic
GC excess."

It almost certainly does not mean that. `Lep` is the exemplar: +3.76 under CORT, +2.01
under HFD — both groups are obese. The concordance is plausibly **shared obesity
biology**, and on the GC-specific genes the two axes actively diverge. Do not cite the
rho as evidence that HFD reproduces a GC-excess state.

### The reframe for Aim 1 — AMENDED, see `CORT-CHROMATIN.md`

> **Correction (user, 2026-11-25).** The "opposite states" reading below overreached.
> Our own dexamethasone/Cushing's work shows **sensitisation — augmented expression — in
> adipocytes after HFD**. That does not conflict with GSE153934, because GSE153934
> measures the **steady state** under continuous CORT (unchallenged), whereas our dex
> work measures the **acute response to challenge** on an HFD background. A brake-release
> model predicts precisely that pair: augmented challenge response, with homeostatic
> downregulation of canonical targets when ligand is continuously present. Chronic
> steady-state suppression and acute hyper-responsiveness are the normal signature of a
> sensitised receptor system under sustained ligand, not a contradiction. Read the
> divergence below as "different readouts", not "different states".

### The reframe for Aim 1

HFD is **not** "more glucocorticoid". Two distinct states:

- **Chronic ligand excess (Cushing):** receptor down, canonical targets down,
  desensitisation. GC resistance.
- **HFD adipocytes:** `Fkbp5` down, receptor unchanged, canonical targets up.
  Sensitisation at normal ligand.

The part of this that survives the correction above: lowering **ligand** is the wrong
lever for a brake-release state, which is consistent with Result 1 and makes FKBP51
rather than ligand the rational target. What does **not** survive is the claim that HFD
and GC excess are opposite states — on an acute challenge they point the same way, and
`CORT-CHROMATIN.md` shows they also converge on the same enhancer repertoire.

It also means the user's original instinct is supported on the part that matters: any
adipocyte GR sensitivity on HFD is unlikely to be ligand-driven.

## Caveats

- GSE153934 is **bulk VAT**; ours is adipocyte-specific TRAP. Direction flips could in
  principle be cell-composition effects, though `Fkbp5`/`Sgk1` are expressed in
  adipocytes.
- 5W and 15W disagree substantially (7,542 vs 2,213 DEGs); the 5W signal is much
  stronger. Treat 15W as the weaker timepoint.
- The CORT model's obesity is a confounder in both directions, as above.
- GSE317086 remains ~20% pancreas (see `SUMMARY.md`), so Result 1's nulls are still
  measured on a diluted readout.
- These are the authors' own DESeq2 results, not re-called from counts. Their model and
  filtering are unknown.

## Not yet done — and the obvious next step

GSE153934 also ships **H3K27ac and H3K27me3 differential peaks** (CORT vs VEH at 5W and
15W, plus per-condition peak sets). That speaks directly to the "no chromatin
rearrangement per se" question: does chronic GC excess actually remodel adipose
chromatin, and do those regions coincide with the HFD-specific ATAC peaks from
GSE236575 where measured GR is *depleted* (OR 0.09)?

Files present on GEO:

```
GSE153934_H3K27ac_CORT15_2-VEH15_DPeaks_results.txt.gz
GSE153934_H3K27ac_CORT5-VEH5_DPeaks_results.txt.gz
GSE153934_H3K27ac_Peaks_{CORT5,VEH5,VEH15}_results.txt.gz
GSE153934_H3K27me3_CORT15-VEH15_DPeaks_results.txt.gz
```

Other candidates found in the same search, if a second agonist set is wanted:
**GSE212349** (GC effects across goWAT/scWAT/iBAT at different housing temperatures,
raw counts posted), **GSE198535** (CORT vs vehicle in WAT with GR floxed/mKO — the
cleanest GR-*dependence* design, n = 12), **GSE202800** (flattened circadian GC
oscillations, n = 103), **GSE189774** (prednisone in already-obese mice, the closest
thing to a diet x GC design).
