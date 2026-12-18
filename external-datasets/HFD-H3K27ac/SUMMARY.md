# GSE153120 adipocyte H3K27ac × GSE236575 ATAC classes

**Headline: the HFD-specific ATAC class is an independently validated set of HFD-activated
enhancers.** HFD-specific peaks gain H3K27ac on high-fat diet in a separate cohort,
separate lab and separate assay (posterior OR 10.7, width-adjusted 11.6, permutation null
1.01), while CHD-specific peaks lose it (OR 0.04) and shared peaks stay flat. This is the
diet-matched active-enhancer test that the GSE153934 CORT comparison could not be, and it
is the first orthogonal confirmation that the three ATAC classes are enhancer-activity
classes rather than accessibility artefacts.

Run: 2026-12-14, branch `adipocyte-scRNAseq`.

## Where this stands

The dataset validates the HFD-specific ATAC class as genuinely gained enhancers, and then
separates three things that are easy to run together:

| question | answer | strength |
|---|---|---|
| Do HFD-specific peaks gain H3K27ac? | Yes — the defining result | OR 10.6, width-adj 11.6 |
| Does AP-1 mark which regions open? | Yes, and specifically (CHD-specific flat) | OR 1.33, p 2.9e-28 |
| Does AP-1 mark which opened regions activate? | **No** | OR 0.99, no dose-response |
| What does mark the activated subset? | Nuclear-receptor DR1; measured PPARγ agrees | OR 1.25–1.37; PPARγ p 2.4e-57 |
| Does any motif class predict gene upregulation? | **No**, DR1 included | DR1 OR 0.92, AP-1 1.05, GR 0.85 |
| Does the H3K27ac mark predict it? | **Yes** — the only thing that does | OR 1.76, RNA log2FC +0.252 |
| Is GR motif content notable anywhere here? | No, in any contrast | 1.10 opening, 1.01 activation |
| Is CTCF-motif chromatin diet-responsive? | No — diet-stable, depleted in both responsive classes | 0.48 HFD, 0.87 CHD vs shared |

So the working picture is **AP-1 opens → DR1/PPARγ-flavoured elements acetylate → the mark,
not the motif, tracks transcription**, on a CTCF-poor background: the chromatin that remodels, in either direction,
is not the chromatin carrying CTCF motifs.
The AP-1 → PPARγ *ordering* is untested: the interaction that would show it is
OR 1.25 [0.91, 1.72], p = 0.17. GSE153120 has no glucocorticoid arm, so none of this
speaks to GC responsiveness — that is what the ±agonist design is for.

Sections below run in the order the argument builds, not the order the work was done.

## Datasets

| | GSE236575 (Hinte 2024) | GSE153120 (Roh 2020, PMID 32992037) |
|---|---|---|
| assay | ATAC-seq | H3K27ac + PPARγ ChIP-seq |
| cells | Adipoq-NuTRAP adipocyte nuclei | Adipoq-NuTRAP adipocyte nuclei |
| depot | eWAT | eWAT ("EPI") |
| diet | chow vs HFD | chow vs HFD, 10 weeks |
| n | 3 / 3 | H3K27ac chow 3, HFD 2; PPARγ 1 / 1 |
| genome | mm10 | mm10 (no liftOver needed) |

The match in cell type, depot, driver and genome build is unusually close — both are
Adipoq-driven NuTRAP adipocyte nuclei from epididymal fat — which is why this comparison
is worth more than the GSE153934 one.

**GEO deposits bigwigs only** for the ChIP (no MACS2 peak files, no ChIP count matrix),
so the unit of analysis is the ATAC peak and the measurement is mean coverage over that
peak, expressed as fold over each sample's own genome-wide mean coverage. That removes
the need for an input track at the cost of being a relative, not absolute, occupancy
measure. Conventions otherwise follow `external-datasets/GR-ChIPseq` and
`anti-CRF/scripts/07`: ATAC peak as unit, **shared peaks as background**, width
adjustment on log10(peak width), beta-binomial posterior OR — so the numbers below are
directly comparable to measured GR (OR 0.09) and CORT-gained H3K27ac (OR 0.60).

## Q1 — Are HFD-specific peaks acetylated at all?

Median fold-over-genome H3K27ac, and % of peaks at ≥ 2-fold:

