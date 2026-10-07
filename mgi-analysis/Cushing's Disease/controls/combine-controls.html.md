---
title: "Combining the Control Data Pulls"
author: "Dave Bridges and Trey Carr"
date: "July 29, 2026"
format:
  html:
    toc: true
    toc-location: right
    keep-md: true
    code-fold: true
    code-summary: "Show the code"
    fig-path: "figures/"
  pdf: default
#theme: journal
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

Because of row limits in the Data Direct interface, the control pool was requested in fifteen separate pulls rather than one.  This document unions those pulls into a single copy of each data file, removes duplicated patient records, and writes the result to `combined_data/` for the downstream analyses in `../cases/`.

Each pull was extracted into its own subdirectory of `extracted/` so that identically named member files do not overwrite each other.  Every pull therefore contributes one `LabResults.csv`, one `EncounterAll.csv`, and so on.

## Experimental Details

The union and de-duplication are done in DuckDB rather than in memory.  At this scale (>4.5 million potential controls) the largest files will not fit in RAM on a single Great Lakes node, and DuckDB streams the CSVs, spills to `temp_directory` when it needs to, and writes Parquet directly.  Nothing larger than a summary table is ever pulled into R.

Two de-duplication rules are used, depending on the grain of the file:

- **Patient-level files** (one row per patient) are reduced to exactly one row per `DeID_PatientID`.  Exact duplicate rows are collapsed first; if a patient still has more than one row afterwards, the row from the earliest pull is kept and the conflict is reported.
- **Encounter- and result-level files** (many rows per patient) are reduced with an exact-row `DISTINCT`, which removes records that were returned by more than one pull without discarding legitimately repeated measurements.


::: {.cell}

```{.r .cell-code}
extracted.dir <- "extracted"   # one subdirectory per pull, created by the 7zz extraction step

# The controls were requested in 14 pulls.  The 15th zip
# (6127 - CushingsDEIDV2V2.zip) is the case data and is extracted into ../cases/,
# not here.  A missing pull silently shrinks the control pool without any other
# symptom -- no error, and a perfectly plausible-looking manifest -- so the
# count is asserted rather than left to be noticed.
expected.pulls <- 14
combined.dir  <- "combined_data"
# spill directory; needs to be on scratch, not /home.  combine.slurm sets
# DUCKDB_TMP; the fallback is for interactive runs.
duckdb.tmp <- Sys.getenv("DUCKDB_TMP", unset = "duckdb_tmp")

# Match these to the sbatch request in ../combine.slurm (--mem=118G, 8 cpus).
# The limit is set below the sbatch request on purpose: R, quarto and the page
# cache also need room inside the cgroup, and exceeding it gets the whole job
# killed rather than just making DuckDB spill.
duckdb.memory.limit <- "70GB"
duckdb.threads      <- 8

# -1 scans the whole file when inferring column types.  Slower, but a value that
# only appears late in a large file cannot then be silently coerced or rejected.
csv.sample.size <- -1

# Files with one row per patient; everything else is treated as row-level.
#
# Getting this wrong in the row-level direction is safe -- an exact-row DISTINCT
# never drops a legitimate record.  Getting it wrong in the patient-level
# direction would silently discard data, so only add a file here once the
# rows-per-patient diagnostic below confirms it really is one row per patient.
patient.level.files <- c("DemographicInfo.csv",
                         "GisNeighborhoodAffluence.csv",
                         # confirmed one row per patient by the grain check on
                         # the 2026-07-30 combine (54,384 rows, 54,384 patients)
                         "MGI_Ancestry.csv")

# Data Direct writes a query specification alongside the data.  It has no
# patient data but does list the requested column names, so it would otherwise
# survive the DeID_PatientID probe below and be combined as if it were data.
exclude.files <- c("Query Specifications.csv")

# used only to report how many control-pool patients are also cases
case.demographics.filename <- "../cases/CaseDemographics.csv"
drop.case.patients.from.controls <- FALSE

library(readr)  #for loading csv files
library(dplyr)  #for data cleaning
library(knitr)  #for kables

dir.create(combined.dir, showWarnings = FALSE)
dir.create(duckdb.tmp,   showWarnings = FALSE)
```
:::


### Inventory of the Extracted Pulls


::: {.cell}

```{.r .cell-code}
control.files <-
  tibble(path = list.files(extracted.dir, pattern = "\\.csv$",
                           recursive = TRUE, full.names = TRUE)) |>
  mutate(pull    = basename(dirname(path)),
         file    = basename(path),
         size_gb = round(file.size(path) / 2^30, 3))

stopifnot(nrow(control.files) > 0)

found.pulls <- n_distinct(control.files$pull)
if (found.pulls != expected.pulls) {
  stop(sprintf("Found %d pulls in %s/ but expected %d.  Pulls present: %s.  A missing pull silently shrinks the control pool without any other symptom, so this stops here rather than combining an incomplete set.",
               found.pulls, extracted.dir, expected.pulls,
               paste(sort(unique(control.files$pull)), collapse = ", ")))
}

file.inventory <-
  control.files |>
  group_by(file) |>
  summarise(n_pulls  = n(),
            total_gb = round(sum(size_gb), 2),
            .groups  = "drop") |>
  arrange(desc(total_gb))

file.inventory |>
  kable(caption = "Extracted control files, by data file and total size on disk")
```

