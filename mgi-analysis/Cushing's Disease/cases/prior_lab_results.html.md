---
title: "Rates of Diabetes and Hba1c Prior to Procedures"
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

To load in the participant data about their Cushing's diagnoses and the procedures.  

## Experimental Details


::: {.cell}

```{.r .cell-code}
encounter.datafile <- "EncounterAll.csv" 
encounter.bmi.datafile <- "EncounterAnthropometricsBMI.csv" 
diagnosis.datafile <- "DiagnosesComprehensiveAll.csv" 
charlson.datafile <- "ComorbiditiesCharlsonComprehensive.csv"
elixhauser.datafile <- "ComorbiditiesElixhauserComprehensive.csv"
LabResults.datafile <- "LabResults.csv"
cushings.datafile <- "CushingsDataClean.csv"

library(readr) #for loading csv files
library(dplyr) #for data cleaning
library(lubridate) #for date cleaning
library(knitr) #for kables
cushings.data <- read_csv(cushings.datafile) %>%
  rename(ProcedureDate = "DeID_AdmitDate_Clean_procedure")#loaded in data about when their cushings procedures were 
encounter.bmi.data <- read_csv(encounter.bmi.datafile)

encounter.data <- read_csv(encounter.datafile) |>
  mutate(DeID_AdmitDate_Clean = as_date(mdy_hm(DeID_AdmitDate))) %>% #clean and format into just dates not times
  left_join(encounter.bmi.data, ,by=c("DeID_PatientID","DeID_EncounterID")) %>% #add in BMI data for each encounter 
  left_join(cushings.data,by="DeID_PatientID") %>% # added in time of cushings diagnosis
  mutate(TimePoint = case_when(ProcedureDate <= DeID_AdmitDate_Clean ~ "Before",
                               ProcedureDate > DeID_AdmitDate_Clean ~ "After",
                               .default="Unknown")) %>% # defined each encounter as before or after
  mutate(ProcedureFollowUp = ProcedureDate - DeID_AdmitDate_Clean)

diagnosis.data <- read_csv(diagnosis.datafile) %>%
  left_join(encounter.data,by=c("DeID_PatientID","DeID_EncounterID"))
charlson.data <- read_csv(charlson.datafile) %>%
  left_join(encounter.data,by=c("DeID_PatientID","DeID_EncounterID"))
elixhauser.data <- read_csv(elixhauser.datafile) %>%
  left_join(encounter.data,by=c("DeID_PatientID","DeID_EncounterID"))
LabResults.data <- read_csv(LabResults.datafile) %>%
  left_join(encounter.data,by=c("DeID_PatientID","DeID_EncounterID"))

total.participants <-
  distinct(encounter.data, DeID_PatientID) %>%
  nrow()
```
:::


## Raw Data

Relevant patient data is in these files:

##Go back and describe each data file. Elixhauser, charlson, labresults

* **Diagnoses** are in DiagnosesComprehensiveAll.csv.  This includes patient ID, encouter ID, TermCodeMapped (ICD code).
* The EncounterAll.csv contains metadata about encounters including dates and BMIs


This files was most recently updated on 2026-07-10.  This script was most recently updated on Tue Aug  4 15:30:31 2026.

## Lab Results

There are 527 unique patients in this data set.


::: {.cell}

```{.r .cell-code}
LabResults.data |>
  count(RESULT_CODE) |>
  arrange(-n) |>
  kable(caption="Total number of lab results for cases.")
```

::: {.cell-output-display}


Table: Total number of lab results for cases.

|RESULT_CODE |    n|
|:-----------|----:|
|GLUC        | 4953|
|POT         | 4773|
|CORT        | 2720|
|ACTH        | 2060|
|AST         |  728|
|ALT         |  723|
|KA          |  462|
|K+A         |  308|
|APOTA       |  244|
|FCU         |  105|
|UCORT       |  105|
|TRIG        |   97|
|KV          |   78|
|K+V         |   67|
|POTU        |   56|
|A1C         |   35|
|CHOL        |   28|
|HDL         |   27|
|CHOL/HDL    |   26|
|LDLC        |   26|
|ACTHL       |   24|
|ACTHP       |   18|
|APOTV       |   17|
|CORTL       |   13|
|CORTR       |   12|
|CORTI       |   11|
|Z1360       |    7|
|Z0709       |    6|
|DLDL        |    4|
|Z0879       |    4|
|Z0880       |    4|
|Z0881       |    4|
|GLUC_WB     |    3|
|INS         |    3|
|COR30       |    2|
|COR60       |    2|
|CORB        |    2|
|FTRIG       |    2|
|MNCOR       |    2|
|SALCT       |    2|
|TRIGF       |    2|
|CORTS       |    1|
|DOCR        |    1|
|FDCTS       |    1|
|GLYC        |    1|
|HYD18       |    1|
|NHDL        |    1|
|POTPL       |    1|
|POTUQ       |    1|
|WBPOT       |    1|


