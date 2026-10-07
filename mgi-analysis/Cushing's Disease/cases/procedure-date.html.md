---
title: "Defining the Diagnosis and Surgery Dates"
author: "Dave Bridges and Trey Carr"
date: "March 3, 2025"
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

To load in the participant data about their Cushing's diagnoses and the procedures.  This is an important landmark for defining effects before or after.

## Experimental Details


::: {.cell}

```{.r .cell-code}
encounter.datafile <- "EncounterAll.csv" 
procedure.datafile <- "ProceduresComprehensive.csv" 
diagnosis.datafile <- "DiagnosesComprehensiveAll.csv" 

library(readr) #for loading csv files
library(dplyr) #for data cleaning
library(lubridate) #for date cleaning
library(knitr) #for kables
encounter.data <- read_csv(encounter.datafile) |>
  mutate(DeID_AdmitDate_Clean = as_date(mdy_hm(DeID_AdmitDate))) #clean and format into just dates not times
procedure.data <- read_csv(procedure.datafile)
diagnosis.data <- read_csv(diagnosis.datafile)
```
:::


## Raw Data

Relevant patient data is in these files:

* **Procedures** are in ProceduresComprehensive.csv.  This includes patient ID, encouter ID, TermCodeMapped (ICD code).
* **Diagnoses** are in DiagnosesComprehensiveAll.csv.  This includes patient ID, encouter ID, TermCodeMapped (ICD code).
* The EncounterAll.csv contains metadata about encounters including dates and BMIs



Describe your raw data files, including what the columns mean (and what units they are in).


This files was most recently updated on 2026-07-10.  This script was most recently updated on Tue Aug  4 15:28:49 2026.

## Data Cleaning

### Procedures

Procedures are defined by ICD codes. 


::: {.cell}

```{.r .cell-code}
procedure_codes <- c("07.6", "07.61", "07.62", "07.63", "07.64", "07.65", "07.68", "07.69", "07.15", "07.72", "0GB00ZZ", "0GT00ZZ", "0GB03ZZ", "0GB04ZZ", "0GT04ZZ", "0GC00ZZ", "0GC03ZZ", "0GC04ZZ", "0GT00ZZ", "0GT04ZZ")
```
:::


We used these ICD codes to define the procedures 07.6,07.61,07.62,07.63,07.64,07.65,07.68,07.69,07.15,07.72,0GB00ZZ,0GT00ZZ,0GB03ZZ,0GB04ZZ,0GT04ZZ,0GC00ZZ,0GC03ZZ,0GC04ZZ,0GT00ZZ,0GT04ZZ.


::: {.cell}

```{.r .cell-code}
cushings.procedures <-
  procedure.data |>
  filter(TermCodeMapped %in% procedure_codes)

#several procedures are not in procedure codes
```
:::


#### Unmapped Procedures

Several procedures are not in our procedure codes. 


::: {.cell}

```{.r .cell-code}
procedure.data |>
  filter(!(TermCodeMapped %in% procedure_codes)) |>
  group_by(TermNameMapped) |>
  count() |>
  arrange(desc(n)) |>
  kable(caption="Unmapped procedures and number of times they occured")
```

::: {.cell-output-display}


Table: Unmapped procedures and number of times they occured

|TermNameMapped                      |   n|
|:-----------------------------------|---:|
|Laprscpy, adrenalectomy, ptl/compl  | 208|
|remove pituit tumor w/scope         | 190|
|Removal of pituitary gland or tumor | 128|
|Anesthesia, adrenal gland removal   | 107|
|Unilateral adrenalectomy            |  64|
|Explore/remove adrenal gland        |  38|
|Resection Lt Adrenal Gl, PEA        |  34|
|Resection Rt Adrenal Gl, PEA        |  28|
|Bilateral adrenalectomy             |  16|
|Explore/remove adrenal gland/tumor  |  14|
|Resection Rt Adrenal Gl, OA         |  14|
|laparoscopy adrenalectomy           |  13|
|Resection Bilat Adrenal Gls, PEA    |  10|
|Resection Lt Adrenal Gl, OA         |  10|
|Excision of Left Adrenal Gland,PEA  |   3|
|Laprscpy w/remov adnexal structures |   3|
|Resection Bilat Adrenal Gls, OA     |   3|
|Adrenal gland lesion excision       |   2|
|Excision Pituitary Gland,PEA,Diagns |   2|
|Excision of BiLtr Adrenal Gland,PEA |   2|
|explore adrenal gland               |   1|
|laparoscopy, remove adnexa          |   1|


:::
:::


These all seem like reasonable procedures so I am going to keep all of them in the dataset.

#### All Procedures


::: {.cell}

```{.r .cell-code}
procedure.data |>
  group_by(TermNameMapped) |>
  count() |>
  arrange(desc(n)) |>
  kable(caption="All procedures and number of times they occured")
```

::: {.cell-output-display}


Table: All procedures and number of times they occured

