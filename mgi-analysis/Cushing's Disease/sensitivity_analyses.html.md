---
title: "Sensitivity Analyses for Cushings x Obesity Project"
author: "Dave Bridges and Trey Carr"
date: "November 21, 2025"
format:
  html:
    toc: true
    toc-location: right
    keep-md: true
    code-fold: true
    code-summary: "Show the code"
  pdf: default
knitr:
  opts_chunk:
    fig.path: "figures/"
    dev: ["png", "pdf"]  # Remove !expr, just use array syntax
    fig.keep: "all"
execute:
  echo: true
  warning: false
---


::: {.cell}

```{.r .cell-code}
# hide this code chunk
#| echo: false
#| message: false

# defines the se function
se <- function(x) {
  sd(x, na.rm = TRUE) / sqrt(length(x))
}

#load these packages, nearly always needed
library(tidyverse)

# sets maize and blue color scheme
color_scheme <- c("#00274c", "#ffcb05")
```
:::


## Purpose

To perform sensitivity analyses for different models and populations

## Data Entry


::: {.cell}

```{.r .cell-code}
case.demographics.filename <- 'cases/CaseDemographics.csv'
control.demographics.filename <- 'cases/ControlDemographics.parquet'

case.lab.results.filename <- 'cases/LabResults.csv'
control.lab.results.filename <- 'controls/combined_data/LabResults.parquet'

bp.filename.cases <- 'cases/NursingStandardVitalSigns.csv'
bp.filename.controls <- 'controls/combined_data/NursingStandardVitalSigns.parquet'

case.encounter.datafile <- "cases/EncounterAll.csv"
case.encounter.bmi.datafile <- "cases/EncounterAnthropometricsBMI.csv"
control.encounter.datafile <- "controls/combined_data/EncounterAll.parquet"
control.encounter.bmi.datafile <- "controls/combined_data/EncounterAnthropometricsBMI.parquet"

library(readr)
library(dplyr)
library(broom)
library(DBI)
library(duckdb)

# The control pool is the union of fifteen Data Direct pulls, combined and
# de-duplicated by controls/combine-controls.qmd, and stored as parquet
# because it is far too large for csv.
#
# Parquet is read through DuckDB rather than the arrow package: arrow does not
# build against the R module on Armis2, and DuckDB is already a dependency of
# the combine step, so this needs no additional package.
#
# Passing `columns` reads only those fields off disk, which is the first thing
# to reach for if the control side of these joins runs out of memory.
controls.con <- dbConnect(duckdb::duckdb())
dbExecute(controls.con, "SET memory_limit='150GB'")  # keep below sbatch --mem
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
dbExecute(controls.con, "SET preserve_insertion_order=false")
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
read.controls <- function(path, columns = NULL) {
  selected <- if (is.null(columns)) "*"
              else paste(sprintf('"%s"', columns), collapse = ", ")
  dbGetQuery(controls.con,
             sprintf("SELECT %s FROM read_parquet('%s')", selected, path)) |>
    as_tibble()
}

# The control files are the union of 14 pulls.  If any single pull contains a
# non-numeric token in a numeric column, DuckDB widens that column to VARCHAR
# across the whole union, while the corresponding case csv still parses as
# numeric.  bind_rows() then refuses to combine the two halves.
#
# This coerces the control side to match the case side, and reports any value
# that fails to parse instead of letting as.numeric() turn it into NA quietly --
# a blood pressure recorded as text is a data question, not a nuisance.
harmonise.numeric <- function(control.data, case.data) {
  shared <- intersect(names(control.data), names(case.data))
  mismatched <- shared[vapply(shared,
                              function(n) is.character(control.data[[n]]) &&
                                          is.numeric(case.data[[n]]),
                              logical(1))]

  for (cname in mismatched) {
    raw       <- control.data[[cname]]
    converted <- suppressWarnings(as.numeric(raw))
    unparsed  <- raw[!is.na(raw) & is.na(converted)]

    cat(sprintf("Coerced control column %s from character to numeric; %d of %d non-missing values did not parse%s\n",
                cname, length(unparsed), sum(!is.na(raw)),
                if (length(unparsed) > 0)
                  sprintf(" (e.g. %s)", paste(head(unique(unparsed), 5), collapse = ", "))
                else ""))

    control.data[[cname]] <- converted
  }
  if (length(mismatched) == 0) cat("No control column needed numeric coercion.\n")
  control.data
}

# Biologically implausible BMI measurements are set to NA.  Bounds of 11-70
# kg/m2 are the filter used by Buta et al, reported in Table 1 of
#   Evans R, Burns J, Damschroder L, Annis A, Freitag MB, Raffa S, Wiitala W.
#   Deriving weight from big data: comparison of body weight measurement-cleaning
#   algorithms. JMIR Med Inform. 2022;10(3):e30328. doi:10.2196/30328
# Applied per measurement rather than per patient, and identically to cases and
# controls.  See the fuller note in propensity_mapping.qmd.
# Collapse to one row per patient, keeping their most recent qualifying
# encounter, so that matching happens at the patient level rather than the
# lab-result level.  See the fuller note in propensity_mapping.qmd; in short,
# `fold` now means matched control *patients* per case, the exact-matched
# covariates are identical between groups by construction, and every matched
# control has a usable BMI.
#
# The post-matching arrange/distinct/Obesity/filter blocks are left in place:
# they are idempotent once the input is already one row per patient.
# Censored lab results ("<7", ">3300") are substituted with their reported
# limit rather than dropped; text that is not a result ("SEE BELOW", "FOOTNOTE")
# still becomes NA.  See the fuller note in propensity_mapping.qmd.
parse.lab.value <- function(x) {
  x     <- trimws(as.character(x))
  num   <- suppressWarnings(as.numeric(x))
  bound <- suppressWarnings(as.numeric(sub("^[<>][[:space:]]*", "", x)))
  censored <- is.na(num) & grepl("^[<>][[:space:]]*[0-9.]+$", x)
  ifelse(censored, bound, num)
}

# Fits a lab outcome as a Gamma GLM with a log link, matching Table 3 in
# propensity_mapping.qmd.  Table 4 must use the same model family, or its "Main
# Analysis" row will not reproduce the primary result.
#
# Two things are handled here rather than at each of the ~56 call sites.  Gamma
# requires strictly positive outcomes, so non-positive values are removed.  And
# the smaller and subgroup samples often leave a covariate with a single level,
# which makes model.matrix() fail outright; those terms are dropped.  If the
# interaction itself is not estimable the function returns NULL, and the summary
# table shows NA for that cell rather than the render aborting.
gamma.fit <- function(formula, data) {
  response <- all.vars(formula)[1]

  data <- data[!is.na(data[[response]]) & data[[response]] > 0, , drop = FALSE]
  if (nrow(data) == 0) return(NULL)

  is.constant <- function(v) {
    v %in% names(data) && length(unique(data[[v]][!is.na(data[[v]])])) < 2
  }
  if (is.constant("Cushings")) return(NULL)

  labels <- attr(terms(formula), "term.labels")
  bad <- vapply(labels,
                function(t) any(vapply(all.vars(str2lang(t)), is.constant, logical(1))),
                logical(1))

  if (any(bad)) {
    # a constant inside the interaction means the contrast cannot be formed
    if (any(grepl(":", labels[bad], fixed = TRUE))) return(NULL)
    formula <- reformulate(labels[!bad], response = response)
  }

  tryCatch(glm(formula, family = Gamma(link = "log"), data = data),
           error = function(e) NULL)
}

# As gamma.fit(), but for the supplementary coefficient tables, which are piped
# straight into tidy() and would fail on a NULL model.
gamma.fit.table <- function(formula, data, caption) {
  model <- gamma.fit(formula, data)
  if (is.null(model)) {
    return(knitr::kable(data.frame(Note = "Not estimable in this sample"),
                        caption = caption))
  }
  model |> tidy() |> kable(caption = caption)
}

one.row.per.patient <- function(data) {
  if ("VALUE" %in% names(data)) {
    data <- data |> mutate(value = parse.lab.value(VALUE))
  }
  data |>
    # Restrict to encounters with a usable BMI *before* choosing one, so that a
    # patient whose most recent visit has no recorded BMI contributes an earlier
    # visit rather than being dropped entirely.
    filter(!is.na(BMI)) |>
    arrange(desc(DeID_AdmitDate)) |>          # most recent qualifying encounter first
    distinct(DeID_PatientID, .keep_all = TRUE) |>
    mutate(Obesity    = if_else(BMI > 30, "Obese", "Non-Obese"),
           ObesityIII = if_else(BMI > 40, "Class III Obese", "All Others")) |>
    filter(!is.na(Obesity))
}

bmi.lower <- 11
bmi.upper <- 70

# How far a BMI measurement may be carried forward to an encounter where none
# was recorded.  365 days matches procedure.result.interval, so the BMI and the
# lab result come from the same clinical window.  See the fuller note in
# propensity_mapping.qmd.
bmi.carry.forward.days <- 365

# Attaches a BMI to every encounter from the most recent plausible measurement
# at or before it, within bmi.carry.forward.days.  Backward only: a later BMI is
# never used, since for a case it could postdate the procedure.  Implemented as
# a DuckDB ASOF join, and used for both arms so they are processed identically.
bmi.filled.encounters <- function(encounter.source, bmi.source, label) {
  admit.expr <- "COALESCE(TRY_CAST(DeID_AdmitDate AS DATE),
                          TRY_CAST(strptime(CAST(DeID_AdmitDate AS VARCHAR), '%m/%d/%Y %H:%M') AS DATE))"

  filled <- dbGetQuery(controls.con, sprintf("
    WITH enc AS (
      SELECT DeID_PatientID, DeID_EncounterID, %s AS admit FROM %s),
    bmi AS (
      SELECT DeID_PatientID, DeID_EncounterID,
             CASE WHEN TRY_CAST(BMI AS DOUBLE) BETWEEN %g AND %g
                  THEN TRY_CAST(BMI AS DOUBLE) END AS BMI
      FROM %s),
    measured AS (
      SELECT e.DeID_PatientID, e.admit, b.BMI
      FROM enc e JOIN bmi b USING (DeID_PatientID, DeID_EncounterID)
      WHERE b.BMI IS NOT NULL)
    SELECT e.DeID_PatientID, e.DeID_EncounterID,
           CASE WHEN date_diff('day', m.admit, e.admit) <= %d THEN m.BMI END AS BMI,
           date_diff('day', m.admit, e.admit) AS BMI_age_days
    FROM enc e
    ASOF LEFT JOIN measured m
      ON e.DeID_PatientID = m.DeID_PatientID AND e.admit >= m.admit",
    admit.expr, encounter.source, bmi.lower, bmi.upper, bmi.source,
    bmi.carry.forward.days))

  cat(sprintf("%s: %s of %s encounters have a usable BMI after carrying forward up to %d days; %s were measured at the encounter itself\n",
              label,
              format(sum(!is.na(filled$BMI)), big.mark = ","),
              format(nrow(filled), big.mark = ","),
              bmi.carry.forward.days,
              format(sum(filled$BMI_age_days == 0, na.rm = TRUE), big.mark = ",")))

  filled
}

#labs dont have dates/ages
case.encounters <- read_csv(case.encounter.datafile)
case.encounters.bmi.raw <- read_csv(case.encounter.bmi.datafile)

# registered so the cases go through exactly the same SQL as the controls
duckdb::duckdb_register(controls.con, "case_encounters", case.encounters)
duckdb::duckdb_register(controls.con, "case_bmi", case.encounters.bmi.raw)

case.encounters.bmi <- bmi.filled.encounters("case_encounters", "case_bmi", "Cases")
```

