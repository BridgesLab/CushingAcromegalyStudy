# The Fkbp5 locus, re-done on the correct coordinates

Run 2026-12-14 by `scripts/fkbp5-locus-rescan.R`; outputs in `results/fkbp5_locus/`.
**This supersedes section 6 of `rnaseq-integration.qmd` and section 6 of `SUMMARY.md`,
both of which analysed the wrong locus at an uncontrolled motif threshold.**

## What went wrong

Section 6 scans **chr4:99,936,000–100,078,000** and calls it Fkbp5. In mm10 that window
contains **Pgm1, Itgb3bp and Ror1**; `peak_40665` sits at the Pgm1 promoter and
`peak_40670` in the Pgm1 gene body. **Fkbp5 is chr17:28,399,094–28,517,524**, minus
strand, TSS ≈ chr17:28,517,524 (Entrez 14229, `TxDb.Mmusculus.UCSC.mm10.knownGene`).

The motif threshold was the second problem. `min.score = "85%"` over 45 name-matched PWMs
corresponds to **p = 4.9e-5 to 1.3e-3, median 4.1e-4** — roughly four times more permissive
than the FIMO p < 1e-4 convention used in this project's composite scans. Scanning 142 kb
with 45 such PWMs returns about 5,200 hits **by chance alone** (142 kb × 2 strands ×
4.1e-4 × 45); the reported 6,635 is ~1.3× that. The "dense Jun-family occupancy" result
was a threshold artefact with no background control, and would have come out the same way
on any 142 kb of mouse genome.

(For reference, p < 1e-4 corresponds to 83.2–95.4% of the score range, median 90.0%, so
"85%" is not a conservative choice.)

One more trap, recorded so it is not re-introduced: **TFBSTools in this version silently
returns zero hits for a numeric `min.score`** — only percentage strings are honoured. The
rescan converts each PWM's p = 1e-4 score cut into its equivalent percentage.

## The locus on chr17

16 ATAC peaks in Fkbp5 ± 20 kb: **15 of 16 close on HFD, 7 significant at padj < 0.05**
(LFC −0.67 to −1.16). By class, 12 are *shared* and 4 are *CHD-specific* — and the four
CHD-specific peaks are among the hardest closers. GSE153120 H3K27ac (see
`external-datasets/HFD-H3K27ac/`) is shown as fold over genome mean.

| peak | kb from TSS | class | ATAC LFC | padj | AP-1 (p<1e-4) | AP-1/kb | GR | K27ac chow → HFD | Δ |
|---|---|---|---|---|---|---|---|---|---|
| peak_24971 | −110.3 | shared | +0.12 | 0.79 | 2 | 1.5 | 6 | 2.81 → 3.73 | +0.40 |
| peak_24972 | −105.7 | shared | −1.00 | 0.071 | 0 | 0 | 0 | 4.55 → 2.17 | −1.05 |
| peak_24973 | −102.1 | **CHD-specific** | **−1.15** | 0.0072 | 38 | 76.8 | 0 | 5.94 → 4.07 | −0.54 |
| peak_24974 | −97.1 | shared | **−0.76** | 0.0025 | 33 | 23.0 | 6 | 25.25 → 21.07 | −0.26 |
| peak_24975 | −93.1 | shared | **−0.74** | 0.021 | 0 | 0 | 6 | 9.32 → 7.74 | −0.26 |
| peak_24976 | −88.5 | **CHD-specific** | **−1.16** | 0.00039 | 1 | 1.1 | 0 | 7.52 → 2.31 | **−1.68** |
| peak_24977 | −85.2 | **CHD-specific** | **−1.00** | 0.035 | 2 | 3.1 | 0 | 3.66 → 1.55 | −1.21 |
| peak_24978 | −78.4 | shared | **−0.67** | 0.031 | 9 | 5.8 | 1 | 8.27 → 5.56 | −0.57 |
| peak_24979 | −70.7 | **CHD-specific** | **−1.02** | 0.0080 | 5 | 5.8 | 0 | 5.02 → 3.50 | −0.51 |
| peak_24980 | −69.4 | shared | −0.21 | 0.78 | 41 | 85.6 | 0 | 3.81 → 2.28 | −0.73 |
| peak_24981 | −32.4 | shared | −0.32 | 0.52 | 0 | 0 | 6 | 8.24 → 7.18 | −0.20 |
| peak_24982 | −31.1 | shared | −0.80 | 0.12 | 2 | 4.1 | 0 | 1.82 → 1.43 | −0.34 |
| peak_24983 | −4.3 | shared | −0.92 | 0.064 | 34 | 18.3 | 16 | 16.60 → 17.18 | +0.05 |
| peak_24984 | +1.0 | shared | −0.69 | 0.17 | 6 | 3.5 | 12 | 14.22 → 11.04 | −0.36 |
| peak_24985 | +4.9 | shared | −0.84 | 0.078 | 0 | 0 | 0 | 5.23 → 2.42 | −1.10 |
| peak_24986 | +10.5 | shared | −0.24 | 0.61 | 0 | 0 | 5 | 3.99 → 3.77 | −0.08 |

