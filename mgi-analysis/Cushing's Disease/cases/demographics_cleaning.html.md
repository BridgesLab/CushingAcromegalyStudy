---
title: "Control Demographics"
author: "Dave Bridges and Trey Carr"
date: "April 9, 2025"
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

To create a table about our control group demographics. SES, Race, Ethniciy, Age, and Sex specifically.

### Case Demographic Data


::: {.cell}

```{.r .cell-code}
encounter.datafile.cases <- "EncounterAll.csv" 
cushings.datafile.cases <- "CushingsDataClean.csv"
demographics.datafile.cases <- "DemographicInfo.csv"
ses.datafile.cases <- "GisNeighborhoodAffluence.csv"


library(readr) #for loading csv files
library(dplyr) #for data cleaning
library(lubridate) #for date cleaning
library(knitr) #for kables
encounter.data.cases <- read_csv(encounter.datafile.cases) |>
  mutate(DeID_AdmitDate_Clean = as_date(mdy_hm(DeID_AdmitDate))) 
demographics.data <- read_csv(demographics.datafile.cases) %>%
  mutate(DeID_DOB_clean = as_date(mdy_hm(DeID_DOB)))
ses.data <- read_csv(ses.datafile.cases)

cushings.data <- read_csv(cushings.datafile.cases) %>%
  rename("cushings_diagnosis"="DeID_AdmitDate_Clean_diagnosis",
         "cushings_procedure"="DeID_AdmitDate_Clean_procedure") %>%
  left_join(demographics.data, by="DeID_PatientID") %>%
  left_join(ses.data, by="DeID_PatientID")

case.filename <- "CaseDemographics.csv"
write_csv(cushings.data, case.filename)
```
:::


Written out cases as CaseDemographics.csv.  There was a total of 486 cases in this file.

The control pool was requested in fifteen separate Data Direct pulls because of row limits in the interface.  Those pulls are unioned and de-duplicated by `../controls/combine-controls.qmd`, which writes one Parquet file per data file into `../controls/combined_data/`.  This document reads that combined output rather than any single pull.


::: {.cell}

```{.r .cell-code}
library(DBI)
library(duckdb)

# Combined control files are parquet; see ../controls/combine-controls.qmd.
# Read and written through DuckDB rather than the arrow package, which does not
# build against the R module on Armis2.
controls.con <- dbConnect(duckdb::duckdb())
dbExecute(controls.con, "SET preserve_insertion_order=false")
```

::: {.cell-output .cell-output-stdout}

```
[1] 0
```


:::

```{.r .cell-code}
read.controls <- function(path) {
  dbGetQuery(controls.con,
             sprintf("SELECT * FROM read_parquet('%s')", path)) |>
    as_tibble()
}

write.controls <- function(data, path) {
  duckdb::duckdb_register(controls.con, "controls_out", data, overwrite = TRUE)
  dbExecute(controls.con,
            sprintf("COPY controls_out TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)", path))
  duckdb::duckdb_unregister(controls.con, "controls_out")
  invisible(path)
}

encounter.datafile.controls <- "../controls/combined_data/EncounterAll.parquet"
demographics.datafile.controls  <- "../controls/combined_data/DemographicInfo.parquet"
ses.datafile.controls  <- "../controls/combined_data/GisNeighborhoodAffluence.parquet"

demographics.data <- read.controls(demographics.datafile.controls) %>%
  mutate(DeID_DOB_clean = as_date(mdy_hm(DeID_DOB)))
ses.data <- read.controls(ses.datafile.controls)

controls.data <- demographics.data %>%
  left_join(ses.data, by="DeID_PatientID")

# written as parquet rather than csv; at this size the csv is slow to re-read
# downstream and loses the column types
controls.filename <- "ControlDemographics.parquet"
write.controls(controls.data, controls.filename)
```
:::


Written out controls as ControlDemographics.parquet.  There was a total of 948345 potential controls in this file.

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