|TermNameMapped                      |   n|
|:-----------------------------------|---:|
|Laprscpy, adrenalectomy, ptl/compl  | 208|
|remove pituit tumor w/scope         | 190|
|Excision of Pituitary Gland,PEA     | 138|
|Removal of pituitary gland or tumor | 128|
|Anesthesia, adrenal gland removal   | 107|
|Part pituitary excise, transsphen   |  98|
|Unilateral adrenalectomy            |  64|
|Explore/remove adrenal gland        |  38|
|Resection Lt Adrenal Gl, PEA        |  34|
|Resection Rt Adrenal Gl, PEA        |  28|
|Total pituitary exc, transsphenoid  |  20|
|Bilateral adrenalectomy             |  16|
|Explore/remove adrenal gland/tumor  |  14|
|Resection Rt Adrenal Gl, OA         |  14|
|laparoscopy adrenalectomy           |  13|
|Resection Pituitary Gland, PEA      |  11|
|Resection Bilat Adrenal Gls, PEA    |  10|
|Resection Lt Adrenal Gl, OA         |  10|
|Excision of Pituitary Gland,OA      |   4|
|Excision of Left Adrenal Gland,PEA  |   3|
|Laprscpy w/remov adnexal structures |   3|
|Resection Bilat Adrenal Gls, OA     |   3|
|Adrenal gland lesion excision       |   2|
|Excision Pituitary Gland,PEA,Diagns |   2|
|Excision of BiLtr Adrenal Gland,PEA |   2|
|Excision of Pituitary Gland,PA      |   1|
|Total excision pituitary gland NEC  |   1|
|explore adrenal gland               |   1|
|laparoscopy, remove adnexa          |   1|


:::

```{.r .cell-code}
first.cushings.procedure <-
  procedure.data |>
    left_join(encounter.data, by=c("DeID_PatientID","DeID_EncounterID")) |> #added in data about encounters
  arrange(DeID_PatientID,DeID_AdmitDate_Clean) |>
  distinct(DeID_PatientID, .keep_all = T)
```
:::


#### Summary of Cushing's Procedures in the Dataset

First checked which year the procedure first occured.


::: {.cell}

```{.r .cell-code}
first.cushings.procedure |>
  # mutate, not summarize: this adds a Year to every row before counting.
  # summarize() returning more than one row per group was deprecated in dplyr
  # 1.1 and is now an error.
  mutate(Year = year(DeID_AdmitDate_Clean)) |>
  count(Year) -> procedures.by.year

procedures.by.year |>
  kable(caption="Diagnoses per year")
```

::: {.cell-output-display}


Table: Diagnoses per year

| Year|  n|
|----:|--:|
| 2000| 13|
| 2001|  5|
| 2002|  7|
| 2003| 15|
| 2004|  7|
| 2005| 10|
| 2006| 19|
| 2007| 21|
| 2008| 22|
| 2009| 16|
| 2010| 20|
| 2011| 11|
| 2012| 22|
| 2013| 25|
| 2014| 20|
| 2015| 19|
| 2016| 27|
| 2017| 24|
| 2018| 36|
| 2019| 20|
| 2020| 16|
| 2021| 30|
| 2022| 22|
| 2023| 30|
| 2024| 24|
| 2025| 31|
| 2026| 12|
|   NA|  1|


:::

```{.r .cell-code}
library(ggplot2)
procedures.by.year |>
  ggplot(aes(x=Year,
         y=n)) +
  geom_bar(stat='identity') +
  labs(y="First-Time Cushing's Procedures",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](procedure-date_files/figure-html/cushings-summary-year-1.png){width=672}
:::
:::


Next evaluated the age at first diagnosis


::: {.cell}

```{.r .cell-code}
first.cushings.procedure |>
  group_by(AgeInYears) |>
  count() -> procedures.by.age

#cushings.by.age |>
#  kable(caption="Diagnoses per age")

library(ggplot2)
procedures.by.age |>
  ggplot(aes(x=AgeInYears,
         y=n)) +
  geom_bar(stat='identity') +
  labs(y="First-Time Cushing's Procedures",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](procedure-date_files/figure-html/cushings-summary-age-1.png){width=672}
:::
:::

The average age of the first recorded diagnosis of Cushings is 46.1641221 $\pm$ 15.9268095 (mean $\pm$ SD).

### Diagnoses

Procedures are defined by ICD codes.  We used E24.0  for ICD10 coding and 255.0  for ICD9 coding


::: {.cell}

```{.r .cell-code}
library(dplyr)
cushings.diagnosis.data <-
  diagnosis.data |>
  filter(TermCodeMapped %in% c('255.0','E24.0')) |>
  left_join(encounter.data, by=c("DeID_PatientID","DeID_EncounterID")) |> #added in data about encounters
  arrange(DeID_PatientID,DeID_AdmitDate_Clean) |>
  distinct(DeID_PatientID, .keep_all = T) #onbly take the first diagnosis date for each patient
```
:::


#### Summary of Cushing's Diagnoses in the Dataset

First checked which year the diagnoses first occured.


::: {.cell}

```{.r .cell-code}
library(knitr)
cushings.diagnosis.data |>
  # mutate, not summarize: see the note in cushings-summary-year above
  mutate(Year = year(DeID_AdmitDate_Clean)) |>
  count(Year) -> cushings.by.year

cushings.by.year |>
  kable(caption="Diagnoses per year")
```

