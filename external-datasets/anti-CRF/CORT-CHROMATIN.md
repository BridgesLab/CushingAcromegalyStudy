# Chronic GC histone marks vs the HFD ATAC classes (GSE153934 x GSE236575)

**Headline: CORT-gained H3K27ac lands specifically on HFD-specific open chromatin
(OR 2.87) and is depleted from chow-accessible and constitutive chromatin. Chronic GC
and HFD converge on the same enhancer repertoire — the opposite of what I predicted.**

Scripts: `scripts/05-lift-histone-peaks.R`, `scripts/06-histone-atac-enrichment.R`.
Data: `data/GSE153934/chrom/`. Results: `results/cort_histone_vs_atac_enrichment.csv`.

---

## Two corrections up front

**1. The "opposite states" framing in `CORT-AGONIST-TEST.md` was wrong, and the user
corrected it.** Our own dexamethasone/Cushing's work shows **sensitisation — augmented
expression — in adipocytes after HFD**. That does not conflict with GSE153934, because
the two measure different things:

| | what is measured | result |
|---|---|---|
| GSE153934 | **steady state** under continuous CORT, unchallenged | canonical targets down, `Nr3c1` down |
| our dex work | **acute agonist challenge** on an HFD background | response **augmented** |

A brake-release model (`Fkbp5` down) predicts exactly that pair: a **larger response to
challenge**, alongside homeostatic downregulation when ligand is continuously present.
Chronic steady-state suppression and acute hyper-responsiveness are not contradictory —
they are the standard signature of a sensitised receptor system under sustained ligand.
So the earlier "HFD and chronic GC excess are opposite states, not a continuum" claim
overreached: a basal steady-state comparison cannot speak to challenge augmentation.
`CORT-AGONIST-TEST.md` has been amended.

**2. I predicted chronic GC and HFD would remodel *different* regions. They don't.**
See below — they converge strongly.

## Data handling

GSE153934 ChIP is **mm9** (confirmed from the series matrix: `Genome_build: mm9
(MGSCv37)`), while GSE236575 ATAC is mm10. All histone regions were lifted
mm9 → mm10 with the UCSC chain; the lift is essentially lossless (100.0–100.4%
of features recovered, the slight excess being single features splitting into two
blocks).

**Normalisation caveat that constrains interpretation.** These are DiffBind calls on
spike-in (dm3) normalised ChIP, and the differential calls are almost entirely
one-directional in every mark:

| mark | tested | FDR<0.05 | gained | lost |
|---|---|---|---|---|
| H3K27ac 5W | 39,581 | 6,872 | 6,819 | 53 |
| H3K27ac 15W | 28,322 | 4,377 | 4,377 | 0 |
| H3K4me3 5W | 23,236 | 12,068 | 12,065 | 3 |
| H3K27me3 5W | 7,792 | 1,304 | 1,304 | 0 |

The repressive mark H3K27me3 rising almost without any losses, alongside both active
marks, is not biology — it is a **global scaling shift** between conditions. So the
absolute "gain" calls cannot be read as locus-specific remodelling, and this analysis
makes no such claim.

What *is* interpretable is the **spatial** question, because a global shift affects all
tested regions alike: conditional on being a tested region, is being called "gained"
associated with overlapping a given ATAC class? Background is therefore the mark's own
tested regions, not the genome.

## Results

`%gain|t` = percent of tested regions overlapping the target that were called gained;
`%gain|bg` = the same for tested regions not overlapping it.

| mark | target | %gain\|t | %gain\|bg | OR | 95% CI | p |
|---|---|---|---|---|---|---|
| **H3K27ac 5W** | **HFD-specific** | **36.7%** | 16.8% | **2.87** | 2.49–3.31 | 7.9e-44 |
| H3K27ac 5W | CHD-specific | 5.5% | 17.5% | **0.27** | 0.19–0.38 | 1.1e-20 |
| H3K27ac 5W | shared | 14.4% | 21.4% | **0.62** | 0.59–0.65 | 3.1e-72 |
| H3K27ac 5W | GR reproducible | 17.5% | 16.6% | 1.07 | 1.01–1.13 | 0.023 |
| H3K27ac 15W | HFD-specific | 21.5% | 15.4% | **1.51** | 1.23–1.83 | 5.6e-05 |
| H3K27ac 15W | CHD-specific | 4.2% | 15.7% | **0.24** | 0.14–0.37 | 2.8e-14 |
| H3K27ac 15W | shared | 12.1% | 21.8% | 0.49 | 0.46–0.53 | 1.1e-99 |
| H3K27ac 15W | GR reproducible | 13.9% | 19.4% | 0.67 | 0.63–0.72 | 1.2e-29 |
| H3K4me3 5W | shared | 69.3% | 24.2% | **7.07** | 6.66–7.52 | <1e-300 |
| H3K4me3 5W | GR reproducible | 71.4% | 21.1% | **9.29** | 8.73–9.90 | <1e-300 |
| H3K4me3 5W | HFD-specific | 42.4% | 52.1% | 0.68 | 0.52–0.88 | 0.0027 |
| H3K4me3 5W | CHD-specific | 34.7% | 52.1% | 0.49 | 0.36–0.67 | 1.8e-06 |
| H3K27me3 5W | GR reproducible | 36.0% | 14.3% | 3.38 | 2.89–3.95 | 3e-50 |
| H3K27me3 5W | shared | 33.1% | 13.9% | 3.05 | 2.64–3.52 | 6.5e-50 |
| H3K27me3 5W | CHD-specific | 34.4% | 16.7% | 2.62 | 1.14–5.69 | 0.015 |
| H3K27me3 5W | HFD-specific | 12.1% | 16.8% | 0.68 | 0.28–1.44 | 0.41 |