::: {.cell-output-display}


Table: Extracted control files, by data file and total size on disk

|file                                     | n_pulls| total_gb|
|:----------------------------------------|-------:|--------:|
|EncounterAll.csv                         |      14|    18.22|
|EncounterAnthropometricsBMI.csv          |      14|    18.13|
|ComorbiditiesCharlsonComprehensive.csv   |      14|    16.71|
|ComorbiditiesElixhauserComprehensive.csv |      14|    16.71|
|LabResults.csv                           |      14|     5.92|
|NursingStandardVitalSigns.csv            |      14|     5.05|
|MedicationOrdersComprehensive.csv        |      14|     2.39|
|ClaritySocialHistory.csv                 |      14|     1.87|
|DiagnosesComprehensiveAll.csv            |      14|     0.44|
|DemographicInfo.csv                      |      14|     0.11|
|GisNeighborhoodAffluence.csv             |      14|     0.04|
|MichiganDeathIndex.csv                   |      14|     0.01|
|MGI_Ancestry.csv                         |      14|     0.00|
|ProceduresComprehensive.csv              |      14|     0.00|
|Query Specifications.csv                 |      14|     0.00|


:::
:::


We found 210 CSV files across 14 pulls, totalling 85.6 Gb.


::: {.cell}

```{.r .cell-code}
control.files |>
  select(file, pull, size_gb) |>
  pivot_wider(names_from = pull, values_from = size_gb, values_fill = 0) |>
  kable(caption = "Size in Gb of each data file within each pull.  A zero means that file was absent from that pull, which is worth checking before combining.")
```

::: {.cell-output-display}


Table: Size in Gb of each data file within each pull.  A zero means that file was absent from that pull, which is worth checking before combining.

|file                                     | Pull1| Pull10| Pull11| Pull12| Pull13| Pull14| Pull2| Pull3| Pull4| Pull4x| Pull6| Pull7| Pull8| Pull9|
|:----------------------------------------|-----:|------:|------:|------:|------:|------:|-----:|-----:|-----:|------:|-----:|-----:|-----:|-----:|
|ClaritySocialHistory.csv                 | 0.160|  0.231|  0.019|  0.131|  0.117|  0.157| 0.200| 0.087| 0.187|  0.023| 0.185| 0.218| 0.145| 0.013|
|ComorbiditiesCharlsonComprehensive.csv   | 1.480|  1.942|  0.163|  1.189|  1.079|  1.413| 1.590| 0.764| 1.777|  0.205| 1.684| 2.020| 1.211| 0.194|
|ComorbiditiesElixhauserComprehensive.csv | 1.480|  1.942|  0.163|  1.189|  1.079|  1.413| 1.590| 0.764| 1.777|  0.205| 1.684| 2.020| 1.211| 0.194|
|DemographicInfo.csv                      | 0.010|  0.012|  0.001|  0.008|  0.005|  0.006| 0.011| 0.011| 0.011|  0.004| 0.008| 0.010| 0.012| 0.004|
|DiagnosesComprehensiveAll.csv            | 0.048|  0.037|  0.003|  0.022|  0.034|  0.047| 0.022| 0.013| 0.063|  0.003| 0.065| 0.060| 0.018| 0.002|
|EncounterAll.csv                         | 1.618|  2.115|  0.178|  1.296|  1.176|  1.540| 1.729| 0.833| 1.939|  0.223| 1.836| 2.205| 1.321| 0.211|
|EncounterAnthropometricsBMI.csv          | 1.636|  2.116|  0.176|  1.258|  1.167|  1.532| 1.736| 0.820| 1.921|  0.219| 1.853| 2.203| 1.301| 0.196|
|GisNeighborhoodAffluence.csv             | 0.003|  0.004|  0.000|  0.003|  0.002|  0.002| 0.004| 0.004| 0.004|  0.001| 0.003| 0.003| 0.004| 0.002|
|LabResults.csv                           | 0.641|  0.533|  0.045|  0.378|  0.341|  0.442| 0.455| 0.315| 0.859|  0.089| 0.737| 0.636| 0.289| 0.155|
|MedicationOrdersComprehensive.csv        | 0.326|  0.233|  0.018|  0.098|  0.137|  0.190| 0.185| 0.099| 0.293|  0.027| 0.336| 0.310| 0.122| 0.012|
|MGI_Ancestry.csv                         | 0.000|  0.000|  0.000|  0.000|  0.000|  0.000| 0.000| 0.000| 0.001|  0.000| 0.001| 0.000| 0.000| 0.000|
|MichiganDeathIndex.csv                   | 0.001|  0.000|  0.000|  0.001|  0.000|  0.000| 0.000| 0.001| 0.001|  0.000| 0.001| 0.001| 0.000| 0.001|
|NursingStandardVitalSigns.csv            | 0.620|  0.581|  0.051|  0.238|  0.279|  0.373| 0.523| 0.247| 0.501|  0.074| 0.569| 0.639| 0.305| 0.054|
|ProceduresComprehensive.csv              | 0.000|  0.000|  0.000|  0.000|  0.000|  0.000| 0.000| 0.000| 0.000|  0.000| 0.000| 0.000| 0.000| 0.000|
|Query Specifications.csv                 | 0.000|  0.000|  0.000|  0.000|  0.000|  0.000| 0.000| 0.000| 0.000|  0.000| 0.000| 0.000| 0.000| 0.000|