::: {.cell-output .cell-output-stdout}

```
Cases: 8,670 of 8,911 encounters have a usable BMI after carrying forward up to 365 days; 7,826 were measured at the encounter itself
```


:::

```{.r .cell-code}
case.encounters.all <- left_join(case.encounters,case.encounters.bmi,
                                 by = join_by(DeID_PatientID, DeID_EncounterID))

control.encounters <- read.controls(control.encounter.datafile)
control.encounters.bmi <- bmi.filled.encounters(
  sprintf("read_parquet('%s')", control.encounter.datafile),
  sprintf("read_parquet('%s')", control.encounter.bmi.datafile),
  "Controls")
```

::: {.cell-output .cell-output-stdout}

```
Controls: 164,651,745 of 205,152,243 encounters have a usable BMI after carrying forward up to 365 days; 97,726,738 were measured at the encounter itself
```


:::

```{.r .cell-code}
control.encounters.all <- left_join(control.encounters,control.encounters.bmi,
                                 by = join_by(DeID_PatientID, DeID_EncounterID))


case.demographics <- read_csv(case.demographics.filename)
control.demographics <- read.controls(control.demographics.filename)

case.labs <- read_csv(case.lab.results.filename) |>
  left_join(case.encounters.all, by = join_by(DeID_PatientID, DeID_EncounterID)) |> #added encounter info
    left_join(case.demographics, by="DeID_PatientID") # added demographic data
control.labs <- read.controls(control.lab.results.filename) |>
  left_join(control.encounters.all, by = join_by(DeID_PatientID, DeID_EncounterID)) |> #added encounter info
  left_join(control.demographics, by="DeID_PatientID") # added demographic data
#remove the un-merged encounter tables, which are the largest objects here.
#control.encounters.all is kept because the blood pressure section below needs it.
rm(control.encounters,control.encounters.bmi)
gc()
```

::: {.cell-output .cell-output-stdout}

```
             used    (Mb) gc trigger    (Mb)   max used    (Mb)
Ncells  215395099 11503.4  431161964 23026.6  215949162 11533.0
Vcells 4647127205 35454.8 8282920823 63193.7 8272562084 63114.7
```


:::

```{.r .cell-code}
#combined into one dataset
library(lubridate)

#this is used to filter for the window between when a lab result is allowable relative to the procedure.
procedure.result.interval <- 365 #within a year

lab.results <- bind_rows(control.labs |> mutate(Cushings=0),
                         case.labs |> mutate(Cushings=1)) |>  #combined, new column indicating cushings
  mutate(cushings_procedure = ymd(cushings_procedure),
         DeID_AdmitDate = mdy_hm(DeID_AdmitDate)) |> 
  mutate(TimePoint = case_when(cushings_procedure<= DeID_AdmitDate ~ "Before",
                               cushings_procedure > DeID_AdmitDate ~ "After",
                               .default="Unknown")) %>% # defined each encounter as before or after
  mutate(ProcedureFollowUp = cushings_procedure - DeID_AdmitDate) #used to define point between the lab result and the procedure.

#filtered out lab results outside of our interval
lab.results.filtered <-
  lab.results |>
  filter(ProcedureFollowUp<procedure.result.interval | is.na(ProcedureFollowUp)) |>
  filter(TimePoint!="After")
  
#filtered out if the age, gender, race, ethnicity was NA for a patient.
complete.data.race.ethnicity.age <-
  lab.results.filtered |>
  filter(!if_any(c(AgeInYears, GenderCode, RaceCode, EthnicityCode), is.na)) |> #removed if they had missing data for age, gender, race or ethnicity
  # The expanded control pool contains 85 controls with GenderName "Unknown",
  # which is a level rather than an NA so the filter above does not catch it.
  # Matching is exact on GenderCode and there are no Unknown cases, so these can
  # never enter a matched set; they are removed here so that the unmatched
  # descriptive tables describe the same population the matching draws from.
  filter(GenderName %in% c("Male", "Female"))

#this is the complete dataset  
complete.data  <-
  complete.data.race.ethnicity.age |>
  mutate(RaceEthnicity = case_when(EthnicityCode=="HL"~"Hispanic or Latino",
                                   RaceCode=="C"~"White",
                                   RaceCode=="AA"~"Black",
                                   RaceCode=="A"~"Asian",
                                   .default="Other")) #defined race/ethnicity categories

#number of controls per case
fold <- 10
```
:::


We began with 669436 controls who had lab data, and **504** cases with Cushing's Disease.

* **Had Laboratory Results**: We also removed 607 lab results from Cushing's patients because they were outside of our acceptable window of 365 days before their procedure.  This eliminated a total of **1** Cushings patients from our dataset.

* **Missing Demographic Data** After filtering out missing demographic data we had 394 cases and 572594 controls with lab results.  The specific pieces of missing information are found here:


::: {.cell}

```{.r .cell-code}
lab.results.filtered |>
  filter(Cushings==1) |> #only for cushings data
  group_by(DeID_PatientID) %>%
  summarise(
    Age_na = sum(is.na(AgeInYears)),
    Gender_na = sum(is.na(GenderCode)),
    Race_na = sum(is.na(RaceCode)),
    Ethnicity_na = sum(is.na(EthnicityCode)),
    Any_na = any(is.na(AgeInYears) | is.na(GenderCode) | is.na(RaceCode) |is.na(EthnicityCode))) |>
  ungroup() |>
    pivot_longer(cols = ends_with("_na"),
                 names_to = "field",
                 values_to = "has_na") |>
  filter(has_na!=0) %>%
  count(field, name = "n_patients_with_NA")-> missing.demographic.summary

library(knitr)
missing.demographic.summary |> arrange(desc(n_patients_with_NA)) |> kable(caption="Summary of exclusions from Cushing's patient pool due to missing demographic data")
```

::: {.cell-output-display}


Table: Summary of exclusions from Cushing's patient pool due to missing demographic data

|field        | n_patients_with_NA|
|:------------|------------------:|
|Any_na       |                115|
|Ethnicity_na |                107|
|Race_na      |                 41|
|Gender_na    |                 40|
|Age_na       |                 16|


:::
:::


Our final dataset therefore included **394** Cushing's patients, and we had the ability to draw from **572594** Cushing's patients control patients.

## Propensity Mapping

Used the R package `mapit` to match based on Age, Gender, Race, and Ethnicity.  We wanted exact matches for everything except age, where we wanted the closest case that had a measurement.  We picked 10 matched controls for each case

### Population Definitions

We generated participant pools for all potential matched participants, then specifically for each outcome


::: {.cell}

```{.r .cell-code}
library(MatchIt)
m.out.all <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> one.row.per.patient(),
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data.all <- match.data(m.out.all)

master.data <- 
  matched_data.all |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  filter(!is.na(Obesity)) 
```
:::



### Hba1c


::: {.cell}

```{.r .cell-code}
m.out.a1c <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> filter(RESULT_CODE %in% c("A1C", "XXA1C", "A1C EX", "X0022")) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data.a1c <- match.data(m.out.a1c)

hba1c.data <- 
  matched_data.a1c |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  mutate(ObesityIII = if_else(BMI>40, "Class III Obese","All Others"))  |>
  filter(!is.na(Obesity)) 
```
:::


#### HbA1c Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
library(emmeans)
#used fully adjusted model
lm.hba1c <- gamma.fit(value ~ RaceEthnicity + AgeInYears + GenderName + Cushings * Obesity, data = hba1c.data)