### What this says

1. **Convergence, not divergence.** CORT-gained H3K27ac is strongly enriched at
   **HFD-specific** ATAC peaks (OR 2.87 at 5W, still 1.51 at 15W) and **depleted** at
   CHD-specific (0.27 / 0.24) and shared (0.62 / 0.49) chromatin. Chronic GC excess
   deposits active enhancer marks on precisely the regions HFD opens. The direction is
   consistent at both timepoints and the gradient across the three ATAC classes is
   monotone, which is hard to explain as an artefact of global scaling.
2. **And it happens where measured GR is depleted.** The prior GR-ChIPseq result was
   that measured GR occupancy is *depleted* at HFD-specific peaks (OR 0.09). Here
   CORT-gained H3K27ac at those same peaks is near-neutral for GR overlap at 5W
   (OR 1.07) and *depleted* at 15W (0.67). So the GC-associated enhancer activation at
   HFD-specific sites is **not** explained by direct GR occupancy — consistent with the
   AP-1 priming route, and with GC acting on those regions indirectly.
3. **H3K4me3 behaves as a sanity check and passes.** It is massively enriched at shared
   and GR-bound regions (OR 7.07 / 9.29) and depleted at both diet-specific classes —
   exactly as a promoter mark should, given GR occupancy sits on constitutive
   chromatin. This is good evidence the liftOver and the overlap machinery are sound.
4. **H3K27me3 tracks the constitutive/GR compartment** (3.05 / 3.38), not the HFD
   compartment (0.68, ns).

So the picture is: chronic GC and HFD act on a **shared HFD-opened enhancer
repertoire** that is not directly GR-occupied, while the directly GR-bound compartment
is constitutive and promoter-like.

### How this bears on the hypotheses

- **"No chromatin rearrangement per se"** — this is the first direct evidence either
  way, and it is equivocal because of the normalisation problem. The spatial result
  shows GC-associated H3K27ac *redistributing toward* HFD-opened regions, which is a
  chromatin-level effect; but with no credible "lost" regions in any mark, this cannot
  establish that chronic GC *opens* anything new. It is consistent with GC marking
  chromatin that HFD has already opened — i.e. reading a landscape rather than
  redrawing it, which is the user's position.
- **FKBP5 as the mediator** — untouched by this analysis.
- The AP-1-primed, GR-depleted HFD compartment from the earlier work now has an
  independent functional annotation: it is where chronic GC gains H3K27ac.

## Caveats

- Spike-in/global scaling, as above. The absolute gain counts are uninterpretable; only
  the relative spatial contrasts are used.
- `%over%` emitted a seqlevels warning (`chrY` vs `chrUn_JH584304`); that is a
  non-overlapping-contig mismatch and does not affect the autosomal overlaps, but the
  sets are not seqlevel-harmonised.
- GSE153934 is **bulk VAT**; GSE236575 ATAC is adipocyte-specific (AdipER-Cre NuTRAP).
  Depot also differs (VAT vs eWAT).
- Overlap is binary presence/absence; no width adjustment was applied, unlike the
  GR-ChIPseq enrichment work. HFD-specific peaks are narrow (median ~500 bp) while
  histone regions are wide (kb-scale), so width-adjusted and shuffled-background
  versions should be run before this is cited.
- DiffBind FDR as published; not re-called.

## Next

1. **Width-adjusted and shuffled-background re-test**, matching the method already used
   in `GR-ChIPseq/` (the posterior-OR beta-binomial approach), before citing OR 2.87.
2. Restrict to the 1,078 AP-1+GR composite HFD peaks and the 151 motif-validated
   GR-bound ones: is CORT-gained H3K27ac concentrated there specifically?
3. The per-condition peak sets (`H3K27ac_Peaks_VEH5/CORT5/VEH15`) allow a
   presence/absence comparison that side-steps the scaling problem — a region called a
   peak in CORT but not VEH is more robust than a Fold value.