:::
:::



### Type 2 Diabetes Lab Results

#### Glucose Measurements


::: {.cell}

```{.r .cell-code}
glucose.data <-
  LabResults.data %>%
  filter(RESULT_CODE %in% c("GLUC","GLUC_WB")) %>%
  mutate(value = as.numeric(VALUE)) %>% #forced into numeric form  
  arrange(DeID_AdmitDate_Clean) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese")) 

glucose.summary <-
  glucose.data %>%
  group_by(TimePoint) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

glucose.summary %>% kable(caption="Summary of glucose levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of glucose levels before and after procedures

|TimePoint |     mean|       se|   n|
|:---------|--------:|--------:|---:|
|After     | 103.0513| 5.155714|  78|
|Before    | 131.5963| 2.407051| 374|
|Unknown   | 138.2564| 7.453927|  39|
|NA        | 114.0000| 2.000000|   2|


:::
:::


We found 493 patients that had a lab result for a HbA1c test. 

Now looking at the effect of BMI


::: {.cell}

```{.r .cell-code}
glucose.summary.bmi <-
  glucose.data %>%
  group_by(TimePoint,Obesity) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

glucose.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  kable(caption="Summary of Hb1ac levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of Hb1ac levels before and after procedures

|TimePoint |Obesity   |     mean|       se|   n|
|:---------|:---------|--------:|--------:|---:|
|Before    |Non-Obese | 123.1556| 3.016041| 135|
|Before    |Obese     | 137.4060| 3.359424| 234|


:::

```{.r .cell-code}
library(ggplot2)
glucose.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  ggplot(aes(y=mean,
           ymin=mean-se,
           ymax=mean+se,
           x=Obesity)) +
  geom_bar(stat='identity') +
  geom_errorbar(width=0.5) +
  geom_hline(yintercept=126, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="Glucose (mg/dL)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_t2d_glucose_bmi-1.png){width=672}
:::

```{.r .cell-code}
glucose.data%>% 
  filter(TimePoint=="Before") %>%
  ggplot(aes(y=value,
           x=BMI)) +
  geom_point() +
  geom_smooth() +
  geom_hline(yintercept=126, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="Glucose (mg/dL)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_t2d_glucose_bmi-2.png){width=672}
:::

```{.r .cell-code}
library(broom)
library(mgcv)
gam(value~s(BMI),
   data=glucose.data %>% filter(TimePoint=="Before"),
   REML=TRUE) -> gam.glucose

lm(value~BMI,
   data=glucose.data %>% filter(TimePoint=="Before")) -> lm.glucose

AIC(lm.glucose, gam.glucose) %>% kable(caption="Glucose for linear and nonlinear models,lower AIC indicates better model fit")
```

::: {.cell-output-display}


Table: Glucose for linear and nonlinear models,lower AIC indicates better model fit

|            |       df|      AIC|
|:-----------|--------:|--------:|
|lm.glucose  | 3.000000| 3874.606|
|gam.glucose | 3.426775| 3874.517|


:::

```{.r .cell-code}
gam.glucose %>%
  tidy %>%
  kable()
```

::: {.cell-output-display}


|term   |      edf|   ref.df| statistic|   p.value|
|:------|--------:|--------:|---------:|---------:|
|s(BMI) | 1.426775| 1.757282|  6.244763| 0.0026034|


:::

```{.r .cell-code}
lm.glucose %>%
  tidy %>%
  kable(caption="Linear model for glucose prior to intervention")
```

::: {.cell-output-display}


Table: Linear model for glucose prior to intervention

|term        |    estimate| std.error| statistic|   p.value|
|:-----------|-----------:|---------:|---------:|---------:|
|(Intercept) | 100.2925591| 9.5390143| 10.513933| 0.0000000|
|BMI         |   0.9285953| 0.2688372|  3.454118| 0.0006166|


:::

```{.r .cell-code}
plot(gam.glucose, pages = 1, residuals = TRUE)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_t2d_glucose_bmi-3.png){width=672}
:::
:::

 

::: {.cell}

```{.r .cell-code}
hba1c.data <-
  LabResults.data %>%
  filter(RESULT_CODE %in% c("A1C", "XXA1C", "A1C EX", "X0022")) %>%
  mutate(value = as.numeric(VALUE)) %>% #forced into numeric form  
  arrange(DeID_AdmitDate_Clean) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese")) 

hba1c.summary <-
  hba1c.data %>%
  group_by(TimePoint) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

hba1c.summary %>% kable(caption="Summary of Hb1ac levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of Hb1ac levels before and after procedures

|TimePoint |     mean|        se|  n|
|:---------|--------:|---------:|--:|
|After     | 6.180000| 0.5112729|  5|
|Before    | 6.854167| 0.3131756| 24|
|Unknown   | 5.300000|        NA|  1|
|NA        | 5.950000| 0.9500000|  2|


:::
:::


We found 32 patients that had a lab result for a HbA1c test. 

Now looking at the effect of BMI


::: {.cell}

```{.r .cell-code}
hba1c.summary.bmi <-
  hba1c.data %>%
  group_by(TimePoint,Obesity) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

hba1c.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  kable(caption="Summary of Hb1ac levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of Hb1ac levels before and after procedures

|TimePoint |Obesity   |     mean|        se|  n|
|:---------|:---------|--------:|---------:|--:|
|Before    |Non-Obese | 6.514286| 0.3210315|  7|
|Before    |Obese     | 7.285714| 0.4725262| 14|


:::

```{.r .cell-code}
library(ggplot2)
hba1c.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  ggplot(aes(y=mean,
           ymin=mean-se,
           ymax=mean+se,
           x=Obesity)) +
  geom_bar(stat='identity') +
  geom_errorbar(width=0.5) +
  geom_hline(yintercept=6.5, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="HbA1c (%)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_t2d_hba1c_bmi-1.png){width=672}
:::

```{.r .cell-code}
hba1c.data%>% 
  filter(TimePoint=="Before") %>%
  ggplot(aes(y=value,
           x=BMI)) +
  geom_point() +
  geom_smooth() +
  geom_hline(yintercept=6.5, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="HbA1c (%)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_t2d_hba1c_bmi-2.png){width=672}
:::

```{.r .cell-code}
library(broom)
library(mgcv)
gam(value~s(BMI)+AgeInYears,
   data=hba1c.data %>% filter(TimePoint=="Before"),
   REML=TRUE) -> gam.hba1c

lm(value~BMI+AgeInYears,
   data=hba1c.data %>% filter(TimePoint=="Before")) -> lm.hba1c

AIC(lm.hba1c, gam.hba1c) %>% kable(caption="AIC for linear and nonlinear models,lower AIC indicates better model fit")
```

::: {.cell-output-display}


Table: AIC for linear and nonlinear models,lower AIC indicates better model fit

|          |       df|      AIC|
|:---------|--------:|--------:|
|lm.hba1c  | 4.000000| 74.25328|
|gam.hba1c | 5.759355| 71.02013|


:::

```{.r .cell-code}
gam.hba1c %>%
  tidy %>%
  kable()
```

::: {.cell-output-display}


|term   |      edf|   ref.df| statistic|   p.value|
|:------|--------:|--------:|---------:|---------:|
|s(BMI) | 2.759355| 3.450598|  4.121414| 0.0190887|


:::

```{.r .cell-code}
plot(gam.hba1c, pages = 1, residuals = TRUE)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_t2d_hba1c_bmi-3.png){width=672}
:::
:::


Used a generalized additive model with a splined term for BMI. The EDF for this was 2.7593546, where $edf > 1$ suggests nonlinearity, this was a better model fit based on the AIC.

### ALT
 

::: {.cell}

```{.r .cell-code}
alt.data <-
  LabResults.data %>%
  filter(RESULT_CODE %in% c("ALT")) %>%
  mutate(value = as.numeric(VALUE)) %>% #forced into numeric form  
  arrange(DeID_AdmitDate_Clean) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese")) 

alt.summary <-
  alt.data %>%
  group_by(TimePoint) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

alt.summary %>% kable(caption="Summary of ALT levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of ALT levels before and after procedures

|TimePoint |      mean|        se|  n|
|:---------|---------:|---------:|--:|
|After     |  39.38806|  2.567669| 67|
|Before    | 103.47872| 20.791481| 94|
|Unknown   |  67.33333| 20.539811| 12|
|NA        |  35.00000| 17.559423|  3|


:::
:::


We found 176 patients that had a lab result for a ALT test. 


### AST
 

::: {.cell}

```{.r .cell-code}
ast.data <-
  LabResults.data %>%
  filter(RESULT_CODE %in% c("AST")) %>%
  mutate(value = as.numeric(VALUE)) %>% #forced into numeric form  
  arrange(DeID_AdmitDate_Clean) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese")) 

ast.summary <-
  ast.data %>%
  group_by(TimePoint) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

ast.summary %>% kable(caption="Summary of AST levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of AST levels before and after procedures

|TimePoint |     mean|        se|  n|
|:---------|--------:|---------:|--:|
|After     | 26.16418|  1.121638| 67|
|Before    | 71.90426| 14.798425| 94|
|Unknown   | 58.75000| 16.962135| 12|
|NA        | 22.00000|  5.033223|  3|


:::
:::


We found 176 patients that had a lab result for a AST test. 




Now looking at the effect of BMI


::: {.cell}

```{.r .cell-code}
alt.summary.bmi <-
  alt.data %>%
  group_by(TimePoint,Obesity) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

alt.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  kable(caption="Summary of ALT levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of ALT levels before and after procedures

|TimePoint |Obesity   |      mean|       se|  n|
|:---------|:---------|---------:|--------:|--:|
|Before    |Non-Obese |  63.34211| 11.24727| 38|
|Before    |Obese     | 137.73077| 36.13078| 52|


:::

```{.r .cell-code}
alt.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  ggplot(aes(y=mean,
           ymin=mean-se,
           ymax=mean+se,
           x=Obesity)) +
  geom_bar(stat='identity') +
  geom_errorbar(width=0.5) +
  geom_hline(yintercept=30, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="ALT (IU/L)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_alt_bmi-1.png){width=672}
:::

```{.r .cell-code}
alt.data%>% 
  filter(TimePoint=="Before") %>%
  ggplot(aes(y=value,
           x=BMI)) +
  geom_point() +
  geom_smooth() +
  geom_hline(yintercept=30, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="ALT (IU/L)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_alt_bmi-2.png){width=672}
:::

```{.r .cell-code}
library(broom)
library(mgcv)
gam(value~s(BMI)+AgeInYears,
   data=alt.data %>% filter(TimePoint=="Before"),
   REML=TRUE) -> gam.alt

lm(value~BMI+AgeInYears,
   data=alt.data %>% filter(TimePoint=="Before")) -> lm.alt

AIC(lm.alt, gam.alt) %>% kable(caption="AIC for linear and nonlinear models,lower AIC indicates better model fit for ALT levels")
```

::: {.cell-output-display}


Table: AIC for linear and nonlinear models,lower AIC indicates better model fit for ALT levels

|        |       df|      AIC|
|:-------|--------:|--------:|
|lm.alt  | 4.000000| 1203.626|
|gam.alt | 6.211942| 1193.707|


:::

```{.r .cell-code}
gam.alt %>%
  tidy %>%
  kable()
```

::: {.cell-output-display}


|term   |      edf|  ref.df| statistic|  p.value|
|:------|--------:|-------:|---------:|--------:|
|s(BMI) | 3.211942| 4.04714|  7.051969| 5.86e-05|


:::

```{.r .cell-code}
plot(gam.alt, pages = 1, residuals = TRUE)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_alt_bmi-3.png){width=672}
:::
:::


Used a generalized additive model with a splined term for BMI. The EDF for this was 3.211942, where $edf > 1$ suggests nonlinearity, this was a better model fit based on the AIC.

### LDL Cholesterol
 

::: {.cell}

```{.r .cell-code}
ldl.data <-
  LabResults.data %>%
  filter(RESULT_CODE %in% c("LDLC", "DLDL")) %>%
  mutate(value = as.numeric(VALUE)) %>% #forced into numeric form  
  arrange(DeID_AdmitDate_Clean) %>% #sort by date
  distinct(DeID_PatientID,.keep_all = T) %>% #unique cases
  mutate(Obesity = if_else(BMI>30, "Obese","Non-Obese")) 

ldl.summary <-
  ldl.data %>%
  group_by(TimePoint) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

ldl.summary %>% kable(caption="Summary of LDL-C levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of LDL-C levels before and after procedures

|TimePoint |     mean|       se|  n|
|:---------|--------:|--------:|--:|
|After     | 101.5000| 43.50000|  2|
|Before    | 119.1053| 10.53864| 21|
|Unknown   |  79.5000| 36.50000|  2|
|NA        | 104.0000| 42.00000|  2|


:::
:::


We found 27 patients that had a lab result for a LDL-C test. 

Now looking at the effect of BMI


::: {.cell}

```{.r .cell-code}
ldl.summary.bmi <-
  ldl.data %>%
  group_by(TimePoint,Obesity) %>%
  summarize(mean=mean(value,na.rm=T),
            se=se(value),
            n=length(value))

ldl.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  kable(caption="Summary of Hb1ac levels before and after procedures")
```

::: {.cell-output-display}


Table: Summary of Hb1ac levels before and after procedures

|TimePoint |Obesity   |     mean|        se|  n|
|:---------|:---------|--------:|---------:|--:|
|Before    |Non-Obese | 132.6667| 31.156441|  7|
|Before    |Obese     | 113.1111|  8.020979| 10|


:::

```{.r .cell-code}
library(ggplot2)
ldl.summary.bmi %>% 
  filter(TimePoint=="Before") %>%
  filter(!(is.na(Obesity))) %>%
  ggplot(aes(y=mean,
           ymin=mean-se,
           ymax=mean+se,
           x=Obesity)) +
  geom_bar(stat='identity') +
  geom_errorbar(width=0.5) +
  geom_hline(yintercept=160, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="LDL (mg/dL)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_ldl_bmi-1.png){width=672}
:::

```{.r .cell-code}
ldl.data%>% 
  filter(TimePoint=="Before") %>%
  ggplot(aes(y=value,
           x=BMI)) +
  geom_point() +
  geom_smooth(method="lm") +
  geom_hline(yintercept=160, lty="dashed") +
  labs(title="Cushing's Patients Only",
       y="LDL (mg/dL)",
       x="") +
  theme_classic(base_size=16)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_ldl_bmi-2.png){width=672}
:::

```{.r .cell-code}
library(broom)
library(mgcv)
gam(value~s(BMI)+AgeInYears,
   data=ldl.data %>% filter(TimePoint=="Before"),
   REML=TRUE) -> gam.ldl

lm(value~BMI+AgeInYears,
   data=ldl.data %>% filter(TimePoint=="Before")) -> lm.ldl

AIC(lm.ldl, gam.ldl) %>% kable(caption="AIC for linear and nonlinear models,lower AIC indicates better model fit")
```

::: {.cell-output-display}


Table: AIC for linear and nonlinear models,lower AIC indicates better model fit

|        |       df|      AIC|
|:-------|--------:|--------:|
|lm.ldl  | 4.000000| 168.3220|
|gam.ldl | 7.225994| 163.8779|


:::

```{.r .cell-code}
gam.ldl %>%
  tidy %>%
  kable()
```

::: {.cell-output-display}


|term   |      edf|   ref.df| statistic|   p.value|
|:------|--------:|--------:|---------:|---------:|
|s(BMI) | 4.225994| 5.047685|  1.437442| 0.2995366|


:::

```{.r .cell-code}
plot(gam.ldl, pages = 1, residuals = TRUE)
```

::: {.cell-output-display}
![](prior_lab_results_files/figure-html/before_ldl_bmi-3.png){width=672}
:::
:::


Used a generalized additive model with a splined term for BMI. The EDF for this was 4.2259943, where $edf > 1$ suggests nonlinearity, this was a better model fit based on the AIC.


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
 [1] mgcv_1.9-4      nlme_3.1-170    broom_1.0.13    knitr_1.51     
 [5] lubridate_1.9.5 forcats_1.0.1   stringr_1.6.0   dplyr_1.2.1    
 [9] purrr_1.2.2     readr_2.2.0     tidyr_1.3.2     tibble_3.3.1   
[13] ggplot2_4.0.3   tidyverse_2.0.0

loaded via a namespace (and not attached):
 [1] generics_0.1.4     stringi_1.8.7      lattice_0.22-9     hms_1.1.4         
 [5] digest_0.6.39      magrittr_2.0.5     evaluate_1.0.5     grid_4.5.1        
 [9] timechange_0.4.0   RColorBrewer_1.1-3 fastmap_1.2.0      jsonlite_2.0.0    
[13] Matrix_1.7-5       backports_1.5.1    scales_1.4.0       cli_3.6.6         
[17] rlang_1.3.0        crayon_1.5.3       bit64_4.8.2        splines_4.5.1     
[21] withr_3.0.3        yaml_2.3.12        tools_4.5.1        parallel_4.5.1    
[25] tzdb_0.5.0         vctrs_0.7.3        R6_2.6.1           lifecycle_1.0.5   
[29] bit_4.6.0          vroom_1.7.1        pkgconfig_2.0.3    pillar_1.11.1     
[33] gtable_0.3.6       glue_1.8.1         xfun_0.60          tidyselect_1.2.1  
[37] farver_2.1.2       htmltools_0.5.9    rmarkdown_2.31     labeling_0.4.3    
[41] compiler_4.5.1     S7_0.2.2          
```


:::
:::

