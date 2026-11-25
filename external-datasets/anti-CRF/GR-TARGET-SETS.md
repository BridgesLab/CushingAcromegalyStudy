# Does the anti-CRF reversal survive a non-circular GR target set?

**Short answer: no. The headline reversal does not survive, and the specificity test
fails. Do not build Aim 1 on the 5-gene result.**

Follow-up to `SUMMARY.md`. Scripts in `scripts/`, outputs in `results/`.

---

## Why this was needed

The reversal reported in `SUMMARY.md` (diet x anti-CRF interaction −0.692, p = 0.042)
used a 5-gene score — `Cdkn1a, Lep, Angptl4, Sgk1, Dusp1` — chosen **because those
genes were up on HFD in our own TRAP-seq**. That is selection on the diet axis, so:

- the HFD main effect (+0.570, p = 0.017) is partly circular by construction;
- the "negative control" (TRAP-flat GR targets, interaction p = 0.995) was close to
  guaranteed, since genes with no HFD response have no HFD signal available to reverse.

The treatment axis was never used in selection, so the interaction was *not* formally
circular — but it was measured on a set whose diet behaviour was pre-selected. This
analysis rebuilds the target set from **measured GR occupancy**, which knows nothing
about diet or anti-CRF, and re-tests.

## Gene sets (built with no diet or treatment information)

Measured GR occupancy: GSE64458 eWAT GR ChIP, strain-reproducible = B6 peaks
overlapping 129 peaks (the two IPs are different strains, not replicates), 62,296
peaks, median fold-enrichment 8.5.

**GRE calling.** `matchPWM` with a relative-score threshold was discarded: at 85% it
called a GRE in only 0.4% of peaks, and even at 75% only 0.9% — implausible for GR ChIP
peaks, because relative-score thresholds are very conservative on a long dimeric motif.
Calibration against width- and chromosome-matched shifted background regions gave 8.5x
to 11x enrichment, so the signal was real but the threshold was wrong
(`scripts/00-motif-threshold-calibration.R`).

Redone with **FIMO, JASPAR MA0113.4 (NR3C1), p < 1e-4**, matching the convention used in
the ATAC motif work: **7,056 / 62,296 peaks (11.3%) carry a GRE** — a sensible minority,
consistent with most GR peaks being tethered or indirect.

Peaks assigned to genes by ChIPseeker (TSS region ±5 kb, mm10), restricted to
adipocyte-expressed genes (TRAP baseMean ≥ 10, 16,804 genes):

| set | definition | n genes |
|---|---|---|
| **Tier A** | promoter GRE: GRE-positive reproducible peak within 2 kb of TSS | 1,181 |
| **Tier B** | strong occupancy, no GRE: fold-enrichment ≥ q90 within 2 kb, GRE-negative | 1,796 |
| **Tier L** | literature canonical adipose GR targets | 24 |

**Matched specificity contrast.** Among TRAP HFD-responsive genes (padj < 0.05,
baseMean ≥ 10; 2,396 genes, 1,603 GR-bound / 793 not), GR-unbound genes were
nearest-neighbour matched on |log2FC| to GR-bound partners, so the two sets differ
essentially only in GR binding. Median |LFC| 2.83 (unbound) vs 2.55 (matched bound) —
reasonably but not perfectly balanced.

## Results

All models `lm(score ~ sex + pancreas_fraction + diet * treat)` on GSE317086, as in
`SUMMARY.md`. The original 5-gene set is included as an internal control and reproduces
exactly, confirming nothing else in the pipeline changed.

| set | n | HFD beta | HFD p | interaction | interaction p |
|---|---|---|---|---|---|
| Tier A: promoter GRE | 1142 | +0.049 | 0.271 | **−0.111** | **0.090** |
| Tier B: strong occupancy, no GRE | 1736 | +0.082 | 0.098 | **−0.138** | **0.054** |
| Tier L: literature canon | 24 | −0.156 | 0.285 | −0.268 | 0.202 |
| HFD-resp GR-bound (\|LFC\|-matched) | 453 | +0.029 | 0.667 | **+0.107** | 0.275 |
| HFD-resp GR-UNBOUND (matched ref) | 342 | −0.004 | 0.958 | **+0.159** | 0.159 |
| HFD-resp GR-bound (all) | 1507 | −0.002 | 0.974 | +0.080 | 0.340 |
| *ORIGINAL 5-gene set (circular)* | 5 | *+0.570* | *0.017* | *−0.692* | *0.042* |