| ATAC class | n | chow | HFD | % marked chow | % marked HFD |
|---|---|---|---|---|---|
| shared | 53,397 | 2.11 | 2.03 | 51.8% | 50.5% |
| CHD-specific | 1,322 | 3.19 | 1.47 | 70.4% | 38.3% |
| HFD-specific | 6,900 | 0.86 | 1.37 | 6.5% | 31.2% |

HFD-specific peaks are **not acetylated in chow** (6.5% at ≥ 2-fold, against 51.8% of
shared and 70.4% of CHD-specific) and become acetylated on HFD (31.2%). The pattern holds
at every threshold from 1- to 5-fold. This is the same accessibility logic recorded for
the measured-GR confound — these regions are closed and silent in the chow animal — now
measured on the activity mark rather than inferred from ATAC counts.

## Q2 — Do they gain acetylation, relative to shared?

Continuous, log2(HFD/chow) difference vs shared peaks (shared mean Δ = −0.111):

| model | HFD-specific | CHD-specific |
|---|---|---|
| raw | **+0.741** [+0.725, +0.757] | −0.841 [−0.875, −0.807] |
| width-adjusted | **+0.759** [+0.743, +0.775] | −0.852 [−0.886, −0.818] |

Binary (gained ≥ 2-fold), framework-matched:

| foreground | % fg | % bg | posterior OR | 95% CrI | width-adj OR | perm. null | emp. p |
|---|---|---|---|---|---|---|---|
| HFD-specific | 29.9% | 3.8% | **10.66** | 9.96–11.40 | **11.61** | 1.01 | < 0.002 |
| CHD-specific | 0.2% | 3.8% | **0.04** | 0.01–0.12 | 0.04 | 0.99 | 1.000 |

Width adjustment slightly *increases* the effect, so this is not a peak-width artefact.
The permutation null shuffles class labels within width deciles and recovers OR ≈ 1.0,
confirming the test is not picking up composition.

**Replicate consistency.** All six HFD-vs-chow replicate pairs give a positive
HFD-specific median Δ (+0.16 to +1.16) and a negative CHD-specific Δ (−0.12 to −1.53).
The absolute values swing with sequencing depth, and the shared-peak baseline swings with
them (−0.77 to +0.72), but the *difference from shared* is positive in all six pairs
(+0.44 to +0.93). The result is not carried by either HFD replicate.

**PPARγ (n = 1 per diet, exploratory).** Median Δ: shared −0.11, CHD-specific −0.38,
HFD-specific +0.17. The direction matches the paper's reported global reduction in PPARγ
binding on HFD, but with one library per diet nothing here is testable.

## AP-1 marks which regions open, not which ones activate

`scripts/04-ap1-vs-activation.R`. AP-1 calls are the same 35 JASPAR 2024 bZIP motifs used
in section 7 of the integration document (FIMO, 500 bp summit windows), joined to the
signal table **by overlap**; 61,619/61,619 peaks matched.

**Q1 — AP-1 *is* enriched in HFD-opened chromatin.** 42.5% of HFD-specific peaks carry an
AP-1 motif against 35.6% of shared: posterior **OR 1.34 [1.27, 1.41]**, width-adjusted
**1.33 [1.27, 1.40]**, p = 2.9e-28. The control matters: **CHD-specific peaks are flat**
(35.2%, OR 0.98 [0.87, 1.10], p = 0.74), so this is specific to chromatin that *opens* on
HFD, not to diet-responsive chromatin in general. This also agrees with the independent
AME scan (`ame_results/HFD_vs_shared`), where AP-1 family motifs sit at ranks 124–218 with
adj p 2.4e-111 to 4.5e-55 and TP−FP gaps of 10–13 points — buried under ~120 homeobox and
other AT-rich motifs with larger raw gaps, but present and strongly significant.

**Q2 — but AP-1 does not predict H3K27ac gain.** Within HFD-specific peaks, 29.7% of
AP-1-positive peaks gain the mark against 30.0% of AP-1-negative ones: **OR 0.99
[0.89, 1.10]**, width-adjusted 1.01, p = 0.89; the continuous difference is +0.007 log2
(p = 0.69). Within shared peaks there is a sliver of signal (4.1% vs 3.7%, OR 1.11,
p = 0.027; +0.026 log2, p = 1.6e-6) which is significant only because n = 53,397.

