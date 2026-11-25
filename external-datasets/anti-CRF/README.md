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