:::
:::


Pulls are ordered so that when a patient appears in more than one pull, the record from the earliest pull wins.  `Pull4_` was a genuine second request rather than a re-run of `Pull4`, so it is ordered immediately after it.


::: {.cell}

```{.r .cell-code}
pull.order <-
  control.files |>
  distinct(pull) |>
  mutate(pull_number   = parse_number(pull),
         is_supplement = str_detect(pull, "[^0-9]$")) |>  # e.g. Pull4x, from Pull4_
  arrange(pull_number, is_supplement) |>
  mutate(priority = row_number())

pull.order |> kable(caption = "Pull precedence used to break ties between duplicated patient records")
```

::: {.cell-output-display}


Table: Pull precedence used to break ties between duplicated patient records

|pull   | pull_number|is_supplement | priority|
|:------|-----------:|:-------------|--------:|
|Pull1  |           1|FALSE         |        1|
|Pull2  |           2|FALSE         |        2|
|Pull3  |           3|FALSE         |        3|
|Pull4  |           4|FALSE         |        4|
|Pull4x |           4|TRUE          |        5|
|Pull6  |           6|FALSE         |        6|
|Pull7  |           7|FALSE         |        7|
|Pull8  |           8|FALSE         |        8|
|Pull9  |           9|FALSE         |        9|
|Pull10 |          10|FALSE         |       10|
|Pull11 |          11|FALSE         |       11|
|Pull12 |          12|FALSE         |       12|
|Pull13 |          13|FALSE         |       13|
|Pull14 |          14|FALSE         |       14|


:::
:::


### Finding the Header Row in Each File

The Data Direct exports are not bare CSVs.  They carry a short preamble (`Query Name:`, run date, and similar) above the real header row, and each zip also contains at least one file that is pure query metadata with no patient data in it at all.  Both have to be handled before anything is combined, or the metadata lines get parsed as column names.

Rather than assume a fixed number of preamble lines, each file is probed for the first line containing `DeID_PatientID`, which is the header row by definition.  Files with no such line are query metadata and are excluded from the combine.


::: {.cell}

```{.r .cell-code}
id.column <- "DeID_PatientID"

# returns the number of lines to skip before the header, or NA if this file
# contains no patient data at all
probe.header <- function(path, max.lines = 25) {
  lines <- read_lines(path, n_max = max.lines, progress = FALSE)
  hit <- which(str_detect(lines, fixed(id.column)))
  if (length(hit) == 0) NA_integer_ else hit[1] - 1L
}

control.files <-
  control.files |>
  mutate(skip = map_int(path, probe.header),
         excluded_reason = case_when(
           file %in% exclude.files ~ "named in exclude.files",
           is.na(skip)             ~ sprintf("no %s column found", id.column),
           .default                = NA_character_))

metadata.files <- control.files |> filter(!is.na(excluded_reason))
data.files     <- control.files |> filter(is.na(excluded_reason))

if (nrow(metadata.files) > 0) {
  metadata.files |>
    count(file, excluded_reason, name = "n_pulls") |>
    kable(caption = "Files excluded from the combine.  These are query metadata rather than patient data.")
}
```

::: {.cell-output-display}


Table: Files excluded from the combine.  These are query metadata rather than patient data.

|file                     |excluded_reason        | n_pulls|
|:------------------------|:----------------------|-------:|
|Query Specifications.csv |named in exclude.files |      14|


:::

```{.r .cell-code}
# the preamble should be the same height in every pull; if it is not, each file
# still gets its own skip, but it is worth knowing about
skip.summary <-
  data.files |>
  group_by(file) |>
  summarise(skip_values = paste(sort(unique(skip)), collapse = ", "),
            consistent  = n_distinct(skip) == 1,
            .groups     = "drop")

skip.summary |>
  kable(caption = "Number of preamble lines above the header row, per data file")
```

::: {.cell-output-display}


Table: Number of preamble lines above the header row, per data file