### What this says

1. **The reversal does not replicate at significance on an independently defined set.**
   Tier A and Tier B point the right way (negative interaction = reversal) at p = 0.090
   and p = 0.054, but the effect is **5–6x smaller** than the 5-gene estimate
   (−0.11 / −0.14 vs −0.69). The 5-gene magnitude was selection-inflated.
2. **The specificity test fails outright.** Among equally HFD-responsive genes, GR-bound
   genes are *not* preferentially reversed: matched GR-bound +0.107 (p = 0.275) vs
   GR-unbound +0.159 (p = 0.159). Both are **positive** — the opposite direction — and
   the GR-unbound estimate is nominally the larger of the two. There is no evidence here
   that anti-CRF reversal tracks GR binding.
3. **Tier B beats Tier A**, which is backwards for a GRE-mediated mechanism: if direct
   GRE binding carried the effect, the GRE-positive set should lead, not the
   GRE-negative one.
4. **Tier L (literature canon) is null** in both directions.

### Why these nulls are weak evidence against, not strong

- **GR occupancy barely discriminates.** 11,797 of 16,804 adipocyte-expressed genes
  have a reproducible GR peak. "GR-bound" is close to "expressed", so a score over
  1,100–1,800 such genes averages mostly GC-unresponsive genes and is a weak instrument.
  This is the agonist-independent problem already flagged in the GR-ChIPseq work: basal
  occupancy dominates and sits on constitutive chromatin.
- **The readout is heavily diluted.** The GSE317086 libraries are ~20% exocrine pancreas
  with `Adipoq` at ~285 CPM median (see `SUMMARY.md`), so adipocyte signal is a minority
  of the measurement on top of everything else.
- So the right reading is **"not established"**, not "refuted".

## What would actually settle it

Occupancy is the wrong selector. The mechanism predicts reversal of **agonist-responsive**
genes, and ~90% of basal GR peaks are not GREs. The decisive gene set is a
**dex- or corticosterone-responsive adipocyte set** — defined by transcriptional response
to agonist, not by binding — which is the dataset already pinned as the next priority in
the GR-ChIPseq work (paired ±agonist). Tested against that set, these same GSE317086
contrasts become a real test rather than a diluted one.

## For the grant

Do **not** cite the 5-gene interaction as support for Aim 1. It is selection-driven and
does not generalise. What survives from this reanalysis is:

- the `Fkbp5` **direction** in their adipose (down on HFD, never up, both sexes),
  which contradicts their GC-resistance framing — this is unaffected by the gene-set
  problem, since it is a single pre-specified gene;
- the **pancreas contamination** critique of their adipose arm;
- the fact that they have **no chromatin data at all**, leaving the GR-occupancy
  depletion result unscooped.

The anti-CRF reversal itself should be described as directionally consistent and
underpowered, with the agonist-responsive test named as the experiment that would
decide it.

## Reproducing

```bash
export SC=scratch && mkdir -p $SC
Rscript scripts/01-gr-peaks-to-fasta.R                 # writes $SC/fimo/repro.fa + motif
fimo --thresh 1e-4 --oc $SC/fimo/out $SC/fimo/nr3c1.meme $SC/fimo/repro.fa
awk 'NR>1 && $3!="" && $1!~"^#" {print $3}' $SC/fimo/out/fimo.tsv | sort -u > $SC/fimo/gre_seqs.txt
Rscript scripts/02-build-gene-sets.R
Rscript scripts/03-reversal-tests.R
```

FIMO output is cached in `results/fimo/` so the scan need not be rerun;
`scripts/00-motif-threshold-calibration.R` documents why FIMO replaced `matchPWM`.