## 1. Adjusted means
emm.hba1c <- emmeans(lm.hba1c, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "HbA1c",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.hba1c <- contrast(emmeans(lm.hba1c, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "HbA1c",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.hba1c <- tidy(lm.hba1c) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "HbA1c",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.hba1c %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.hba1c <- means_wide %>%
  left_join(contrast.hba1c, by = c("Outcome", "Obesity"))

gamma.fit.table(value ~ Cushings + BMI + Cushings:Obesity, hba1c.data,
                "2x2 ANOVA with Interaction for effects of Obesity and BMI on HbA1c")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on HbA1c

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  1.6590784| 0.1440789| 11.5150687| 0.0000000|
|Cushings              | -0.0044023| 0.2161089| -0.0203706| 0.9838873|
|BMI                   |  0.0045226| 0.0047251|  0.9571287| 0.3464140|
|Cushings:ObesityObese |  0.1570177| 0.2707928|  0.5798445| 0.5664976|


:::
:::


### Glucose


::: {.cell}

```{.r .cell-code}
m.out.glucose <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> filter(RESULT_CODE %in% c("GLUC","GLUC_WB")) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data.glucose <- match.data(m.out.glucose)

glucose.data <- 
  matched_data.glucose |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  mutate(ObesityIII = if_else(BMI>40, "Class III Obese","All Others"))  |>
  filter(!is.na(Obesity)) 
```
:::


#### Glucose Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
lm.glucose <- gamma.fit(value ~ RaceEthnicity + AgeInYears + GenderName +  Cushings * Obesity, data = glucose.data)

## 1. Adjusted means
emm.glucose <- emmeans(lm.glucose, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Glucose",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.glucose <- contrast(emmeans(lm.glucose, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Glucose",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.glucose <- tidy(lm.glucose) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "Glucose",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.glucose %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.glucose <- means_wide %>%
  left_join(contrast.glucose, by = c("Outcome", "Obesity"))

gamma.fit.table(value ~ Cushings + BMI + Cushings:Obesity, glucose.data,
                "2x2 ANOVA with Interaction for effects of Obesity and BMI on Glucose")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on Glucose

|term                  |  estimate| std.error|  statistic|   p.value|
|:---------------------|---------:|---------:|----------:|---------:|
|(Intercept)           | 4.4109569| 0.0669295| 65.9045537| 0.0000000|
|Cushings              | 0.1420648| 0.0921248|  1.5420907| 0.1235779|
|BMI                   | 0.0092883| 0.0022201|  4.1838319| 0.0000329|
|Cushings:ObesityObese | 0.0222731| 0.1144164|  0.1946673| 0.8457192|


:::
:::


### Liver Enzymes

#### ALT


::: {.cell}

```{.r .cell-code}
m.out.alt <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> filter(RESULT_CODE %in% c("ALT")) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),
                 ratio=fold) # Force exact matches
matched_data.alt <- match.data(m.out.alt)

alt.data <- 
  matched_data.alt |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  filter(!is.na(Obesity))
```
:::



##### ALT Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
lm.alt <- gamma.fit(value ~ RaceEthnicity + AgeInYears + GenderName +  Cushings * Obesity, data = alt.data)

## 1. Adjusted means
emm.alt <- emmeans(lm.alt, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "ALT",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.alt <- contrast(emmeans(lm.alt, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "ALT",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.alt <- tidy(lm.alt) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "ALT",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.alt %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.alt <- means_wide %>%
  left_join(contrast.alt, by = c("Outcome", "Obesity"))

gamma.fit.table(value ~ Cushings + BMI + Cushings:Obesity, alt.data,
                "2x2 ANOVA with Interaction for effects of Obesity and BMI on ALT")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on ALT

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  2.7199458| 0.6506339|  4.1804551| 0.0000535|
|Cushings              |  1.2474614| 0.8294041|  1.5040454| 0.1350331|
|BMI                   |  0.0254410| 0.0207273|  1.2274138| 0.2219197|
|Cushings:ObesityObese | -0.2869316| 1.0957506| -0.2618585| 0.7938514|


:::
:::


#### AST


::: {.cell}

```{.r .cell-code}
m.out.ast <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> filter(RESULT_CODE %in% c("AST")) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),
                 ratio=fold) # Force exact matches

matched_data.ast <- match.data(m.out.ast)

ast.data <- 
  matched_data.ast |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  filter(!is.na(Obesity))
```
:::


##### AST Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
lm.ast <- gamma.fit(value ~ RaceEthnicity + AgeInYears + GenderName +                     Cushings * Obesity, data = ast.data)

## 1. Adjusted means
emm.ast <- emmeans(lm.ast, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "AST",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.ast <- contrast(emmeans(lm.ast, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "AST",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.ast <- tidy(lm.ast) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "AST",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.ast %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.ast <- means_wide %>%
  left_join(contrast.ast, by = c("Outcome", "Obesity"))

gamma.fit.table(value ~ Cushings + BMI + Cushings:Obesity, ast.data,
                "2x2 ANOVA with Interaction for effects of Obesity and BMI on AST")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on AST

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  3.7106292| 0.4789427|  7.7475435| 0.0000000|
|Cushings              |  0.0938898| 0.6099122|  0.1539398| 0.8778996|
|BMI                   | -0.0083400| 0.0152314| -0.5475525| 0.5849527|
|Cushings:ObesityObese |  1.0031081| 0.8056192|  1.2451392| 0.2153553|


:::
:::


### Blood Pressure

Blood pressure data is in a separate file (cases/NursingStandardVitalSigns.csv and controls/combined_data/NursingStandardVitalSigns.parquet).  We have mean noninvasive blood pressure, as well as systolic and diastolic.  These data, similar to lab results need to be mapped to encounter data 


::: {.cell}

```{.r .cell-code}
bp.data.cases <- read_csv(bp.filename.cases) |>
  left_join(case.encounters.all) |>
  left_join(case.demographics, by="DeID_PatientID") 

bp.data.controls <- read.controls(bp.filename.controls) |>
  left_join(control.encounters.all) |>
  left_join(control.demographics, by="DeID_PatientID") 

bp.results <- bind_rows(harmonise.numeric(bp.data.controls, bp.data.cases) |> mutate(Cushings=0),
          bp.data.cases |> mutate(Cushings=1)) |>  #combined, new column indicating cushings
  mutate(cushings_procedure = ymd(cushings_procedure),
         DeID_AdmitDate = mdy_hm(DeID_AdmitDate)) |> 
  mutate(TimePoint = case_when(cushings_procedure<= DeID_AdmitDate ~ "Before",
                               cushings_procedure > DeID_AdmitDate ~ "After",
                               .default="Unknown")) %>% # defined each encounter as before or after
  mutate(ProcedureFollowUp = cushings_procedure - DeID_AdmitDate) #used to define point between the lab result and the procedure.
```

::: {.cell-output .cell-output-stdout}

```
Coerced control column BPMeanNonInvasive from character to numeric; 53 of 19866876 non-missing values did not parse (e.g. NIBP MAP)
Coerced control column BPDiaNonInvasive from character to numeric; 85 of 59557857 non-missing values did not parse (e.g. 85', 6'6, BP Dias,  , 70?)
Coerced control column BPSysNonInvasive from character to numeric; 84 of 59578643 non-missing values did not parse (e.g. 105-, 104?, 122?, BP Sys,  )
```


:::

```{.r .cell-code}
#filtered out lab results outside of our interval
bp.results.filtered <-
  bp.results |>
  filter(ProcedureFollowUp<procedure.result.interval | is.na(ProcedureFollowUp)) |>
  filter(TimePoint!="After")
  
#filtered out if the age, gender, race, ethnicity was NA for a patient.
bp.data.race.ethnicity.age <-
  bp.results.filtered |>
  filter(!if_any(c(AgeInYears, GenderCode, RaceCode, EthnicityCode), is.na)) |> #removed if they had missing data for age, gender, race or ethnicity
  # The expanded control pool contains 85 controls with GenderName "Unknown",
  # which is a level rather than an NA so the filter above does not catch it.
  # Matching is exact on GenderCode and there are no Unknown cases, so these can
  # never enter a matched set; they are removed here so that the unmatched
  # descriptive tables describe the same population the matching draws from.
  filter(GenderName %in% c("Male", "Female"))

#this is the complete dataset  
bp.data  <-
  bp.data.race.ethnicity.age |>
  mutate(RaceEthnicity = case_when(EthnicityCode=="HL"~"Hispanic or Latino",
                                   RaceCode=="C"~"White",
                                   RaceCode=="AA"~"Black",
                                   RaceCode=="A"~"Asian",
                                   .default="Other")) #defined race/ethnicity categories
```
:::


#### Inclusion and Exclusion for Blood Pressure Data

We began with 856348 controls who had lab data, and **391** cases with Cushing's Disease.

* **Had Laboratory Results**: We also removed 173 lab results from Cushing's patients because they were outside of our acceptable window of 365 days before their procedure.  This eliminated a total of **1** Cushings patients from our dataset.

* **Missing Demographic Data** After filtering out missing demographic data we had 340 cases and 772733 controls with lab results.  The specific pieces of missing information are found here:


::: {.cell}

```{.r .cell-code}
bp.results.filtered |>
  filter(Cushings==1) |> #only for cushings data
  group_by(DeID_PatientID) %>%
  summarise(
    Age_na = sum(is.na(AgeInYears)),
    Gender_na = sum(is.na(GenderCode)),
    Race_na = sum(is.na(RaceCode)),
    Ethnicity_na = sum(is.na(EthnicityCode)),
    Any_na = any(is.na(AgeInYears) | is.na(GenderCode) | is.na(RaceCode) |is.na(EthnicityCode))) |>
  ungroup() |>
    pivot_longer(cols = ends_with("_na"),
                 names_to = "field",
                 values_to = "has_na") |>
  filter(has_na!=0) %>%
  count(field, name = "n_patients_with_NA")-> missing.demographic.summary.bp

library(knitr)
missing.demographic.summary.bp |> arrange(desc(n_patients_with_NA)) |> kable(caption="Summary of exclusions from Cushing's patient pool due to missing demographic data, for blood pressure measures")
```

::: {.cell-output-display}


Table: Summary of exclusions from Cushing's patient pool due to missing demographic data, for blood pressure measures

|field        | n_patients_with_NA|
|:------------|------------------:|
|Any_na       |                 57|
|Ethnicity_na |                 47|
|Race_na      |                 38|
|Gender_na    |                 37|
|Age_na       |                 12|


:::
:::


Our final dataset for blood pressure therefore included **394** Cushing's patients, and we had the ability to draw from **572594** control patients.


#### Blood Pressure Propensity Mapping


::: {.cell}

```{.r .cell-code}
m.out.bp <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = bp.data |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data <- match.data(m.out.bp)

bp.data <- 
  matched_data |>
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  mutate(ObesityIII = if_else(BMI>40, "Class III Obese","All Others"))  |>
  filter(!is.na(Obesity)) |>
  mutate(MAP_imputed = if_else(
    is.na(BPMeanNonInvasive) & !is.na(BPSysNonInvasive) & !is.na(BPDiaNonInvasive),
    (BPSysNonInvasive + 2*BPDiaNonInvasive)/3,
    BPMeanNonInvasive
  ))

# Calculate agreement statistics
map_agreement <- bp.data %>%
  filter(!is.na(BPMeanNonInvasive) & !is.na(BPSysNonInvasive) & !is.na(BPDiaNonInvasive)) %>%
  mutate(MAP_calc = (BPSysNonInvasive + 2*BPDiaNonInvasive)/3,
         difference = BPMeanNonInvasive - MAP_calc) %>%
  summarise(
    mean_diff = round(mean(difference), 2),
    sd_diff = round(sd(difference), 2),
    correlation = round(cor(BPMeanNonInvasive, MAP_calc), 3)
  )

# Count how many will be imputed
n_imputed <- bp.data %>%
  filter(is.na(BPMeanNonInvasive) & !is.na(BPSysNonInvasive) & !is.na(BPDiaNonInvasive)) %>%
  nrow()
```
:::


Mean arterial pressure was directly measured in the majority of cases. When MAP was missing but systolic and diastolic BP were available (n=549), MAP was calculated as (SBP + 2×DBP)/3. The calculated values showed high agreement with measured MAP (r=0.956, mean difference=1.21 ± 4.01 mmHg) in cases where both were available.

#### Mean Arterial Pressure Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
lm.map <- lm(MAP_imputed ~ RaceEthnicity + AgeInYears + GenderName +                     Cushings * Obesity, data = bp.data)

## 1. Adjusted means
emm.map <- emmeans(lm.map, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Mean Arterial Pressure",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.map <- contrast(emmeans(lm.map, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Mean Arterial Pressure",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.map <- tidy(lm.map) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "Mean Arterial Pressure",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.map %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.map <- means_wide %>%
  left_join(contrast.map, by = c("Outcome", "Obesity"))
```
:::



#### Systolic Blood Pressure Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
lm.sbp <- lm(BPSysNonInvasive ~ RaceEthnicity + AgeInYears + GenderName + Cushings * Obesity, data = bp.data)

## 1. Adjusted means
emm.sbp <- emmeans(lm.sbp, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Systolic Blood Pressure",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.sbp <- contrast(emmeans(lm.sbp, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Systolic Blood Pressure",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.sbp <- tidy(lm.sbp) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "Systolic Blood Pressure",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.sbp %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.sbp <- means_wide %>%
  left_join(contrast.sbp, by = c("Outcome", "Obesity"))
```
:::


#### Diastolic Arterial Pressure Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
lm.dbp <- lm(BPDiaNonInvasive ~ RaceEthnicity + AgeInYears + GenderName + Cushings * Obesity, data = bp.data)

## 1. Adjusted means
emm.dbp <- emmeans(lm.dbp, ~ Cushings | Obesity) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Diastolic Blood Pressure",
    Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, Cushings, Mean_CI)

## 2. Within-stratum Cushing–Control difference
contrast.dbp <- contrast(emmeans(lm.dbp, ~ Cushings | Obesity),
                             method = "revpairwise") %>%
  summary(infer = TRUE) %>%
  as.data.frame() %>%
  mutate(
    Outcome = "Diastolic Blood Pressure",
    Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)
  ) %>%
  select(Outcome, Obesity, contrast, Diff_CI, p.value)

## 3. Interaction term
interaction_row.dbp <- tidy(lm.dbp) %>%
  filter(term == "Cushings:ObesityObese") %>%
  mutate(
    Outcome = "Diastolic Blood Pressure",
    Interaction_CI = sprintf("%.2f (%.2f–%.2f)",
                             estimate,
                             estimate - 1.96 * std.error,
                             estimate + 1.96 * std.error)
  ) %>%
  select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.dbp %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.dbp <- means_wide %>%
  left_join(contrast.dbp, by = c("Outcome", "Obesity"))
```
:::


## Summary of Interaction Effects


::: {.cell}

```{.r .cell-code}
create_lm_summary_row <- function(model_name, lm.glucose = NULL, lm.hba1c = NULL, 
                                   lm.alt = NULL, lm.ast = NULL, 
                                   lm.map = NULL, lm.sbp = NULL, lm.dbp = NULL, 
                                   coef_name = NULL) {
  
  # Helper function to extract and format results from a single model
  format_estimate <- function(model, coef_name = NULL) {
    if (is.null(model)) return(NA_character_)

    # The lab outcomes are Gamma GLMs on a log link, so the interaction
    # coefficient is a ratio of ratios rather than a difference in native units.
    # Recover the difference of differences on the response scale instead, which
    # is the same quantity propensity_mapping.qmd reports in Table 3, and keeps
    # every cell of this table in mg/dL, U/L or %.
    #
    # Blood pressure models remain linear, where the coefficient already is the
    # difference of differences, so they take the original path below.
    if (inherits(model, "glm") && stats::family(model)$link != "identity") {
      est <- tryCatch({
        emm <- emmeans::emmeans(model, ~ Cushings | Obesity, regrid = "response")
        dd  <- emmeans::contrast(emmeans::contrast(emm, method = "revpairwise"),
                                 method = "revpairwise", by = NULL)
        as.data.frame(summary(dd, infer = TRUE))
      }, error = function(e) NULL)

      if (is.null(est) || nrow(est) == 0) return(NA_character_)

      lo <- intersect(c("lower.CL","asymp.LCL","LCL"), names(est))[1]
      hi <- intersect(c("upper.CL","asymp.UCL","UCL"), names(est))[1]

      result <- sprintf("%.2f [%.2f, %.2f]", est$estimate[1], est[[lo]][1], est[[hi]][1])
      if (!is.na(est$p.value[1]) && est$p.value[1] < 0.05) result <- paste0(result, "*")
      return(result)
    }

    # Get coefficient summary
    coef_summary <- summary(model)$coefficients
    
    # If coef_name specified, use that row, otherwise use second row (first predictor)
    if (!is.null(coef_name)) {
      if (!coef_name %in% rownames(coef_summary)) return(NA_character_)
      row_idx <- which(rownames(coef_summary) == coef_name)
    } else {
      row_idx <- 2  # Default to first predictor (row 2, since row 1 is intercept)
    }
    
    estimate <- coef_summary[row_idx, "Estimate"]
    se <- coef_summary[row_idx, "Std. Error"]
    p_value <- coef_summary[row_idx, "Pr(>|t|)"]
    
    # Calculate 95% CI
    ci_lower <- estimate - 1.96 * se
    ci_upper <- estimate + 1.96 * se
    
    # Format the string
    result <- sprintf("%.2f [%.2f, %.2f]", estimate, ci_lower, ci_upper)
    
    # Add asterisk if p < 0.05
    if (p_value < 0.05) {
      result <- paste0(result, "*")
    }
    
    return(result)
  }
  
  # Create the row
  tibble(
    `Primary outcome` = model_name,
    Glucose = format_estimate(lm.glucose, coef_name),
    HbA1c = format_estimate(lm.hba1c, coef_name),
    ALT = format_estimate(lm.alt, coef_name),
    AST = format_estimate(lm.ast, coef_name),
    MAP = format_estimate(lm.map, coef_name),
    SBP = format_estimate(lm.sbp, coef_name),
    DBP = format_estimate(lm.dbp, coef_name)
  )
}

row1 <- create_lm_summary_row(
  model_name = "Main Analysis",
  lm.glucose = lm.glucose,
  lm.hba1c = lm.hba1c,
  lm.alt = lm.alt,
  lm.ast = lm.ast,
  lm.map = lm.map,
  lm.sbp = lm.sbp,
  lm.dbp = lm.dbp,
  coef_name = "Cushings:ObesityObese"
)
```
:::


## Alternate Models

### Modifying Covariates

#### Crude models

This includes models with no covariates other than Cushings $\times$ Obesity


::: {.cell}

```{.r .cell-code}
lm.hba1c.crude <- gamma.fit(value ~ Cushings * Obesity, data = hba1c.data )
lm.glucose.crude <- gamma.fit(value ~ Cushings * Obesity, data = glucose.data )
lm.alt.crude <- gamma.fit(value ~ Cushings * Obesity, data = alt.data )
lm.ast.crude <- gamma.fit(value ~ Cushings * Obesity, data = ast.data )
lm.map.crude <- lm(MAP_imputed ~ Cushings * Obesity, data = bp.data )
lm.sbp.crude <- lm(BPSysNonInvasive ~ Cushings * Obesity, data = bp.data )
lm.dbp.crude <- lm(BPDiaNonInvasive ~ Cushings * Obesity, data = bp.data )

crude.models <- create_lm_summary_row(
  model_name = "Unadjusted Models",
  lm.glucose = lm.glucose.crude,
  lm.hba1c = lm.hba1c.crude,
  lm.alt = lm.alt.crude,
  lm.ast = lm.ast.crude,
  lm.map = lm.map.crude,
  lm.sbp = lm.sbp.crude,
  lm.dbp = lm.dbp.crude,
  coef_name = "Cushings:ObesityObese"
)
```
:::


#### Gender adjusted only


::: {.cell}

```{.r .cell-code}
lm.hba1c.gender.only <- gamma.fit(value ~ GenderCode + Cushings * Obesity, data = hba1c.data )
lm.glucose.gender.only <- gamma.fit(value ~ GenderCode + Cushings * Obesity, data = glucose.data )
lm.alt.gender.only <- gamma.fit(value ~ GenderCode + Cushings * Obesity, data = alt.data )
lm.ast.gender.only <- gamma.fit(value ~ GenderCode + Cushings * Obesity, data = ast.data )
lm.map.gender.only <- lm(MAP_imputed ~ GenderCode + Cushings * Obesity, data = bp.data )
lm.sbp.gender.only <- lm(BPSysNonInvasive ~ GenderCode + Cushings * Obesity, data = bp.data )
lm.dbp.gender.only <- lm(BPDiaNonInvasive ~ GenderCode + Cushings * Obesity, data = bp.data )

gender.only.models <- create_lm_summary_row(
  model_name = "Adjusting for Gender Only",
  lm.glucose = lm.glucose.gender.only,
  lm.hba1c = lm.hba1c.gender.only,
  lm.alt = lm.alt.gender.only,
  lm.ast = lm.ast.gender.only,
  lm.map = lm.map.gender.only,
  lm.sbp = lm.sbp.gender.only,
  lm.dbp = lm.dbp.gender.only,
  coef_name = "Cushings:ObesityObese"
)
```
:::


#### Age adjusted only


::: {.cell}

```{.r .cell-code}
lm.hba1c.age.only <- gamma.fit(value ~ AgeInYears + Cushings * Obesity, data = hba1c.data )
lm.glucose.age.only <- gamma.fit(value ~ AgeInYears + Cushings * Obesity, data = glucose.data )
lm.alt.age.only <- gamma.fit(value ~ AgeInYears + Cushings * Obesity, data = alt.data )
lm.ast.age.only <- gamma.fit(value ~ AgeInYears + Cushings * Obesity, data = ast.data )
lm.map.age.only <- lm(MAP_imputed ~ AgeInYears + Cushings * Obesity, data = bp.data )
lm.sbp.age.only <- lm(BPSysNonInvasive ~ AgeInYears + Cushings * Obesity, data = bp.data )
lm.dbp.age.only <- lm(BPDiaNonInvasive ~ AgeInYears + Cushings * Obesity, data = bp.data )

age.only.models <- create_lm_summary_row(
  model_name = "Adjusting for Age Only",
  lm.glucose = lm.glucose.age.only,
  lm.hba1c = lm.hba1c.age.only,
  lm.alt = lm.alt.age.only,
  lm.ast = lm.ast.age.only,
  lm.map = lm.map.age.only,
  lm.sbp = lm.sbp.age.only,
  lm.dbp = lm.dbp.age.only,
  coef_name = "Cushings:ObesityObese"
)
```
:::


#### Race/ethnicity adjusted only


::: {.cell}

```{.r .cell-code}
lm.hba1c.race.only <- gamma.fit(value ~ RaceEthnicity + Cushings * Obesity, data = hba1c.data )
lm.glucose.race.only <- gamma.fit(value ~ RaceEthnicity + Cushings * Obesity, data = glucose.data )
lm.alt.race.only <- gamma.fit(value ~ RaceEthnicity + Cushings * Obesity, data = alt.data )
lm.ast.race.only <- gamma.fit(value ~ RaceEthnicity + Cushings * Obesity, data = ast.data )
lm.map.race.only <- lm(MAP_imputed ~ RaceEthnicity + Cushings * Obesity, data = bp.data )
lm.sbp.race.only <- lm(BPSysNonInvasive ~ RaceEthnicity + Cushings * Obesity, data = bp.data )
lm.dbp.race.only <- lm(BPDiaNonInvasive ~ RaceEthnicity + Cushings * Obesity, data = bp.data )

race.only.models <- create_lm_summary_row(
  model_name = "Adjusting for Race and Ethnicity Only",
  lm.glucose = lm.glucose.race.only,
  lm.hba1c = lm.hba1c.race.only,
  lm.alt = lm.alt.race.only,
  lm.ast = lm.ast.race.only,
  lm.map = lm.map.race.only,
  lm.sbp = lm.sbp.race.only,
  lm.dbp = lm.dbp.race.only,
  coef_name = "Cushings:ObesityObese"
)
```
:::


### Sex Stratified models


::: {.cell}

```{.r .cell-code}
lm.hba1c.m <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = hba1c.data |> filter(GenderCode=="M"))
lm.glucose.m <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = glucose.data |> filter(GenderCode=="M"))
lm.alt.m <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = alt.data |> filter(GenderCode=="M"))
lm.ast.m <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = ast.data |> filter(GenderCode=="M"))
lm.map.m <- lm(MAP_imputed ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(GenderCode=="M"))
lm.sbp.m <- lm(BPSysNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(GenderCode=="M"))
lm.dbp.m <- lm(BPDiaNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(GenderCode=="M"))

males.only <- create_lm_summary_row(
  model_name = "Male Patients",
  lm.glucose = lm.glucose.m,
  lm.hba1c = lm.hba1c.m,
  lm.alt = lm.alt.m,
  lm.ast = lm.ast.m,
  lm.map = lm.map.m,
  lm.sbp = lm.sbp.m,
  lm.dbp = lm.dbp.m,
  coef_name = "Cushings:ObesityObese"
)



lm.hba1c.f <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = hba1c.data |> filter(GenderCode=="F"))
lm.glucose.f <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = glucose.data |> filter(GenderCode=="F"))
lm.alt.f <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = alt.data |> filter(GenderCode=="F"))
lm.ast.f <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = ast.data |> filter(GenderCode=="F"))
lm.map.f <- lm(MAP_imputed ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(GenderCode=="F"))
lm.sbp.f <- lm(BPSysNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(GenderCode=="F"))
lm.dbp.f <- lm(BPDiaNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(GenderCode=="F"))

females.only <- create_lm_summary_row(
  model_name = "Female Patients",
  lm.glucose = lm.glucose.f,
  lm.hba1c = lm.hba1c.f,
  lm.alt = lm.alt.f,
  lm.ast = lm.ast.f,
  lm.map = lm.map.f,
  lm.sbp = lm.sbp.f,
  lm.dbp = lm.dbp.f,
  coef_name = "Cushings:ObesityObese"
)
```
:::


### Different Treatment of BMI

#### BMI after group-based stratification


::: {.cell}

```{.r .cell-code}
lm.hba1c.bmi.within.group <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity + BMI, data = hba1c.data )
lm.glucose.bmi.within.group <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity + BMI, data = glucose.data )
lm.alt.bmi.within.group <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity + BMI, data = alt.data )
lm.ast.bmi.within.group <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity + BMI, data = ast.data )
lm.map.bmi.within.group <- lm(MAP_imputed ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = bp.data )
lm.sbp.bmi.within.group <- lm(BPSysNonInvasive ~ GenderCode + RaceEthnicity + Cushings * Obesity + BMI, data = bp.data )
lm.dbp.bmi.within.group <- lm(BPDiaNonInvasive ~ GenderCode + RaceEthnicity + Cushings * Obesity + BMI, data = bp.data )