|file                                     |skip_values |consistent |
|:----------------------------------------|:-----------|:----------|
|ClaritySocialHistory.csv                 |0           |TRUE       |
|ComorbiditiesCharlsonComprehensive.csv   |0           |TRUE       |
|ComorbiditiesElixhauserComprehensive.csv |0           |TRUE       |
|DemographicInfo.csv                      |0           |TRUE       |
|DiagnosesComprehensiveAll.csv            |0           |TRUE       |
|EncounterAll.csv                         |0           |TRUE       |
|EncounterAnthropometricsBMI.csv          |0           |TRUE       |
|GisNeighborhoodAffluence.csv             |0           |TRUE       |
|LabResults.csv                           |0           |TRUE       |
|MGI_Ancestry.csv                         |0           |TRUE       |
|MedicationOrdersComprehensive.csv        |0           |TRUE       |
|MichiganDeathIndex.csv                   |0           |TRUE       |
|NursingStandardVitalSigns.csv            |0           |TRUE       |
|ProceduresComprehensive.csv              |0           |TRUE       |


:::

```{.r .cell-code}
if (any(!skip.summary$consistent)) {
  cat("NOTE: the preamble height differs between pulls for at least one file.  Each file is read with its own skip, so this is handled, but it means the exports were not all generated the same way.\n")
}

stopifnot(nrow(data.files) > 0)
```
:::


196 of the 210 extracted CSVs contain patient data and will be combined.

### Checking that the Pulls Share a Schema

The pulls were requested at different times, so their column sets are not guaranteed to agree.  `union_by_name` will reconcile them by filling missing columns with nulls, but a silent mismatch would mean a variable is missing for part of the control pool, so it is checked explicitly first.


::: {.cell}

```{.r .cell-code}
read.header <- function(path, skip) {
  names(read_csv(path, skip = skip, n_max = 0,
                 show_col_types = FALSE, progress = FALSE))
}

schemas <-
  data.files |>
  mutate(columns = map2_chr(path, skip,
                            ~ paste(read.header(.x, .y), collapse = "|")))

modal.schema <-
  schemas |>
  count(file, columns, name = "n_pulls_sharing_schema") |>
  group_by(file) |>
  slice_max(order_by = n_pulls_sharing_schema, n = 1, with_ties = FALSE) |>
  ungroup() |>
  select(file, modal_columns = columns)

split.columns <- function(x) unlist(str_split(x, "\\|"))

schema.mismatches <-
  schemas |>
  left_join(modal.schema, by = "file") |>
  filter(columns != modal_columns) |>
  mutate(missing_columns = map2_chr(modal_columns, columns,
                                    ~ paste(setdiff(split.columns(.x),
                                                    split.columns(.y)), collapse = ", ")),
         extra_columns   = map2_chr(modal_columns, columns,
                                    ~ paste(setdiff(split.columns(.y),
                                                    split.columns(.x)), collapse = ", "))) |>
  select(file, pull, missing_columns, extra_columns)

if (nrow(schema.mismatches) == 0) {
  cat("All pulls agree on column names for every data file.\n")
} else {
  schema.mismatches |>
    kable(caption = "Pulls whose columns differ from the most common schema for that data file.  These are reconciled by name, with missing columns filled as NA.")
}
```

::: {.cell-output .cell-output-stdout}

```
All pulls agree on column names for every data file.
```


:::
:::


### Setting up DuckDB


::: {.cell}

```{.r .cell-code}
library(DBI)
library(duckdb)

con <- dbConnect(duckdb::duckdb(), dbdir = ":memory:")

dbExecute(con, sprintf("SET memory_limit='%s'", duckdb.memory.limit))
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
dbExecute(con, sprintf("SET threads=%d", duckdb.threads))
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
dbExecute(con, sprintf("SET temp_directory='%s'", duckdb.tmp))
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
# without this, COPY buffers the whole result to preserve row order, which
# defeats the point of streaming a file this size
dbExecute(con, "SET preserve_insertion_order=false")
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
dbWriteTable(con, "pull_order", pull.order |> select(pull, priority), overwrite = TRUE)

# Reads every pull's copy of one data file as a single relation, tagged with the
# pull it came from.
#
# This is built as an explicit UNION ALL BY NAME over the individual files
# rather than a single glob, because each file needs its own `skip` to get past
# its preamble and a glob only accepts one value.  BY NAME also reconciles
# pulls whose column sets differ, filling absent columns with NULL.

# Column types are inferred independently for each file, and that is dangerous
# here.  A code column that happens to contain only "F" within one pull is
# sniffed as BOOLEAN; when it is then unioned with the VARCHAR version from
# another pull, its values are cast to the strings "true"/"false".  That turns
# every Female into "false" silently -- no error, no warning, and the corruption
# is only visible if you happen to tabulate the column.
#
# No column in this dataset is genuinely boolean, so any column inferred as
# BOOLEAN is forced to VARCHAR.  Forced columns are reported below rather than
# fixed quietly, because a column needing this is worth knowing about.
boolean.columns <- function(path, skip) {
  described <- dbGetQuery(con, sprintf(
    "DESCRIBE SELECT * FROM read_csv('%s', header=true, skip=%d, sample_size=%d)",
    path, skip, csv.sample.size))
  described$column_name[described$column_type == "BOOLEAN"]
}

data.files <-
  data.files |>
  mutate(boolean_columns = map2(path, skip, boolean.columns))

forced.varchar <-
  data.files |>
  select(file, pull, boolean_columns) |>
  tidyr::unnest(boolean_columns) |>
  rename(column = boolean_columns)

if (nrow(forced.varchar) > 0) {
  forced.varchar |>
    count(file, column, name = "n_pulls_affected") |>
    kable(caption = "Columns inferred as BOOLEAN in at least one pull and forced to VARCHAR.  Left uncorrected, values in these columns would have been rewritten as \"true\"/\"false\".")
} else {
  cat("No column was inferred as BOOLEAN in any pull.\n")
}
```

