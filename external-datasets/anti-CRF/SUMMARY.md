# anti-CRF (Krumm et al. 2026) reanalysis — GSE317086 mesenteric fat

**Question.** Krumm et al. (JCI Insight 2026;11(22):e210525, doi:10.1172/jci.insight.210525)
treat middle-aged DIO mice with an anti-CRF monoclonal (CTRND05), lower circulating
corticosterone, and report ↓`Fkbp5` / ↑`Nr3c1` across five tissues, which they read as
*restored GR sensitivity* reversing HFD-induced **GC resistance**.

Our adipocyte TRAP-seq (Hinte, GSE236578) shows the opposite sign for the brake:
`Fkbp5` **down** on HFD (LFC −1.29, padj 0.0098) with `Nr3c1` flat and GR targets up —
i.e. **sensitisation**, not resistance. This reanalysis settles the sign in their own
adipose data and tests whether lowering GC drive reverses our brake-release programme.

Analysis: `fkbp5-direction.qmd` → `fkbp5-direction.html`; outputs in `results/`.
Data: `data/GSE317086_fat_counts.csv.gz` (41 samples, LFD/HFD × IgG1/anti-CRF × M/F,
n = 4–6 per cell).

---

## 1. QC finding: "mesenteric fat" is ~20% exocrine pancreas

This governs everything below and is a usable critique of their adipose claims.

- Pancreatic acinar panel (20 genes) = **median 20.6% of reads, range 0–33%**
- `Adipoq` **median 285 CPM** (range 36–3,054) — orders of magnitude below pure adipose
- spearman(pancreas fraction, `Adipoq`) = **−0.88** — a straight dilution series
- **Unbalanced across the groups being compared**: median pancreas % runs 3.1%
  (HFD/anti-CRF/F) to 29.1% (HFD/IgG1/M)
- Top unadjusted "anti-CRF in HFD" hits are defensins, `Spint3/4`, `Rnase11`, `Prr27`
  at LFC +22 to +27 — all-or-nothing gut/epithelial carryover, not biology
- One sample carries 34,629 counts of `Pbsn` (probasin, prostate-specific)

All models therefore carry a logit pancreas-fraction covariate (`lp`). The purity term
is itself significant for the GR-target score (p = 0.0082). Only 10/41 samples fall
under 10% pancreas and they are badly unbalanced, so the purity-restricted fit is a
direction check only.

## 2. H1 — sign test: their adipose agrees with us, not with their own framing

Purity-adjusted, HFD/IgG1 vs LFD/IgG1:

| gene | bulk fat LFC (padj) | our TRAP LFC (padj) |
|---|---|---|
| **Fkbp5** | **−0.71 (0.156)** | **−1.29 (0.0098)** |
| Nr3c1 | **−0.37 (0.0096)** | −0.30 (ns) |
| Cdkn1a | **+0.79 (0.0022)** | +4.14 (2.9e-9) |
| Tsc22d3 | **−0.75 (0.00023)** | −0.03 (ns) |
| Angptl4 | +0.60 (0.22) | +1.95 (0.0017) |
| Lep | +0.19 (0.79) | +2.01 (0.014) |
| Dusp1 | +0.34 (0.42) | +1.13 (0.029) |
| Sgk1 | −0.11 (0.84) | +1.77 (0.0011) |
| Hsd11b1 | −0.25 (0.65) | −0.93 (p=0.021) |

`Fkbp5` is **down in both sexes** (F −0.82, M −0.65; both ns) and down in the
purity-restricted subset (−0.56). It is **never up**. So their own adipose data contain
no support for the GC-resistance framing in fat — the direction matches our
brake-release model, though bulk dilution leaves it short of significance.

Note `Nr3c1` is significantly **down** in bulk fat on HFD (−0.37, padj 0.0096), i.e.
their cross-tissue "↑Nr3c1 = restored sensitivity" claim does not hold in adipose either.

## 3. H2 — anti-CRF reverses the GR-target programme, and only under HFD ⚠️ SUPERSEDED

> **This did not survive a non-circular gene set. See `GR-TARGET-SETS.md`.**
> The 5-gene score below was chosen because those genes were up on HFD in our own
> TRAP-seq, which inflates both the HFD main effect and the apparent reversal, and makes
> the "negative control" near-guaranteed. Rebuilt from measured GR occupancy (no diet
> information), the interaction is directionally consistent but not significant
> (Tier A p = 0.090, Tier B p = 0.054) and 5-6x smaller, and a |LFC|-matched
> GR-bound vs GR-unbound contrast shows **no** GR specificity.
> Do not cite this interaction as support for Aim 1.

GR-target score = mean z-scored VST across `Cdkn1a, Lep, Angptl4, Sgk1, Dusp1`
(the genes up in our HFD adipocytes).

| diet | treat | n | GR score | pancreas % |
|---|---|---|---|---|
| LFD | IgG1 | 9 | −0.183 | 17 |
| LFD | anti-CRF | 9 | −0.199 | 20 |
| HFD | IgG1 | 12 | **+0.442** | 19 |
| HFD | anti-CRF | 11 | −0.170 | 14 |