bmi.within.group.models <- create_lm_summary_row(
  model_name = "Adjusting for BMI within Group",
  lm.glucose = lm.glucose.bmi.within.group,
  lm.hba1c = lm.hba1c.bmi.within.group,
  lm.alt = lm.alt.bmi.within.group,
  lm.ast = lm.ast.bmi.within.group,
  lm.map = lm.map.bmi.within.group,
  lm.sbp = lm.sbp.bmi.within.group,
  lm.dbp = lm.dbp.bmi.within.group,
  coef_name = "Cushings:ObesityObese"
)
```
:::


#### BMI as linear

In sensitivity analyses modelling BMI as a continuous predictor (linear term or restricted cubic spline), the Cushing's × obesity interaction is summarised on the **obese-minus-lean shift scale** so that it is directly comparable to the dichotomous BMI ≥30 interaction reported elsewhere in Table 4. Specifically, we fit the model `outcome ~ covariates + Cushings * BMI` (or `... * ns(BMI, df = 4)` for the spline version), then contrast predicted outcomes at the mean BMI among participants with BMI ≥30 versus the mean BMI among those with BMI <30. The reported estimate is the difference-in-differences `[Cushings effect at obese-mean BMI] − [Cushings effect at lean-mean BMI]`, which uses the same sign convention as the `Cushings:ObesityObese` coefficient in the dichotomous model (positive = synergy, Cushings effect amplified at higher BMI). Estimates are reported in native outcome units with 95% confidence intervals; `*` indicates `p < 0.05`.


::: {.cell}

```{.r .cell-code}
lm.hba1c.bmi.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * BMI, data = hba1c.data )
lm.glucose.bmi.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * BMI, data = glucose.data )
lm.alt.bmi.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * BMI, data = alt.data )
lm.ast.bmi.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * BMI, data = ast.data )
lm.map.bmi.linear <- lm(MAP_imputed ~ GenderCode + RaceEthnicity + Cushings * BMI, data = bp.data )
lm.sbp.bmi.linear <- lm(BPSysNonInvasive ~ GenderCode + RaceEthnicity + Cushings * BMI, data = bp.data )
lm.dbp.bmi.linear <- lm(BPDiaNonInvasive ~ GenderCode + RaceEthnicity + Cushings * BMI, data = bp.data )


