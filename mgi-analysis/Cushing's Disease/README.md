To do this analysis we requested data from Michigan Medicine Data Direct, most recently on 2025-05-08. Data are split between cases (those with Cushing's disease) and controls (teh general population).  Note that most of these csv files are not available in the Github respository due to data sharing restrictions.

## Layout

Case documents and data live in `cases/`, control data in `controls/`.  The qmds in `cases/` are run from that directory and refer to the controls as `../controls/`.

## Combining the Control Pulls

The control pool was expanded so that controls can be matched to cases by year.  It now contains more than 4.5 million potential controls, which exceeds the row limit of the Data Direct interface, so it was requested in fifteen separate pulls.

- The control zips are extracted into their own subdirectories of `controls/extracted/` (`Pull1` ... `Pull14`, plus `Pull4x`, which is the second `Pull4_` request and not a re-run of `Pull4`; there is no `Pull5`).  One subdirectory per pull keeps identically named member files from overwriting each other.  `6127 - CushingsDEIDV2V2.zip` is the *case* data and belongs in `cases/`, not here.
- Each pull also contains `Query Specifications.csv`, which is query metadata rather than patient data and is excluded from the combine.  The data files carry a short preamble above the header row, which is detected per file rather than assumed.
- `controls/combine-controls.qmd` unions the pulls and writes one de-duplicated Parquet file per data file into `controls/combined_data/`, along with `combine-manifest.csv` recording input and output row counts.  Patient-level files (DemographicInfo, GisNeighborhoodAffluence) are reduced to one row per `DeID_PatientID`; encounter- and result-level files get an exact-row `DISTINCT`.  The work is done in DuckDB because the largest files do not fit in memory.
- Run this with `sbatch combine.slurm`.  It only needs re-running when the control data are re-pulled, not when an analysis changes.

## Data Cleaning Steps

- `cases/procedure-date.qmd` Generates uses EncounterAll, ProceduresComprehensive, DiagnosesComprehensiveAll and generates **CushingsDataClean**
- `cases/demographics_cleaning.qmd` analyzes demographics for cases, uses CushingsDataClean,  DemographicInfo, GisNeighborhoodAffluence and EncounterAll.  This file generates **ControlDemographics.parquet** and **CaseDemographics.csv** merging in their emographics and neighborhood SES.
- `cases/prior_lab_results.qmd` analysed the lab results before diagnoses.  Uses EncounterAll, EncounterAnthropometricsBMI, DiagnosesComprehensiveAll, ComorbiditiesCharlsonComprehensive, ComorbiditiesElixhauserComprehensive, LabResults and CushingsDataClean

## Analysis

- `cases/propensity_mapping.qmd` loads in the cases and does outcome-specific propensity mapping and then the analyses for each outcome.  This is where the majority of the data analyses are done.
- `cases/sensitivity_analyses.qmd` repeats the interaction estimates across alternative specifications, and generates Table 4.

Run these with `sbatch analysis.slurm`, which checks that `controls/combined_data/` exists first.  Resource guidance, and what to do if it runs out of memory, is in the comments at the bottom of that file.