`lm(gr_score ~ sex + lp + diet * treat)`:

- `dietHFD` **+0.570, p = 0.017** — HFD raises the GR-target programme
- `treatantiCRF` +0.049, p = 0.84 — no effect under LFD
- **`dietHFD:treatantiCRF` −0.692, p = 0.042** — anti-CRF abolishes it, HFD-specifically
- purity `lp` −0.114, p = 0.0082

anti-CRF returns the HFD score (+0.442) essentially to the LFD level (−0.170 vs −0.183).

**Negative control:** the same model on GR targets that were *flat* in our TRAP data
(`Tsc22d3, Per1, Klf15, Pnpla2, Lipe`) gives interaction **+0.002, p = 0.995**. The
reversal is specific to the gene set our own data nominated — it is not a global shift.

At face value this looked like the strongest result here. It does not hold up: see the
superseded notice at the top of this section and `GR-TARGET-SETS.md`. The reversal is
best described as directionally consistent and underpowered.

## 4. H3 — brake–output coupling NOT detected in bulk ❌

Per-animal `Fkbp5` vs GR-target score: r = −0.27 (LFD, p = 0.28), r = −0.26 (HFD,
p = 0.23); partial estimate −0.063, p = 0.66 after sex, purity and diet. `Nr3c1`
likewise uncorrelated. Honest negative — but `Fkbp5` is only ~20–45 CPM in these
libraries, so dilution plausibly destroys the per-animal signal. **Needs adipocyte-
specific material; do not claim coupling from this dataset.**

## 5. H4 — bulk mesenteric fat is a weak but real proxy

Spearman of bulk-fat HFD effect vs adipocyte TRAP HFD effect:

| set | n | rho | p |
|---|---|---|---|
| all shared genes | 15,035 | +0.105 | 1.9e-38 |
| TRAP padj<0.05 | 1,889 | +0.213 | 7.1e-21 |
| both padj<0.05 | 91 | **+0.439** | 1.6e-05 |

Concordance rises with stringency, as expected if the limitation is dilution rather
than disagreement.

---

## Bottom line for the grant

1. **Their adipose data support our sign, not their framing.** `Fkbp5` down, `Nr3c1`
   down, GR targets up under HFD. The "GC resistance" story is not what adipose shows.
2. ~~The reversal test passed with a specific negative control.~~ **Withdrawn** -- the
   gene set was selected on the diet axis. On a GR-occupancy-defined set the reversal is
   directionally consistent but not significant, and shows no GR specificity. See
   `GR-TARGET-SETS.md`. The decisive test needs an agonist-responsive (dex/CORT) gene
   set, not an occupancy-defined one.
3. **Their adipose tissue is not an adipose readout.** ~20% pancreas, `Adipoq` ~285 CPM,
   contamination unbalanced 3% vs 29% across compared groups. This is both a reviewer-
   grade caveat on their Supplemental Fig 4 adipose claims and the clearest
   justification for adipocyte-specific TRAP/nuclear approaches in our aims.
4. **They did no chromatin work at all** — no ATAC, ChIP or Hi-C; they explicitly name
   the epigenome as unexamined. Our GR-occupancy depletion result is unscooped.
5. **FKBP5 itself is never manipulated** in their study; the intervention is upstream
   ligand reduction. Pathway de-risked, target untested — that gap is ours.

## Caveats

- Mesenteric depot here vs Hinte's eWAT.
- Their mice are 58–68 wk, diet from 32 wk (therapeutic dosing into established
  obesity); Hinte's DIO is younger and shorter.
- Bulk tissue vs AdipER-Cre NuTRAP adipocyte-specific translatome.
- The paper's own DEG calls use uncorrected P ≤ 0.05 with |log2FC| ≥ 0.2; everything
  here is re-called from counts with DESeq2 and FDR.
- `data/` is a GEO-derived copy; re-downloadable from
  `ftp.ncbi.nlm.nih.gov/geo/series/GSE317nnn/GSE317086/suppl/`.

## Not yet done

- **Peak-class test.** Partition their adipose DEGs by nearest GSE236575 peak class
  (shared / CHD-specific / HFD-specific) and test whether anti-CRF-responsive genes sit
  near GR-bound constitutive and chow-accessible peaks (measured-GR OR 1.88–3.19) and
  are depleted near HFD-specific AP-1 peaks (OR 0.09). This transfers the 2D depletion
  result into an independent intervention dataset.
- Companion tissues: GSE317085 brain, GSE317092 hypothalamus, GSE317093 liver,
  GSE317099 muscle (same naming scheme); proteomics MassIVE MSV000102636. Muscle/liver
  would test whether the `Fkbp5`↓-with-targets↑ decoupling is adipocyte-specific — the
  crux of the tissue-selectivity argument for targeting FKBP51.
- Confirm the sex of the Hinte GSE236575/GSE236578 animals (their HFD males responded
  more than females).