# Unified helper: Cushing's x BMI interaction on the obese-minus-lean scale,
# in native outcome units, signed so positive = synergy. Same sign/scale
# convention as the Cushings:ObesityObese coefficient in the dichotomous model,
# so rows using this helper are directly comparable to the rest of Table 4.
#
# Works for both linear (Cushings * BMI) and spline (Cushings * ns(BMI, df=4))
# models because ref_grid + emmeans handle prediction machinery identically.
library(emmeans)
library(splines)

bmi_interaction_contrast <- function(model, data = NULL) {

  # gamma.fit() returns NULL when a model is not estimable in a given sample;
  # report that as a missing cell rather than aborting the table.
  if (is.null(model)) return(NA_character_)

  if (is.null(data)) data <- model.frame(model)

  # Mean BMI within lean (<30) and obese (>=30) subgroups
  means_bmi <- data %>%
    filter(!is.na(BMI)) %>%
    mutate(obese = BMI >= 30) %>%
    group_by(obese) %>%
    summarise(mean_bmi = mean(BMI), .groups = "drop")

  bmi_lean  <- means_bmi$mean_bmi[!means_bmi$obese]
  bmi_obese <- means_bmi$mean_bmi[ means_bmi$obese]

  # Reference grid at the two BMI anchor points, crossed with Cushings levels
  rg <- ref_grid(
    model,
    data = data,
    at   = list(BMI = c(bmi_lean, bmi_obese)),
    cov.reduce = FALSE
  )

  # regrid to the response scale before contrasting: for a Gamma GLM the linear
  # predictor is on the log scale, and the c(1,-1,-1,1) contrast below would
  # otherwise return a ratio of ratios rather than a difference in native units.
  # For a linear model this is a no-op.
  emm <- emmeans(rg, ~ Cushings * BMI, regrid = "response")

  # Row order of emm: (C=0,lean), (C=0,obese), (C=1,lean), (C=1,obese)
  # Interaction = [(C=1,obese) - (C=0,obese)] - [(C=1,lean) - (C=0,lean)]
  #             = c(1, -1, -1, 1) applied in that row order.
  # Positive estimate = Cushings effect amplified in obese stratum (synergy).
  contr <- contrast(
    emm,
    method = list(
      `Cushings_x_Obesity` = c(1, -1, -1, 1)
    ),
    infer = TRUE
  )

  s <- as.data.frame(summary(contr))

  ci_lower <- intersect(c("lower.CL", "asymp.LCL", "LCL", "lower"), names(s))[1]
  ci_upper <- intersect(c("upper.CL", "asymp.UCL", "UCL", "upper"), names(s))[1]

  sprintf("%.2f [%.2f, %.2f]%s",
          s$estimate,
          s[[ci_lower]],
          s[[ci_upper]],
          ifelse(s$p.value < 0.05, "*", ""))
}

