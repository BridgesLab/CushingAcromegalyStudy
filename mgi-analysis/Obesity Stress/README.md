This folder contains the analytical scripts and the results (html and md files) for the stress-obesity project using MGI data. The actual data is not present, so these scripts *cannot be reproducibly run*, as the data is protected based on HUM00071298. For more details see:

Zawistowski M, Fritsche LG, Pandit A, Vanderwerff B, Patil S, Schmidt EM, VandeHaar P, Willer CJ, Brummett CM, Kheterpal S, Zhou X, Boehnke M, Abecasis GR, Zöllner S. The Michigan Genomics Initiative: A biobank linking genotypes and electronic clinical records in Michigan Medicine patients. Cell Genom. 2023 Jan 31;3(2):100257. doi: 10.1016/j.xgen.2023.100257. PMID: 36819667; PMCID: PMC9932985.

As such all these scripts are run separately on the armis secure server where the input files reside.

# Analysis on Server

Run the slurm file (`obesity-stress.slurm`) to execute scripts in this order:

## Phase 1: Data Preparation (must run sequentially)

* **diabetes-diagnosis-data.Rmd** to identify Type 2 diabetes diagnoses from ICD9/ICD10 codes (`ClarityMedicalHistory.csv`) and annotate the Elixhauser comorbidity data with a `Type2Diabetes` flag and first diagnosis date. Generates `ComorbidityDataAnnotated.csv`.

* **obesity-stress-encounter-data.Rmd** to take longitudinal BMI encounter records (`EncounterAnthropometricsBMI.csv`) and select the **last (most recent)** BMI per participant, filtering implausible values (BMI 9–129). Generates `LastEncounterAnthropometricsBMI.csv`.

* **obesity-stress-data-entry.Rmd** to integrate all data sources (surveys/demographics, comorbidities, last BMI, and GIS neighborhood affluence scores). Applies inclusion criteria (must have BMI, age group, and a stress score). Creates derived variables: six-level and binary BMI categories, stress dichotomized at the sample median, and race/ethnicity groupings. Generates `data-combined.csv`, which is the input for all downstream scripts.

## Phase 2: Analyses (all read from `data-combined.csv`)

### Descriptive / Demographic

* **obesity-stress-demographics.Rmd** to summarize demographics stratified by stress and obesity status.

* **obesity-stress-demographics-stress.Rmd** to analyse demographic correlates of perceived stress (univariate binomial regression for each covariate). Generates `Stress Demographics Table.csv` (Table 1 of manuscript).

* **obesity-stress-demographics-type2diabetes.Rmd** to analyse demographics stratified by Type 2 diabetes status.

### Primary Analysis

* **stress-type2-diabetes.Rmd** to analyse the association between stress and Type 2 diabetes, building multivariable logistic models sequentially (unadjusted → + obesity → + gender → + age → + race/ethnicity → + neighborhood SES). Tests effect modification by obesity status (obese vs. non-obese and across all six BMI classes). Generates `Multivariable Analysis of Stress-Diabetes Associations.csv`, `Obesity-Stress Interaction Table.csv`, and `Obesity-Stress Interaction Table by Class.csv` (Tables 2 & 3 of manuscript).

* **obesity-stress-type2-diabetes.Rmd** to visualize Type 2 diabetes prevalence by BMI category and stress, stratified by sex, race/ethnicity, and neighborhood disadvantage (Figures 2A–2D of manuscript).

### Secondary / Comorbidity Analyses

* **obesity-stress-diabetes-complicated.Rmd** to analyse the relationships between stress, obesity and complicated diabetes (Elixhauser-defined).

* **obesity-stress-liver.Rmd** to analyse the relationships between stress, obesity and liver disease.

* **obesity-stress-hypertension.Rmd** to analyse the relationships between stress, obesity and hypertension.

* **obesity-stress-chf.Rmd** to analyse the relationships between stress, obesity and congestive heart failure.

* **obesity-stress-cpd.Rmd** to analyse the relationships between stress, obesity and chronic pulmonary disease.

* **obesity-stress-arythmia.Rmd** to analyse the relationships between stress, obesity and cardiac arrhythmia.

## Inactive Scripts (commented out in SLURM)

* **obesity-stress-encounter-enrollment-data.Rmd** — an alternative BMI preparation step for **longitudinal** analyses. Rather than the last recorded BMI, this script selects the BMI closest to the survey/enrollment date (within 365 days). Generates `SurveyAnthropometricsBMI.csv`.

* **obesity-stress-type2-diabetes-longitudinal.Rmd** — longitudinal Type 2 diabetes analysis intended to use `SurveyAnthropometricsBMI.csv` as its BMI source.

# Output Summary Files

The following CSV files in this folder are summary-level outputs extracted from the scripts above and are used in the manuscript. They contain no individual-level patient data.

| File | Source Script |
|---|---|
| `Stress Demographics Table.csv` | obesity-stress-demographics-stress.Rmd |
| `Type 2 Diabetes Demographics Table.csv` | obesity-stress-demographics-type2diabetes.Rmd |
| `Multivariable Analysis of Stress-Diabetes Associations.csv` | stress-type2-diabetes.Rmd |
| `Obesity-Stress Interaction Table.csv` | stress-type2-diabetes.Rmd |
| `Obesity-Stress Interaction Table by Class.csv` | stress-type2-diabetes.Rmd |

> **Note:** `comorbidity_data.csv` and `multivariate_data.csv` are also present in this folder but their exact provenance (which script generated them and under what variable definitions) is not yet documented. These should be traced back to their source before relying on them.