## Verdict on AP-1 — negative, and now on defensible ground

- **The locus is not significantly AP-1-enriched.** 11 of 16 peaks carry ≥ 1 canonical AP-1
  motif at p < 1e-4, against 252 of 500 randomly sampled shared peaks scanned identically:
  **Fisher OR 2.16 [0.68, 8.06], p = 0.20**. AP-1 density is higher at the locus (median
  3.28 vs 0.47 hits/kb) but not significantly so (Wilcoxon p = 0.12), and that comparison
  is not width-matched.
- **AP-1 content does not track closure within the locus.** Median ATAC LFC is −0.80 for
  AP-1-positive peaks and −0.74 for AP-1-negative (Wilcoxon p = 0.51); AP-1 density vs LFC
  gives Spearman rho = −0.11, p = 0.68. The two hardest closers, `peak_24976` (−1.16) and
  `peak_24977` (−1.00), carry 1 and 2 motifs respectively, while the two most AP-1-dense
  peaks, `peak_24980` (41 hits) and `peak_24973` (38), close by −0.21 and −1.15.
- 6 of the 7 significantly closing peaks carry an AP-1 motif, but so do half of all shared
  peaks, so that figure carries no information on its own.

**So the project's standing conclusion — closure at Fkbp5 is not predominantly AP-1-driven
— survives, and for the first time rests on the right locus and a controlled threshold.**
What does *not* survive is the opposite claim in `SUMMARY.md` section 6c, the unified
cascade "HFD → Junb↑ → AP-1 binding at Fkbp5 → Fkbp5↓". There is no motif evidence for
Junb acting directly at Fkbp5. The TRAP-seq result that Fkbp5 falls on HFD (LFC −1.29,
padj = 0.010) is symbol-keyed and unaffected by any of this.

## What the chromatin does say

Fkbp5 silencing on HFD looks **enhancer-level, not promoter-level**. The promoter-proximal
peak `peak_24983` (−4.3 kb, 16.6 fold acetylated in chow, 16 GR-class motifs) holds its
acetylation (+0.05) while distal elements in the −85 to −105 kb cluster both close and
deacetylate (−1.68, −1.21, −1.05). The four CHD-specific peaks — open and acetylated in
chow, shut and deacetylated on HFD — are the clearest candidate Fkbp5 enhancers, and they
are the natural targets for the CUT&RUN or enhancer-deletion experiments the proposal
needs, in place of the chr4 coordinates previously nominated.

Incidentally, the mis-annotated locus holds its own result: **Pgm1** (chr4:99,929,414–
99,987,294) closes on HFD at its promoter (`peak_40665`, LFC −0.70, padj 1.9e-5) and in
its gene body (`peak_40670`, −0.67, padj 0.019), with low acetylation throughout
(1.6 fold, Δ −0.61). That is a glycolysis/glycogen gene, and it is a real observation —
it just has nothing to do with FKBP51.