# Sanity check: compare helper output to direct Cushings:BMI coefficient
# scaled by (mean_obese - mean_lean). These should match closely for the
# linear model.
.sanity_lean  <- mean(glucose.data$BMI[glucose.data$BMI <  30], na.rm = TRUE)
.sanity_obese <- mean(glucose.data$BMI[glucose.data$BMI >= 30], na.rm = TRUE)
.sanity_coef  <- coef(lm.glucose.bmi.linear)["Cushings:BMI"]
cat("Direct Cushings:BMI coef * (mean_obese - mean_lean) = ",
    round(.sanity_coef * (.sanity_obese - .sanity_lean), 3), "\n")
```

::: {.cell-output .cell-output-stdout}

```
Direct Cushings:BMI coef * (mean_obese - mean_lean) =  -0.031 
```


:::

```{.r .cell-code}
cat("Helper output for glucose linear model           = ",
    bmi_interaction_contrast(lm.glucose.bmi.linear, data = glucose.data), "\n")
```

::: {.cell-output .cell-output-stdout}

```
Helper output for glucose linear model           =  -0.03 [-0.17, 0.11] 
```


:::

```{.r .cell-code}
bmi.linear.models <- data.frame(
  Glucose = bmi_interaction_contrast(lm.glucose.bmi.linear, data = glucose.data),
  HbA1c   = bmi_interaction_contrast(lm.hba1c.bmi.linear,   data = hba1c.data),
  ALT     = bmi_interaction_contrast(lm.alt.bmi.linear,     data = alt.data),
  AST     = bmi_interaction_contrast(lm.ast.bmi.linear,     data = ast.data),
  MAP     = bmi_interaction_contrast(lm.map.bmi.linear,     data = bp.data),
  SBP     = bmi_interaction_contrast(lm.sbp.bmi.linear,     data = bp.data),
  DBP     = bmi_interaction_contrast(lm.dbp.bmi.linear,     data = bp.data)
)
```
:::


#### BMI as splined nonlinear covariate

Used the splines package.  `ns(BMI, df = 4)` fits a natural (restricted) cubic spline with 4 total degrees of freedom, which places 3 interior knots (by default at the 5th, 50th, and 95th percentiles of BMI) and forces the function to be linear beyond the outermost knots. This creates a smooth, flexible curve that can bend up to three times but remains well-behaved and avoids wild extrapolations at the extremes.

Decades of epidemiological research (Framingham, Nurses’ Health, ARIC, UK Biobank, *etc.*) have repeatedly shown that 4 df are sufficient to capture the true non-linear shapes of BMI with outcomes like diabetes, cardiovascular events, and mortality, without overfitting noise. It reliably reproduces the typical pattern of slowly rising risk at low-to-normal BMI, steepening in the overweight/obese range, and occasional flattening at very high BMI, while keeping confidence intervals honest in the tails where data are sparse. Using fewer df ($\leq$3) often forces an oversimplified shape that misses real curvature, whereas more than 5 df rarely improves fit meaningfully and risks spurious wiggles unless you have thousands of observations.


::: {.cell}

```{.r .cell-code}
library(splines)
lm.hba1c.bmi.non.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = hba1c.data )
lm.glucose.bmi.non.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = glucose.data )
lm.alt.bmi.non.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = alt.data )
lm.ast.bmi.non.linear <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = ast.data )
lm.map.bmi.non.linear <- lm(MAP_imputed ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = bp.data )
lm.sbp.bmi.non.linear <- lm(BPSysNonInvasive ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = bp.data )
lm.dbp.bmi.non.linear <- lm(BPDiaNonInvasive ~ GenderCode + RaceEthnicity + Cushings * ns(BMI, df = 4), data = bp.data )

# Apply the same unified helper defined in the BMI-linear chunk.
# Because the helper uses ref_grid + emmeans, it handles spline models
# transparently. Outputs are on the obese-minus-lean scale in native units,
# directly comparable to the BMI (Linear) row and to the dichotomous rows.
bmi.non.linear.models <- data.frame(
  Glucose = bmi_interaction_contrast(lm.glucose.bmi.non.linear, data = glucose.data),
  HbA1c   = bmi_interaction_contrast(lm.hba1c.bmi.non.linear,   data = hba1c.data),
  ALT     = bmi_interaction_contrast(lm.alt.bmi.non.linear,     data = alt.data),
  AST     = bmi_interaction_contrast(lm.ast.bmi.non.linear,     data = ast.data),
  MAP     = bmi_interaction_contrast(lm.map.bmi.non.linear,     data = bp.data),
  SBP     = bmi_interaction_contrast(lm.sbp.bmi.non.linear,     data = bp.data),
  DBP     = bmi_interaction_contrast(lm.dbp.bmi.non.linear,     data = bp.data)
)
```
:::


#### BMI as categories

##### BMI Class I


::: {.cell}

```{.r .cell-code}
lm.hba1c.ci <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = hba1c.data |> filter(BMI<=35))
lm.glucose.ci <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = glucose.data |> filter(BMI<=35))
lm.alt.ci <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = alt.data |> filter(BMI<=35))
lm.ast.ci <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = ast.data |> filter(BMI<=35))
lm.map.ci <- lm(MAP_imputed ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI<=35))
lm.sbp.ci<- lm(BPSysNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI<=35))
lm.dbp.ci<- lm(BPDiaNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI<=35))

classI.obesity.only <- create_lm_summary_row(
  model_name = "Class I Obesity",
  lm.glucose = lm.glucose.ci,
  lm.hba1c = lm.hba1c.ci,
  lm.alt = lm.alt.ci,
  lm.ast = lm.ast.ci,
  lm.map = lm.map.ci,
  lm.sbp = lm.sbp.ci,
  lm.dbp = lm.dbp.ci,
  coef_name = "Cushings:ObesityObese"
)
```
:::


##### BMI Class II


::: {.cell}

```{.r .cell-code}
lm.hba1c.cii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = hba1c.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))
lm.glucose.cii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = glucose.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))
lm.alt.cii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = alt.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))
lm.ast.cii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = ast.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))
lm.map.cii <- lm(MAP_imputed ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))
lm.sbp.cii<- lm(BPSysNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))
lm.dbp.cii<- lm(BPDiaNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI < 30 | (BMI >= 35 & BMI < 40)))