**Q3 — and that null is not class-specific.** In a logistic model of P(gained) on
class × AP-1 with width: class OR **12.04 [11.00, 13.17]**, AP-1 OR 1.11 [1.01, 1.21],
interaction **0.90 [0.78, 1.03], p = 0.13**. Being HFD-specific is worth twelve-fold;
carrying an AP-1 motif is worth nothing on top of it.

**Q4 — no dose-response.** Across HFD-specific peaks binned by AP-1 motif count, the
median log2 gain is flat and so is the gained fraction:

| AP-1 motifs | n | median Δ | % gained | chow → HFD |
|---|---|---|---|---|
| 0 | 3,967 | +0.576 | 30.0% | 0.86 → 1.36 |
| 1 | 765 | +0.580 | 29.2% | 0.87 → 1.35 |
| 2 | 319 | +0.497 | 27.9% | 0.87 → 1.30 |
| 3–4 | 254 | +0.667 | 33.5% | 0.85 → 1.44 |
| 5+ | 1,595 | +0.586 | 29.8% | 0.88 → 1.43 |

Spearman(count, Δ) = +0.003, p = 0.81. The 1,595 peaks carrying five or more AP-1 motifs
behave exactly like the 3,967 carrying none.

**Reading.** AP-1 content is a property of *which* regions open on HFD; once a region is in
the HFD-specific class, its chance of acquiring H3K27ac is the same whether it carries five
AP-1 motifs or none. That is what a pioneer-type opener looks like — AP-1 sets
accessibility, and something else decides whether the opened element is activated. It is
also the third independent readout agreeing that the AP-1 + GR composite subset is not
privileged (no extra acetylation here, no extra paired-gene upregulation in §3 of the
integration document).

Caveat: at FIMO p < 1e-4 in 500 bp windows the motif is common (35.6% of shared peaks), so
presence/absence has limited discriminative power; the enrichment is real but modest, and
the shared-peak table stores presence only, so Q4 is HFD-specific peaks alone.

## What *does* mark the activated subset: nuclear-receptor DR1 elements

`k27ac-motif-anatomy.qmd` (rendered HTML alongside) visualises every comparison in this
write-up and then screens all 775 scanned motifs for presence in activated
(Δ ≥ 1, n = 2,061) versus non-activated (n = 4,839) HFD-specific peaks.

**16 motifs reach BH < 0.05, and they fall into two coherent groups.** Enriched in the
activated subset: PPARA::RXRA (OR 1.36), NR2F1 (1.33), Rxra (1.31), HNF4A (1.30), Nr2f6
(1.28), Pparg::Rxra (1.26), THRB (1.26), RXRG (1.26), RXRB (1.25), NKX2-4 (1.37) — i.e.
**nuclear-receptor direct-repeat (DR1) elements**. Depleted: three independent **CTCF**
matrices (0.70, 0.76, 0.78), NFIC (0.77), MAF (0.71), NKX6-3 (0.64). AP-1 and GR are
nowhere near significance in this contrast.

The DR1 rows are **one family result, not ten independent ones** — PPARA::RXRA, Pparg::Rxra,
Rxra, RXRB and RXRG recognise near-identical sequence — and the effect sizes are modest.
What makes it more than a motif-redundancy artefact is that **measured PPARγ occupancy from
the same series agrees**: at HFD-specific peaks, PPARγ signal is 1.11 at activated vs 0.90
at non-activated peaks on HFD (Wilcoxon p = 2.4e-57), against 0.90 vs 0.85 in chow
(p = 4.8e-5). Motif content and an orthogonal ChIP measurement point the same way.

Two things this does and does not support:

- It **separates activated from non-activated peaks inside a single ATAC class**. All 6,900
  of these regions opened on HFD; DR1 content distinguishes the third that get acetylated,
  while AP-1 content distinguishes the class from shared chromatin and says nothing about
  activation. Two motif families, two different jobs, same peak set.
- It sits in **tension with the source paper**, which reports globally *reduced* PPARγ
  binding in HFD adipocytes. Global loss with local retention at the newly activated subset
  is a sharper and testable claim: replicated differential PPARγ ChIP should show gain at
  these peaks against a falling genome-wide background.
- It does **not** name PPARγ as the activator. DR1 is read by PPAR, RXR, COUP-TF, HNF4 and
  THR alike and this analysis cannot separate them. Nor does it revive a GC-centred
  reading — the GR motif is flat in both contrasts.