::: {.cell-output-display}


Table: Diagnoses per year

| Year|  n|
|----:|--:|
| 2000| 13|
| 2001|  6|
| 2002|  7|
| 2003| 15|
| 2004|  7|
| 2005| 10|
| 2006| 19|
| 2007| 21|
| 2008| 22|
| 2009| 16|
| 2010| 20|
| 2011| 11|
| 2012| 23|
| 2013| 26|
| 2014| 18|
| 2015| 19|
| 2016| 27|
| 2017| 23|
| 2018| 35|
| 2019| 20|
| 2020| 16|
| 2021| 31|
| 2022| 23|
| 2023| 28|
| 2024| 24|
| 2025| 32|
| 2026| 11|


:::

```{.r .cell-code}
library(ggplot2)
cushings.by.year |>
  ggplot(aes(x=Year,
         y=n)) +
  geom_bar(stat='identity') +
  labs(y="First-Time Cushing's Diagnoses",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](procedure-date_files/figure-html/procedure-summary-year-1.png){width=672}
:::
:::


Next evaluated the age at first diagnosis


::: {.cell}

```{.r .cell-code}
cushings.diagnosis.data |>
  group_by(AgeInYears) |>
  count() -> cushings.by.age

#cushings.by.age |>
#  kable(caption="Diagnoses per age")

library(ggplot2)
cushings.by.age |>
  ggplot(aes(x=AgeInYears,
         y=n)) +
  geom_bar(stat='identity') +
  labs(y="First-Time Cushing's Diagnoses",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](procedure-date_files/figure-html/procedure-summary-age-1.png){width=672}
:::
:::


The average age of the first recorded diagnosis of Cushings is 46.0669216 $\pm$ 15.9436663 (mean $\pm$ SD).

### Matching Procedures to Diagnoses


::: {.cell}

```{.r .cell-code}
combined.treatment.data <- left_join(first.cushings.procedure,cushings.diagnosis.data,
                                     by=c("DeID_PatientID"),
                                     suffix=c("_procedure","_diagnosis")) |>
  mutate(TreatmentInterval = DeID_AdmitDate_Clean_procedure - DeID_AdmitDate_Clean_diagnosis)

combined.treatment.data.clean <-
  combined.treatment.data |>
  filter(!is.na(TreatmentInterval)) |> #remove patients with missing dates
  filter(TreatmentInterval >=0 ) #remove patients with negative dates
```
:::


Out of 525 participants, there were 34 patients with errors in this data (treatment appears to have occured before diagnosis).  A few were missing procedure or diagnosis dates (n=5).  The remaining 486 were reasonable.  Surprisingly 383 patients had diagnoses and procedures on the same day.

The average treatment interval, excluding these was 2.59670781893004 $\pm$ 15.7023181 days


::: {.cell}

```{.r .cell-code}
combined.treatment.data |>
  ggplot(aes(x=TreatmentInterval)) +
  geom_histogram(binwidth=1) +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](procedure-date_files/figure-html/treatment-interval-histogram-1.png){width=672}
:::
:::


::: {.cell}

```{.r .cell-code}
output_file <- 'CushingsDataClean.csv'

combined.treatment.data.clean |>
  select(DeID_PatientID, 
         DeID_AdmitDate_Clean_procedure,
         DeID_AdmitDate_Clean_diagnosis,
         AgeInYears_procedure,
         TreatmentInterval) |>
  write_csv(output_file)
```
:::


A file containing diagnosis dates, age and treatment intervals were written into CushingsDataClean.csv.  This can be used to anchor other diagnoses and lab results to before or after their Cushing's treatments.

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
 [1] knitr_1.51      lubridate_1.9.5 forcats_1.0.1   stringr_1.6.0  
 [5] dplyr_1.2.1     purrr_1.2.2     readr_2.2.0     tidyr_1.3.2    
 [9] tibble_3.3.1    ggplot2_4.0.3   tidyverse_2.0.0

loaded via a namespace (and not attached):
 [1] bit_4.6.0          gtable_0.3.6       jsonlite_2.0.0     crayon_1.5.3      
 [5] compiler_4.5.1     tidyselect_1.2.1   parallel_4.5.1     scales_1.4.0      
 [9] yaml_2.3.12        fastmap_1.2.0      R6_2.6.1           labeling_0.4.3    
[13] generics_0.1.4     pillar_1.11.1      RColorBrewer_1.1-3 tzdb_0.5.0        
[17] rlang_1.3.0        stringi_1.8.7      xfun_0.60          S7_0.2.2          
[21] bit64_4.8.2        timechange_0.4.0   cli_3.6.6          withr_3.0.3       
[25] magrittr_2.0.5     digest_0.6.39      grid_4.5.1         vroom_1.7.1       
[29] hms_1.1.4          lifecycle_1.0.5    vctrs_0.7.3        evaluate_1.0.5    
[33] glue_1.8.1         farver_2.1.2       rmarkdown_2.31     tools_4.5.1       
[37] pkgconfig_2.0.3    htmltools_0.5.9   
```


:::
:::