classII.obesity.only <- create_lm_summary_row(
  model_name = "Class II Obesity",
  lm.glucose = lm.glucose.cii,
  lm.hba1c = lm.hba1c.cii,
  lm.alt = lm.alt.cii,
  lm.ast = lm.ast.cii,
  lm.map = lm.map.cii,
  lm.sbp = lm.sbp.cii,
  lm.dbp = lm.dbp.cii,
  coef_name = "Cushings:ObesityObese"
)
```
:::


##### BMI Class III


::: {.cell}

```{.r .cell-code}
lm.hba1c.ciii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = hba1c.data |> filter(BMI < 30 | BMI >= 40))
lm.glucose.ciii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = glucose.data |> filter(BMI < 30 | BMI >= 40))
lm.alt.ciii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = alt.data |> filter(BMI < 30 | BMI >= 40))
lm.ast.ciii <- gamma.fit(value ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = ast.data |> filter(BMI < 30 | BMI >= 40))
lm.map.ciii <- lm(MAP_imputed ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI < 30 | BMI >= 40))
lm.sbp.ciii<- lm(BPSysNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI < 30 | BMI >= 40))
lm.dbp.ciii<- lm(BPDiaNonInvasive ~ RaceEthnicity + AgeInYears + Cushings * Obesity, data = bp.data |> filter(BMI < 30 | BMI >= 40))

classIII.obesity.only <- create_lm_summary_row(
  model_name = "Class III Obesity",
  lm.glucose = lm.glucose.ciii,
  lm.hba1c = lm.hba1c.ciii,
  lm.alt = lm.alt.ciii,
  lm.ast = lm.ast.ciii,
  lm.map = lm.map.ciii,
  lm.sbp = lm.sbp.ciii,
  lm.dbp = lm.dbp.ciii,
  coef_name = "Cushings:ObesityObese"
)
```
:::



#### Matching Participants by BMI


::: {.cell}

```{.r .cell-code}
m.out.a1c.bmi <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity + BMI, 
                 data = complete.data |> filter(RESULT_CODE %in% c("A1C", "XXA1C", "A1C EX", "X0022")) |> filter(!is.na(BMI)) |> filter(is.finite(BMI)) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data.a1c.bmi <- match.data(m.out.a1c.bmi)

hba1c.data.bmi <- 
  matched_data.a1c.bmi |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  mutate(ObesityIII = if_else(BMI>40, "Class III Obese","All Others"))  |>
  filter(!is.na(Obesity)) 

m.out.glucose.bmi <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity + BMI, 
                 data = complete.data |> filter(RESULT_CODE %in% c("GLUC","GLUC_WB"))|> filter(!is.na(BMI)) |> filter(is.finite(BMI)) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data.glucose.bmi <- match.data(m.out.glucose.bmi)

glucose.data.bmi <- 
  matched_data.glucose.bmi |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  mutate(ObesityIII = if_else(BMI>40, "Class III Obese","All Others"))  |>
  filter(!is.na(Obesity))

m.out.alt.bmi <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity + BMI, 
                 data = complete.data |> filter(RESULT_CODE %in% c("ALT"))|> filter(!is.na(BMI)) |> filter(is.finite(BMI)) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),
                 ratio=fold) # Force exact matches
matched_data.alt.bmi <- match.data(m.out.alt.bmi)

alt.data.bmi <- 
  matched_data.alt.bmi |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  filter(!is.na(Obesity))

m.out.ast.bmi <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity + BMI, 
                 data = complete.data |> filter(RESULT_CODE %in% c("AST"))|> filter(!is.na(BMI)) |> filter(is.finite(BMI)) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),
                 ratio=fold) # Force exact matches
matched_data.ast.bmi <- match.data(m.out.ast.bmi)

ast.data.bmi <- 
  matched_data.ast.bmi |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  filter(!is.na(Obesity))

m.out.bp.bmi <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity + BMI, 
                 data = bp.data |> filter(!is.na(BMI)) |> filter(is.finite(BMI)) |> select(-weights,-distance, -subclass) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

matched_data.bp.bmi <- match.data(m.out.bp.bmi)

bp.data.bmi <- 
  matched_data.bp.bmi |>
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  mutate(ObesityIII = if_else(BMI>40, "Class III Obese","All Others"))  |>
  filter(!is.na(Obesity)) |>
  mutate(MAP_imputed = if_else(
    is.na(BPMeanNonInvasive) & !is.na(BPSysNonInvasive) & !is.na(BPDiaNonInvasive),
    (BPSysNonInvasive + 2*BPDiaNonInvasive)/3,
    BPMeanNonInvasive
  ))

lm.hba1c.bmi.matched <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = hba1c.data.bmi )
lm.glucose.bmi.matched <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = glucose.data.bmi )
lm.alt.bmi.matched <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = alt.data.bmi )
lm.ast.bmi.matched <- gamma.fit(value ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = ast.data.bmi )
lm.map.bmi.matched <- lm(MAP_imputed ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = bp.data.bmi )
lm.sbp.bmi.matched <- lm(BPSysNonInvasive ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = bp.data.bmi )
lm.dbp.bmi.matched <- lm(BPDiaNonInvasive ~ GenderCode + RaceEthnicity + Cushings * Obesity, data = bp.data.bmi )

bmi.matched.models <- create_lm_summary_row(
  model_name = "Matching for BMI",
  lm.glucose = lm.glucose.bmi.matched,
  lm.hba1c = lm.hba1c.bmi.matched,
  lm.alt = lm.alt.bmi.matched,
  lm.ast = lm.ast.bmi.matched,
  lm.map = lm.map.bmi.matched,
  lm.sbp = lm.sbp.bmi.matched,
  lm.dbp = lm.dbp.bmi.matched,
  coef_name = "Cushings:ObesityObese"
)
```
:::



## Summary of Sensitivity Analyses


::: {.cell}

```{.r .cell-code}
summary.sensitivity.data <- bind_rows(row1,
                                      crude.models,
                                      age.only.models, 
                                      gender.only.models, 
                                      race.only.models, 
                                      males.only, 
                                      females.only,
                                      bmi.within.group.models,
                                      bmi.linear.models     |> mutate(`Primary outcome` = "BMI (Linear, obese-lean shift)"),
                                      bmi.non.linear.models |> mutate(`Primary outcome` = "BMI (Spline ns df=4, obese-lean shift)"),
                                      bmi.matched.models,
                                      classI.obesity.only,
                                      classII.obesity.only,
                                      classIII.obesity.only
                                      ) |>
  rename(Model = `Primary outcome`)