Caveat specific to the cross-contrast scatter in the qmd: the opening axis is taken from
the pre-existing AME run, which reports only motifs passing its own threshold, so that axis
is significance-selected and almost entirely positive. Read it vertically.

## The chain breaks at the gene: the mark predicts output, the motif does not

`scripts/05-dr1-genes-and-ctcf.R`.

**DR1 does not predict gene upregulation.** Among HFD-specific peaks, 8.9% of DR1-positive
peaks sit near an HFD-upregulated TRAP-seq gene against 9.5% of DR1-negative ones:
posterior OR **0.92 [0.73, 1.17]**, width-adjusted 0.92, p = 0.50. Restricting to the nine
DR1 motifs that reached significance in the activation screen gives 0.98. AP-1 1.05, GR
0.85 — so DR1 joins every other motif class in failing this test, exactly as the repaired
§3 of the integration document found.

**But the H3K27ac mark itself does predict it**, which no motif class has:

| | n | % near an HFD-up gene |
|---|---|---|
| DR1− / K27ac gained | 264 | 13.6% |
| DR1+ / K27ac gained | 1,797 | 11.8% |
| DR1− / no gain | 700 | 8.0% |
| DR1+ / no gain | 4,139 | 7.6% |

Logistic with width: gained **OR 1.76 [1.13, 2.75], p = 0.013**; DR1 0.95, p = 0.71;
interaction 0.90, p = 0.66. Continuously, nearest-gene RNA log2FC is **+0.252 (p = 4.0e-7)**
for gained peaks and +0.064 (p = 0.32) for DR1. So the ordering is motif → mark → gene with
the motif step informative about the mark and uninformative about the gene: measured
acetylation carries information that its sequence predictor does not.

One reason the broad DR1 family tests weakly: it is present in **86%** of HFD-specific peaks
(5,936/6,900), so it cannot discriminate much. The nine-motif set is the sharper instrument
and still gives nothing.

**AP-1 × DR1, the sequential model.** If AP-1 opens and DR1 then activates, AP-1 should
help only where DR1 is present. Directionally it does — AP-1+/DR1− is the *least* activated
cell (25.1% gained) and AP-1+/DR1+ the most (30.4%) — but the interaction is
**OR 1.25 [0.91, 1.72], p = 0.17** with only 390 peaks in the AP-1+/DR1− cell. Suggestive,
underpowered, not evidence.

## CTCF: the prediction does NOT hold once the background is anchored

CTCF motifs are depleted in the activated subset (script 04 volcano). That is a contrast
between two sets of peaks in the same animals and cannot by itself mean CTCF binding or TAD
structure changes. The structural reading does make a separate testable prediction, though
— that HFD should preferentially close CTCF-motif chromatin — and that prediction holds:

- **CHD-specific peaks (those that close on HFD) are CTCF-motif-rich**: 58.1% vs 41.9% of
  HFD-specific peaks, posterior **OR 1.92 [1.71, 2.17]**, width-adjusted **2.00**,
  p = 3.2e-28.
- Within HFD-specific peaks, CTCF-positive ones **open less** (median ATAC log2FC 1.55 vs
  1.64, p = 4.0e-10) and **acetylate less** (median Δ 0.527 vs 0.618, p = 3.2e-6; 27.5% vs
  31.6% gained).

**That contrast was unanchored, and anchoring it flips the reading.**
`scripts/06-ctcf-shared-scan.R` scans all three classes with one FIMO command on identical
500 bp windows (JASPAR 2024, p < 1e-4), including the 53,397 shared peaks that had no CTCF
calls. The HFD-specific result reproduces the pipeline's own scan at **100% concordance**
(37.4% positive both ways), so the method is identical and only the background is new:

| class | n | % CTCF+ | posterior OR vs shared | width-adjusted | p |
|---|---|---|---|---|---|
| shared | 53,397 | **55.4** | — | — | — |
| CHD-specific (closes on HFD) | 1,322 | 51.9 | **0.87** [0.78, 0.97] | 0.89 | 0.032 |
| HFD-specific (opens on HFD) | 6,900 | 37.4 | **0.48** [0.46, 0.51] | 0.46 | 4.3e-186 |

CTCF motifs are **depleted in both diet-responsive classes**, overwhelmingly so in the
opening one. The 58.1% vs 41.9% contrast in the previous section was driven almost entirely
by HFD-specific peaks being CTCF-poor, not by CHD-specific peaks being CTCF-rich — and
CHD-specific peaks are, if anything, slightly *below* the constitutive background too.