::: {.cell-output-display}


Table: Columns inferred as BOOLEAN in at least one pull and forced to VARCHAR.  Left uncorrected, values in these columns would have been rewritten as "true"/"false".

|file                |column     | n_pulls_affected|
|:-------------------|:----------|----------------:|
|DemographicInfo.csv |GenderCode |                8|


:::

```{.r .cell-code}
read.csv.clause <- function(path, skip, boolean.cols) {
  types <- if (length(boolean.cols) > 0) {
    sprintf(", types={%s}",
            paste(sprintf("'%s': 'VARCHAR'", boolean.cols), collapse = ", "))
  } else ""
  sprintf("read_csv('%s', union_by_name=true, sample_size=%d, header=true, skip=%d%s)",
          path, csv.sample.size, skip, types)
}

source.relation <- function(fname) {
  parts <- data.files |> filter(file == fname)
  stopifnot(nrow(parts) > 0)
  sprintf("(%s)",
          paste(sprintf("SELECT *, '%s' AS pull FROM %s",
                        parts$pull,
                        pmap_chr(list(parts$path, parts$skip, parts$boolean_columns),
                                 read.csv.clause)),
                collapse = " UNION ALL BY NAME "))
}

parquet.path <- function(fname) {
  file.path(combined.dir, str_replace(fname, "\\.csv$", ".parquet"))
}
```
:::


### Patients Contributed by Each Pull

How many distinct patients each pull contributed, and how much they overlap.  Two things to look for: a pull returning a suspiciously round number of patients suggests the export was silently truncated at a row limit, and a pull contributing far fewer patients than its neighbours suggests it did not complete.


::: {.cell}

```{.r .cell-code}
patient.count.file <- "DemographicInfo.csv"

pull.counts <-
  dbGetQuery(con, paste(sprintf(
    "SELECT '%s' AS pull, count(*) AS rows_in, count(DISTINCT %s) AS patients
     FROM read_csv('%s', header=true, skip=%d, sample_size=%d)",
    (data.files |> filter(file == patient.count.file))$pull,
    id.column,
    (data.files |> filter(file == patient.count.file))$path,
    (data.files |> filter(file == patient.count.file))$skip,
    csv.sample.size),
    collapse = " UNION ALL ")) |>
  left_join(pull.order |> select(pull, priority), by = "pull") |>
  arrange(priority) |>
  select(-priority)

pull.counts |>
  kable(caption = sprintf("Rows and distinct patients contributed by each pull, from %s", patient.count.file),
        format.args = list(big.mark = ","))
```

::: {.cell-output-display}


Table: Rows and distinct patients contributed by each pull, from DemographicInfo.csv

|pull   | rows_in| patients|
|:------|-------:|--------:|
|Pull1  |  80,134|   80,134|
|Pull2  |  94,756|   94,756|
|Pull3  |  95,318|   95,318|
|Pull4  |  97,958|   97,958|
|Pull4x |  30,669|   30,669|
|Pull6  |  64,342|   64,342|
|Pull7  |  82,281|   82,281|
|Pull8  |  93,548|   93,548|
|Pull9  |  42,956|   42,956|
|Pull10 |  96,901|   96,901|
|Pull11 |   9,758|    9,758|
|Pull12 |  73,150|   73,150|
|Pull13 |  40,214|   40,214|
|Pull14 |  49,360|   49,360|


:::
:::


Summed naively that is 951,345 patients, against 14 pulls.  The difference between that sum and the de-duplicated total below is the extent to which the pulls overlap.


::: {.cell}

```{.r .cell-code}
patients.by.pull <- sprintf(
  "SELECT DISTINCT '%s' AS pull, %s FROM read_csv('%s', header=true, skip=%d, sample_size=%d)",
  (data.files |> filter(file == patient.count.file))$pull,
  id.column,
  (data.files |> filter(file == patient.count.file))$path,
  (data.files |> filter(file == patient.count.file))$skip,
  csv.sample.size)

overlap.summary <- dbGetQuery(con, sprintf(
  "WITH all_pulls AS (%s)
   SELECT n_pulls AS appears_in_n_pulls, count(*) AS n_patients
   FROM (SELECT %s, count(DISTINCT pull) AS n_pulls FROM all_pulls GROUP BY %s)
   GROUP BY n_pulls ORDER BY n_pulls",
  paste(patients.by.pull, collapse = " UNION ALL "), id.column, id.column))

overlap.summary |>
  kable(caption = "How many patients appear in one pull, two pulls, and so on.  Ideally almost all appear in exactly one.",
        format.args = list(big.mark = ","))
```

