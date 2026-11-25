# anti-CRF / GSE317086

Reanalysis of the adipose arm of Krumm et al., *Anti-CRF antibody–mediated HPA axis
modulation induces selective fat mass loss with lean mass preservation*,
JCI Insight 2026;11(22):e210525 (doi:10.1172/jci.insight.210525).

Tests whether lowering GC drive reverses the adipocyte GR brake-release programme seen
in GSE236578, and settles the `Fkbp5` direction under HFD in adipose.

- `fkbp5-direction.qmd` → `fkbp5-direction.html` — the analysis
- `SUMMARY.md` — results and what they mean for the grant
- `data/GSE317086_fat_counts.csv.gz` — GEO processed counts (41 samples)
- `results/` — DESeq2 contrasts, purity QC

GEO series from this paper: GSE317085 (brain), **GSE317086 (fat)**, GSE317092
(hypothalamus), GSE317093 (liver), GSE317099 (muscle). Proteomics: MassIVE MSV000102636.
Files live at `ftp.ncbi.nlm.nih.gov/geo/series/GSE317nnn/<GSE>/suppl/<GSE>_<tissue>_counts.csv.gz`.

Render: `quarto render fkbp5-direction.qmd`
(quarto on this mac: `/Applications/RStudio.app/Contents/Resources/app/quarto/bin/quarto`)

## Follow-up: non-circular GR target sets

`GR-TARGET-SETS.md` re-tests the reversal using gene sets built from measured GR
occupancy (GSE64458 eWAT, strain-reproducible, FIMO MA0113.4 p<1e-4) rather than from
our own HFD TRAP result. The reversal does not survive, and a |LFC|-matched GR-bound vs
GR-unbound contrast shows no GR specificity. Read that file before citing anything from
section 3 of `SUMMARY.md`.

- `scripts/00-motif-threshold-calibration.R` — why FIMO replaced matchPWM
- `scripts/01-gr-peaks-to-fasta.R`, `02-build-gene-sets.R`, `03-reversal-tests.R`
- `results/fimo/` — cached FIMO scan, so it need not be rerun

## Follow-up 2: the agonist-responsive test

`CORT-AGONIST-TEST.md` tests the reversal against CORT-responsive gene sets from
GSE153934 (Cushing syndrome mouse VAT, chronic corticosterone, 5W + 15W). The reversal
is null (p = 0.19-0.81), so across three independent set definitions only the circular
one was ever significant. The useful finding is the opposite direction: chronic GC
excess desensitises (Nr3c1 down, Sgk1/Per1/Klf15 down, Fkbp5 not up) while HFD
sensitises (Fkbp5 down, Nr3c1 flat, targets up) -- two distinct states, not a continuum.

- `scripts/04-cort-responsive-sets.R`
- `data/GSE153934/` — the authors' DESeq2 results, keyed by gene symbol
- GSE153934 also has H3K27ac / H3K27me3 differential peaks, not yet analysed

## Follow-up 3: chronic GC histone marks vs the HFD ATAC classes

`CORT-CHROMATIN.md`. **The OR 2.87 "convergence" result is RETRACTED.** On
width-adjusted re-test with the GR-ChIPseq framework (ATAC-peak as unit, shared as
background) CORT-gained H3K27ac is *depleted* at HFD-specific peaks (posterior OR 0.60,
width-adjusted 0.66; 0.35 at 15W) — the same direction as measured GR, and the shuffled
null shows nothing enriched above chance. The first analysis conditioned on being a
tested H3K27ac region, which kept only the 12.8% of HFD-specific peaks that sit in
acetylated chromatin. The comparison also cannot answer the question, because GSE153934
has no HFD arm. Treat this as uninformative about AP-1 priming. Note the spike-in normalisation caveat: all four marks are near-exclusively
"gained", so only the relative spatial contrasts are interpretable. GSE153934 ChIP is
mm9 and is lifted to mm10 here.

Also amends the "opposite states" reframe in `CORT-AGONIST-TEST.md`, which conflated a
chronic steady-state readout with an acute challenge readout.

- `scripts/05-lift-histone-peaks.R`, `scripts/06-histone-atac-enrichment.R`
- `scripts/07-width-adjusted-retest.R` — the re-test that produced the retraction