So the "HFD closes CTCF-anchored chromatin" prediction fails.

### Saying this precisely, because it is easy to garble

**A motif is DNA sequence and does not change with diet.** Every peak carries the same CTCF
matrices in chow and in HFD animals; nothing here "goes up" in one class and "down" in
another. What varies is the **sequence composition of each peak class**, and the classes are
defined by accessibility, not by CTCF. Nor is any of this a measurement of CTCF protein:
most of the 29,586 CTCF-motif shared peaks are presumably unoccupied.

With that said, there are **two separate statements**, both supported, and running them
together is what caused the confusion:

**(1) Between classes — CTCF-motif chromatin is diet-stable.** 90.1% of all CTCF-motif
peaks sit in the shared class. The rate comparison carries the argument rather than that
90% (shared is 86.7% of all peaks regardless): chromatin that changes with diet, in
*either* direction, is CTCF-poor, and chromatin that stays put is CTCF-rich. "Diet-stable",
not "constitutive" in any absolute sense.

**(2) Within a class — CTCF-motif peaks are accessible but poorly acetylated.** This holds
wherever there is power to see it:

| class | CTCF motif | n | chow | HFD | median Δ | % gained |
|---|---|---|---|---|---|---|
| shared | − | 23,807 | 2.33 | 2.26 | −0.12 | 4.3 |
| shared | **+** | 29,590 | **1.90** | 1.84 | −0.14 | 3.5 |
| HFD-specific | − | 4,322 | 0.87 | 1.43 | **+0.62** | 31.8 |
| HFD-specific | **+** | 2,578 | 0.85 | 1.26 | **+0.52** | 26.6 |
| CHD-specific | − | 636 | 3.26 | 1.43 | −0.92 | 0.2 |
| CHD-specific | + | 686 | 3.18 | 1.51 | −0.88 | 0.1 |

Shared CTCF-positive peaks are lower-acetylated at baseline (1.90 vs 2.33, p ≈ 0) and
HFD-specific CTCF-positive peaks gain less (p = 1.1e-7); CHD-specific shows no difference
(p = 0.21), but that class is collapsing wholesale so there is little left to separate.
They also open less (ATAC log2FC 1.55 vs 1.64). All of which is the expected signature of
structural or insulator elements rather than enhancers — a real connection to acetylation,
consistently negative.

Neither statement is evidence about TADs. A TAD claim in either direction needs CTCF ChIP
or Hi-C in chow versus HFD adipocytes; the project's Hi-C (GSE95533) is 3T3-L1
differentiation, not diet, so it cannot serve.

**Correction to script 05:** its `^CTCF` regex pooled CTCFL (MA1102.3, BORIS — a testis
paralogue with a similar motif) in with the three true CTCF matrices, inflating both class
percentages (41.9% and 58.1% rather than 37.4% and 51.9%). Script 06 keeps them apart; its
numbers supersede.

## Secondary results

**The AP-1 + GR composite peaks gain no more than the rest of the class.** Of the 1,078
composite HFD-specific peaks, 1,080 ATAC peaks matched; median Δ +0.601 vs +0.576 for
other HFD-specific peaks, width-adjusted difference +0.039 [−0.009, +0.087], p = 0.11,
Wilcoxon p = 0.42. The composite subset is activated exactly as much as the HFD-specific
class as a whole — no more, no less. So H3K27ac does not single out the composite peaks;
whatever is special about them is not extra enhancer activation.

**Sgk1's composite peak does validate.** The single HFD-specific peak in the Sgk1 locus
gains +0.99 log2 H3K27ac (1.09 → 2.22 fold-over-genome), the largest gain among the named
loci. The project's flagship local AP-1+GR candidate behaves as an HFD-activated enhancer
in an independent dataset.

**The Fkbp5 locus deactivates on HFD.** Within chr17:28.39–28.54 Mb, 12 shared peaks lose
acetylation (median Δ −0.30) and 4 CHD-specific peaks lose it hard (−0.88), from a high
chow baseline (5–7 fold over genome). Independent support for Fkbp5 locus closure.

**Angptl4 and Lep behave as the brake-release model predicts.** Both are heavily
acetylated in chow (16.0 and 14.1 fold) and decline slightly on HFD (−0.46, −0.36) — these
are pre-existing, constitutively active regions, not HFD-gained ones, consistent with
their induction running through standing GREs rather than new chromatin.