library(kableExtra)
summary.sensitivity.data |>
  kable(caption="Summary of sensitivity analyses") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Summary of sensitivity analyses</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Model </th>
   <th style="text-align:left;"> Glucose </th>
   <th style="text-align:left;"> HbA1c </th>
   <th style="text-align:left;"> ALT </th>
   <th style="text-align:left;"> AST </th>
   <th style="text-align:left;"> MAP </th>
   <th style="text-align:left;"> SBP </th>
   <th style="text-align:left;"> DBP </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Main Analysis </td>
   <td style="text-align:left;"> 10.31 [-18.60, 39.22] </td>
   <td style="text-align:left;"> 0.97 [-2.57, 4.51] </td>
   <td style="text-align:left;"> -20.47 [-241.57, 200.63] </td>
   <td style="text-align:left;"> 90.12 [-62.69, 242.93] </td>
   <td style="text-align:left;"> 1.40 [-7.93, 10.74] </td>
   <td style="text-align:left;"> -0.19 [-14.58, 14.20] </td>
   <td style="text-align:left;"> 2.80 [-5.31, 10.91] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Unadjusted Models </td>
   <td style="text-align:left;"> 6.47 [-22.26, 35.19] </td>
   <td style="text-align:left;"> 0.89 [-2.54, 4.32] </td>
   <td style="text-align:left;"> -11.55 [-199.34, 176.23] </td>
   <td style="text-align:left;"> 48.87 [-49.41, 147.14] </td>
   <td style="text-align:left;"> 0.15 [-9.25, 9.54] </td>
   <td style="text-align:left;"> -2.90 [-17.71, 11.91] </td>
   <td style="text-align:left;"> 2.23 [-5.93, 10.39] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Adjusting for Age Only </td>
   <td style="text-align:left;"> 10.15 [-17.91, 38.21] </td>
   <td style="text-align:left;"> 0.97 [-2.57, 4.51] </td>
   <td style="text-align:left;"> -21.76 [-198.58, 155.07] </td>
   <td style="text-align:left;"> 48.31 [-50.16, 146.78] </td>
   <td style="text-align:left;"> 0.51 [-8.86, 9.88] </td>
   <td style="text-align:left;"> -1.34 [-15.73, 13.05] </td>
   <td style="text-align:left;"> 2.00 [-6.15, 10.16] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Adjusting for Gender Only </td>
   <td style="text-align:left;"> 7.04 [-22.08, 36.16] </td>
   <td style="text-align:left;"> 0.89 [-2.54, 4.32] </td>
   <td style="text-align:left;"> -9.07 [-215.10, 196.96] </td>
   <td style="text-align:left;"> 75.04 [-61.59, 211.66] </td>
   <td style="text-align:left;"> 0.84 [-8.48, 10.17] </td>
   <td style="text-align:left;"> -1.97 [-16.71, 12.77] </td>
   <td style="text-align:left;"> 2.82 [-5.28, 10.93] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Adjusting for Race and Ethnicity Only </td>
   <td style="text-align:left;"> 6.59 [-21.71, 34.89] </td>
   <td style="text-align:left;"> 0.89 [-2.54, 4.32] </td>
   <td style="text-align:left;"> -15.90 [-224.39, 192.58] </td>
   <td style="text-align:left;"> 53.29 [-52.21, 158.80] </td>
   <td style="text-align:left;"> 0.13 [-9.28, 9.55] </td>
   <td style="text-align:left;"> -3.14 [-17.99, 11.70] </td>
   <td style="text-align:left;"> 2.35 [-5.81, 10.51] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Male Patients </td>
   <td style="text-align:left;"> 39.64 [-30.62, 109.89] </td>
   <td style="text-align:left;"> NA </td>
   <td style="text-align:left;"> NA [NA, NA] </td>
   <td style="text-align:left;"> NA [NA, NA] </td>
   <td style="text-align:left;"> 13.61 [-7.38, 34.60] </td>
   <td style="text-align:left;"> 21.92 [-10.42, 54.25] </td>
   <td style="text-align:left;"> 8.20 [-10.54, 26.95] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female Patients </td>
   <td style="text-align:left;"> 7.23 [-25.51, 39.97] </td>
   <td style="text-align:left;"> 0.97 [-2.57, 4.51] </td>
   <td style="text-align:left;"> -21.76 [-239.08, 195.55] </td>
   <td style="text-align:left;"> 48.81 [-41.30, 138.92] </td>
   <td style="text-align:left;"> -0.75 [-11.28, 9.77] </td>
   <td style="text-align:left;"> -4.66 [-20.94, 11.62] </td>
   <td style="text-align:left;"> 2.21 [-6.92, 11.33] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Adjusting for BMI within Group </td>
   <td style="text-align:left;"> 2.83 [-25.47, 31.12] </td>
   <td style="text-align:left;"> 0.97 [-2.58, 4.52] </td>
   <td style="text-align:left;"> 53.01 [-227.03, 333.05] </td>
   <td style="text-align:left;"> 119.80 [-61.56, 301.16] </td>
   <td style="text-align:left;"> 0.98 [-8.38, 10.34] </td>
   <td style="text-align:left;"> -3.64 [-18.25, 10.97] </td>
   <td style="text-align:left;"> 2.79 [-5.33, 10.91] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI (Linear, obese-lean shift) </td>
   <td style="text-align:left;"> -0.03 [-0.17, 0.11] </td>
   <td style="text-align:left;"> 0.20 [-0.22, 0.62] </td>
   <td style="text-align:left;"> 0.15 [-1.45, 1.74] </td>
   <td style="text-align:left;"> 0.87 [-0.10, 1.84] </td>
   <td style="text-align:left;"> -4.04 [-9.60, 1.53] </td>
   <td style="text-align:left;"> -7.27 [-16.01, 1.46] </td>
   <td style="text-align:left;"> -1.62 [-6.48, 3.23] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI (Spline ns df=4, obese-lean shift) </td>
   <td style="text-align:left;"> 0.08 [-0.25, 0.41] </td>
   <td style="text-align:left;"> NA [NA, NA]NA </td>
   <td style="text-align:left;"> -1.94 [-4.83, 0.94] </td>
   <td style="text-align:left;"> -0.47 [-2.45, 1.51] </td>
   <td style="text-align:left;"> 8.84 [-4.61, 22.28] </td>
   <td style="text-align:left;"> 6.50 [-14.68, 27.69] </td>
   <td style="text-align:left;"> 9.35 [-2.36, 21.07] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Matching for BMI </td>
   <td style="text-align:left;"> 11.11 [-15.71, 37.92] </td>
   <td style="text-align:left;"> 1.08 [-2.04, 4.20] </td>
   <td style="text-align:left;"> 10.61 [-101.27, 122.50] </td>
   <td style="text-align:left;"> 48.44 [-11.59, 108.46] </td>
   <td style="text-align:left;"> 0.98 [-8.38, 10.34] </td>
   <td style="text-align:left;"> -2.00 [-16.78, 12.79] </td>
   <td style="text-align:left;"> 3.06 [-5.05, 11.17] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Class I Obesity </td>
   <td style="text-align:left;"> -3.41 [-32.36, 25.54] </td>
   <td style="text-align:left;"> NA [NA, NA] </td>
   <td style="text-align:left;"> -151.03 [-308.79, 6.73] </td>
   <td style="text-align:left;"> -22.39 [-124.11, 79.32] </td>
   <td style="text-align:left;"> 5.79 [-5.36, 16.94] </td>
   <td style="text-align:left;"> 6.45 [-10.22, 23.12] </td>
   <td style="text-align:left;"> 5.78 [-3.99, 15.55] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Class II Obesity </td>
   <td style="text-align:left;"> 30.93 [-20.92, 82.77] </td>
   <td style="text-align:left;"> 0.70 [-1.94, 3.35] </td>
   <td style="text-align:left;"> -60.07 [-152.83, 32.69] </td>
   <td style="text-align:left;"> 5.14 [-57.52, 67.79] </td>
   <td style="text-align:left;"> 8.08 [-8.47, 24.62] </td>
   <td style="text-align:left;"> 7.87 [-17.43, 33.16] </td>
   <td style="text-align:left;"> 7.17 [-7.29, 21.64] </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Class III Obesity </td>
   <td style="text-align:left;"> 11.95 [-20.48, 44.39] </td>
   <td style="text-align:left;"> 3.35 [0.26, 6.44]* </td>
   <td style="text-align:left;"> 83.77 [-97.98, 265.52] </td>
   <td style="text-align:left;"> 170.61 [-111.36, 452.57] </td>
   <td style="text-align:left;"> -6.28 [-17.97, 5.41] </td>
   <td style="text-align:left;"> -11.88 [-29.51, 5.75] </td>
   <td style="text-align:left;"> -2.26 [-12.45, 7.92] </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
summary.sensitivity.data |> write_csv("Sensitivity Analyses.csv")
```
:::


Changes in matching
- n = 1:1, 1:5
- match by calendar year, not possible with existing data (recency bias)
- imputed missing data
- NB You should avoid imputing HbA1c because its missingness is plausibly missing not at random (MNAR): clinicians order HbA1c selectively when they suspect hyperglycaemia or known diabetes, so the probability a value is observed is directly related to the (unobserved) true HbA1c. Imputing under a MAR assumption will therefore produce biased estimates (and with only ~20 observed cases the imputations will be highly unstable), so treat HbA1c as a complete-case outcome or, if you must address missingness, use explicit MNAR sensitivity models (e.g., pattern-mixture or selection models) and report how much those assumptions would need to change to alter your conclusions.
- Gender term
- Stratified by adrenal/pituitary
- Including "non-treated"

## Session Information


::: {.cell}

```{.r .cell-code}
sessionInfo()
```

::: {.cell-output .cell-output-stdout}

```
R version 4.5.1 (2025-06-13)
Platform: x86_64-conda-linux-gnu
Running under: Red Hat Enterprise Linux 8.10 (Ootpa)

Matrix products: default
BLAS/LAPACK: /home/davebrid/.conda/envs/quarto-cushings/lib/libopenblasp-r0.3.30.so;  LAPACK version 3.12.0

locale:
 [1] LC_CTYPE=en_US.UTF-8       LC_NUMERIC=C              
 [3] LC_TIME=en_US.UTF-8        LC_COLLATE=en_US.UTF-8    
 [5] LC_MONETARY=en_US.UTF-8    LC_MESSAGES=en_US.UTF-8   
 [7] LC_PAPER=en_US.UTF-8       LC_NAME=C                 
 [9] LC_ADDRESS=C               LC_TELEPHONE=C            
[11] LC_MEASUREMENT=en_US.UTF-8 LC_IDENTIFICATION=C       

time zone: America/Detroit
tzcode source: system (glibc)

attached base packages:
[1] splines   stats     graphics  grDevices utils     datasets  methods  
[8] base     

other attached packages:
 [1] kableExtra_1.4.1 emmeans_2.0.4    MatchIt_4.7.2    knitr_1.51      
 [5] duckdb_1.5.5     DBI_1.3.0        broom_1.0.13     lubridate_1.9.5 
 [9] forcats_1.0.1    stringr_1.6.0    dplyr_1.2.1      purrr_1.2.2     
[13] readr_2.2.0      tidyr_1.3.2      tibble_3.3.1     ggplot2_4.0.3   
[17] tidyverse_2.0.0 

loaded via a namespace (and not attached):
 [1] generics_0.1.4     xml2_1.5.1         stringi_1.8.7      hms_1.1.4         
 [5] digest_0.6.39      magrittr_2.0.5     estimability_2.0.0 evaluate_1.0.5    
 [9] grid_4.5.1         timechange_0.4.0   RColorBrewer_1.1-3 mvtnorm_1.4-2     
[13] fastmap_1.2.0      jsonlite_2.0.0     backports_1.5.1    viridisLite_0.4.3 
[17] scales_1.4.0       textshaping_1.0.3  cli_3.6.6          rlang_1.3.0       
[21] chk_0.10.0         crayon_1.5.3       bit64_4.8.2        withr_3.0.3       
[25] yaml_2.3.12        tools_4.5.1        parallel_4.5.1     tzdb_0.5.0        
[29] vctrs_0.7.3        R6_2.6.1           lifecycle_1.0.5    bit_4.6.0         
[33] vroom_1.7.1        pkgconfig_2.0.3    pillar_1.11.1      gtable_0.3.6      
[37] glue_1.8.1         Rcpp_1.1.2         systemfonts_1.3.1  xfun_0.60         
[41] tidyselect_1.2.1   rstudioapi_0.19.0  farver_2.1.2       htmltools_0.5.9   
[45] svglite_2.2.2      rmarkdown_2.31     compiler_4.5.1     S7_0.2.2          
```


:::
:::