::: {.cell-output-display}


Table: How many patients appear in one pull, two pulls, and so on.  Ideally almost all appear in exactly one.

| appears_in_n_pulls| n_patients|
|------------------:|----------:|
|                  1|    945,349|
|                  2|      2,992|
|                  3|          4|


:::
:::


### Combining the Encounter- and Result-Level Files


::: {.cell}

```{.r .cell-code}
row.level.files <- setdiff(unique(data.files$file), patient.level.files)

combine.row.level <- function(fname) {
  src <- source.relation(fname)
  out <- parquet.path(fname)

  rows.in <- dbGetQuery(con, sprintf("SELECT count(*) AS n FROM %s", src))$n

  dbExecute(con, sprintf(
    "COPY (SELECT DISTINCT * EXCLUDE(pull) FROM %s)
     TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)", src, out))

  summary.row <- dbGetQuery(con, sprintf(
    "SELECT count(*) AS rows_out, count(DISTINCT DeID_PatientID) AS patients
     FROM read_parquet('%s')", out))

  tibble(file               = fname,
         rows_in            = rows.in,
         rows_out           = summary.row$rows_out,
         duplicates_removed = rows.in - summary.row$rows_out,
         patients           = summary.row$patients,
         output_gb          = round(file.size(out) / 2^30, 3))
}

row.level.summary <- bind_rows(lapply(row.level.files, combine.row.level))

row.level.summary |>
  mutate(rows_per_patient = round(rows_out / patients, 2)) |>
  kable(caption = "Encounter- and result-level files after union and exact-row de-duplication",
        format.args = list(big.mark = ","))
```

::: {.cell-output-display}


Table: Encounter- and result-level files after union and exact-row de-duplication

|file                                     |     rows_in|    rows_out| duplicates_removed| patients| output_gb| rows_per_patient|
|:----------------------------------------|-----------:|-----------:|------------------:|--------:|---------:|----------------:|
|ClaritySocialHistory.csv                 |  21,213,433|  21,179,172|             34,261|  903,036|     0.713|            23.45|
|ComorbiditiesCharlsonComprehensive.csv   | 205,429,802| 205,152,243|            277,559|  948,344|     4.989|           216.33|
|ComorbiditiesElixhauserComprehensive.csv | 205,429,802| 205,152,243|            277,559|  948,344|     5.014|           216.33|
|DiagnosesComprehensiveAll.csv            |   3,822,313|   3,648,276|            174,037|  148,563|     0.103|            24.56|
|EncounterAll.csv                         | 205,429,802| 205,152,243|            277,559|  948,344|     6.030|           216.33|
|EncounterAnthropometricsBMI.csv          | 205,429,802| 205,152,243|            277,559|  948,344|     6.010|           216.33|
|LabResults.csv                           |  46,403,001|  42,982,770|          3,420,231|  669,436|     1.281|            64.21|
|MedicationOrdersComprehensive.csv        |   9,801,007|   9,790,555|             10,452|  633,891|     0.639|            15.45|
|MichiganDeathIndex.csv                   |     139,017|     138,983|                 34|  138,960|     0.003|             1.00|
|NursingStandardVitalSigns.csv            |  65,211,135|  60,631,113|          4,580,022|  856,348|     1.428|            70.80|
|ProceduresComprehensive.csv              |      14,180|      14,139|                 41|    8,935|     0.000|             1.58|


:::
:::


These were all treated as having many rows per patient.  Any file above with `rows_per_patient` of exactly 1 is really patient-level, and should be moved into `patient.level.files` so that conflicting records between pulls are reported rather than silently kept as two rows.  `MGI_Ancestry.csv` and `MichiganDeathIndex.csv` are the likely candidates.


::: {.cell}

```{.r .cell-code}
possible.patient.level <-
  row.level.summary |>
  filter(rows_out == patients) |>
  pull(file)

if (length(possible.patient.level) > 0) {
  cat(sprintf("These files have exactly one row per patient and are candidates for patient.level.files: %s\n",
              paste(possible.patient.level, collapse = ", ")))
} else {
  cat("No row-level file turned out to have exactly one row per patient.\n")
}
```

::: {.cell-output .cell-output-stdout}

```
No row-level file turned out to have exactly one row per patient.
```


:::
:::


### Combining the Patient-Level Files


::: {.cell}

