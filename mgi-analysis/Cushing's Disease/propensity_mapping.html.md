---
title: "Propensity Mapped Comparison Between Cases and Controls"
author: "Dave Bridges and Trey Carr"
date: "April 9, 2025"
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

# color_scheme holds two colours, so scale_*_manual(values = color_scheme)
# aborts with "Insufficient values in manual scale" as soon as a mapped variable
# has more than two levels.  That is easy to hit now: the expanded control pool
# contains categories the cases do not have, and a single such plot takes down
# the whole render.
#
# These interpolate between the same two colours for however many levels are
# present.  colorRampPalette returns its endpoints unchanged for n = 2, so every
# existing two-level figure is byte-identical to before.
umich.palette <- function(n) grDevices::colorRampPalette(color_scheme)(max(n, 1))

scale_fill_umich <- function(...) {
  ggplot2::discrete_scale(aesthetics = "fill", palette = umich.palette, ...)
}

scale_color_umich <- function(...) {
  ggplot2::discrete_scale(aesthetics = "colour", palette = umich.palette, ...)
}
```
:::


## Purpose

To create a propensity mapped subgroup for lab results.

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

# Chi-squared test for equal proportions of males and females within a sample.
#
# Restricted to Male and Female deliberately.  The expanded control pool has a
# third GenderName level ("Unknown", 85 of 948,345 controls) which the cases do
# not have.  Including it would test against equal thirds, which is not the
# stated hypothesis and is not what the published analysis did; the previous
# hardcoded p=c(0.5,0.5) assumed two categories throughout.  Any other level is
# dropped from the test and reported in the caption rather than passed silently.
#
# Counts are recovered from the formatted summary tables ("123 (45.67%)").  That
# parsing is fragile, so a sample that ends up with fewer than two usable
# categories reports the problem instead of aborting the render -- previously
# stats::chisq.test() failed with "'x' must at least have 2 elements" and took
# the whole document down with it.
#
# With `p` omitted the test is against equal proportions, which is identical to
# p=c(0.5,0.5) for two categories, so published values are unchanged.
# stats:: is explicit because janitor masks chisq.test.
gender.chisq <- function(summary.gender, caption,
                         gender.levels = c("Male", "Female")) {
  parsed <- summary.gender |>
    mutate(n = as.numeric(str_remove_all(str_extract(`Cushing's`, "^[0-9,]+"), ",")))

  counts  <- parsed |> filter(Group %in% gender.levels, !is.na(n))
  dropped <- setdiff(parsed$Group, counts$Group)

  note <- if (length(dropped) > 0) {
    sprintf(" Excluded from the test: %s.", paste(dropped, collapse = ", "))
  } else ""

  if (nrow(counts) < 2) {
    parsed |>
      kable(caption = paste0(caption,
                             " -- NOT RUN: fewer than two of ",
                             paste(gender.levels, collapse = "/"),
                             " present with parseable counts.", note)) |>
      kable_styling(full_width = FALSE, position = "center")
  } else {
    stats::chisq.test(x = counts$n) |>
      tidy() |>
      kable(caption = paste0(caption, note), digits = c(1, 99, 1, 1)) |>
      kable_styling(full_width = FALSE, position = "center")
  }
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
  # Coerce whenever one arm parsed a column as text and the other as numeric.
  # The control side is the usual offender, because a single non-numeric token
  # in any one of the 14 pulls widens the whole union to VARCHAR -- but the
  # check is symmetric so the mirror image cannot slip through either.
  mismatched <- shared[vapply(shared,
                              function(n) is.character(control.data[[n]]) &&
                                          (is.numeric(case.data[[n]]) ||
                                           inherits(case.data[[n]], "integer")),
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

# Biologically implausible BMI measurements are set to NA.
#
# Bounds of 11-70 kg/m2 are the filter used by Buta et al, reported in Table 1 of
#   Evans R, Burns J, Damschroder L, Annis A, Freitag MB, Raffa S, Wiitala W.
#   Deriving weight from big data: comparison of body weight measurement-cleaning
#   algorithms. JMIR Med Inform. 2022;10(3):e30328. doi:10.2196/30328
# That review compared weight-cleaning algorithms applied to VHA electronic
# health record data and found that simple cutoff filters performed comparably
# to substantially more complex SD-based and mixed-model approaches.  Evans'
# own headline recommendation is expressed as weight (34-318 kg) rather than
# BMI; EncounterAnthropometricsBMI carries weight and height as well, so that
# rule could be applied instead or in addition if wanted.
#
# Two properties matter here.  The filter is applied per measurement, not per
# patient: a patient with one bad weight entry keeps their other encounters.
# And it is applied identically to cases and controls, so it cannot introduce
# differential misclassification between the groups being compared.
#
# The value is set to NA rather than the row being dropped, so that an
# implausible anthropometric reading does not also discard the lab result or
# blood pressure recorded at the same encounter.  Downstream, Obesity is derived
# from BMI and rows with a missing Obesity are already excluded.
# Collapse to one row per patient, keeping their most recent qualifying
# encounter.  Every matchit() call below is given data that has already passed
# through this, so matching happens at the patient level rather than the
# lab-result level.
#
# Previously the collapse happened *after* matching, which had three
# consequences.  ratio = fold selected 10 control rows per case row, so a case
# contributing 10 lab results drew 10x more controls than one contributing a
# single result.  The exact matching on GenderCode and RaceEthnicity was
# enforced on rows, so the balance did not survive the collapse to patients --
# published Table 1 shows 81.81% vs 79.94% female for variables that were
# supposedly matched exactly.  And filter(!is.na(Obesity)) ran after matching,
# silently discarding matched controls and breaking the intended ratio.
#
# Doing it first means `fold` is the number of matched control *patients* per
# case, exact-matched covariates are identical between groups by construction,
# and every matched control has a usable BMI.
#
# The post-matching arrange/distinct/Obesity/filter blocks further down are left
# in place: they are idempotent once the input is already one row per patient.
# Lab results are not always a bare number.  Around 44,000 are censored at an
# assay limit ("<7", ">3300") and a further ~45,000 are not results at all
# ("SEE BELOW", "FOOTNOTE", "[REDACTED]", "See Comment").
#
# as.numeric() turned all of these into NA, which silently discarded the
# censored ones -- including every ALT above 3300 and every AST above 6000, i.e.
# the most extreme liver injury in the cohort.  Dropping precisely the largest
# values biases the case-control comparison toward the null.
#
# Censored values are therefore substituted with their reported limit: "<7"
# becomes 7 and ">3300" becomes 3300.  This is conservative in the direction
# that matters -- it shrinks extreme values toward the centre, so any ALT or AST
# difference it produces is an underestimate rather than an artefact.  Text that
# is not a result still becomes NA and is excluded.
parse.lab.value <- function(x) {
  x     <- trimws(as.character(x))
  num   <- suppressWarnings(as.numeric(x))
  bound <- suppressWarnings(as.numeric(sub("^[<>][[:space:]]*", "", x)))
  censored <- is.na(num) & grepl("^[<>][[:space:]]*[0-9.]+$", x)
  ifelse(censored, bound, num)
}

one.row.per.patient <- function(data) {
  if ("VALUE" %in% names(data)) {
    data <- data |> mutate(value = parse.lab.value(VALUE))
  }
  data |>
    # Restrict to encounters with a usable BMI *before* choosing one, so that a
    # patient whose most recent visit has no recorded BMI contributes an earlier
    # visit rather than being dropped.  Filtering after the choice discarded
    # patients unnecessarily -- it removed all Asian cases on the first attempt.
    filter(!is.na(BMI)) |>
    arrange(desc(DeID_AdmitDate)) |>          # most recent qualifying encounter first
    distinct(DeID_PatientID, .keep_all = TRUE) |>
    mutate(Obesity    = if_else(BMI > 30, "Obese", "Non-Obese"),
           ObesityIII = if_else(BMI > 40, "Class III Obese", "All Others")) |>
    filter(!is.na(Obesity))
}

# --- Modelling the lab outcomes -------------------------------------------
#
# The lab analytes are strictly positive and right-skewed, and a Gaussian linear
# model on them produced impossible results: adjusted mean ALT of 54.97
# (-2.49 - 112.44).  A negative lower bound for an enzyme concentration means
# the model is misspecified, not that the data are odd.
#
# These are fitted as Gamma GLMs with a log link, which respects positivity and
# lets the variance grow with the mean, instead of excluding extreme values.
# Filtering was considered and rejected: with only a few hundred cases, a
# genuinely high ALT is signal rather than noise, and there is no technical
# ceiling for these assays that would justify a cutoff.
#
# Contrasts are taken after regrid("response"), so they remain *differences* in
# the original units (mg/dL, U/L, %) and stay comparable to the published
# Table 3, rather than becoming ratios as a log-transformed outcome would give.
#
# The interaction is likewise computed as a difference of differences on the
# response scale.  It cannot be read off the model coefficient any more: under a
# log link that coefficient is a ratio of ratios, and reporting it in the same
# column as before would silently change the units of the estimate.

# emmeans names its estimate column "emmean" for a linear model but "response"
# once a log link has been regridded; normalise so the formatting below is the
# same for both.
normalise.emmean <- function(x) {
  x <- as.data.frame(x)
  names(x)[names(x) %in% c("response", "rate")] <- "emmean"

  # emmeans names its confidence limits for the kind of inference it used:
  # lower.CL/upper.CL when the test has finite degrees of freedom, and
  # asymp.LCL/asymp.UCL when it is asymptotic.  A GLM, and especially a contrast
  # of contrasts on one, gives the asymptotic form, so the names are normalised
  # here rather than assumed -- referring to lower.CL directly failed with
  # "object 'lower.CL' not found".
  lo <- intersect(c("lower.CL", "asymp.LCL", "LCL", "lower"), names(x))[1]
  hi <- intersect(c("upper.CL", "asymp.UCL", "UCL", "upper"), names(x))[1]
  if (!is.na(lo)) names(x)[names(x) == lo] <- "lower.CL"
  if (!is.na(hi)) names(x)[names(x) == hi] <- "upper.CL"

  x
}

adjusted.means <- function(model, outcome) {
  emmeans(model, ~ Cushings | Obesity, regrid = "response") |>
    normalise.emmean() |>
    mutate(Outcome = outcome,
           Mean_CI = sprintf("%.2f (%.2f–%.2f)", emmean, lower.CL, upper.CL)) |>
    select(Outcome, Obesity, Cushings, Mean_CI)
}

stratum.contrasts <- function(model, outcome) {
  contrast(emmeans(model, ~ Cushings | Obesity, regrid = "response"),
           method = "revpairwise") |>
    summary(infer = TRUE) |>
    normalise.emmean() |>
    mutate(Outcome = outcome,
           Diff_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)) |>
    select(Outcome, Obesity, contrast, Diff_CI, p.value)
}

# Difference of differences on the response scale: (Cushing - Control | Obese)
# minus (Cushing - Control | Non-Obese).
interaction.row <- function(model, outcome) {
  within.stratum <- contrast(emmeans(model, ~ Cushings | Obesity, regrid = "response"),
                             method = "revpairwise")

  contrast(within.stratum, method = "revpairwise", by = NULL) |>
    summary(infer = TRUE) |>
    normalise.emmean() |>
    mutate(Outcome        = outcome,
           term           = "Cushings:ObesityObese",
           std.error      = SE,
           statistic      = estimate / SE,
           Interaction_CI = sprintf("%.2f (%.2f–%.2f)", estimate, lower.CL, upper.CL)) |>
    select(Outcome, term, estimate, std.error, statistic, p.value, Interaction_CI)
}

# Fits the adjusted outcome model, dropping covariates that are constant within
# this analyte's matched sample.
#
# The smaller analytes are homogeneous: the HbA1c and LDL-C subsets are almost
# entirely White, and because matching is exact on RaceEthnicity the matched
# controls inherit that.  A covariate with one level carries no information and
# makes model.matrix() fail outright with "contrasts can be applied only to
# factors with 2 or more levels", which aborts the whole render.
#
# Dropping it changes the adjustment set for that outcome, so it is reported in
# the document rather than done quietly.
#
# Levels are counted on the complete cases, because those are the rows lm() and
# glm() actually fit.  Counting on the whole data frame let a covariate through
# that had two levels overall but only one among rows with a usable outcome.
#
# family = NULL fits an ordinary linear model.  The blood pressure outcomes use
# that: they are approximately normal and were always modelled linearly, so only
# the covariate handling is shared with the lab outcomes, not the Gamma family.
fit.outcome.model <- function(data, response, covariates, label,
                              family = Gamma(link = "log")) {
  data <- data[complete.cases(data[, c(response, covariates, "Cushings", "Obesity")]), ,
               drop = FALSE]
  informative <- function(v) length(unique(data[[v]])) > 1

  for (v in c("Cushings", "Obesity")) {
    if (!informative(v)) {
      stop(sprintf("%s: '%s' has a single level in this sample, so the Cushings x Obesity interaction is not estimable.",
                   label, v))
    }
  }

  usable  <- covariates[vapply(covariates, informative, logical(1))]
  dropped <- setdiff(covariates, usable)

  if (length(dropped) > 0) {
    cat(sprintf("%s: %s constant within this matched sample and dropped from the adjusted model (n = %s)\n",
                label, paste(dropped, collapse = ", "), format(nrow(data), big.mark = ",")))
  }

  model.formula <- reformulate(c(usable, "Cushings * Obesity"), response = response)
  if (is.null(family)) return(lm(model.formula, data = data))
  glm(model.formula, family = family, data = data)
}

# Gamma requires strictly positive outcomes.  A recorded value of zero for these
# analytes is an assay artefact rather than a measurement, but it is reported
# rather than dropped silently.
positive.values <- function(data, label) {
  n.bad <- sum(!is.na(data$value) & data$value <= 0)
  if (n.bad > 0) {
    cat(sprintf("%s: %s of %s values were <= 0 and excluded (Gamma GLM requires positive outcomes)\n",
                label, format(n.bad, big.mark = ","),
                format(sum(!is.na(data$value)), big.mark = ",")))
  }
  data |> filter(is.na(value) | value > 0)
}

bmi.lower <- 11
bmi.upper <- 70

# How far a BMI measurement may be carried forward to an encounter where none
# was recorded.  BMI is measured at only a minority of encounters, so without
# this a lab result is usable only if a weight happened to be taken at the same
# visit -- which discards most results and, worse, is unlikely to be unrelated
# to why the patient was seen.
#
# 365 days matches procedure.result.interval, so the BMI and the lab result come
# from the same clinical window.
bmi.carry.forward.days <- 365

# Attaches a BMI to every encounter using the most recent plausible measurement
# recorded at or before it, within bmi.carry.forward.days.
#
# The carry is backward only.  A later BMI is never used, because for a case
# that measurement could postdate the procedure and would describe treated
# rather than active disease.
#
# Implemented as a DuckDB ASOF join: at 205M control encounters this is not
# feasible as an in-memory rolling join, and the same SQL is used for cases so
# that both arms are processed identically.
bmi.filled.encounters <- function(encounter.source, bmi.source, label) {
  admit.expr <- "COALESCE(TRY_CAST(DeID_AdmitDate AS DATE),
                          TRY_CAST(strptime(CAST(DeID_AdmitDate AS VARCHAR), '%m/%d/%Y %H:%M') AS DATE))"

  filled <- dbGetQuery(controls.con, sprintf("
    WITH enc AS (
      SELECT DeID_PatientID, DeID_EncounterID, %s AS admit FROM %s),
    bmi AS (
      SELECT DeID_PatientID, DeID_EncounterID,
             CASE WHEN TRY_CAST(BMI AS DOUBLE) BETWEEN %g AND %g
                  THEN TRY_CAST(BMI AS DOUBLE) END AS BMI,
             TRY_CAST(BMI AS DOUBLE) AS BMI_raw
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

  implausible <- dbGetQuery(controls.con, sprintf("
    SELECT count(*) FILTER (WHERE TRY_CAST(BMI AS DOUBLE) IS NOT NULL) AS measured,
           count(*) FILTER (WHERE TRY_CAST(BMI AS DOUBLE) IS NOT NULL
                              AND TRY_CAST(BMI AS DOUBLE) NOT BETWEEN %g AND %g) AS implausible
    FROM %s", bmi.lower, bmi.upper, bmi.source))

  cat(sprintf("%s: %s of %s recorded BMI values were outside %g-%g kg/m2 and discarded (%.3f%%)\n",
              label, format(implausible$implausible, big.mark = ","),
              format(implausible$measured, big.mark = ","),
              bmi.lower, bmi.upper,
              100 * implausible$implausible / max(implausible$measured, 1)))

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
Cases: 22 of 7,845 recorded BMI values were outside 11-70 kg/m2 and discarded (0.280%)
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
Controls: 226,465 of 98,156,844 recorded BMI values were outside 11-70 kg/m2 and discarded (0.231%)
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
Ncells  215388005 11503.0  431152317 23026.1  215937395 11532.4
Vcells 4647137957 35454.9 8282949134 63193.9 8272572836 63114.8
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
  # TimePoint describes the LAB relative to the procedure.  The previous coding
  # was inverted: it assigned "Before" when cushings_procedure <= DeID_AdmitDate,
  # i.e. when the lab came AFTER the procedure, and the filter below then kept
  # exactly those rows.  The analysis therefore ran on post-treatment labs while
  # the methods described pre-procedure ones, and ProcedureFollowUp was always
  # negative so the 365-day window never excluded anything.
  mutate(TimePoint = case_when(DeID_AdmitDate <  cushings_procedure ~ "Before",
                               DeID_AdmitDate >= cushings_procedure ~ "After",
                               .default="Unknown")) %>% # lab before or after the procedure
  # positive = this many days BEFORE the procedure
  mutate(ProcedureFollowUp = as.numeric(difftime(cushings_procedure,
                                                 as_date(DeID_AdmitDate),
                                                 units = "days")))

#filtered out lab results outside of our interval
lab.results.filtered <-
  lab.results |>
  # keep pre-procedure labs within the window; controls have no procedure date
  # (TimePoint "Unknown", ProcedureFollowUp NA) and are all retained
  filter(TimePoint != "After") |>
  filter(is.na(ProcedureFollowUp) |
           (ProcedureFollowUp > 0 & ProcedureFollowUp <= procedure.result.interval))
  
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

# LDL-C is already excluded from the summary tables because it has too few
# cases, and after the BMI carry-forward and the positivity requirement it can
# have none at all -- at which point matchit() fails outright with "the
# treatment must be a binary variable" and takes the render with it.
#
# The LDL-C chunks are therefore conditional on there being enough cases to
# analyse.  The count is reported either way so its absence is visible rather
# than silent.
ldl.min.cases <- 10

# The pool is built once here and reused by the LDL-C chunks below, so the
# decision to run them is made on exactly the data matchit() would receive.
# Deriving the flag separately risked the two disagreeing -- which is precisely
# what happened: a case count computed from complete.data said the section was
# analysable while the collapsed pool contained no cases at all.
ldl.pool <-
  complete.data |>
  filter(RESULT_CODE %in% c("LDLC","DLDL")) |>
  one.row.per.patient()

ldl.case.count <- sum(ldl.pool$Cushings == 1, na.rm = TRUE)
ldl.analysable <- ldl.case.count >= ldl.min.cases &&
                  n_distinct(ldl.pool$Cushings) > 1

cat(sprintf("LDL-C: %d Cushing's patients have a usable LDL-C result with a BMI; %s (minimum %d)\n",
            ldl.case.count,
            if (ldl.analysable) "the LDL-C section will be run" else "the LDL-C section will be skipped",
            ldl.min.cases))
```

::: {.cell-output .cell-output-stdout}

```
LDL-C: 0 Cushing's patients have a usable LDL-C result with a BMI; the LDL-C section will be skipped (minimum 10)
```


:::

```{.r .cell-code}
# How the raw VALUE strings resolve, per analyte.  "censored" values are kept at
# their reported limit; "not a result" values are the only text that is dropped.
lab.value.parsing <-
  complete.data |>
  filter(!is.na(VALUE),
         RESULT_CODE %in% c("A1C","XXA1C","A1C EX","X0022","GLUC","GLUC_WB",
                            "ALT","AST","LDLC","DLDL")) |>
  mutate(raw = trimws(as.character(VALUE)),
         Parsed = case_when(
           !is.na(suppressWarnings(as.numeric(raw))) ~ "numeric",
           grepl("^<[[:space:]]*[0-9.]+$", raw)      ~ "censored below (kept at limit)",
           grepl("^>[[:space:]]*[0-9.]+$", raw)      ~ "censored above (kept at limit)",
           .default = "not a result (dropped)")) |>
  count(RESULT_CODE, Parsed) |>
  pivot_wider(names_from = Parsed, values_from = n, values_fill = 0)

lab.value.parsing |>
  knitr::kable(caption = "How raw laboratory VALUE strings were interpreted, by analyte",
               format.args = list(big.mark = ","))
```

::: {.cell-output-display}


Table: How raw laboratory VALUE strings were interpreted, by analyte

|RESULT_CODE | censored above (kept at limit)| censored below (kept at limit)| not a result (dropped)|   numeric|
|:-----------|------------------------------:|------------------------------:|----------------------:|---------:|
|A1C         |                              1|                             64|                  1,546| 1,030,266|
|A1C EX      |                              0|                              0|                      1|        63|
|ALT         |                            232|                         39,413|                    837| 4,725,827|
|AST         |                            273|                          3,078|                    854| 4,754,014|
|DLDL        |                              0|                              0|                     18|    56,590|
|GLUC        |                              0|                             17|                  2,837| 8,650,578|
|GLUC_WB     |                              0|                              0|                      0|    19,329|
|LDLC        |                              0|                              0|                 29,375| 1,252,013|
|XXA1C       |                              5|                             38|                     28|    24,908|


:::
:::


Note the controls dont have ages or BMIs because it depends on when the lab results were obtained, so had to merge in with encounter data.

### Participant Inclusion Data

We began with 669436 controls who had lab data, and **504** cases with Cushing's Disease.

* **Had Laboratory Results**: We also removed 10343 lab results from Cushing's patients because they were outside of our acceptable window of 365 days before their procedure.  This eliminated a total of **186** Cushings patients from our dataset.

* **Missing Demographic Data** After filtering out missing demographic data we had 46 cases and 572594 controls with lab results.  The specific pieces of missing information are found here:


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
|Any_na       |                276|
|Ethnicity_na |                270|
|Gender_na    |                265|
|Race_na      |                265|
|Age_na       |                 16|


:::

```{.r .cell-code}
# These are the last uses of the intermediate lab tables.  Each is tens of
# millions of rows wide and they would otherwise stay live for the remaining
# ~90 chunks, on top of the 205M-row encounter table that the blood pressure
# section still needs.  That combination is what exhausted 250G.
#
# lab.results itself is kept: the participant-count prose below still uses it.
rm(control.labs, case.labs, complete.data.race.ethnicity.age, lab.results.filtered)
gc()
```

::: {.cell-output .cell-output-stdout}

```
             used    (Mb)  gc trigger     (Mb)    max used     (Mb)
Ncells  215456534 11506.7   431152317  23026.1   217288313  11604.5
Vcells 6429253872 49051.4 14313227302 109201.3 14291535138 109035.8
```


:::
:::


Our final dataset therefore included **46** Cushing's patients, and we had the ability to draw from **572594** Cushing's patients control patients.

## Propensity Mapping

Used the R package `mapit` to match based on Age, Gender, Race, and Ethnicity.  We wanted exact matches for everything except age, where we wanted the closest case that had a measurement.  We picked 10 matched controls for each case

### Total Population


::: {.cell}

```{.r .cell-code}
library(MatchIt)
m.out.all <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> one.row.per.patient(),
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

summary(m.out.all, standardize = TRUE)  # Balance statistics[5]
```

::: {.cell-output .cell-output-stdout}

```

Call:
matchit(formula = Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
    data = one.row.per.patient(complete.data), method = "nearest", 
    exact = c("GenderCode", "RaceEthnicity"), ratio = fold)

Summary of Balance for All Data:
                                Means Treated Means Control Std. Mean Diff.
distance                               0.0000        0.0000          1.4476
AgeInYears                            41.5000       49.7703         -0.4421
GenderCodeF                            1.0000        0.5220          0.9570
GenderCodeM                            0.0000        0.4780         -0.9570
RaceEthnicityAsian                     0.0000        0.0504         -0.2303
RaceEthnicityBlack                     0.1667        0.0951          0.1921
RaceEthnicityHispanic or Latino        0.0000        0.0364         -0.1943
RaceEthnicityOther                     0.0000        0.0353         -0.1914
RaceEthnicityWhite                     0.8333        0.7828          0.1355
                                Var. Ratio eCDF Mean eCDF Max
distance                            0.7182    0.3739   0.6497
AgeInYears                          0.6965    0.1180   0.2957
GenderCodeF                              .    0.4780   0.4780
GenderCodeM                              .    0.4780   0.4780
RaceEthnicityAsian                       .    0.0504   0.0504
RaceEthnicityBlack                       .    0.0716   0.0716
RaceEthnicityHispanic or Latino          .    0.0364   0.0364
RaceEthnicityOther                       .    0.0353   0.0353
RaceEthnicityWhite                       .    0.0505   0.0505

Summary of Balance for Matched Data:
                                Means Treated Means Control Std. Mean Diff.
distance                               0.0000        0.0000               0
AgeInYears                            41.5000       41.5000               0
GenderCodeF                            1.0000        1.0000               0
GenderCodeM                            0.0000        0.0000               0
RaceEthnicityAsian                     0.0000        0.0000               0
RaceEthnicityBlack                     0.1667        0.1667               0
RaceEthnicityHispanic or Latino        0.0000        0.0000               0
RaceEthnicityOther                     0.0000        0.0000               0
RaceEthnicityWhite                     0.8333        0.8333               0
                                Var. Ratio eCDF Mean eCDF Max Std. Pair Dist.
distance                              1.18         0        0               0
AgeInYears                            1.18         0        0               0
GenderCodeF                              .         0        0               0
GenderCodeM                              .         0        0               0
RaceEthnicityAsian                       .         0        0               0
RaceEthnicityBlack                       .         0        0               0
RaceEthnicityHispanic or Latino          .         0        0               0
RaceEthnicityOther                       .         0        0               0
RaceEthnicityWhite                       .         0        0               0

Sample Sizes:
          Control Treated
All        542062       6
Matched        60       6
Unmatched  542002       0
Discarded       0       0
```


:::

```{.r .cell-code}
plot(m.out.all, type = "jitter")         # Propensity score distribution[5]
```

::: {.cell-output-display}
![](figures/total-population-propensity-1.png){width=672}
:::

::: {.cell-output .cell-output-stdout}

```
To identify the units, use first mouse button; to stop, use second.
```


:::

```{.r .cell-code}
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


#### Demographics of the Total Population


::: {.cell}

```{.r .cell-code}
library(janitor)
master.summary.gender <-
  master.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

master.summary.race.ethnicity <-
  master.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

master.summary.quant <-
  master.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


master.summary.table <-
  bind_rows(master.summary.quant,
          master.summary.gender,
          master.summary.race.ethnicity)

library(kableExtra)
master.summary.table |>
  kable(caption="Demographic Summary for Master List") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Demographic Summary for Master List</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 41.50 ± 17.22 </td>
   <td style="text-align:left;"> 41.50 ± 18.71 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 29.92 ± 8.27 </td>
   <td style="text-align:left;"> 35.26 ± 7.09 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 60 (100.00%) </td>
   <td style="text-align:left;"> 6 (100.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 50 (83.33%) </td>
   <td style="text-align:left;"> 5 (83.33%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Black </td>
   <td style="text-align:left;"> 10 (16.67%) </td>
   <td style="text-align:left;"> 1 (16.67%) </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(master.summary.table,"Demographic Summary - Master Sample.csv")

#statistics for BMI
master.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for entire sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro Wilk test for BMI for entire sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> shapiro.p </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 1.250753e-28 </td>
  </tr>
  <tr>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 1.716739e-55 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
library(broom)
wilcox.test(BMI~Cushings,master.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for entire sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Mann Whitney test for effect of Cushing's on BMI for entire sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> statistic </th>
   <th style="text-align:right;"> p.value </th>
   <th style="text-align:left;"> method </th>
   <th style="text-align:left;"> alternative </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 107 </td>
   <td style="text-align:right;"> 0.1058542 </td>
   <td style="text-align:left;"> Wilcoxon rank sum test with continuity correction </td>
   <td style="text-align:left;"> two.sided </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
gender.chisq(master.summary.gender,
             "Chi-squared test for equal proportions of males and females in the master sample")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Chi-squared test for equal proportions of males and females in the master sample -- NOT RUN: fewer than two of Male/Female present with parseable counts.</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 60 (100.00%) </td>
   <td style="text-align:left;"> 6 (100.00%) </td>
   <td style="text-align:right;"> 6 </td>
  </tr>
</tbody>
</table>

`````
:::
:::


Specific points described in the manuscript:


::: {.cell}

```{.r .cell-code}
complete.data |> 
  distinct(DeID_PatientID, .keep_all=T) |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_totals() |>
  rename('Controls'=`0`,
         'Cases'=`1`) -> unmatched.totals.race
  
race.totals <- 
  filter(unmatched.totals.race, RaceEthnicity=="Total") |> 
  select(Cases,Controls) |>
  as.integer()
white.totals<- 
  filter(unmatched.totals.race, RaceEthnicity=="White") |> 
  select(Cases,Controls) |>
  as.integer()

asian.totals<- 
  filter(unmatched.totals.race, RaceEthnicity=="Asian") |> 
  select(Cases,Controls) |>
  as.integer()

black.totals<- 
  filter(unmatched.totals.race, RaceEthnicity=="Black") |> 
  select(Cases,Controls) |>
  as.integer()

hl.totals<- 
  filter(unmatched.totals.race, RaceEthnicity=="Hispanic or Latino") |> 
  select(Cases,Controls) |>
  as.integer()

nonwhite.totals <- race.totals-white.totals
nonasian.totals <- race.totals-asian.totals
nonblack.totals <- race.totals-black.totals
nonhl.totals <- race.totals-hl.totals

# for obesity status using matched data

master.data |> 
  tabyl(Obesity,Cushings) |>
  adorn_totals() |>
  rename('Controls'=`0`,
         'Cases'=`1`) -> totals.obesity

# for gender differences
complete.data |> 
  distinct(DeID_PatientID, .keep_all=T) |>
  tabyl(GenderCode,Cushings) |>
  adorn_totals() |>
  rename(`Total Population`=`0`,
         `Cushing's Disease`=`1`) -> unmatched.totals.gender

# Printed so the gender codes actually present are visible in the rendered
# document.  Anything other than F, M and Total is a category that exists in the
# control pool but not in the cases, which would put a spurious slice in the
# figures below and cannot be matched to any case.
unmatched.totals.gender |>
  kable(caption = "Gender distribution before matching, by gender code")
```

::: {.cell-output-display}


Table: Gender distribution before matching, by gender code

|GenderCode | Total Population| Cushing's Disease|
|:----------|----------------:|-----------------:|
|F          |           299135|                 6|
|M          |           273459|                 1|
|Total      |           572594|                 7|


:::

```{.r .cell-code}
male.totals<- 
  filter(unmatched.totals.gender, GenderCode=="M") |> 
  select(`Cushing's Disease`,`Total Population`) |>
  as.integer()

female.totals<- 
  filter(unmatched.totals.gender, GenderCode=="F") |> 
  select(`Cushing's Disease`,`Total Population`) |>
  as.integer()
```
:::


- Prior to matching by Gender, we noted that participants with Cushing's disease were more likely to identify as Female (**85.7142857%** than the overall Michigan Medicine participant population (**52.2420773%** **p=0.1631339**)


::: {.cell}

```{.r .cell-code}
unmatched.totals.gender |>
  mutate(Percent.Cases = `Cushing's Disease`/`Cushing's Disease`[GenderCode=="Total"]*100,
         Percent.Controls = `Total Population`/`Total Population`[GenderCode=="Total"]*100) |>
  pivot_longer(cols=starts_with('Percent'),
               names_to = 'Population',
               values_to = 'Percent') |>
  filter(GenderCode!="Total") -> gender.unmatched.summary

gender.unmatched.summary |>
  filter(Population=="Percent.Cases") |>
  mutate(Label= paste0(GenderCode, " - ", round(Percent,0), "%")) |>
  select(Label,GenderCode,`Cushing's Disease`) |>
  ggplot(aes(x = 2, y = `Cushing's Disease`, fill = GenderCode)) +
  geom_col(width = 1, color = "white") +
  coord_polar(theta = "y", start = 0) +
  geom_text(aes(label = Label),
            position = position_stack(vjust = 0.5),
            color = "white", size = 5) +
  xlim(0.5, 2.5) +
  scale_fill_grey() +
  theme_classic(base_size = 16) +
  theme(
    axis.line = element_blank(),
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    axis.title = element_blank(),
    legend.position = "none",
    plot.background = element_rect(fill = "transparent", colour = NA)
  ) 
```

::: {.cell-output-display}
![](figures/gender-matching-1.png){width=672}
:::

```{.r .cell-code}
gender.unmatched.summary |>
  filter(Population=="Percent.Cases") |>
  mutate(Label= paste0(GenderCode, " - ", round(Percent,0), "%")) |>
  select(Label,GenderCode,`Cushing's Disease`) |>
  ggplot(aes(x = 2, y = `Cushing's Disease`, fill = GenderCode)) +
  geom_col(width = 1, color = "white") +
  coord_polar(theta = "y", start = 0) +
  geom_text(aes(label = Label),
            position = position_stack(vjust = 0.5),
            color = "white", size = 5) +
  xlim(0.5, 2.5) +
  scale_fill_umich() +
  theme_classic(base_size = 16) +
  theme(
    axis.line = element_blank(),
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    axis.title = element_blank(),
    legend.position = "none",
    plot.background = element_rect(fill = "transparent", colour = NA)
  ) 
```

::: {.cell-output-display}
![](figures/gender-matching-2.png){width=672}
:::

```{.r .cell-code}
gender.unmatched.summary |>
  ggplot(aes(y=Percent,
             x=reorder(as.factor(GenderCode),Percent),
             fill=Population)) +
  geom_bar(stat='identity',position="dodge") +
  theme_classic(base_size=16) +
  scale_fill_grey(labels=c("Cushing's Disease","Total Population")) +
  labs(y="Percent",x="",fill="") +
  theme(legend.position=c(0.15,0.95),
        legend.background = element_rect(fill = "transparent", colour = NA),
        legend.box.background = element_rect(fill = "transparent", colour = NA))
```

::: {.cell-output-display}
![](figures/gender-matching-3.png){width=672}
:::

```{.r .cell-code}
gender.unmatched.summary |>
  ggplot(aes(y=Percent,
             x=reorder(as.factor(GenderCode),Percent),
             fill=Population)) +
  geom_bar(stat='identity',position="dodge") +
  theme_classic(base_size=16) +
  scale_fill_umich(labels=c("Cushing's Disease","Total Population")) +
  labs(y="Percent",x="",fill="") +
  theme(legend.position=c(0.15,0.95),
        legend.background = element_rect(fill = "transparent", colour = NA),
        legend.box.background = element_rect(fill = "transparent", colour = NA))
```

::: {.cell-output-display}
![](figures/gender-matching-4.png){width=672}
:::
:::


- Prior to matching for Race and Ethnicity, we noted that participants with Cushing’s disease were more likely to identify as Non-Hispanic White (**85.7142857%** than the overall Michigan Medicine participant population (**78.1625375%** Non-Hispanic White, **p=0.9791142**)
- Correspondingly, participants with Cushing’s disease were less likely to identify as Asian (**p=1**) or Black. (**p=1**).


::: {.cell}

```{.r .cell-code}
race.matching <- tibble(
  Race = c("White", "Black", "Asian","Hispanic or Latino"),
  `Total Population` = c(white.totals[2]/race.totals[2]*100,
                         black.totals[2]/race.totals[2]*100, 
                         asian.totals[2]/race.totals[2]*100,
                         hl.totals[2]/race.totals[2]*100),
  `Cushing's Disease` = c(white.totals[1]/race.totals[1]*100, 
              black.totals[1]/race.totals[1]*100, 
              asian.totals[1]/race.totals[1]*100,
              hl.totals[1]/race.totals[1]*100)) 

race.matching |>
  pivot_longer(cols=c(2:3), names_to = "Population", values_to = "Percent") |>
  mutate(Population=relevel(as.factor(Population),ref="Total Population")) |>
  ggplot(aes(y=Percent,
             x=reorder(as.factor(Race),-Percent),
             fill=Population)) +
  geom_bar(stat='identity',position="dodge") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  labs(y="Percent",x="",fill="") +
  theme(legend.position=c(0.75,0.75))
```

::: {.cell-output-display}
![](figures/race-matching-1.png){width=672}
:::

```{.r .cell-code}
race.matching |>
  pivot_longer(cols=c(2:3), names_to = "Population", values_to = "Percent") |>
  mutate(Population=relevel(as.factor(Population),ref="Total Population")) |>
  ggplot(aes(y=Percent,
             x=reorder(as.factor(Race),-Percent),
             fill=Population)) +
  geom_bar(stat='identity',position="dodge") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  labs(y="Percent",x="",fill="") +
  theme(legend.position=c(0.75,0.75))
```

::: {.cell-output-display}
![](figures/race-matching-2.png){width=672}
:::
:::


- As we expected, participants with Cushing’s disease had a higher BMI than the controls, with **83.3333333**% of participants with Cushing’s disease having a BMI above 30 kg/m2, compared to only **48.3333333%** controls (p=**0.2273444**).  


::: {.cell}

```{.r .cell-code}
totals.obesity |>
  mutate(Percent.Cases = Cases/Cases[Obesity=="Total"]*100,
         Percent.Controls = Controls/Controls[Obesity=="Total"]*100) |>
  pivot_longer(cols=starts_with('Percent'),
               names_to = 'Population',
               values_to = 'Percent') |>
  filter(Obesity!="Total") |>
  ggplot(aes(y=Percent,
             x=reorder(as.factor(Obesity),Percent),
             fill=Population)) +
  geom_bar(stat='identity',position="dodge") +
  theme_classic(base_size=16) +
  scale_fill_grey(labels=c("Cushing's Disease","Total Population")) +
  labs(y="Percent",x="",fill="") +
  theme(legend.position=c(0.15,0.95),
        legend.background = element_rect(fill = "transparent", colour = NA),
        legend.box.background = element_rect(fill = "transparent", colour = NA))
```

::: {.cell-output-display}
![](figures/obesity-matching-1.png){width=672}
:::

```{.r .cell-code}
totals.obesity |>
  mutate(Percent.Cases = Cases/Cases[Obesity=="Total"]*100,
         Percent.Controls = Controls/Controls[Obesity=="Total"]*100) |>
  pivot_longer(cols=starts_with('Percent'),
               names_to = 'Population',
               values_to = 'Percent') |>
  filter(Obesity!="Total") |>
  ggplot(aes(y=Percent,
             x=reorder(as.factor(Obesity),Percent),
             fill=Population)) +
  geom_bar(stat='identity',position="dodge") +
  theme_classic(base_size=16) +
  scale_fill_umich(labels=c("Cushing's Disease","Total Population")) +
  labs(y="Percent",x="",fill="") +
  theme(legend.position=c(0.15,0.95),
        legend.background = element_rect(fill = "transparent", colour = NA),
        legend.box.background = element_rect(fill = "transparent", colour = NA))
```

::: {.cell-output-display}
![](figures/obesity-matching-2.png){width=672}
:::
:::


#### Stratified Demographics for the Entire Population


::: {.cell}

```{.r .cell-code}
# first check for normality of Age and BMI
master.data |>
  group_by(Obesity,Cushings)|>
  summarize(Age = shapiro.test(sample(AgeInYears,3000,replace=T))$p.value,
            BMI = shapiro.test(sample(BMI,3000,replace=T))$p.value,
            n= length(Cushings)) -> master.data.dist

master.data.dist |>
  kable(caption="Shapiro-Wilk Tests for Distribution of Quantitative Variables",
        digits=c(1,1,99,99,1))|>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro-Wilk Tests for Distribution of Quantitative Variables</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Obesity </th>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> Age </th>
   <th style="text-align:right;"> BMI </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 4.341934e-49 </td>
   <td style="text-align:right;"> 3.615606e-27 </td>
   <td style="text-align:right;"> 31 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 3.768616e-30 </td>
   <td style="text-align:right;"> 3.533034e-31 </td>
   <td style="text-align:right;"> 1 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 4.355541e-49 </td>
   <td style="text-align:right;"> 4.069106e-44 </td>
   <td style="text-align:right;"> 29 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 1.558324e-53 </td>
   <td style="text-align:right;"> 7.870317e-59 </td>
   <td style="text-align:right;"> 5 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
#kruskal wallis testst since they are not normally distributed

master.quant.kw <-
  master.data |> 
  mutate(ObesityCushings=paste0(Obesity,Cushings)) |>
  summarize(BMI.kw=kruskal.test(BMI~ObesityCushings)$p.value,
            Age.kw=kruskal.test(AgeInYears~ObesityCushings)$p.value)

master.2x2.quant.summary <- 
  master.data |>
  group_by(Obesity, Cushings) |>
  summarize_at(.vars = c('AgeInYears', 'BMI'),
               .funs = list(mean = mean, sd = sd,n=length)) |>
  mutate(Age = paste0(round(AgeInYears_mean, 2), " +/- ", round(AgeInYears_sd, 2)),
         BMI = paste0(round(BMI_mean, 2), " +/- ", round(BMI_sd, 2)),
         n = as.character(BMI_n)) |>
  select(Obesity, Cushings, BMI, Age,n) |>
  ungroup() |>
  pivot_longer(
    cols = c(n, BMI, Age),
    names_to = "Variable",
    values_to = "Value"
  ) %>%
  # Create group column combining Obesity and Cushings
  mutate(group = paste(Obesity, Cushings, sep = "_")) %>%
  # Pivot wider to spread group into columns, keeping Variable as row identifier
  pivot_wider(
    id_cols = Variable,  # Explicitly specify Variable as the row identifier
    names_from = group,
    values_from = Value,
    names_sort = TRUE
  ) |>
  mutate(p.value=c(NA,as.numeric(master.quant.kw))) |>
  rename("Control, BMI < 30"=`Non-Obese_0`,
         "Cushing's, BMI < 30"=`Non-Obese_1`,
         "Control, BMI > 30" = `Obese_0`,
         "Cushing's, BMI > 30" = Obese_1)


# Create the group column (replacing hyphen with underscore for clean column names)
master.data <- master.data %>%
  mutate(group = paste(gsub("-", "_", Obesity), Cushings, sep = "_"))

# Define the categorical variables to iterate over
cat_vars <- c("GenderName", "RaceEthnicity")

# Initialize an empty list to store tables for each variable
master.tables_list <- list()

# Loop over each categorical variable
for (var in cat_vars) {
  # Compute counts
  counts_df <- master.data %>%
    group_by(!!sym(var), group) %>%
    summarise(count = n(), .groups = "drop") %>%
    # Pivot to wide format
    pivot_wider(
      names_from = group,
      values_from = count,
      values_fill = 0,
      names_sort = TRUE
    ) %>%
    rename(Variable = !!sym(var))

  # pivot_wider only creates a column for groups actually present in the data.
  # With the matched samples now small, a whole group can be absent (no obese
  # cases, say), which would make the across() below fail on a missing column.
  group.cols <- c("Non_Obese_0", "Non_Obese_1", "Obese_0", "Obese_1")
  for (gc in setdiff(group.cols, names(counts_df))) counts_df[[gc]] <- 0L

  # Total for sorting, taken from the numeric counts BEFORE they are formatted.
  # This previously formatted first and then parsed the numbers back out of the
  # strings via sapply(); sapply() collapses to a plain vector when the table
  # has a single row, and rowSums() then fails with "'x' must be an array of at
  # least two dimensions".  One row occurs whenever GenderName or RaceEthnicity
  # has only one level in the matched sample, which now happens.
  counts_df <- counts_df %>%
    mutate(total_count = rowSums(across(all_of(group.cols)), na.rm = TRUE))

  # Calculate group-wise (column-wise) percentages
  counts_df <- counts_df %>%
    mutate(across(all_of(group.cols),
                  ~ sprintf("%d (%.1f%%)", .x, .x / sum(.x, na.rm = TRUE) * 100),
                  .names = "{.col}")) %>%
    # Sort by total count in descending order
    arrange(desc(total_count)) %>%
    # Select desired columns
    select(Variable, all_of(group.cols))

  # Compute chi-squared test p-value.  A degenerate contingency table (a single
  # level in either dimension) is possible at these sample sizes, so a failure
  # yields NA rather than stopping the render.
  cont_table <- table(master.data[[var]], master.data$group)
  p_val <- tryCatch(chisq.test(cont_table)$p.value, error = function(e) NA_real_)

  # Add p-value to the first row
  counts_df <- counts_df %>%
    mutate(p.value = if_else(row_number() == 1, p_val, NA_real_))

  # Add to list
  master.tables_list[[var]] <- counts_df
}


# Combine all variable tables into one
master.2x2.counts.table <- bind_rows(master.tables_list) |>
  rename("Control, BMI < 30"=`Non_Obese_0`,
         "Cushing's, BMI < 30"=`Non_Obese_1`,
         "Control, BMI > 30" = `Obese_0`,
         "Cushing's, BMI > 30" = Obese_1)
  
master.2x2.table <-
  bind_rows(master.2x2.quant.summary,
            master.2x2.counts.table) 

kable(master.2x2.table,
      caption="Summary of stratified variables") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Summary of stratified variables</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Variable </th>
   <th style="text-align:left;"> Control, BMI &lt; 30 </th>
   <th style="text-align:left;"> Cushing's, BMI &lt; 30 </th>
   <th style="text-align:left;"> Control, BMI &gt; 30 </th>
   <th style="text-align:left;"> Cushing's, BMI &gt; 30 </th>
   <th style="text-align:right;"> p.value </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> n </td>
   <td style="text-align:left;"> 31 </td>
   <td style="text-align:left;"> 1 </td>
   <td style="text-align:left;"> 29 </td>
   <td style="text-align:left;"> 5 </td>
   <td style="text-align:right;"> NA </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 23.58 +/- 3.53 </td>
   <td style="text-align:left;"> 22.83 +/- NA </td>
   <td style="text-align:left;"> 36.69 +/- 6.23 </td>
   <td style="text-align:left;"> 37.75 +/- 4.05 </td>
   <td style="text-align:right;"> 0.0000000 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 38.9 +/- 15.52 </td>
   <td style="text-align:left;"> 67 +/- NA </td>
   <td style="text-align:left;"> 44.28 +/- 18.74 </td>
   <td style="text-align:left;"> 36.4 +/- 15.57 </td>
   <td style="text-align:right;"> 0.2711383 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 31 (100.0%) </td>
   <td style="text-align:left;"> 1 (100.0%) </td>
   <td style="text-align:left;"> 29 (100.0%) </td>
   <td style="text-align:left;"> 5 (100.0%) </td>
   <td style="text-align:right;"> 0.0000000 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 26 (83.9%) </td>
   <td style="text-align:left;"> 1 (100.0%) </td>
   <td style="text-align:left;"> 24 (82.8%) </td>
   <td style="text-align:left;"> 4 (80.0%) </td>
   <td style="text-align:right;"> 0.9685495 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Black </td>
   <td style="text-align:left;"> 5 (16.1%) </td>
   <td style="text-align:left;"> 0 (0.0%) </td>
   <td style="text-align:left;"> 5 (17.2%) </td>
   <td style="text-align:left;"> 1 (20.0%) </td>
   <td style="text-align:right;"> NA </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
master.2x2.table |> write_csv(na="",file="Stratified Demographic Summary - Master Sample.csv")
```
:::



::: {.cell}

```{.r .cell-code}
master.data |>
  mutate(Obesity = fct_recode(Obesity, "NonObese"="Non-Obese")) |>
  tabyl(GenderName, Obesity, Cushings)  -> matched.table.gender

master.data |>
  mutate(Obesity = fct_recode(Obesity, "NonObese"="Non-Obese")) |>
  tabyl(RaceEthnicity, Obesity, Cushings)  -> matched.table.raceethnicity

matched.table.raceethnicity[[2]] |>
  adorn_totals() |>
  mutate(Pct=NonObese/(Obese+NonObese)*100)-> matched.table.raceethnicity.cushings

# A race/ethnicity category with no matched cases returns zero rows here, and
# subtracting a zero-row data frame from a one-row one aborts the render.  That
# is a plausible state rather than a bug -- there are only a few hundred cases,
# so a small stratum can legitimately be empty -- so absent categories return
# explicit zeros and are reported.
stratum.counts <- function(counts.table, category) {
  row <- counts.table |> filter(RaceEthnicity == category) |> select(Obese, NonObese)
  if (nrow(row) == 0) {
    cat(sprintf("Note: no matched Cushing's patients in the '%s' race/ethnicity category.\n", category))
    tibble(Obese = 0L, NonObese = 0L)
  } else row
}

matched.asian.cushings <- stratum.counts(matched.table.raceethnicity.cushings, "Asian")
```

::: {.cell-output .cell-output-stdout}

```
Note: no matched Cushing's patients in the 'Asian' race/ethnicity category.
```


:::

```{.r .cell-code}
matched.hl.cushings    <- stratum.counts(matched.table.raceethnicity.cushings, "Hispanic or Latino")
```

::: {.cell-output .cell-output-stdout}

```
Note: no matched Cushing's patients in the 'Hispanic or Latino' race/ethnicity category.
```


:::

```{.r .cell-code}
matched.total.cushings <- stratum.counts(matched.table.raceethnicity.cushings, "Total")

matched.nonasian.cushings <- matched.total.cushings - matched.asian.cushings

matched.nonhl.cushings <- matched.total.cushings - matched.hl.cushings

# Fisher's test on a 2x2 with an empty row is not meaningful; return NA rather
# than erroring inside the inline prose below.
safe.fisher.p <- function(a, b) {
  m <- as.matrix(rbind(a, b))
  if (any(rowSums(m) == 0) || any(colSums(m) == 0)) NA_real_ else fisher.test(m)$p.value
}
```
:::


Details specified in the manuscript:

- For example, among participants with a $BMI > 30 mg/m^2$, participants with Cushing’s disease had a higher BMI than controls (p=0.5076189).


::: {.cell}

```{.r .cell-code}
master.data |>
  group_by(Cushings,Obesity) |>
  summarize(BMI.mean = mean(BMI,na.rm=T),
            BMI.se = se(BMI),
            BMI.n = length(!is.na(BMI))) -> matched.bmi.summary

matched.bmi.summary |>
  ggplot(aes(x=Obesity,
             y=BMI.mean,
             fill=as.factor(Cushings))) +
  geom_bar(stat='identity',position = position_dodge(width = 0.9)) +
  geom_errorbar(aes(ymin=BMI.mean - BMI.se,
                    ymax=BMI.mean + BMI.se),
                position = position_dodge(width = 0.9),
                width = 0.5) +
  theme_classic(base_size=16) +
  scale_fill_grey(name="",labels=c("Control","Cushing's Disease")) +
  labs(y="BMI (kg/m2)",x="")
```

::: {.cell-output-display}
![](figures/stratfied-demographics-obesity-1.png){width=672}
:::

```{.r .cell-code}
matched.bmi.summary |>
  ggplot(aes(x=Obesity,
             y=BMI.mean,
             fill=as.factor(Cushings))) +
  geom_bar(stat='identity',position = position_dodge(width = 0.9)) +
  geom_errorbar(aes(ymin=BMI.mean - BMI.se,
                    ymax=BMI.mean + BMI.se),
                position = position_dodge(width = 0.9),
                width = 0.5) +
  theme_classic(base_size=16) +
  scale_fill_umich(name="",labels=c("Control","Cushing's Disease")) +
  labs(y="BMI (kg/m2)",x="")
```

::: {.cell-output-display}
![](figures/stratfied-demographics-obesity-2.png){width=672}
:::
:::


- Females with Cushing’s disease were more likely to have a BMI over 30 kg/m2 (83.3333333% of females with Cushing's disease had a $BMI>30$) than males (%), p=0.1024704).  


::: {.cell}

```{.r .cell-code}
matched.table.gender[[2]] |> 
  mutate(Pct = Obese/(NonObese+Obese)*100) |>
  ggplot(aes(x=GenderName,
             y=Pct,
             fill=GenderName)) +
  geom_bar(stat='identity') +
  theme_classic(base_size=16) +
  scale_fill_grey(name="") +
  labs(y="Percent with BMI > 30 kg/m2",x="") +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/stratfied-demographics-gender-1.png){width=672}
:::

```{.r .cell-code}
matched.table.gender[[2]] |> 
  mutate(Pct = Obese/(NonObese+Obese)*100) |>
  ggplot(aes(x=GenderName,
             y=Pct,
             fill=GenderName)) +
  geom_bar(stat='identity') +
  theme_classic(base_size=16) +
  scale_fill_umich(name="")  +
  labs(y="Percent with BMI > 30 kg/m2",x="") +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/stratfied-demographics-gender-2.png){width=672}
:::
:::


- Among participants with Cushing’s disease, Asian (%) and Hispanic or Latino (%) participants were more likely have a BMI  under 30 kg/m2 compared to the overall average (16.6666667%, p=NA and NA respectively).
- The average age of participants with Cushing’s disease with or without obesity was similar.


### Hba1c


::: {.cell}

```{.r .cell-code}
m.out.a1c <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = complete.data |> filter(RESULT_CODE %in% c("A1C", "XXA1C", "A1C EX", "X0022")) |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

summary(m.out.a1c, standardize = TRUE)  # Balance statistics[5]
```

::: {.cell-output .cell-output-stdout}

```

Call:
matchit(formula = Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
    data = one.row.per.patient(filter(complete.data, RESULT_CODE %in% 
        c("A1C", "XXA1C", "A1C EX", "X0022"))), method = "nearest", 
    exact = c("GenderCode", "RaceEthnicity"), ratio = fold)

Summary of Balance for All Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                    0        0.0000          1.7491
AgeInYears                                 28       53.7865         -1.3247
GenderCodeF                                 1        0.5167          0.9671
GenderCodeM                                 0        0.4833         -0.9671
RaceEthnicityAsian                          0        0.0665         -0.2669
RaceEthnicityBlack                          0        0.1076         -0.3472
RaceEthnicityHispanic or Latino             0        0.0394         -0.2024
RaceEthnicityOther                          0        0.0353         -0.1914
RaceEthnicityWhite                          1        0.7512          0.5755
                                Var. Ratio eCDF Mean eCDF Max
distance                                 .    0.4349   0.9559
AgeInYears                               .    0.3136   0.8754
GenderCodeF                              .    0.4833   0.4833
GenderCodeM                              .    0.4833   0.4833
RaceEthnicityAsian                       .    0.0665   0.0665
RaceEthnicityBlack                       .    0.1076   0.1076
RaceEthnicityHispanic or Latino          .    0.0394   0.0394
RaceEthnicityOther                       .    0.0353   0.0353
RaceEthnicityWhite                       .    0.2488   0.2488

Summary of Balance for Matched Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                    0             0               0
AgeInYears                                 28            28               0
GenderCodeF                                 1             1               0
GenderCodeM                                 0             0               0
RaceEthnicityAsian                          0             0               0
RaceEthnicityBlack                          0             0               0
RaceEthnicityHispanic or Latino             0             0               0
RaceEthnicityOther                          0             0               0
RaceEthnicityWhite                          1             1               0
                                Var. Ratio eCDF Mean eCDF Max Std. Pair Dist.
distance                                 .         0        0               0
AgeInYears                               .         0        0               0
GenderCodeF                              .         0        0               0
GenderCodeM                              .         0        0               0
RaceEthnicityAsian                       .         0        0               0
RaceEthnicityBlack                       .         0        0               0
RaceEthnicityHispanic or Latino          .         0        0               0
RaceEthnicityOther                       .         0        0               0
RaceEthnicityWhite                       .         0        0               0

Sample Sizes:
          Control Treated
All        256887       1
Matched        10       1
Unmatched  256877       0
Discarded       0       0
```


:::

```{.r .cell-code}
plot(m.out.a1c, type = "jitter")         # Propensity score distribution[5]
```

::: {.cell-output-display}
![](figures/hba1c-propensity-1.png){width=672}
:::

::: {.cell-output .cell-output-stdout}

```
To identify the units, use first mouse button; to stop, use second.
```


:::

```{.r .cell-code}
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


#### Demographics of Participants with HbA1c Values


::: {.cell}

```{.r .cell-code}
hba1c.summary.gender <-
  hba1c.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

hba1c.summary.race.ethnicity <-
  hba1c.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

hba1c.summary.quant <-
  hba1c.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


hba1c.summary.table <-
  bind_rows(hba1c.summary.quant,
          hba1c.summary.gender,
          hba1c.summary.race.ethnicity)

hba1c.summary.table |>
  kable(caption="Demographic Summary for HbA1c List") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Demographic Summary for HbA1c List</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 28.00 ± 0.00 </td>
   <td style="text-align:left;"> 28.00 ± NA </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 32.27 ± 6.02 </td>
   <td style="text-align:left;"> 30.78 ± NA </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 10 (100.00%) </td>
   <td style="text-align:left;"> 1 (100.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 10 (100.00%) </td>
   <td style="text-align:left;"> 1 (100.00%) </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(hba1c.summary.table,"Demographic Summary - HbA1c Sample.csv")

#statistics for BMI
hba1c.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for HbA1c sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro Wilk test for BMI for HbA1c sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> shapiro.p </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 5.181325e-39 </td>
  </tr>
  <tr>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 9.792949e-31 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
wilcox.test(BMI~Cushings,hba1c.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for HbA1c sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Mann Whitney test for effect of Cushing's on BMI for HbA1c sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> statistic </th>
   <th style="text-align:right;"> p.value </th>
   <th style="text-align:left;"> method </th>
   <th style="text-align:left;"> alternative </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 4 </td>
   <td style="text-align:right;"> 0.9090909 </td>
   <td style="text-align:left;"> Wilcoxon rank sum exact test </td>
   <td style="text-align:left;"> two.sided </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
gender.chisq(hba1c.summary.gender,
             "Chi-squared test for equal proportions of males and females in the HbA1c sample")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Chi-squared test for equal proportions of males and females in the HbA1c sample -- NOT RUN: fewer than two of Male/Female present with parseable counts.</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 10 (100.00%) </td>
   <td style="text-align:left;"> 1 (100.00%) </td>
   <td style="text-align:right;"> 1 </td>
  </tr>
</tbody>
</table>

`````
:::
:::



::: {.cell}

```{.r .cell-code}
hba1c.summary <-
  hba1c.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            sd=sd(value,na.rm=T),
            n=length(value))

hba1c.summary.iii <-
  hba1c.data %>%
  group_by(Cushings,ObesityIII) |>
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            sd=sd(value,na.rm=T),
            n=length(value))

library(ggplot2)
ggplot(hba1c.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  scale_fill_grey(labels=c("Controls","Cases"),name="") +
  labs(y="Hba1c (Percent)",x="") +
  theme_classic(base_size=16) +
  theme(legend.position=c(0.1,0.9))
```

::: {.cell-output-display}
![](figures/hba1c-analyses-1.png){width=672}
:::

```{.r .cell-code}
ggplot(hba1c.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  scale_fill_umich(labels=c("Controls","Cases"),name="") +
  labs(y="Hba1c (Percent)",x="") +
  theme_classic(base_size=16) +
  theme(legend.position=c(0.1,0.9))
```

::: {.cell-output-display}
![](figures/hba1c-analyses-2.png){width=672}
:::

```{.r .cell-code}
ggplot(hba1c.summary.iii,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=ObesityIII,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Hba1c (Percent)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/hba1c-analyses-3.png){width=672}
:::

```{.r .cell-code}
ggplot(hba1c.summary.iii,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=ObesityIII,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Hba1c (Percent)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/hba1c-analyses-4.png){width=672}
:::

```{.r .cell-code}
ggplot(hba1c.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Hba1c (Percent)",x="") +
  scale_fill_grey() +
  theme_classic(base_size=16) +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/hba1c-analyses-5.png){width=672}
:::

```{.r .cell-code}
ggplot(hba1c.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Hba1c (Percent)",x="") +
  scale_fill_umich() +
  theme_classic(base_size=16) +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/hba1c-analyses-6.png){width=672}
:::

```{.r .cell-code}
library(knitr)
hba1c.summary %>% kable(caption="Summary of Hb1ac levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of Hb1ac levels by obesity and pre-existing Cushing's

| Cushings|Obesity   | mean|        se|        sd|  n|
|--------:|:---------|----:|---------:|---------:|--:|
|        0|Non-Obese | 5.12| 0.1356466| 0.3033150|  5|
|        0|Obese     | 5.42| 0.1984943| 0.4438468|  5|
|        1|Obese     | 5.70|        NA|        NA|  1|


:::

```{.r .cell-code}
library(broom)
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=hba1c.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on Hba1c")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on Hba1c

|term                  | estimate| std.error|  statistic|   p.value|
|:---------------------|--------:|---------:|----------:|---------:|
|(Intercept)           |     5.12| 0.1700000| 30.1176471| 0.0000000|
|Cushings              |     0.28| 0.4164133|  0.6724089| 0.5202676|
|ObesityObese          |     0.30| 0.2404163|  1.2478355| 0.2473769|
|Cushings:ObesityObese |       NA|        NA|         NA|        NA|


:::

```{.r .cell-code}
# Class III obesity (BMI > 40) can be absent entirely from the smaller matched
# samples, which would leave ObesityIII with a single level and abort the render.
if (n_distinct(hba1c.data$ObesityIII) > 1) {
  lm(value ~ Cushings + ObesityIII + Cushings:ObesityIII,data=hba1c.data) |>
    tidy() |>
    kable(caption="2x2 ANOVA with Interaction for effects of Class III Obesity and Cushings on Hba1c")
} else {
  cat("Class III obesity (BMI > 40) is not represented in the matched HbA1c sample, so this model was not fitted.\n")
}
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Class III Obesity and Cushings on Hba1c

|term                               |  estimate| std.error| statistic|   p.value|
|:----------------------------------|---------:|---------:|---------:|---------:|
|(Intercept)                        | 5.1666667| 0.0763763| 67.647546| 0.0000000|
|Cushings                           | 0.5333333| 0.2415229|  2.208210| 0.0582434|
|ObesityIIIClass III Obese          | 1.0333333| 0.2415229|  4.278407| 0.0026933|
|Cushings:ObesityIIIClass III Obese |        NA|        NA|        NA|        NA|


:::

```{.r .cell-code}
lm(value ~ Cushings + BMI + Cushings:Obesity,data=hba1c.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on Hba1c")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on Hba1c

|term                  |  estimate| std.error| statistic|   p.value|
|:---------------------|---------:|---------:|---------:|---------:|
|(Intercept)           | 3.8406203| 0.5521759|  6.955429| 0.0001178|
|Cushings              | 0.4961102| 0.3201728|  1.549508| 0.1598539|
|BMI                   | 0.0442891| 0.0168472|  2.628866| 0.0302313|
|Cushings:ObesityObese |        NA|        NA|        NA|        NA|


:::
:::


#### HbA1c Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
library(emmeans)
#used fully adjusted model
hba1c.data <- positive.values(hba1c.data, "HbA1c")
model.hba1c <- fit.outcome.model(hba1c.data, "value",
                                 c("RaceEthnicity", "AgeInYears", "GenderName"),
                                 "HbA1c")
```

::: {.cell-output .cell-output-stdout}

```
HbA1c: RaceEthnicity, AgeInYears, GenderName constant within this matched sample and dropped from the adjusted model (n = 11)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.hba1c <- adjusted.means(model.hba1c, "HbA1c")

## 2. Within-stratum Cushing–Control difference
contrast.hba1c <- stratum.contrasts(model.hba1c, "HbA1c")

## 3. Interaction term
interaction_row.hba1c <- interaction.row(model.hba1c, "HbA1c")

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.hba1c %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.hba1c <- means_wide %>%
  left_join(contrast.hba1c, by = c("Outcome", "Obesity"))

hba1c.summary %>% kable(caption="Summary of HbA1c levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of HbA1c levels by obesity and pre-existing Cushing's

| Cushings|Obesity   | mean|        se|        sd|  n|
|--------:|:---------|----:|---------:|---------:|--:|
|        0|Non-Obese | 5.12| 0.1356466| 0.3033150|  5|
|        0|Obese     | 5.42| 0.1984943| 0.4438468|  5|
|        1|Obese     | 5.70|        NA|        NA|  1|


:::

```{.r .cell-code}
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=hba1c.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on HbA1c")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on HbA1c

|term                  | estimate| std.error|  statistic|   p.value|
|:---------------------|--------:|---------:|----------:|---------:|
|(Intercept)           |     5.12| 0.1700000| 30.1176471| 0.0000000|
|Cushings              |     0.28| 0.4164133|  0.6724089| 0.5202676|
|ObesityObese          |     0.30| 0.2404163|  1.2478355| 0.2473769|
|Cushings:ObesityObese |       NA|        NA|         NA|        NA|


:::

```{.r .cell-code}
lm(value ~ Cushings + BMI + Cushings:Obesity,data=hba1c.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on HbA1c")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on HbA1c

|term                  |  estimate| std.error| statistic|   p.value|
|:---------------------|---------:|---------:|---------:|---------:|
|(Intercept)           | 3.8406203| 0.5521759|  6.955429| 0.0001178|
|Cushings              | 0.4961102| 0.3201728|  1.549508| 0.1598539|
|BMI                   | 0.0442891| 0.0168472|  2.628866| 0.0302313|
|Cushings:ObesityObese |        NA|        NA|        NA|        NA|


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

summary(m.out.glucose, standardize = TRUE)  # Balance statistics[5]
```

::: {.cell-output .cell-output-stdout}

```

Call:
matchit(formula = Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
    data = one.row.per.patient(filter(complete.data, RESULT_CODE %in% 
        c("GLUC", "GLUC_WB"))), method = "nearest", exact = c("GenderCode", 
        "RaceEthnicity"), ratio = fold)

Summary of Balance for All Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                  0.0        0.0000          1.0829
AgeInYears                               39.6       50.1111         -0.5189
GenderCodeF                               1.0        0.5189          0.9629
GenderCodeM                               0.0        0.4811         -0.9629
RaceEthnicityAsian                        0.0        0.0491         -0.2271
RaceEthnicityBlack                        0.2        0.0951          0.2622
RaceEthnicityHispanic or Latino           0.0        0.0359         -0.1930
RaceEthnicityOther                        0.0        0.0349         -0.1903
RaceEthnicityWhite                        0.8        0.7849          0.0376
                                Var. Ratio eCDF Mean eCDF Max
distance                            1.6063    0.3762   0.6508
AgeInYears                          0.8234    0.1411   0.3934
GenderCodeF                              .    0.4811   0.4811
GenderCodeM                              .    0.4811   0.4811
RaceEthnicityAsian                       .    0.0491   0.0491
RaceEthnicityBlack                       .    0.1049   0.1049
RaceEthnicityHispanic or Latino          .    0.0359   0.0359
RaceEthnicityOther                       .    0.0349   0.0349
RaceEthnicityWhite                       .    0.0151   0.0151

Summary of Balance for Matched Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                  0.0           0.0              -0
AgeInYears                               39.6          39.6               0
GenderCodeF                               1.0           1.0               0
GenderCodeM                               0.0           0.0               0
RaceEthnicityAsian                        0.0           0.0               0
RaceEthnicityBlack                        0.2           0.2               0
RaceEthnicityHispanic or Latino           0.0           0.0               0
RaceEthnicityOther                        0.0           0.0               0
RaceEthnicityWhite                        0.8           0.8               0
                                Var. Ratio eCDF Mean eCDF Max Std. Pair Dist.
distance                             1.225         0        0               0
AgeInYears                           1.225         0        0               0
GenderCodeF                              .         0        0               0
GenderCodeM                              .         0        0               0
RaceEthnicityAsian                       .         0        0               0
RaceEthnicityBlack                       .         0        0               0
RaceEthnicityHispanic or Latino          .         0        0               0
RaceEthnicityOther                       .         0        0               0
RaceEthnicityWhite                       .         0        0               0

Sample Sizes:
          Control Treated
All        513168       5
Matched        50       5
Unmatched  513118       0
Discarded       0       0
```


:::

```{.r .cell-code}
plot(m.out.glucose, type = "jitter")         # Propensity score distribution[5]
```

::: {.cell-output-display}
![](figures/glucose-propensity-1.png){width=672}
:::

::: {.cell-output .cell-output-stdout}

```
To identify the units, use first mouse button; to stop, use second.
```


:::

```{.r .cell-code}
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


#### Demographics of Participants with Glucose Values


::: {.cell}

```{.r .cell-code}
glucose.summary.gender <-
  glucose.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

glucose.summary.race.ethnicity <-
  glucose.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

glucose.summary.quant <-
  glucose.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


glucose.summary.table <-
  bind_rows(glucose.summary.quant,
          glucose.summary.gender,
          glucose.summary.race.ethnicity)

glucose.summary.table |>
  kable(caption="Demographic Summary for Glucose List") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Demographic Summary for Glucose List</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 39.60 ± 18.30 </td>
   <td style="text-align:left;"> 39.60 ± 20.26 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 29.43 ± 8.34 </td>
   <td style="text-align:left;"> 34.04 ± 7.18 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 50 (100.00%) </td>
   <td style="text-align:left;"> 5 (100.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 40 (80.00%) </td>
   <td style="text-align:left;"> 4 (80.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Black </td>
   <td style="text-align:left;"> 10 (20.00%) </td>
   <td style="text-align:left;"> 1 (20.00%) </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(glucose.summary.table,"Demographic Summary - Glucose Sample.csv")

#statistics for BMI
glucose.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for Glucose sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro Wilk test for BMI for Glucose sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> shapiro.p </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 7.578734e-36 </td>
  </tr>
  <tr>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 5.971673e-58 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
wilcox.test(BMI~Cushings,glucose.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for Glucose sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Mann Whitney test for effect of Cushing's on BMI for Glucose sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> statistic </th>
   <th style="text-align:right;"> p.value </th>
   <th style="text-align:left;"> method </th>
   <th style="text-align:left;"> alternative </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 80 </td>
   <td style="text-align:right;"> 0.192634 </td>
   <td style="text-align:left;"> Wilcoxon rank sum test with continuity correction </td>
   <td style="text-align:left;"> two.sided </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
gender.chisq(glucose.summary.gender,
             "Chi-squared test for equal proportions of males and females in the Glucose sample")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Chi-squared test for equal proportions of males and females in the Glucose sample -- NOT RUN: fewer than two of Male/Female present with parseable counts.</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 50 (100.00%) </td>
   <td style="text-align:left;"> 5 (100.00%) </td>
   <td style="text-align:right;"> 5 </td>
  </tr>
</tbody>
</table>

`````
:::
:::



::: {.cell}

```{.r .cell-code}
glucose.summary <-
  glucose.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            sd=sd(value,na.rm=T),
            n=length(value))

ggplot(glucose.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Glucose (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/glucose-analysis-1.png){width=672}
:::

```{.r .cell-code}
ggplot(glucose.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Glucose (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/glucose-analysis-2.png){width=672}
:::

```{.r .cell-code}
ggplot(glucose.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Glucuose (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/glucose-analysis-3.png){width=672}
:::

```{.r .cell-code}
ggplot(glucose.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Glucuose (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/glucose-analysis-4.png){width=672}
:::
:::


#### Glucose Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
glucose.data <- positive.values(glucose.data, "Glucose")
model.glucose <- fit.outcome.model(glucose.data, "value",
                                 c("RaceEthnicity", "AgeInYears", "GenderName"),
                                 "Glucose")
```

::: {.cell-output .cell-output-stdout}

```
Glucose: GenderName constant within this matched sample and dropped from the adjusted model (n = 55)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.glucose <- adjusted.means(model.glucose, "Glucose")

## 2. Within-stratum Cushing–Control difference
contrast.glucose <- stratum.contrasts(model.glucose, "Glucose")

## 3. Interaction term
interaction_row.glucose <- interaction.row(model.glucose, "Glucose")

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.glucose %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.glucose <- means_wide %>%
  left_join(contrast.glucose, by = c("Outcome", "Obesity"))

glucose.summary %>% kable(caption="Summary of glucose levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of glucose levels by obesity and pre-existing Cushing's

| Cushings|Obesity   |     mean|        se|        sd|  n|
|--------:|:---------|--------:|---------:|---------:|--:|
|        0|Non-Obese | 101.8571|  5.702203|  30.17322| 28|
|        0|Obese     | 111.1364|  8.586281|  40.27323| 22|
|        1|Non-Obese | 105.0000|        NA|        NA|  1|
|        1|Obese     | 139.7500| 51.891513| 103.78303|  4|


:::

```{.r .cell-code}
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=glucose.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on Glucose")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on Glucose

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           | 101.857143|  7.980841| 12.7627086| 0.0000000|
|Cushings              |   3.142857| 42.978142|  0.0731269| 0.9419912|
|ObesityObese          |   9.279221| 12.031570|  0.7712394| 0.4441237|
|Cushings:ObesityObese |  25.470779| 48.724144|  0.5227548| 0.6034086|


:::

```{.r .cell-code}
lm(value ~ Cushings + BMI + Cushings:Obesity,data=glucose.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on Glucose")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on Glucose

|term                  |   estimate|  std.error| statistic|   p.value|
|:---------------------|----------:|----------:|---------:|---------:|
|(Intercept)           | 98.6939730| 22.0749982| 4.4708485| 0.0000437|
|Cushings              |  0.6835881| 43.1135800| 0.0158555| 0.9874115|
|BMI                   |  0.2462390|  0.7219232| 0.3410875| 0.7344390|
|Cushings:ObesityObese | 31.3009260| 48.5015768| 0.6453589| 0.5215876|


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

summary(m.out.alt, standardize = TRUE)  # Balance statistics[5]
```

::: {.cell-output .cell-output-stdout}

```

Call:
matchit(formula = Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
    data = one.row.per.patient(filter(complete.data, RESULT_CODE %in% 
        c("ALT"))), method = "nearest", exact = c("GenderCode", 
        "RaceEthnicity"), ratio = fold)

Summary of Balance for All Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                  0.0        0.0000          1.0934
AgeInYears                               39.6       50.3569         -0.5311
GenderCodeF                               1.0        0.5229          0.9553
GenderCodeM                               0.0        0.4771         -0.9553
RaceEthnicityAsian                        0.0        0.0504         -0.2303
RaceEthnicityBlack                        0.2        0.0973          0.2568
RaceEthnicityHispanic or Latino           0.0        0.0365         -0.1946
RaceEthnicityOther                        0.0        0.0346         -0.1894
RaceEthnicityWhite                        0.8        0.7812          0.0469
                                Var. Ratio eCDF Mean eCDF Max
distance                            1.5640    0.3743   0.6479
AgeInYears                          0.8427    0.1418   0.3991
GenderCodeF                              .    0.4771   0.4771
GenderCodeM                              .    0.4771   0.4771
RaceEthnicityAsian                       .    0.0504   0.0504
RaceEthnicityBlack                       .    0.1027   0.1027
RaceEthnicityHispanic or Latino          .    0.0365   0.0365
RaceEthnicityOther                       .    0.0346   0.0346
RaceEthnicityWhite                       .    0.0188   0.0188

Summary of Balance for Matched Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                  0.0           0.0               0
AgeInYears                               39.6          39.6               0
GenderCodeF                               1.0           1.0               0
GenderCodeM                               0.0           0.0               0
RaceEthnicityAsian                        0.0           0.0               0
RaceEthnicityBlack                        0.2           0.2               0
RaceEthnicityHispanic or Latino           0.0           0.0               0
RaceEthnicityOther                        0.0           0.0               0
RaceEthnicityWhite                        0.8           0.8               0
                                Var. Ratio eCDF Mean eCDF Max Std. Pair Dist.
distance                             1.225         0        0               0
AgeInYears                           1.225         0        0               0
GenderCodeF                              .         0        0               0
GenderCodeM                              .         0        0               0
RaceEthnicityAsian                       .         0        0               0
RaceEthnicityBlack                       .         0        0               0
RaceEthnicityHispanic or Latino          .         0        0               0
RaceEthnicityOther                       .         0        0               0
RaceEthnicityWhite                       .         0        0               0

Sample Sizes:
          Control Treated
All        441598       5
Matched        50       5
Unmatched  441548       0
Discarded       0       0
```


:::

```{.r .cell-code}
plot(m.out.alt, type = "jitter")  
```

::: {.cell-output-display}
![](figures/alt-propensity-1.png){width=672}
:::

::: {.cell-output .cell-output-stdout}

```
To identify the units, use first mouse button; to stop, use second.
```


:::

```{.r .cell-code}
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


##### Demographics of Participants with ALT Values


::: {.cell}

```{.r .cell-code}
alt.summary.gender <-
  alt.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

alt.summary.race.ethnicity <-
  alt.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

alt.summary.quant <-
  alt.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


alt.summary.table <-
  bind_rows(alt.summary.quant,
          alt.summary.gender,
          alt.summary.race.ethnicity)

alt.summary.table |>
  kable(caption="Demographic Summary for ALT List") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Demographic Summary for ALT List</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 39.60 ± 18.30 </td>
   <td style="text-align:left;"> 39.60 ± 20.26 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 29.72 ± 7.18 </td>
   <td style="text-align:left;"> 34.04 ± 7.18 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 50 (100.00%) </td>
   <td style="text-align:left;"> 5 (100.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 40 (80.00%) </td>
   <td style="text-align:left;"> 4 (80.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Black </td>
   <td style="text-align:left;"> 10 (20.00%) </td>
   <td style="text-align:left;"> 1 (20.00%) </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(alt.summary.table,"Demographic Summary - ALT Sample.csv")

#statistics for BMI
alt.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for ALT sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro Wilk test for BMI for ALT sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> shapiro.p </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 9.817083e-23 </td>
  </tr>
  <tr>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 8.846699e-58 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
wilcox.test(BMI~Cushings,alt.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for ALT sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Mann Whitney test for effect of Cushing's on BMI for ALT sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> statistic </th>
   <th style="text-align:right;"> p.value </th>
   <th style="text-align:left;"> method </th>
   <th style="text-align:left;"> alternative </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 82 </td>
   <td style="text-align:right;"> 0.2133993 </td>
   <td style="text-align:left;"> Wilcoxon rank sum test with continuity correction </td>
   <td style="text-align:left;"> two.sided </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
gender.chisq(alt.summary.gender,
             "Chi-squared test for equal proportions of males and females in the ALT sample")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Chi-squared test for equal proportions of males and females in the ALT sample -- NOT RUN: fewer than two of Male/Female present with parseable counts.</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 50 (100.00%) </td>
   <td style="text-align:left;"> 5 (100.00%) </td>
   <td style="text-align:right;"> 5 </td>
  </tr>
</tbody>
</table>

`````
:::
:::



::: {.cell}

```{.r .cell-code}
alt.summary <-
  alt.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            sd=sd(value,na.rm=T),
            n=length(value))

library(ggplot2)
ggplot(alt.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="ALT (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/alt-analysis-1.png){width=672}
:::

```{.r .cell-code}
ggplot(alt.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="ALT (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/alt-analysis-2.png){width=672}
:::

```{.r .cell-code}
ggplot(alt.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="ALT (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/alt-analysis-3.png){width=672}
:::

```{.r .cell-code}
ggplot(alt.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="ALT (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/alt-analysis-4.png){width=672}
:::

```{.r .cell-code}
library(knitr)
alt.summary %>% kable(caption="Summary of ALT levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of ALT levels by obesity and pre-existing Cushing's

| Cushings|Obesity   |     mean|        se|       sd|  n|
|--------:|:---------|--------:|---------:|--------:|--:|
|        0|Non-Obese | 33.04167|  7.355733| 36.03559| 24|
|        0|Obese     | 22.38462|  2.305229| 11.75441| 26|
|        1|Non-Obese | 28.00000|        NA|       NA|  1|
|        1|Obese     | 39.50000| 11.863810| 23.72762|  4|


:::

```{.r .cell-code}
library(broom)
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=alt.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on ALT")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on ALT

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  33.041667|  5.348180|  6.1781138| 0.0000001|
|Cushings              |  -5.041667| 26.740902| -0.1885376| 0.8512034|
|ObesityObese          | -10.657051|  7.416592| -1.4369203| 0.1568475|
|Cushings:ObesityObese |  22.157051| 30.217492|  0.7332525| 0.4667617|


:::
:::


##### ALT Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
alt.data <- positive.values(alt.data, "ALT")
model.alt <- fit.outcome.model(alt.data, "value",
                                 c("RaceEthnicity", "AgeInYears", "GenderName"),
                                 "ALT")
```

::: {.cell-output .cell-output-stdout}

```
ALT: GenderName constant within this matched sample and dropped from the adjusted model (n = 55)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.alt <- adjusted.means(model.alt, "ALT")

## 2. Within-stratum Cushing–Control difference
contrast.alt <- stratum.contrasts(model.alt, "ALT")

## 3. Interaction term
interaction_row.alt <- interaction.row(model.alt, "ALT")

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.alt %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.alt <- means_wide %>%
  left_join(contrast.alt, by = c("Outcome", "Obesity"))

alt.summary %>% kable(caption="Summary of ALT levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of ALT levels by obesity and pre-existing Cushing's

| Cushings|Obesity   |     mean|        se|       sd|  n|
|--------:|:---------|--------:|---------:|--------:|--:|
|        0|Non-Obese | 33.04167|  7.355733| 36.03559| 24|
|        0|Obese     | 22.38462|  2.305229| 11.75441| 26|
|        1|Non-Obese | 28.00000|        NA|       NA|  1|
|        1|Obese     | 39.50000| 11.863810| 23.72762|  4|


:::

```{.r .cell-code}
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=alt.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on ALT")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on ALT

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  33.041667|  5.348180|  6.1781138| 0.0000001|
|Cushings              |  -5.041667| 26.740902| -0.1885376| 0.8512034|
|ObesityObese          | -10.657051|  7.416592| -1.4369203| 0.1568475|
|Cushings:ObesityObese |  22.157051| 30.217492|  0.7332525| 0.4667617|


:::

```{.r .cell-code}
lm(value ~ Cushings + BMI + Cushings:Obesity,data=alt.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on ALT")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on ALT

|term                  |   estimate|  std.error|  statistic|   p.value|
|:---------------------|----------:|----------:|----------:|---------:|
|(Intercept)           | 37.5843164| 16.0265323|  2.3451309| 0.0229495|
|Cushings              | -1.8366628| 27.1227277| -0.0677167| 0.9462759|
|BMI                   | -0.3393144|  0.5241717| -0.6473344| 0.5203188|
|Cushings:ObesityObese | 16.2527828| 30.6506263|  0.5302594| 0.5982334|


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

summary(m.out.ast, standardize = TRUE)  # Balance statistics[5]
```

::: {.cell-output .cell-output-stdout}

```

Call:
matchit(formula = Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
    data = one.row.per.patient(filter(complete.data, RESULT_CODE %in% 
        c("AST"))), method = "nearest", exact = c("GenderCode", 
        "RaceEthnicity"), ratio = fold)

Summary of Balance for All Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                  0.0        0.0000          1.0934
AgeInYears                               39.6       50.3635         -0.5314
GenderCodeF                               1.0        0.5230          0.9551
GenderCodeM                               0.0        0.4770         -0.9551
RaceEthnicityAsian                        0.0        0.0504         -0.2303
RaceEthnicityBlack                        0.2        0.0973          0.2567
RaceEthnicityHispanic or Latino           0.0        0.0365         -0.1946
RaceEthnicityOther                        0.0        0.0346         -0.1894
RaceEthnicityWhite                        0.8        0.7812          0.0470
                                Var. Ratio eCDF Mean eCDF Max
distance                            1.5638    0.3738   0.6478
AgeInYears                          0.8430    0.1419   0.3994
GenderCodeF                              .    0.4770   0.4770
GenderCodeM                              .    0.4770   0.4770
RaceEthnicityAsian                       .    0.0504   0.0504
RaceEthnicityBlack                       .    0.1027   0.1027
RaceEthnicityHispanic or Latino          .    0.0365   0.0365
RaceEthnicityOther                       .    0.0346   0.0346
RaceEthnicityWhite                       .    0.0188   0.0188

Summary of Balance for Matched Data:
                                Means Treated Means Control Std. Mean Diff.
distance                                  0.0           0.0               0
AgeInYears                               39.6          39.6               0
GenderCodeF                               1.0           1.0               0
GenderCodeM                               0.0           0.0               0
RaceEthnicityAsian                        0.0           0.0               0
RaceEthnicityBlack                        0.2           0.2               0
RaceEthnicityHispanic or Latino           0.0           0.0               0
RaceEthnicityOther                        0.0           0.0               0
RaceEthnicityWhite                        0.8           0.8               0
                                Var. Ratio eCDF Mean eCDF Max Std. Pair Dist.
distance                             1.225         0        0               0
AgeInYears                           1.225         0        0               0
GenderCodeF                              .         0        0               0
GenderCodeM                              .         0        0               0
RaceEthnicityAsian                       .         0        0               0
RaceEthnicityBlack                       .         0        0               0
RaceEthnicityHispanic or Latino          .         0        0               0
RaceEthnicityOther                       .         0        0               0
RaceEthnicityWhite                       .         0        0               0

Sample Sizes:
          Control Treated
All        440923       5
Matched        50       5
Unmatched  440873       0
Discarded       0       0
```


:::

```{.r .cell-code}
plot(m.out.ast, type = "jitter")  
```

::: {.cell-output-display}
![](figures/ast-propensity-1.png){width=672}
:::

::: {.cell-output .cell-output-stdout}

```
To identify the units, use first mouse button; to stop, use second.
```


:::

```{.r .cell-code}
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


##### Demographics of Participants with AST Values


::: {.cell}

```{.r .cell-code}
ast.summary.gender <-
  ast.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

ast.summary.race.ethnicity <-
  ast.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

ast.summary.quant <-
  ast.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


ast.summary.table <-
  bind_rows(ast.summary.quant,
          ast.summary.gender,
          ast.summary.race.ethnicity)

ast.summary.table |>
  kable(caption="Demographic Summary for AST List") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Demographic Summary for AST List</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 39.60 ± 18.30 </td>
   <td style="text-align:left;"> 39.60 ± 20.26 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 29.72 ± 7.18 </td>
   <td style="text-align:left;"> 34.04 ± 7.18 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 50 (100.00%) </td>
   <td style="text-align:left;"> 5 (100.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 40 (80.00%) </td>
   <td style="text-align:left;"> 4 (80.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Black </td>
   <td style="text-align:left;"> 10 (20.00%) </td>
   <td style="text-align:left;"> 1 (20.00%) </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(ast.summary.table,"Demographic Summary - AST Sample.csv")

#statistics for BMI
ast.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for AST sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro Wilk test for BMI for AST sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> shapiro.p </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 6.564662e-26 </td>
  </tr>
  <tr>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 9.023465e-58 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
wilcox.test(BMI~Cushings,ast.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for AST sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Mann Whitney test for effect of Cushing's on BMI for AST sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> statistic </th>
   <th style="text-align:right;"> p.value </th>
   <th style="text-align:left;"> method </th>
   <th style="text-align:left;"> alternative </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 82 </td>
   <td style="text-align:right;"> 0.2133993 </td>
   <td style="text-align:left;"> Wilcoxon rank sum test with continuity correction </td>
   <td style="text-align:left;"> two.sided </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
gender.chisq(ast.summary.gender,
             "Chi-squared test for equal proportions of males and females in the AST sample")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Chi-squared test for equal proportions of males and females in the AST sample -- NOT RUN: fewer than two of Male/Female present with parseable counts.</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 50 (100.00%) </td>
   <td style="text-align:left;"> 5 (100.00%) </td>
   <td style="text-align:right;"> 5 </td>
  </tr>
</tbody>
</table>

`````
:::
:::



::: {.cell}

```{.r .cell-code}
ast.summary <-
  ast.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            sd=sd(value,na.rm=T),
            n=length(value))

library(ggplot2)
ggplot(ast.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="AST (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/ast-analysis-1.png){width=672}
:::

```{.r .cell-code}
ggplot(ast.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="AST (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/ast-analysis-2.png){width=672}
:::

```{.r .cell-code}
ggplot(ast.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="AST (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/ast-analysis-3.png){width=672}
:::

```{.r .cell-code}
ggplot(ast.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="AST (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/ast-analysis-4.png){width=672}
:::

```{.r .cell-code}
library(knitr)
ast.summary %>% kable(caption="Summary of AST levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of AST levels by obesity and pre-existing Cushing's

| Cushings|Obesity   |     mean|       se|        sd|  n|
|--------:|:---------|--------:|--------:|---------:|--:|
|        0|Non-Obese | 32.83333| 5.756429| 28.200627| 24|
|        0|Obese     | 22.23077| 1.405820|  7.168306| 26|
|        1|Non-Obese | 29.00000|       NA|        NA|  1|
|        1|Obese     | 26.50000| 5.330729| 10.661457|  4|


:::

```{.r .cell-code}
library(broom)
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=ast.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on AST")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on AST

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  32.833333|  4.033859|  8.1394354| 0.0000000|
|Cushings              |  -3.833333| 20.169294| -0.1900579| 0.8500182|
|ObesityObese          | -10.602564|  5.593956| -1.8953608| 0.0637189|
|Cushings:ObesityObese |   8.102564| 22.791508|  0.3555080| 0.7236753|


:::
:::


##### AST Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
ast.data <- positive.values(ast.data, "AST")
model.ast <- fit.outcome.model(ast.data, "value",
                                 c("RaceEthnicity", "AgeInYears", "GenderName"),
                                 "AST")
```

::: {.cell-output .cell-output-stdout}

```
AST: GenderName constant within this matched sample and dropped from the adjusted model (n = 55)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.ast <- adjusted.means(model.ast, "AST")

## 2. Within-stratum Cushing–Control difference
contrast.ast <- stratum.contrasts(model.ast, "AST")

## 3. Interaction term
interaction_row.ast <- interaction.row(model.ast, "AST")

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.ast %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.ast <- means_wide %>%
  left_join(contrast.ast, by = c("Outcome", "Obesity"))

ast.summary %>% kable(caption="Summary of AST levels by obesity and pre-existing Cushing's")
```

::: {.cell-output-display}


Table: Summary of AST levels by obesity and pre-existing Cushing's

| Cushings|Obesity   |     mean|       se|        sd|  n|
|--------:|:---------|--------:|--------:|---------:|--:|
|        0|Non-Obese | 32.83333| 5.756429| 28.200627| 24|
|        0|Obese     | 22.23077| 1.405820|  7.168306| 26|
|        1|Non-Obese | 29.00000|       NA|        NA|  1|
|        1|Obese     | 26.50000| 5.330729| 10.661457|  4|


:::

```{.r .cell-code}
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=ast.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on AST")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on AST

|term                  |   estimate| std.error|  statistic|   p.value|
|:---------------------|----------:|---------:|----------:|---------:|
|(Intercept)           |  32.833333|  4.033859|  8.1394354| 0.0000000|
|Cushings              |  -3.833333| 20.169294| -0.1900579| 0.8500182|
|ObesityObese          | -10.602564|  5.593956| -1.8953608| 0.0637189|
|Cushings:ObesityObese |   8.102564| 22.791508|  0.3555080| 0.7236753|


:::

```{.r .cell-code}
lm(value ~ Cushings + BMI + Cushings:Obesity,data=ast.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on AST")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on AST

|term                  |   estimate|  std.error|  statistic|   p.value|
|:---------------------|----------:|----------:|----------:|---------:|
|(Intercept)           | 42.1962739| 12.1230634|  3.4806610| 0.0010340|
|Cushings              | -1.7670195| 20.5166371| -0.0861262| 0.9317034|
|BMI                   | -0.5005529|  0.3965029| -1.2624192| 0.2125402|
|Cushings:ObesityObese |  4.5112535| 23.1852705|  0.1945741| 0.8464994|


:::
:::



### LDL Cholesterol


::: {.cell}

```{.r .cell-code}
m.out.ldl <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity,
                 data = ldl.pool,
                 method = "nearest",
                 exact = c("GenderCode", "RaceEthnicity"),
                 ratio=fold) # Force exact matches

summary(m.out.ldl, standardize = TRUE)  # Balance statistics[5]
plot(m.out.ldl, type = "jitter")  

matched_data.ldl <- match.data(m.out.ldl)

ldl.data <- 
  matched_data.ldl |>
  mutate(value = parse.lab.value(VALUE)) %>% #forced into numeric form  
  arrange(desc(DeID_AdmitDate)) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese"))  |>
  filter(!is.na(Obesity)) 
```
:::


#### Demographics of Participants with LDL-C Values


::: {.cell}

```{.r .cell-code}
ldl.summary.gender <-
  ldl.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

ldl.summary.race.ethnicity <-
  ldl.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

ldl.summary.quant <-
  ldl.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


ldl.summary.table <-
  bind_rows(ldl.summary.quant,
          ldl.summary.gender,
          ldl.summary.race.ethnicity)

ldl.summary.table |>
  kable(caption="Demographic Summary for LDL-C List") |>
  kable_styling(full_width = FALSE, position = "center")

write_csv(ldl.summary.table,"Demographic Summary - LDL-C Sample.csv")

#statistics for BMI
ldl.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for LDL-C sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")

wilcox.test(BMI~Cushings,ldl.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for LDL-C sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")

gender.chisq(ldl.summary.gender,
             "Chi-squared test for equal proportions of males and females in the LDL-C sample")
```
:::



::: {.cell}

```{.r .cell-code}
ldl.summary <-
  ldl.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            sd=sd(value,na.rm=T),
            n=length(value))

ggplot(ldl.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="LDL Cholesterol (mg/dL)", x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")

ggplot(ldl.summary,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="LDL Cholesterol (mg/dL)", x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")

ggplot(ldl.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="LDL Cholesterol (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")

ggplot(ldl.data,
       aes(y=value,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="LDL Cholesterol (mg/dL)",x="") +
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")

ldl.summary %>% kable(caption="Summary of LDL-C levels by obesity and pre-existing Cushing's")

lm(value ~ Cushings + Obesity + Cushings:Obesity,data=ldl.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on LDL-C")

lm(value ~ Cushings + BMI + Cushings:Obesity,data=ldl.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on LDL-C")
```
:::


#### LDL-C Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.  

**Important**: This model unlike all the otehrs was not adjusted for RaceEthnicity, as all participants with a LDL-C value were of the same Race/Ethnicity (White).


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
ldl.data <- positive.values(ldl.data, "LDL-C")
model.ldl <- fit.outcome.model(ldl.data, "value",
                                 c("AgeInYears", "GenderName"),
                                 "LDL-C")

## 1. Adjusted means
emm.ldl <- adjusted.means(model.ldl, "LDL-C")

## 2. Within-stratum Cushing–Control difference
contrast.ldl <- stratum.contrasts(model.ldl, "LDL-C")

## 3. Interaction term
interaction_row.ldl <- interaction.row(model.ldl, "LDL-C")

## 4. Combine into one publication-style table:
# Pivot adjusted means to wide format (Control vs Cushing side by side)
means_wide <- emm.ldl %>%
  mutate(Cushings = ifelse(Cushings == 1, "Cushing", "Control")) %>%
  pivot_wider(names_from = Cushings, values_from = Mean_CI)

# Merge means with differences
table.ldl <- means_wide %>%
  left_join(contrast.ldl, by = c("Outcome", "Obesity"))

ldl.summary %>% kable(caption="Summary of LDL-C levels by obesity and pre-existing Cushing's")
lm(value ~ Cushings + Obesity + Cushings:Obesity,data=ldl.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on LDL-C")

lm(value ~ Cushings + BMI + Cushings:Obesity,data=ldl.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on LDL-C")
```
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
  # TimePoint describes the LAB relative to the procedure.  The previous coding
  # was inverted: it assigned "Before" when cushings_procedure <= DeID_AdmitDate,
  # i.e. when the lab came AFTER the procedure, and the filter below then kept
  # exactly those rows.  The analysis therefore ran on post-treatment labs while
  # the methods described pre-procedure ones, and ProcedureFollowUp was always
  # negative so the 365-day window never excluded anything.
  mutate(TimePoint = case_when(DeID_AdmitDate <  cushings_procedure ~ "Before",
                               DeID_AdmitDate >= cushings_procedure ~ "After",
                               .default="Unknown")) %>% # lab before or after the procedure
  # positive = this many days BEFORE the procedure
  mutate(ProcedureFollowUp = as.numeric(difftime(cushings_procedure,
                                                 as_date(DeID_AdmitDate),
                                                 units = "days")))
```

::: {.cell-output .cell-output-stdout}

```
Coerced control column BPMeanNonInvasive from character to numeric; 53 of 19866876 non-missing values did not parse (e.g. NIBP MAP)
Coerced control column BPDiaNonInvasive from character to numeric; 85 of 59557857 non-missing values did not parse (e.g. 85', 6'6, BP Dias,  , 70?)
Coerced control column BPSysNonInvasive from character to numeric; 84 of 59578643 non-missing values did not parse (e.g. 105-, 104?, 122?, BP Sys,  )
```


:::

```{.r .cell-code}
# This was the last use of the 205M-row encounter table and of the unbound
# blood pressure halves.  Freeing them here is what keeps the peak down, since
# bp.results is itself ~60M rows and everything after this point works from it.
rm(control.encounters.all, bp.data.controls, bp.data.cases)
gc()
```

::: {.cell-output .cell-output-stdout}

```
             used    (Mb)  gc trigger     (Mb)    max used     (Mb)
Ncells   27926565  1491.5   344921854  18420.9   270792551  14461.9
Vcells 5783114742 44121.7 14313227302 109201.3 14311729131 109189.9
```


:::

```{.r .cell-code}
#filtered out lab results outside of our interval
bp.results.filtered <-
  bp.results |>
  # keep pre-procedure labs within the window; controls have no procedure date
  # (TimePoint "Unknown", ProcedureFollowUp NA) and are all retained
  filter(TimePoint != "After") |>
  filter(is.na(ProcedureFollowUp) |
           (ProcedureFollowUp > 0 & ProcedureFollowUp <= procedure.result.interval))
  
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

* **Had Laboratory Results**: We also removed 12425 lab results from Cushing's patients because they were outside of our acceptable window of 365 days before their procedure.  This eliminated a total of **159** Cushings patients from our dataset.

* **Missing Demographic Data** After filtering out missing demographic data we had 29 cases and 772733 controls with lab results.  The specific pieces of missing information are found here:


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
|Any_na       |                204|
|Ethnicity_na |                200|
|Gender_na    |                199|
|Race_na      |                199|
|Age_na       |                 12|


:::
:::


Our final dataset for blood pressure therefore included **46** Cushing's patients, and we had the ability to draw from **572594** control patients.


#### Blood Pressure Propensity Mapping


::: {.cell}

```{.r .cell-code}
# Keep only vital-signs rows that carry a usable blood pressure before choosing
# each patient's row.  one.row.per.patient() picks the most recent row with a
# BMI, and a vital-signs row need not record a blood pressure, so without this
# a patient could be matched on a row with no BP outcome at all.  Such patients
# fall out of every BP model, which shrinks the fitted sample and is the likely
# reason a covariate was constant in it.  "Usable" means MAP can be obtained: measured
# directly, or from SBP and DBP, matching the MAP_imputed rule below.
bp.data <- bp.data |>
  filter(!is.na(BPMeanNonInvasive) |
           (!is.na(BPSysNonInvasive) & !is.na(BPDiaNonInvasive)))

m.out.bp <- matchit(Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
                 data = bp.data |> one.row.per.patient(), 
                 method = "nearest", 
                 exact = c("GenderCode", "RaceEthnicity"),# Force exact matches
                 ratio=fold) 

summary(m.out.bp, standardize = TRUE)  # Balance statistics[5]
```

::: {.cell-output .cell-output-stdout}

```

Call:
matchit(formula = Cushings ~ AgeInYears + GenderCode + RaceEthnicity, 
    data = one.row.per.patient(bp.data), method = "nearest", 
    exact = c("GenderCode", "RaceEthnicity"), ratio = fold)

Summary of Balance for All Data:
                                Means Treated Means Control Std. Mean Diff.
distance                               0.0000        0.0000          1.9341
AgeInYears                            41.5000       45.0178         -0.1881
GenderCodeF                            1.0000        0.5157          0.9691
GenderCodeM                            0.0000        0.4843         -0.9691
RaceEthnicityAsian                     0.0000        0.0538         -0.2385
RaceEthnicityBlack                     0.1667        0.0944          0.1938
RaceEthnicityHispanic or Latino        0.0000        0.0394         -0.2026
RaceEthnicityOther                     0.0000        0.0380         -0.1988
RaceEthnicityWhite                     0.8333        0.7743          0.1584
                                Var. Ratio eCDF Mean eCDF Max
distance                            0.3694    0.3782   0.6487
AgeInYears                          0.5745    0.1036   0.2385
GenderCodeF                              .    0.4843   0.4843
GenderCodeM                              .    0.4843   0.4843
RaceEthnicityAsian                       .    0.0538   0.0538
RaceEthnicityBlack                       .    0.0722   0.0722
RaceEthnicityHispanic or Latino          .    0.0394   0.0394
RaceEthnicityOther                       .    0.0380   0.0380
RaceEthnicityWhite                       .    0.0590   0.0590

Summary of Balance for Matched Data:
                                Means Treated Means Control Std. Mean Diff.
distance                               0.0000        0.0000               0
AgeInYears                            41.5000       41.5000               0
GenderCodeF                            1.0000        1.0000               0
GenderCodeM                            0.0000        0.0000               0
RaceEthnicityAsian                     0.0000        0.0000               0
RaceEthnicityBlack                     0.1667        0.1667               0
RaceEthnicityHispanic or Latino        0.0000        0.0000               0
RaceEthnicityOther                     0.0000        0.0000               0
RaceEthnicityWhite                     0.8333        0.8333               0
                                Var. Ratio eCDF Mean eCDF Max Std. Pair Dist.
distance                              1.18         0        0               0
AgeInYears                            1.18         0        0               0
GenderCodeF                              .         0        0               0
GenderCodeM                              .         0        0               0
RaceEthnicityAsian                       .         0        0               0
RaceEthnicityBlack                       .         0        0               0
RaceEthnicityHispanic or Latino          .         0        0               0
RaceEthnicityOther                       .         0        0               0
RaceEthnicityWhite                       .         0        0               0

Sample Sizes:
          Control Treated
All        755514       6
Matched        60       6
Unmatched  755454       0
Discarded       0       0
```


:::

```{.r .cell-code}
plot(m.out.bp, type = "jitter")         # Propensity score distribution[5]
```

::: {.cell-output-display}
![](figures/bp-propensity-1.png){width=672}
:::

::: {.cell-output .cell-output-stdout}

```
To identify the units, use first mouse button; to stop, use second.
```


:::

```{.r .cell-code}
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

# Diagnostic: how many matched patients actually have each BP outcome.
# one.row.per.patient() picks each patient's row on BMI alone, not on whether
# that vital-signs row carries a blood pressure, so a matched patient can enter
# with no BP outcome.  If these counts are far below `matched`, that explains a
# covariate being constant among the rows the BP models fit.
bp.data |>
  group_by(Cushings) |>
  summarise(matched    = n(),
            MAP        = sum(!is.na(MAP_imputed)),
            SBP        = sum(!is.na(BPSysNonInvasive)),
            DBP        = sum(!is.na(BPDiaNonInvasive)),
            Race.MAP   = n_distinct(RaceEthnicity[!is.na(MAP_imputed)]),
            Gender.MAP = n_distinct(GenderName[!is.na(MAP_imputed)])) |>
  knitr::kable(caption = "Matched blood pressure sample: patients with a usable outcome, and covariate levels among them")
```

::: {.cell-output-display}


Table: Matched blood pressure sample: patients with a usable outcome, and covariate levels among them

| Cushings| matched| MAP| SBP| DBP| Race.MAP| Gender.MAP|
|--------:|-------:|---:|---:|---:|--------:|----------:|
|        0|      60|  60|  60|  60|        2|          1|
|        1|       6|   6|   6|   6|        2|          1|


:::
:::


Mean arterial pressure was directly measured in the majority of cases. When MAP was missing but systolic and diastolic BP were available (n=63), MAP was calculated as (SBP + 2×DBP)/3. The calculated values showed high agreement with measured MAP (r=0.96, mean difference=-1.44 ± 3.83 mmHg) in cases where both were available.


#### Demographics of Participants with Blood Pressure Values


::: {.cell}

```{.r .cell-code}
bp.summary.gender <-
  bp.data |>
  tabyl(GenderName,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=GenderName)|>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

bp.summary.race.ethnicity <-
  bp.data |>
  tabyl(RaceEthnicity,Cushings) |>
  adorn_percentages("col") %>%
  adorn_pct_formatting(digits = 2) %>%
  adorn_ns(position = "front") %>%
  mutate(across(starts_with("."), ~ paste0(.x))) %>%
  mutate(across(starts_with("."), ~ gsub("(.+)% \\((.+)\\)", "\\2 (\\1%)", .x))) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=RaceEthnicity) |>
  mutate(Cushings_count = as.numeric(str_extract(`Cushing's`, "^\\d+"))) |>
  arrange(desc(Cushings_count)) |>
  select(-Cushings_count)

bp.summary.quant <-
  bp.data |>
  group_by(Cushings) %>%
  summarise(
    Age_Mean = mean(AgeInYears, na.rm = TRUE),
    Age_SD = sd(AgeInYears),
    BMI_Mean = mean(BMI, na.rm = TRUE),
    BMI_SD = sd(BMI)
  ) %>%
  mutate(
    Age = sprintf("%.2f ± %.2f", Age_Mean, Age_SD),
    BMI = sprintf("%.2f ± %.2f", BMI_Mean, BMI_SD)
  ) %>%
  select(Cushings, Age, BMI)  |>
  pivot_longer(cols=c('Age','BMI')) |>
  pivot_wider(names_from=Cushings) |>
  rename(Controls=`0`,
         `Cushing's`=`1`,
         Group=name)


bp.summary.table <-
  bind_rows(bp.summary.quant,
          bp.summary.gender,
          bp.summary.race.ethnicity)

bp.summary.table |>
  kable(caption="Demographic Summary for Blood Pressure List") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Demographic Summary for Blood Pressure List</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Age </td>
   <td style="text-align:left;"> 41.50 ± 17.22 </td>
   <td style="text-align:left;"> 41.50 ± 18.71 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> BMI </td>
   <td style="text-align:left;"> 28.47 ± 7.53 </td>
   <td style="text-align:left;"> 35.26 ± 7.09 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 60 (100.00%) </td>
   <td style="text-align:left;"> 6 (100.00%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> White </td>
   <td style="text-align:left;"> 50 (83.33%) </td>
   <td style="text-align:left;"> 5 (83.33%) </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Black </td>
   <td style="text-align:left;"> 10 (16.67%) </td>
   <td style="text-align:left;"> 1 (16.67%) </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(bp.summary.table,"Demographic Summary - Blood Pressure Sample.csv")

#statistics for BMI
bp.data |>
  group_by(Cushings) |>
  summarize(shapiro.p=shapiro.test(sample(BMI,3000,replace=T))$p.value) |>
  kable(caption="Shapiro Wilk test for BMI for Blood Pressure sample", digits=c(1,99)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Shapiro Wilk test for BMI for Blood Pressure sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> Cushings </th>
   <th style="text-align:right;"> shapiro.p </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 0 </td>
   <td style="text-align:right;"> 6.011009e-36 </td>
  </tr>
  <tr>
   <td style="text-align:right;"> 1 </td>
   <td style="text-align:right;"> 2.103406e-55 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
wilcox.test(BMI~Cushings,bp.data) |>
  tidy() |>
  kable(caption="Mann Whitney test for effect of Cushing's on BMI for Blood Pressure sample",
        digits=c(1,99,1,1)) |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Mann Whitney test for effect of Cushing's on BMI for Blood Pressure sample</caption>
 <thead>
  <tr>
   <th style="text-align:right;"> statistic </th>
   <th style="text-align:right;"> p.value </th>
   <th style="text-align:left;"> method </th>
   <th style="text-align:left;"> alternative </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:right;"> 87 </td>
   <td style="text-align:right;"> 0.03909256 </td>
   <td style="text-align:left;"> Wilcoxon rank sum test with continuity correction </td>
   <td style="text-align:left;"> two.sided </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
gender.chisq(bp.summary.gender,
             "Chi-squared test for equal proportions of males and females in the Blood Pressure sample")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Chi-squared test for equal proportions of males and females in the Blood Pressure sample -- NOT RUN: fewer than two of Male/Female present with parseable counts.</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Group </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> n </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Female </td>
   <td style="text-align:left;"> 60 (100.00%) </td>
   <td style="text-align:left;"> 6 (100.00%) </td>
   <td style="text-align:right;"> 6 </td>
  </tr>
</tbody>
</table>

`````
:::
:::


#### Mean Arterial Pressure


::: {.cell}

```{.r .cell-code}
#MAP
bp.summary.map <-
  bp.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(MAP_imputed,na.rm=T),
            se=se(MAP_imputed),
            sd=sd(MAP_imputed,na.rm=T),
            n=length(MAP_imputed))

ggplot(bp.summary.map,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Blood Pressure (Mean; mmHg)", x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-map-1.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.summary.map,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Blood Pressure (Mean; mmHg)", x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-map-2.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.data,
       aes(y=MAP_imputed,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Blood Pressure (Mean; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-map-3.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.data,
       aes(y=MAP_imputed,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Blood Pressure (Mean; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-map-4.png){width=672}
:::

```{.r .cell-code}
bp.summary.map %>% kable(caption="Summary of blood pressure levels by obesity and pre-existing Cushing's (Mean)")
```

::: {.cell-output-display}


Table: Summary of blood pressure levels by obesity and pre-existing Cushing's (Mean)

| Cushings|Obesity   |      mean|       se|        sd|  n|
|--------:|:---------|---------:|--------:|---------:|--:|
|        0|Non-Obese |  84.71795| 1.790812| 11.183619| 39|
|        0|Obese     |  90.42857| 2.460067| 11.273441| 21|
|        1|Non-Obese | 113.66667|       NA|        NA|  1|
|        1|Obese     | 100.33333| 2.433562|  5.441609|  5|


:::

```{.r .cell-code}
lm(MAP_imputed ~ Cushings + Obesity + Cushings:Obesity,data=bp.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on Blood Pressure (Mean)")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on Blood Pressure (Mean)

|term                  |   estimate| std.error| statistic|   p.value|
|:---------------------|----------:|---------:|---------:|---------:|
|(Intercept)           |  84.717949|  1.750935| 48.384404| 0.0000000|
|Cushings              |  28.948718| 11.073885|  2.614143| 0.0112140|
|ObesityObese          |   5.710623|  2.959620|  1.929512| 0.0582466|
|Cushings:ObesityObese | -19.043956| 12.338458| -1.543463| 0.1278076|


:::

```{.r .cell-code}
lm(MAP_imputed ~ Cushings + BMI + Cushings:Obesity,data=bp.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on Blood Pressure (Mean)")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on Blood Pressure (Mean)

|term                  |  estimate|  std.error| statistic|   p.value|
|:---------------------|---------:|----------:|---------:|---------:|
|(Intercept)           |  74.15352|  5.4349963| 13.643711| 0.0000000|
|Cushings              |  29.43820| 10.9114841|  2.697910| 0.0089768|
|BMI                   |   0.44124|  0.1845318|  2.391132| 0.0198454|
|Cushings:ObesityObese | -19.91448| 12.1172414| -1.643483| 0.1053453|


:::
:::


##### MAP Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
# linear model (family = NULL); see fit.outcome.model() for why covariates may be dropped
lm.map <- fit.outcome.model(bp.data, "MAP_imputed",
                              c("RaceEthnicity", "AgeInYears", "GenderName"),
                              "Mean Arterial Pressure", family = NULL)
```

::: {.cell-output .cell-output-stdout}

```
Mean Arterial Pressure: GenderName constant within this matched sample and dropped from the adjusted model (n = 66)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.map <- adjusted.means(lm.map, "Mean Arterial Pressure")

## 2. Within-stratum Cushing–Control difference
contrast.map <- stratum.contrasts(lm.map, "Mean Arterial Pressure")

## 3. Interaction term
interaction_row.map <- interaction.row(lm.map, "Mean Arterial Pressure")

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



#### Systolic Blood Pressure


::: {.cell}

```{.r .cell-code}
#systolic
bp.summary.sys <-
  bp.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(BPSysNonInvasive,na.rm=T),
            se=se(BPSysNonInvasive),
            sd=sd(BPSysNonInvasive,na.rm=T),
            n=length(BPSysNonInvasive))

ggplot(bp.summary.sys,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Blood Pressure (Systolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-systolic-1.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.summary.sys,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Blood Pressure (Systolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-systolic-2.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.data,
       aes(y=BPSysNonInvasive,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Blood Pressure (Systolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-systolic-3.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.data,
       aes(y=BPSysNonInvasive,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Blood Pressure (Systolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-systolic-4.png){width=672}
:::

```{.r .cell-code}
bp.summary.sys %>% kable(caption="Summary of blood pressure levels by obesity and pre-existing Cushing's (Systolic)")
```

::: {.cell-output-display}


Table: Summary of blood pressure levels by obesity and pre-existing Cushing's (Systolic)

| Cushings|Obesity   |     mean|       se|       sd|  n|
|--------:|:---------|--------:|--------:|--------:|--:|
|        0|Non-Obese | 117.8462| 2.456515| 15.34093| 39|
|        0|Obese     | 128.8095| 4.280976| 19.61790| 21|
|        1|Non-Obese | 189.0000|       NA|       NA|  1|
|        1|Obese     | 135.2000| 7.116179| 15.91226|  5|


:::

```{.r .cell-code}
lm(BPSysNonInvasive ~ Cushings + Obesity + Cushings:Obesity,data=bp.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on Blood Pressure (Systolic)")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on Blood Pressure (Systolic)

|term                  |  estimate| std.error| statistic|   p.value|
|:---------------------|---------:|---------:|---------:|---------:|
|(Intercept)           | 117.84615|  2.701983| 43.614700| 0.0000000|
|Cushings              |  71.15385| 17.088838|  4.163762| 0.0000984|
|ObesityObese          |  10.96337|  4.567184|  2.400466| 0.0193893|
|Cushings:ObesityObese | -64.76337| 19.040283| -3.401387| 0.0011784|


:::

```{.r .cell-code}
lm(BPSysNonInvasive ~ Cushings + BMI + Cushings:Obesity,data=bp.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on Blood Pressure (Systolic)")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on Blood Pressure (Systolic)

|term                  |    estimate|  std.error| statistic|   p.value|
|:---------------------|-----------:|----------:|---------:|---------:|
|(Intercept)           |  96.8759320|  8.2820805| 11.697053| 0.0000000|
|Cushings              |  72.2299077| 16.6273874|  4.344032| 0.0000528|
|BMI                   |   0.8712798|  0.2811975|  3.098462| 0.0029226|
|Cushings:ObesityObese | -66.7952434| 18.4647721| -3.617442| 0.0005990|


:::
:::


##### Systolic Blood Pressure Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
# linear model (family = NULL); see fit.outcome.model() for why covariates may be dropped
lm.sbp <- fit.outcome.model(bp.data, "BPSysNonInvasive",
                              c("RaceEthnicity", "AgeInYears", "GenderName"),
                              "Systolic Blood Pressure", family = NULL)
```

::: {.cell-output .cell-output-stdout}

```
Systolic Blood Pressure: GenderName constant within this matched sample and dropped from the adjusted model (n = 66)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.sbp <- adjusted.means(lm.sbp, "Systolic Blood Pressure")

## 2. Within-stratum Cushing–Control difference
contrast.sbp <- stratum.contrasts(lm.sbp, "Systolic Blood Pressure")

## 3. Interaction term
interaction_row.sbp <- interaction.row(lm.sbp, "Systolic Blood Pressure")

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


#### Diastolic Arterial Pressure


::: {.cell}

```{.r .cell-code}
#MAP
bp.summary.dia <-
  bp.data %>%
  group_by(Cushings,Obesity) |>
  summarize(mean=mean(BPDiaNonInvasive,na.rm=T),
            se=se(BPDiaNonInvasive),
            sd=sd(BPDiaNonInvasive,na.rm=T),
            n=length(BPDiaNonInvasive))

ggplot(bp.summary.dia,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Blood Pressure (Diastolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-diastolic-1.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.summary.dia,
       aes(y=mean,
           ymin=mean- se,
           ymax=mean+ se,
           x=Obesity,
           fill=as.factor(Cushings))) +
  geom_col(position = position_dodge(width = 0.9)) +
  geom_errorbar(
    position = position_dodge(width = 0.9), # must match geom_col
    width = 0.5
  ) +
  labs(y="Blood Pressure (Diastolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-diastolic-2.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.data,
       aes(y=BPDiaNonInvasive,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Blood Pressure (Diastolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_grey() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-diastolic-3.png){width=672}
:::

```{.r .cell-code}
ggplot(bp.data,
       aes(y=BPDiaNonInvasive,
           x=BMI,
           col=as.factor(Cushings))) +
  geom_point() +
  stat_smooth(method="loess", se=F) +
  labs(y="Blood Pressure (Diastolic; mmHg)",x="") +
  geom_hline(yintercept = 60, linetype = "solid", color = "gray30") +
  coord_cartesian(ylim = c(60, NA)) +  # Use this instead of scale_y_continuous
  theme_classic(base_size=16) +
  scale_fill_umich() +
  theme(legend.position="none")
```

::: {.cell-output-display}
![](figures/bp-diastolic-4.png){width=672}
:::

```{.r .cell-code}
bp.summary.dia %>% kable(caption="Summary of blood pressure levels by obesity and pre-existing Cushing's (Diastoic)")
```

::: {.cell-output-display}


Table: Summary of blood pressure levels by obesity and pre-existing Cushing's (Diastoic)

| Cushings|Obesity   |     mean|       se|        sd|  n|
|--------:|:---------|--------:|--------:|---------:|--:|
|        0|Non-Obese | 68.20513| 1.645826| 10.278182| 39|
|        0|Obese     | 71.61905| 2.115111|  9.692658| 21|
|        1|Non-Obese | 76.00000|       NA|        NA|  1|
|        1|Obese     | 82.20000| 3.261901|  7.293833|  5|


:::

```{.r .cell-code}
lm(BPDiaNonInvasive ~ Cushings + Obesity + Cushings:Obesity,data=bp.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and Cushings on Blood Pressure (Diastolic)")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and Cushings on Blood Pressure (Diastolic)

|term                  |  estimate| std.error|  statistic|   p.value|
|:---------------------|---------:|---------:|----------:|---------:|
|(Intercept)           | 68.205128|  1.589111| 42.9203068| 0.0000000|
|Cushings              |  7.794872| 10.050420|  0.7755767| 0.4409473|
|ObesityObese          |  3.413919|  2.686088|  1.2709635| 0.2084896|
|Cushings:ObesityObese |  2.786081| 11.198119|  0.2487990| 0.8043386|


:::

```{.r .cell-code}
lm(BPDiaNonInvasive ~ Cushings + BMI + Cushings:Obesity,data=bp.data) |> 
  tidy() |> 
  kable(caption="2x2 ANOVA with Interaction for effects of Obesity and BMI on Blood Pressure (Diastolic)")
```

::: {.cell-output-display}


Table: 2x2 ANOVA with Interaction for effects of Obesity and BMI on Blood Pressure (Diastolic)

|term                  |   estimate|  std.error|  statistic|   p.value|
|:---------------------|----------:|----------:|----------:|---------:|
|(Intercept)           | 62.2570726|  4.9842110| 12.4908583| 0.0000000|
|Cushings              |  8.0146957| 10.0064720|  0.8009512| 0.4262187|
|BMI                   |  0.2508722|  0.1692265|  1.4824642| 0.1432822|
|Cushings:ObesityObese |  2.4582102| 11.1122223|  0.2212168| 0.8256506|


:::
:::


##### Diastolic Blood Pressure Statistics

Used the fully adjusted model to test the interaction between Cushings's diagnoses and obesity.


::: {.cell}

```{.r .cell-code}
#used fully adjusted model
# linear model (family = NULL); see fit.outcome.model() for why covariates may be dropped
lm.dbp <- fit.outcome.model(bp.data, "BPDiaNonInvasive",
                              c("RaceEthnicity", "AgeInYears", "GenderName"),
                              "Diastolic Blood Pressure", family = NULL)
```

::: {.cell-output .cell-output-stdout}

```
Diastolic Blood Pressure: GenderName constant within this matched sample and dropped from the adjusted model (n = 66)
```


:::

```{.r .cell-code}
## 1. Adjusted means
emm.dbp <- adjusted.means(lm.dbp, "Diastolic Blood Pressure")

## 2. Within-stratum Cushing–Control difference
contrast.dbp <- stratum.contrasts(lm.dbp, "Diastolic Blood Pressure")

## 3. Interaction term
interaction_row.dbp <- interaction.row(lm.dbp, "Diastolic Blood Pressure")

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



## Diagnostic Data on Propensity Mapping


::: {.cell}

```{.r .cell-code}
# List of matchit objects by outcome does not include LDLc
outcomes <- list(
  `Any Outcome` = m.out.all,
  Glucose = m.out.glucose, 
    HbA1c = m.out.a1c,
  ALT = m.out.alt,
  AST = m.out.ast,
  `Blood Pressure` = m.out.bp
)

# Function to extract age means ± SE per group
extract_age_summary <- function(m.out, outcome_name) {
  matched_data <- match.data(m.out)
  
  # Pre-matching summary
  pre_summary <- m.out$model$data %>% 
    group_by(Cushings) %>% 
    summarise(
      Mean = mean(AgeInYears, na.rm = TRUE),
      SE = sd(AgeInYears, na.rm = TRUE)/sqrt(n())
    ) %>% 
    mutate(Stage = "Pre-matching")
  
  # Post-matching summary
  post_summary <- matched_data %>% 
    group_by(Cushings) %>% 
    summarise(
      Mean = mean(AgeInYears, na.rm = TRUE),
      SE = sd(AgeInYears, na.rm = TRUE)/sqrt(n())
    ) %>% 
    mutate(Stage = "Post-matching")
  
  bind_rows(pre_summary, post_summary) %>% 
    mutate(Outcome = outcome_name) %>%
    select(Outcome, Stage, Cushings, Mean, SE)
}

# Function to extract SMD for AgeInYears
extract_age_smd <- function(m.out, outcome_name){
  s <- summary(m.out, standardize = TRUE)
  
  bal_all <- s$sum.all      # pre-matching balance
  bal_matched <- s$sum.matched  # post-matching balance
  
  data.frame(
    Outcome = outcome_name,
    Stage = c("Pre-matching", "Post-matching"),
    SMD_Age = c(
      bal_all["AgeInYears","Std. Mean Diff."],
      bal_matched["AgeInYears","Std. Mean Diff."]
    )
  )
}

# Apply functions to all outcomes
age_table <- bind_rows(lapply(names(outcomes), function(x) extract_age_summary(outcomes[[x]], x)))
smd_table <- bind_rows(lapply(names(outcomes), function(x) extract_age_smd(outcomes[[x]], x)))

# Merge BEFORE pivot
full_table <- full_join(age_table, smd_table, by = c("Outcome", "Stage"))

# Format for display
full_table_formatted <- full_table %>%
  mutate(
    Cushings = case_when(Cushings == 0 ~ "Control",
                         Cushings == 1 ~ "Cushing"),
    Stage = factor(Stage, levels = c("Pre-matching", "Post-matching")),
    across(c(Mean, SE, SMD_Age), ~round(., 2))
  ) %>%
  pivot_wider(
    names_from = Cushings,
    values_from = c(Mean, SE)
  ) %>%
  arrange(Outcome, Stage)
library(kableExtra)

# Display table with kableExtra
full_table_formatted %>%
  kable(caption = "Propensity Matching Summary for Age (means ± SE and SMD).") %>%
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Propensity Matching Summary for Age (means ± SE and SMD).</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Outcome </th>
   <th style="text-align:left;"> Stage </th>
   <th style="text-align:right;"> SMD_Age </th>
   <th style="text-align:right;"> Mean_Control </th>
   <th style="text-align:right;"> Mean_Cushing </th>
   <th style="text-align:right;"> SE_Control </th>
   <th style="text-align:right;"> SE_Cushing </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:right;"> -0.53 </td>
   <td style="text-align:right;"> 50.36 </td>
   <td style="text-align:right;"> 39.6 </td>
   <td style="text-align:right;"> 0.03 </td>
   <td style="text-align:right;"> 9.06 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> 39.60 </td>
   <td style="text-align:right;"> 39.6 </td>
   <td style="text-align:right;"> 2.59 </td>
   <td style="text-align:right;"> 9.06 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:right;"> -0.53 </td>
   <td style="text-align:right;"> 50.36 </td>
   <td style="text-align:right;"> 39.6 </td>
   <td style="text-align:right;"> 0.03 </td>
   <td style="text-align:right;"> 9.06 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> 39.60 </td>
   <td style="text-align:right;"> 39.6 </td>
   <td style="text-align:right;"> 2.59 </td>
   <td style="text-align:right;"> 9.06 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Any Outcome </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:right;"> -0.44 </td>
   <td style="text-align:right;"> 49.77 </td>
   <td style="text-align:right;"> 41.5 </td>
   <td style="text-align:right;"> 0.03 </td>
   <td style="text-align:right;"> 7.64 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Any Outcome </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> 41.50 </td>
   <td style="text-align:right;"> 41.5 </td>
   <td style="text-align:right;"> 2.22 </td>
   <td style="text-align:right;"> 7.64 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Blood Pressure </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:right;"> -0.19 </td>
   <td style="text-align:right;"> 45.02 </td>
   <td style="text-align:right;"> 41.5 </td>
   <td style="text-align:right;"> 0.03 </td>
   <td style="text-align:right;"> 7.64 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Blood Pressure </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> 41.50 </td>
   <td style="text-align:right;"> 41.5 </td>
   <td style="text-align:right;"> 2.22 </td>
   <td style="text-align:right;"> 7.64 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:right;"> -0.52 </td>
   <td style="text-align:right;"> 50.11 </td>
   <td style="text-align:right;"> 39.6 </td>
   <td style="text-align:right;"> 0.03 </td>
   <td style="text-align:right;"> 9.06 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> 39.60 </td>
   <td style="text-align:right;"> 39.6 </td>
   <td style="text-align:right;"> 2.59 </td>
   <td style="text-align:right;"> 9.06 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:right;"> -1.32 </td>
   <td style="text-align:right;"> 53.79 </td>
   <td style="text-align:right;"> 28.0 </td>
   <td style="text-align:right;"> 0.04 </td>
   <td style="text-align:right;"> NA </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> 28.00 </td>
   <td style="text-align:right;"> 28.0 </td>
   <td style="text-align:right;"> 0.00 </td>
   <td style="text-align:right;"> NA </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
propensity.diagnostics.table.pub <-
  full_table_formatted |>
  mutate(
    Mean_Control = sapply(Mean_Control, `[`, 1),   # takes first element
    Mean_Cushing = sapply(Mean_Cushing, `[`, 1),
    SE_Control   = sapply(SE_Control,   `[`, 1),
    SE_Cushing   = sapply(SE_Cushing,   `[`, 1)
  ) |>
  mutate(Controls= paste0(round(Mean_Control,2)," +/- ",round(SE_Control,2)),
         `Cushing's`= paste0(round(Mean_Cushing,2)," +/- ",round(SE_Cushing,2))) |>
  rename(`Standardized Mean Difference`=SMD_Age) |>
  mutate(`Standardized Mean Difference`=round(`Standardized Mean Difference`,4)) |>
  select(Outcome,Stage,Controls,`Cushing's`,`Standardized Mean Difference`)

kable(propensity.diagnostics.table.pub,caption="Publication Version of Propensity Mapping Summary") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Publication Version of Propensity Mapping Summary</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Outcome </th>
   <th style="text-align:left;"> Stage </th>
   <th style="text-align:left;"> Controls </th>
   <th style="text-align:left;"> Cushing's </th>
   <th style="text-align:right;"> Standardized Mean Difference </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:left;"> 50.36 +/- 0.03 </td>
   <td style="text-align:left;"> 39.6 +/- 9.06 </td>
   <td style="text-align:right;"> -0.53 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:left;"> 39.6 +/- 2.59 </td>
   <td style="text-align:left;"> 39.6 +/- 9.06 </td>
   <td style="text-align:right;"> 0.00 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:left;"> 50.36 +/- 0.03 </td>
   <td style="text-align:left;"> 39.6 +/- 9.06 </td>
   <td style="text-align:right;"> -0.53 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:left;"> 39.6 +/- 2.59 </td>
   <td style="text-align:left;"> 39.6 +/- 9.06 </td>
   <td style="text-align:right;"> 0.00 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Any Outcome </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:left;"> 49.77 +/- 0.03 </td>
   <td style="text-align:left;"> 41.5 +/- 7.64 </td>
   <td style="text-align:right;"> -0.44 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Any Outcome </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:left;"> 41.5 +/- 2.22 </td>
   <td style="text-align:left;"> 41.5 +/- 7.64 </td>
   <td style="text-align:right;"> 0.00 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Blood Pressure </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:left;"> 45.02 +/- 0.03 </td>
   <td style="text-align:left;"> 41.5 +/- 7.64 </td>
   <td style="text-align:right;"> -0.19 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Blood Pressure </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:left;"> 41.5 +/- 2.22 </td>
   <td style="text-align:left;"> 41.5 +/- 7.64 </td>
   <td style="text-align:right;"> 0.00 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:left;"> 50.11 +/- 0.03 </td>
   <td style="text-align:left;"> 39.6 +/- 9.06 </td>
   <td style="text-align:right;"> -0.52 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:left;"> 39.6 +/- 2.59 </td>
   <td style="text-align:left;"> 39.6 +/- 9.06 </td>
   <td style="text-align:right;"> 0.00 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> Pre-matching </td>
   <td style="text-align:left;"> 53.79 +/- 0.04 </td>
   <td style="text-align:left;"> 28 +/- NA </td>
   <td style="text-align:right;"> -1.32 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> Post-matching </td>
   <td style="text-align:left;"> 28 +/- 0 </td>
   <td style="text-align:left;"> 28 +/- NA </td>
   <td style="text-align:right;"> 0.00 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(propensity.diagnostics.table.pub,"Propensity Matching Summary - Age.csv")
```
:::


### Love Plots

Generated Love plots using ggplot for each outcome.


::: {.cell}

```{.r .cell-code}
library(cobalt)
library(ggplot2)

plots <- lapply(names(outcomes), function(name) {
  # Generate Love plot, force only SMDs
  gg <- love.plot(
    outcomes[[name]],
    stats = "mean.diffs",  # only standardized mean differences
    threshold = 0.1,
    abs = TRUE,
    stars = "none"         # avoids mixing with raw differences
  )
  
  # gg is now a ggplot object directly
  gg + 
    theme_classic(base_size=6) +
    labs(
      title = name,
      x = "Standardized Mean Difference",
      color = "Stage",
    ) +
    scale_color_grey() +
    theme(legend.position = "none")
})

# Example: display master plot
plots[[1]]
```

::: {.cell-output-display}
![](figures/love-plots-1.png){width=672}
:::

```{.r .cell-code}
library(cowplot)

combined_plot <- plot_grid(
  plotlist = plots,   # your list of ggplot objects
  ncol = 2,           # number of columns
  labels = names(plots)  # optional: label each subplot with the outcome name
)

# Display
combined_plot
```

::: {.cell-output-display}
![](figures/love-plots-2.png){width=672}
:::

```{.r .cell-code}
plots <- lapply(names(outcomes), function(name) {
  # Generate Love plot, force only SMDs
  gg <- love.plot(
    outcomes[[name]],
    stats = "mean.diffs",  # only standardized mean differences
    threshold = 0.1,
    abs = TRUE,
    stars = "none"         # avoids mixing with raw differences
  )
  
  # gg is now a ggplot object directly
  gg + 
    theme_classic(base_size=6) +
    labs(
      title = name,
      x = "Standardized Mean Difference",
      color = "Stage",
    ) +
    scale_color_umich() +
    theme(legend.position = c(0.75,0.5),
    legend.background = element_rect(fill = "transparent"),
    legend.box.background = element_rect(fill = "transparent")
  )
})

# Example: display HbA1c plot
plots[[1]]
```

::: {.cell-output-display}
![](figures/love-plots-3.png){width=672}
:::

```{.r .cell-code}
library(cowplot)

combined_plot <- plot_grid(
  plotlist = plots,   # your list of ggplot objects
  ncol = 2,           # number of columns
  labels = names(plots)  # optional: label each subplot with the outcome name
)

# Display
combined_plot
```

::: {.cell-output-display}
![](figures/love-plots-4.png){width=672}
:::
:::


## Summary of Interaction Effects


::: {.cell}

```{.r .cell-code}
table_summary <- bind_rows(
  table.glucose,
  table.hba1c,
  table.alt,
  table.ast,
  table.map,
  table.sbp,
  table.dbp
) |>
  select(-contrast)

table_summary |>
  kable(caption="Summary of contrasts for all outcomes") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Summary of contrasts for all outcomes</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Outcome </th>
   <th style="text-align:left;"> Obesity </th>
   <th style="text-align:left;"> Control </th>
   <th style="text-align:left;"> Cushing </th>
   <th style="text-align:left;"> Diff_CI </th>
   <th style="text-align:right;"> p.value </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 111.66 (92.41–130.91) </td>
   <td style="text-align:left;"> 110.53 (32.57–188.48) </td>
   <td style="text-align:left;"> -1.13 (-80.55–78.28) </td>
   <td style="text-align:right;"> 0.9772380 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 119.74 (99.34–140.15) </td>
   <td style="text-align:left;"> 146.24 (93.15–199.33) </td>
   <td style="text-align:left;"> 26.49 (-27.49–80.47) </td>
   <td style="text-align:right;"> 0.3288486 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 5.12 (4.74–5.50) </td>
   <td style="text-align:left;"> NA (NA–NA) </td>
   <td style="text-align:left;"> NA (NA–NA) </td>
   <td style="text-align:right;"> NA </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 5.42 (5.02–5.82) </td>
   <td style="text-align:left;"> 5.70 (4.76–6.64) </td>
   <td style="text-align:left;"> 0.28 (-0.74–1.30) </td>
   <td style="text-align:right;"> 0.5446991 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 37.60 (19.99–55.20) </td>
   <td style="text-align:left;"> 26.99 (-21.09–75.07) </td>
   <td style="text-align:left;"> -10.61 (-61.00–39.79) </td>
   <td style="text-align:right;"> 0.6741758 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 23.93 (14.12–33.74) </td>
   <td style="text-align:left;"> 44.01 (3.55–84.48) </td>
   <td style="text-align:left;"> 20.08 (-19.92–60.08) </td>
   <td style="text-align:right;"> 0.3179354 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 36.72 (24.30–49.13) </td>
   <td style="text-align:left;"> 29.68 (-8.56–67.93) </td>
   <td style="text-align:left;"> -7.03 (-46.67–32.61) </td>
   <td style="text-align:right;"> 0.7230525 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 24.02 (16.91–31.14) </td>
   <td style="text-align:left;"> 29.86 (10.01–49.71) </td>
   <td style="text-align:left;"> 5.84 (-14.10–25.77) </td>
   <td style="text-align:right;"> 0.5590368 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Mean Arterial Pressure </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 82.32 (77.98–86.65) </td>
   <td style="text-align:left;"> 111.38 (89.34–133.42) </td>
   <td style="text-align:left;"> 29.06 (6.78–51.34) </td>
   <td style="text-align:right;"> 0.0114412 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Mean Arterial Pressure </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 87.20 (81.35–93.06) </td>
   <td style="text-align:left;"> 97.56 (87.36–107.77) </td>
   <td style="text-align:left;"> 10.36 (-0.43–21.15) </td>
   <td style="text-align:right;"> 0.0595702 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Systolic Blood Pressure </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 115.50 (108.88–122.13) </td>
   <td style="text-align:left;"> 181.84 (148.17–215.51) </td>
   <td style="text-align:left;"> 66.34 (32.29–100.39) </td>
   <td style="text-align:right;"> 0.0002476 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Systolic Blood Pressure </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 125.47 (116.52–134.42) </td>
   <td style="text-align:left;"> 133.40 (117.81–148.99) </td>
   <td style="text-align:left;"> 7.93 (-8.56–24.42) </td>
   <td style="text-align:right;"> 0.3397147 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Diastolic Blood Pressure </td>
   <td style="text-align:left;"> Non-Obese </td>
   <td style="text-align:left;"> 65.62 (61.76–69.49) </td>
   <td style="text-align:left;"> 76.34 (56.70–95.98) </td>
   <td style="text-align:left;"> 10.72 (-9.14–30.57) </td>
   <td style="text-align:right;"> 0.2845802 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Diastolic Blood Pressure </td>
   <td style="text-align:left;"> Obese </td>
   <td style="text-align:left;"> 68.26 (63.04–73.48) </td>
   <td style="text-align:left;"> 78.71 (69.62–87.80) </td>
   <td style="text-align:left;"> 10.45 (0.83–20.06) </td>
   <td style="text-align:right;"> 0.0337594 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(table_summary,"Summary of Contrasts - All Outcomes.csv")

interaction_summary <- bind_rows(
  interaction_row.glucose,
  interaction_row.hba1c,
  interaction_row.alt,
  interaction_row.ast,
  interaction_row.map,
  interaction_row.sbp,
  interaction_row.dbp
) |>
  select(Outcome,Interaction_CI,p.value) |>
  rename(`Interaction Estimate`=Interaction_CI)

interaction_summary |>
  kable(caption="Summary of interactions for all outcomes as mean with 95% confidence interval") |>
  kable_styling(full_width = FALSE, position = "center")
```

::: {.cell-output-display}
`````{=html}
<table class="table" style="width: auto !important; margin-left: auto; margin-right: auto;">
<caption>Summary of interactions for all outcomes as mean with 95% confidence interval</caption>
 <thead>
  <tr>
   <th style="text-align:left;"> Outcome </th>
   <th style="text-align:left;"> Interaction Estimate </th>
   <th style="text-align:right;"> p.value </th>
  </tr>
 </thead>
<tbody>
  <tr>
   <td style="text-align:left;"> Glucose </td>
   <td style="text-align:left;"> 27.63 (-69.91–125.17) </td>
   <td style="text-align:right;"> 0.5718405 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> HbA1c </td>
   <td style="text-align:left;"> NA (NA–NA) </td>
   <td style="text-align:right;"> NA </td>
  </tr>
  <tr>
   <td style="text-align:left;"> ALT </td>
   <td style="text-align:left;"> 30.69 (-35.20–96.58) </td>
   <td style="text-align:right;"> 0.3538792 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> AST </td>
   <td style="text-align:left;"> 12.87 (-32.20–57.93) </td>
   <td style="text-align:right;"> 0.5687297 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Mean Arterial Pressure </td>
   <td style="text-align:left;"> -18.70 (-43.60–6.19) </td>
   <td style="text-align:right;"> 0.1381157 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Systolic Blood Pressure </td>
   <td style="text-align:left;"> -58.41 (-96.45–-20.37) </td>
   <td style="text-align:right;"> 0.0032021 </td>
  </tr>
  <tr>
   <td style="text-align:left;"> Diastolic Blood Pressure </td>
   <td style="text-align:left;"> -0.27 (-22.46–21.91) </td>
   <td style="text-align:right;"> 0.9804699 </td>
  </tr>
</tbody>
</table>

`````
:::

```{.r .cell-code}
write_csv(interaction_summary,"Summary of Interactions - All Outcomes.csv")
```
:::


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
[1] stats     graphics  grDevices utils     datasets  methods   base     

other attached packages:
 [1] cowplot_1.2.0    cobalt_4.6.3     emmeans_2.0.4    broom_1.0.13    
 [5] kableExtra_1.4.1 janitor_2.2.1    MatchIt_4.7.2    knitr_1.51      
 [9] duckdb_1.5.5     DBI_1.3.0        lubridate_1.9.5  forcats_1.0.1   
[13] stringr_1.6.0    dplyr_1.2.1      purrr_1.2.2      readr_2.2.0     
[17] tidyr_1.3.2      tibble_3.3.1     ggplot2_4.0.3    tidyverse_2.0.0 

loaded via a namespace (and not attached):
 [1] gtable_0.3.6       xfun_0.60          lattice_0.22-9     tzdb_0.5.0        
 [5] arg_0.2.0          vctrs_0.7.3        tools_4.5.1        generics_0.1.4    
 [9] parallel_4.5.1     pkgconfig_2.0.3    Matrix_1.7-5       RColorBrewer_1.1-3
[13] S7_0.2.2           lifecycle_1.0.5    compiler_4.5.1     farver_2.1.2      
[17] textshaping_1.0.3  snakecase_0.11.1   htmltools_0.5.9    yaml_2.3.12       
[21] pillar_1.11.1      crayon_1.5.3       nlme_3.1-170       tidyselect_1.2.1  
[25] digest_0.6.39      mvtnorm_1.4-2      stringi_1.8.7      labeling_0.4.3    
[29] splines_4.5.1      fastmap_1.2.0      grid_4.5.1         cli_3.6.6         
[33] magrittr_2.0.5     withr_3.0.3        scales_1.4.0       backports_1.5.1   
[37] bit64_4.8.2        estimability_2.0.0 timechange_0.4.0   rmarkdown_2.31    
[41] bit_4.6.0          chk_0.10.0         hms_1.1.4          evaluate_1.0.5    
[45] viridisLite_0.4.3  mgcv_1.9-4         rlang_1.3.0        Rcpp_1.1.2        
[49] glue_1.8.1         xml2_1.5.1         svglite_2.2.2      rstudioapi_0.19.0 
[53] vroom_1.7.1        jsonlite_2.0.0     R6_2.6.1           systemfonts_1.3.1 
```


:::
:::

