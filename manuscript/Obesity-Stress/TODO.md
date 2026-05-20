# Analysis

- [x] Calculate percentages in obesity-stress-demographics-stress.Rmd
- [x] Calculate median stress level in obesity-stress-demographics-stress.Rmd
- [x] Report beta coefficents as exponentiated in obesity-stress-demographics-stress.Rmd
- [x] Add diabetes prevalence to obesity-stress-demographics-stress.Rmd
- [] What is absolute prevalence in lean versus obese participants?
- [] Clarify effect of obesity in males versus females
- [] Calculate p-value for BMI differences in obese diabetic participants
- [] Calculate p-value for demographic differences in high vs low stress in Table 1
- [] Modify table 1 to show obese vs non-obese

## Methodological Revisions (from code review)

### 🔴 Must fix before submission

- [] **Fix BMI definition in manuscript methods**: Currently says "median value" — code uses last (most recent) BMI. Update methods text to match. See obesity-stress-data-entry.Rmd.
- [] **Decide on BMI approach for cross-sectional analysis**: Current code uses last recorded BMI, which may be years after the stress survey. The alternative (BMI closest to survey date, within 365 days) is already implemented in obesity-stress-encounter-enrollment-data.Rmd. Using survey-proximal BMI would be more defensible for a cross-sectional design and resolve the methods text error. Requires a deliberate decision then re-run on armis.
- [] **Sensitivity analysis: restrict T2D to diagnoses made *after* enrollment**. Current analysis includes all ICD-coded T2D regardless of when the diagnosis was made — many cases predate the stress survey, creating reverse causality. Both the T2D diagnosis date (DeID_Diabetes_Diagnosis from diabetes-diagnosis-data.Rmd) and the survey date (Survey.Date) should be in data-combined.csv. Filter to incident-only T2D and repeat primary analysis.
- [] **Switch stress categorization from median split to tertiles** (recommended) or justify current threshold. Median split (PSS4 ≥ 5) puts most of the "high stress" group in the moderate range (4–7), and PSS-4 lacks well-validated clinical cutoffs. Tertiles retain all participants, demonstrate dose-response, and are more defensible than excluding the middle group (low 0–3 vs. high 8–16). Requires updating obesity-stress-demographics-stress.Rmd and stress-type2-diabetes.Rmd. Continuous PSS analysis already exists as a sensitivity.

### 🟡 Important — strengthens the paper

- [] **Clarify multiplicative vs. additive interaction**: The abstract says stress enhanced T2D "15% above that expected by obesity or stress alone" — this language implies additive interaction but the logistic regression tests multiplicative interaction. Either (a) reword to make clear this is multiplicative excess ("15% beyond the multiplicative combination of individual effects"), or (b) add a RERI/additive interaction estimate computed from the stratified ORs in Table 3. Reviewers with an epidemiology background will catch this.
- [] **Explain OR increase when adjusting for age** (Table 2: OR rises from 1.22 to 1.35 when age is added). This is because older participants have lower stress but much higher diabetes rates — age is a negative confounder, so adjusting for it reveals a stronger stress-diabetes relationship. Add a brief explanatory sentence in methods or results to preempt reviewer questions.
- [] **Add comparison of included vs. excluded participants** (those missing PSS data, n ≈ 22,233). Most journals will request this. Generate a supplementary table comparing age, sex, race, and T2D prevalence between the included cohort and those excluded for missing PSS. Data for this are on armis.

### 🟢 Lower priority — methods transparency

- [] **Add multiple testing statement to statistical methods**: The interaction p-value (0.029) and stratified subgroup analyses (by gender, race/ethnicity, SES) together constitute multiple comparisons. Add a sentence noting these subgroup and interaction analyses are exploratory and uncorrected for multiple comparisons.
- [] **Pull and report relevant ICD9/10 codes** used to define T2D (already in Supplementary Table 1 template — confirm it is complete).

# Writing

- [X] Write background  (Irit)
- [X] Expand on clinical importance (Irit)
- [] Get more details about enrollment strategies from Matt Z (@davebridges)
- [X] Find out more about why PSS was unavailable for so many
- [X] Check about why there are so many missing BMI's
- [X] Pull relevant ICD9/10 codes
- [X] How were race and ethnicity defined in MGI
- [X] Write methods/results - demographics and CONSORT diagram (@davebridges)
- [X] Write methods/results - prevalence and paramaterization of stress (@davebridges)
- [X] Write methods/results - relationship between stress and diabetes
- [X] Write methods/results - other chronic diseases
- [X] Write discussion  (Irit)
- [] Update methods to reflect any changes from Methodological Revisions above
- [] Format for target journal

# Review and Submission

- [X] Dave
- [X] Irit
- [X] Kate
- [] Decide on target journal
- [] Check journal standards for p value reporting
- [] Post preprint