```{.r .cell-code}
combine.patient.level <- function(fname) {
  src <- source.relation(fname)
  out <- parquet.path(fname)

  dbExecute(con, sprintf(
    "CREATE OR REPLACE TEMP VIEW raw_with_pull AS SELECT * FROM %s", src))

  rows.in <- dbGetQuery(con, "SELECT count(*) AS n FROM raw_with_pull")$n

  # GROUP BY ALL collapses exact duplicate rows while remembering the earliest
  # pull each surviving row came from
  dbExecute(con, "
    CREATE OR REPLACE TEMP TABLE dedup_rows AS
    SELECT r.* EXCLUDE(pull), min(p.priority) AS first_pull_priority
    FROM raw_with_pull r
    JOIN pull_order p ON r.pull = p.pull
    GROUP BY ALL")

  rows.exact.dedup <- dbGetQuery(con, "SELECT count(*) AS n FROM dedup_rows")$n

  conflicts <- dbGetQuery(con, "
    SELECT DeID_PatientID, count(*) AS n_conflicting_rows
    FROM dedup_rows
    GROUP BY DeID_PatientID
    HAVING count(*) > 1
    ORDER BY n_conflicting_rows DESC")

  if (nrow(conflicts) > 0) {
    write_csv(conflicts, file.path(combined.dir,
                                   str_replace(fname, "\\.csv$", "-conflicting-patients.csv")))
  }

  dbExecute(con, sprintf(
    "COPY (
       SELECT * EXCLUDE(first_pull_priority, rn) FROM (
         SELECT *, row_number() OVER (PARTITION BY DeID_PatientID
                                      ORDER BY first_pull_priority) AS rn
         FROM dedup_rows)
       WHERE rn = 1)
     TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)", out))

  summary.row <- dbGetQuery(con, sprintf(
    "SELECT count(*) AS rows_out, count(DISTINCT DeID_PatientID) AS patients
     FROM read_parquet('%s')", out))

  tibble(file                  = fname,
         rows_in               = rows.in,
         rows_after_exact      = rows.exact.dedup,
         conflicting_patients  = nrow(conflicts),
         rows_out              = summary.row$rows_out,
         patients              = summary.row$patients,
         output_gb             = round(file.size(out) / 2^30, 3))
}

patient.level.summary <-
  bind_rows(lapply(intersect(patient.level.files, unique(data.files$file)),
                   combine.patient.level))

patient.level.summary |>
  kable(caption = "Patient-level files after union and reduction to one row per patient.  `conflicting_patients` are those whose records differed between pulls; for these the earliest pull was kept and the full list written to combined_data/.",
        format.args = list(big.mark = ","))
```

::: {.cell-output-display}


Table: Patient-level files after union and reduction to one row per patient.  `conflicting_patients` are those whose records differed between pulls; for these the earliest pull was kept and the full list written to combined_data/.

|file                         | rows_in| rows_after_exact| conflicting_patients| rows_out| patients| output_gb|
|:----------------------------|-------:|----------------:|--------------------:|--------:|--------:|---------:|
|DemographicInfo.csv          | 951,345|          948,345|                    0|  948,345|  948,345|     0.024|
|GisNeighborhoodAffluence.csv | 886,672|          883,948|                    0|  883,948|  883,948|     0.018|
|MGI_Ancestry.csv             |  54,417|           54,384|                    0|   54,384|   54,384|     0.001|


:::
:::


Our combined control pool contains **948,345** unique potential controls with demographic data.

### Checking the Coded Columns

The combined coded columns are tabulated here as a standing check.  Type inference silently rewrote `GenderCode` values of `F` to `false` on the first attempt, which produced no error and was only caught much later, at the analysis stage.  Anything resembling `true`/`false` below, or a code that does not belong to the expected set, means it has happened again.


::: {.cell}

```{.r .cell-code}
coded.columns <- list(
  DemographicInfo.csv = c("GenderCode", "RaceCode", "EthnicityCode"))

coded.summary <-
  bind_rows(lapply(names(coded.columns), function(fname) {
    if (!(fname %in% data.files$file)) return(NULL)
    bind_rows(lapply(coded.columns[[fname]], function(cname) {
      dbGetQuery(con, sprintf(
        "SELECT '%s' AS file, '%s' AS column, CAST(\"%s\" AS VARCHAR) AS value,
                count(*) AS n
         FROM read_parquet('%s')
         GROUP BY 3 ORDER BY n DESC", fname, cname, cname, parquet.path(fname)))
    }))
  }))

coded.summary |>
  kable(caption = "Distinct values of the coded demographic columns after combining",
        format.args = list(big.mark = ","))
```

::: {.cell-output-display}


Table: Distinct values of the coded demographic columns after combining

|file                |column        |value |       n|
|:-------------------|:-------------|:-----|-------:|
|DemographicInfo.csv |GenderCode    |F     | 488,128|
|DemographicInfo.csv |GenderCode    |M     | 460,132|
|DemographicInfo.csv |GenderCode    |U     |      85|
|DemographicInfo.csv |RaceCode      |C     | 742,047|
|DemographicInfo.csv |RaceCode      |AA    |  89,767|
|DemographicInfo.csv |RaceCode      |A     |  50,858|
|DemographicInfo.csv |RaceCode      |O     |  30,472|
|DemographicInfo.csv |RaceCode      |U     |  15,395|
|DemographicInfo.csv |RaceCode      |NA    |   9,139|
|DemographicInfo.csv |RaceCode      |D     |   5,606|
|DemographicInfo.csv |RaceCode      |AI    |   4,280|
|DemographicInfo.csv |RaceCode      |P     |     781|
|DemographicInfo.csv |EthnicityCode |NonHL | 767,493|
|DemographicInfo.csv |EthnicityCode |NA    | 118,513|
|DemographicInfo.csv |EthnicityCode |HL    |  33,634|
|DemographicInfo.csv |EthnicityCode |U     |  22,737|
|DemographicInfo.csv |EthnicityCode |D     |   5,968|