## ⚠️ Correction to the project's Fkbp5 coordinates

**Fkbp5 is chr17:28,399,094–28,517,524 in mm10** (Entrez 14229, verified against
`TxDb.Mmusculus.UCSC.mm10.knownGene`). The window used elsewhere in this project,
chr4:99.9–100.07 Mb, is a different locus, and the peak IDs reported as Fkbp5 peaks
(`peak_40665` at chr4:99,929,264–99,931,912 and `peak_40670` at chr4:99,968,583–99,970,148)
are not in the Fkbp5 gene.

The biological conclusion survives and gets **stronger**, not weaker. At the true locus
the GSE236575 ATAC data contain 16 peaks, 15 of them with negative log2FC and 7
significant at padj < 0.05 (LFC −0.67 to −1.16, `peak_24971`–`peak_24986`) — against 2
significant peaks at −0.70/−0.67 in the chr4 window. The locus closes on HFD more
convincingly than previously reported.

What needs redoing on the correct coordinates: the AP-1 motif content of the Fkbp5 locus
peaks, and therefore the claim that "closure at Fkbp5 is NOT predominantly AP-1-driven",
which was derived from the chr4 peaks.

## Caveats

- Bigwig-only: relative coverage scaled to each sample's genome-wide mean, no input or
  IgG track, so these are enrichment ratios and not peak calls. Absolute "% acetylated"
  figures depend on the fold-over-genome cut; the class *contrasts* do not.
- Different cohorts and HFD durations (GSE153120 is 10 weeks; GSE236575's duration is not
  matched), different labs, male mice in both.
- HFD H3K27ac has n = 2 and the libraries differ in depth; see the replicate table.
- The test asks whether two independent measures of the same diet transition agree. It
  validates the ATAC classes as activity classes; it says nothing on its own about what
  opens them, and nothing about glucocorticoids — GSE153120 has no GC arm.

## Files

**Document**

- `k27ac-motif-anatomy.qmd` (+ rendered `.html`, figures in `figures/k27ac/`) — every
  comparison in this write-up as figures: peak/mark inventory, forest plot of the headline
  ORs split by contrast, the 775-motif activation volcano, opening-vs-activation scatter,
  and the PPARγ corroboration.

**Scripts** (run from this directory)

- `00-download.sh` — the 7 GSE153120 bigwigs from GEO
- `01-quantify-k27ac.R` — bigwig → per-ATAC-peak signal (`results/k27ac_peak_signal.rds|.tsv.gz`)
- `02-class-tests.R` — Q1/Q2, occupancy, posterior + width-adjusted ORs, permutation null
- `03-composite-and-robustness.R` — replicate pairs, composite subset, named loci
- `04-ap1-vs-activation.R` — AP-1 in opening vs activation, interaction, dose-response
- `05-dr1-genes-and-ctcf.R` — DR1 vs nearest-gene upregulation; first (unanchored) CTCF pass
- `06-ctcf-shared-scan.R` — FIMO for CTCF over all three classes incl. shared; supersedes
  05's CTCF result and separates CTCFL from CTCF

**Results**

- Class tests: `k27ac_occupancy_by_class.csv`, `k27ac_delta_continuous.csv`,
  `k27ac_gained_width_adjusted.csv`, `k27ac_replicate_pairs.csv`,
  `k27ac_hfd_specific_peaks.csv`, `k27ac_named_loci.csv`, `pparg_by_class.csv`
- Motifs: `ap1_presence_by_class.csv`, `ap1_vs_k27ac_gain.csv`, `ap1_dose_response.csv`,
  `motif_screen_opening_vs_activation.csv` (all 775 motifs, both contrasts),
  `k27ac_with_ap1.csv.gz`
- Genes and CTCF: `dr1_vs_gene_upregulation.csv`, `dr1_by_gain_gene_upregulation.csv`, `ap1_by_dr1_activation.csv`,
  `ctcf_vs_shared.csv` (use this one), `ctcf_by_class.csv` (superseded),
  `ctcf_counts_all_classes.csv.gz`, `ctcf_where.csv`, `ctcf_acetylation.csv`
- `data/bigwig/` — 7 GSE153120 bigwigs (gitignored via `*.bw`; re-download with
  `scripts/00-download.sh`)