:::

```{.r .cell-code}
suspicious <-
  coded.summary |>
  filter(tolower(value) %in% c("true", "false"))

if (nrow(suspicious) > 0) {
  stop(sprintf("Coded columns contain boolean-like values (%s).  A column was inferred as BOOLEAN and its values rewritten; check the forced-to-VARCHAR table above.",
               paste(unique(suspicious$column), collapse = ", ")))
} else {
  cat("No coded column contains boolean-like values.\n")
}
```

::: {.cell-output .cell-output-stdout}

```
No coded column contains boolean-like values.
```


:::
:::


### Overlap With the Cases

The cases were requested separately, so a patient with Cushing's disease could in principle also appear in the control pool.  This checks for that rather than assuming it away.


::: {.cell}

```{.r .cell-code}
if (file.exists(case.demographics.filename)) {
  case.ids <- read_csv(case.demographics.filename, show_col_types = FALSE) |>
    distinct(DeID_PatientID)
  dbWriteTable(con, "case_ids", case.ids, overwrite = TRUE)

  case.overlap <- dbGetQuery(con, sprintf(
    "SELECT count(*) AS n
     FROM read_parquet('%s') c
     INNER JOIN case_ids k ON c.DeID_PatientID = k.DeID_PatientID",
    parquet.path("DemographicInfo.csv")))$n

  cat(sprintf("%s of the %s cases also appear in the combined control pool.\n",
              format(case.overlap, big.mark = ","),
              format(nrow(case.ids), big.mark = ",")))

  if (drop.case.patients.from.controls && case.overlap > 0) {
    for (fname in unique(data.files$file)) {
      out <- parquet.path(fname)
      tmp <- str_replace(out, "\\.parquet$", "-tmp.parquet")
      dbExecute(con, sprintf(
        "COPY (SELECT * FROM read_parquet('%s')
               WHERE DeID_PatientID NOT IN (SELECT DeID_PatientID FROM case_ids))
         TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)", out, tmp))
      file.rename(tmp, out)
    }
    cat("Case patients were removed from every combined control file.\n")
  }
} else {
  case.overlap <- NA_integer_
  cat(sprintf("%s not found, so case/control overlap was not checked.  Run cases/procedure-date.qmd and cases/demographics_cleaning.qmd first.\n",
              case.demographics.filename))
}
```

::: {.cell-output .cell-output-stdout}

```
406 of the 486 cases also appear in the combined control pool.
```


:::
:::


### Manifest

Row counts are written out alongside the data so that the downstream documents and the STROBE flow diagram can cite them without re-reading the Parquet files.


::: {.cell}

```{.r .cell-code}
manifest <-
  bind_rows(row.level.summary |> mutate(grain = "row-level"),
            patient.level.summary |> mutate(grain = "patient-level")) |>
  mutate(combined_on = Sys.Date(),
         n_pulls     = n_distinct(control.files$pull),
         case_overlap_patients = case.overlap) |>
  relocate(grain, .after = file)

manifest.filename <- file.path(combined.dir, "combine-manifest.csv")
write_csv(manifest, manifest.filename)

dbDisconnect(con, shutdown = TRUE)
```
:::


Wrote 14 combined files to combined_data and a manifest to combined_data/combine-manifest.csv.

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
 [1] duckdb_1.5.5    DBI_1.3.0       knitr_1.51      lubridate_1.9.5
 [5] forcats_1.0.1   stringr_1.6.0   dplyr_1.2.1     purrr_1.2.2    
 [9] readr_2.2.0     tidyr_1.3.2     tibble_3.3.1    ggplot2_4.0.3  
[13] tidyverse_2.0.0

loaded via a namespace (and not attached):
 [1] bit_4.6.0          gtable_0.3.6       jsonlite_2.0.0     crayon_1.5.3      
 [5] compiler_4.5.1     tidyselect_1.2.1   parallel_4.5.1     scales_1.4.0      
 [9] yaml_2.3.12        fastmap_1.2.0      R6_2.6.1           generics_0.1.4    
[13] pillar_1.11.1      RColorBrewer_1.1-3 tzdb_0.5.0         rlang_1.3.0       
[17] stringi_1.8.7      xfun_0.60          S7_0.2.2           bit64_4.8.2       
[21] timechange_0.4.0   cli_3.6.6          withr_3.0.3        magrittr_2.0.5    
[25] digest_0.6.39      grid_4.5.1         vroom_1.7.1        hms_1.1.4         
[29] lifecycle_1.0.5    vctrs_0.7.3        evaluate_1.0.5     glue_1.8.1        
[33] farver_2.1.2       rmarkdown_2.31     tools_4.5.1        pkgconfig_2.0.3   
[37] htmltools_0.5.9   
```


:::
:::

