---
title: "Summary of Demographic Factors for Percieved Stress"
author: "Dave Bridges"
date: "2023-09-25"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
---

## Purpose

To define covariates for stress-obesity relationships, referring to associations with the exposure (stress).


``` r
library(knitr)
#figures made will go to directory called figures, will make them as both png and pdf files 
opts_chunk$set(fig.path='figures/',
               echo=TRUE, warning=FALSE, message=FALSE,dev=c('png','pdf'))
options(scipen = 2, digits = 3)

library(readr)
library(dplyr)
```

```
## 
## Attaching package: 'dplyr'
```

```
## The following objects are masked from 'package:stats':
## 
##     filter, lag
```

```
## The following objects are masked from 'package:base':
## 
##     intersect, setdiff, setequal, union
```

``` r
library(tidyr)
library(ggplot2)

input.file <- 'data-combined.csv'
combined.data <- read_csv(input.file) %>% #set reference values for each group
  mutate(Race.Ethnicity = relevel(as.factor(Race.Ethnicity),ref="White")) %>%
  mutate(Gender = relevel(as.factor(Gender),ref="F")) %>%
  mutate(BMI_cat = factor(as.factor(BMI_cat),levels=c("Underweight","Normal","Overweight","Class I Obese","Class II Obese","Class III Obese")))%>%
  filter(!(is.na(HypertensionAny))) %>%
  filter(!(is.na(Stress))) %>%
  filter(Stress!="NA") %>%
  mutate(Stress=case_when(Stress=="High"~1,
                          Stress=="Low"~0))
```

```
## Rows: 39518 Columns: 43
```

```
## ── Column specification ────────────────────────────────────────────────────────
## Delimiter: ","
## chr  (18): DeID_PatientID, Gender, DeID_Survey_Date, DeID_EncounterID, BMI_c...
## dbl  (23): age, Stress_d1, Survey.Year, CardiacArrhythmias, ChronicPulmonary...
## dttm  (2): Survey.Date, DeID_Diabetes_Diagnosis
## 
## ℹ Use `spec()` to retrieve the full column specification for this data.
## ℹ Specify the column types or set `show_col_types = FALSE` to quiet this message.
```

# Definition of Stress

Stress is defined as high or low, based on whether the participant is above or below the median value (5).


``` r
combined.data %>%
  group_by(Stress) %>%
  count %>%
  ungroup %>%
  mutate(Pct = n/sum(n)*100) %>%
  kable(caption="Number of participants by high or low stress")
```



Table: Number of participants by high or low stress

| Stress|     n|  Pct|
|------:|-----:|----:|
|      0| 22809| 57.7|
|      1| 16709| 42.3|

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:46:06 2026. This dataset has 39518 values.

Performed univariate analyses on the categorical associations with stress incidence. Treated both age and BMI as both linear and categorical variables.

## By Race and Ethnicity


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Race.Ethnicity,Stress) %>%
  count %>%
  pivot_wider(id_cols=Race.Ethnicity,
              names_from=Stress,
              values_from = n,
              names_prefix='Stress') %>% 
  rename("Yes"="Stress1",
         "No"="Stress0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.race

stress.race %>%
  ggplot(aes(y=Prevalence,x=Race.Ethnicity)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/stress-type2-counts-race-ethnicity-1.png)<!-- -->

``` r
stress.race %>%
  knitr::kable(caption="Number of participants by stress and race/ethnicity",
               digits =c(0,2,3,2,99))
```



Table: Number of participants by stress and race/ethnicity

|Race.Ethnicity  |    No|   Yes| Prevalence|
|:---------------|-----:|-----:|----------:|
|White           | 20424| 14738|       41.9|
|Asian           |   349|   227|       39.4|
|Black           |   876|   858|       49.5|
|Hispanic/Latino |   429|   347|       44.7|
|Other           |   731|   539|       42.4|


``` r
library(broom)
glm(Stress~Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> race.glm

race.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of ethicity on stress",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of ethicity on stress

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             53838|       NA|
|Race.Ethnicity |  4|       42|       39513|             53796| 1.52e-08|

``` r
race.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of ethicity on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of ethicity on stress incidence, exponentiated

|term                          | estimate| std.error| statistic|  p.value|
|:-----------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                   |     0.72|     0.011|    -30.19| 0.00e+00|
|Race.EthnicityAsian           |     0.90|     0.086|     -1.21| 2.27e-01|
|Race.EthnicityBlack           |     1.36|     0.049|      6.21| 5.45e-10|
|Race.EthnicityHispanic/Latino |     1.12|     0.073|      1.56| 1.18e-01|
|Race.EthnicityOther           |     1.02|     0.058|      0.37| 7.09e-01|

## By Gender


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Gender,Stress) %>%
  count %>%
  pivot_wider(id_cols=Gender,
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> 
  stress.gender

stress.gender %>%
  ggplot(aes(y=Prevalence,x=Gender)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/stress-type2-counts-gender-1.png)<!-- -->

``` r
stress.gender %>% 
  knitr::kable(caption="Number of participants by stress and gender",
               digits =c(0,2,3,2,99))
```



Table: Number of participants by stress and gender

|Gender |    No|  Yes| Prevalence|
|:------|-----:|----:|----------:|
|F      | 11534| 9216|       44.4|
|M      | 11275| 7493|       39.9|

## Interaction Between Gender and BMI

Modelling shows a significant interaction between BMI and gender with respect to stress risk


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Gender,Stress,BMI_cat.Ob.NonOb) %>%
  count %>%
  pivot_wider(id_cols=c(Gender,BMI_cat.Ob.NonOb),
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> 
  stress.gender.bmi

glm(Stress~Gender+BMI_cat.Ob.NonOb+BMI_cat.Ob.NonOb:Gender, 
    family="binomial",
    data=combined.data) -> gender.bmi.glm

kable(stress.gender.bmi, caption="Prevalence of stress by obesity and gender")
```



Table: Prevalence of stress by obesity and gender

|Gender |BMI_cat.Ob.NonOb |   No|  Yes| Prevalence|
|:------|:----------------|----:|----:|----------:|
|F      |Non-Obese        | 6820| 4979|       42.2|
|F      |Obese            | 4714| 4237|       47.3|
|M      |Non-Obese        | 6706| 4267|       38.9|
|M      |Obese            | 4569| 3226|       41.4|

``` r
gender.bmi.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of gender:BMI interaction on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of gender:BMI interaction on stress incidence

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             53838|       NA|
|Gender                  |  1|       81|       39516|             53757| 1.77e-19|
|BMI_cat.Ob.NonOb        |  1|       60|       39515|             53697| 9.95e-15|
|Gender:BMI_cat.Ob.NonOb |  1|        6|       39514|             53690| 1.19e-02|

``` r
gender.bmi.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of gender:BMI on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of gender:BMI on stress incidence, exponentiated

|term                          | estimate| std.error| statistic|  p.value|
|:-----------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                   |     0.73|     0.019|    -16.88| 6.45e-64|
|GenderM                       |     0.87|     0.027|     -5.08| 3.69e-07|
|BMI_cat.Ob.NonObObese         |     1.23|     0.028|      7.37| 1.68e-13|
|GenderM:BMI_cat.Ob.NonObObese |     0.90|     0.041|     -2.51| 1.19e-02|


``` r
stress.gender.bmi %>%
  ggplot(aes(y=Prevalence,x=Gender,fill=BMI_cat.Ob.NonOb)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/stress-type2-counts-gender-bmi-1.png)<!-- -->



``` r
library(broom)
glm(Stress~Gender, 
    family="binomial",
    data=combined.data) -> gender.glm

gender.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of gender on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of gender on stress incidence

|term   | df| deviance| df.residual| residual.deviance|  p.value|
|:------|--:|--------:|-----------:|-----------------:|--------:|
|NULL   | NA|       NA|       39517|             53838|       NA|
|Gender |  1|       81|       39516|             53757| 1.77e-19|

``` r
gender.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of gender on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of gender on stress incidence, exponentiated

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |     0.80|     0.014|    -16.06| 5.02e-58|
|GenderM     |     0.83|     0.020|     -9.02| 1.89e-19|

## By Age


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Age.group,Stress) %>%
  count %>%
  pivot_wider(id_cols=Age.group,
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.age


stress.age %>%
  ggplot(aes(y=Prevalence,x=Age.group)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/stress-type2-counts-age-1.png)<!-- -->

``` r
stress.age %>%
  knitr::kable(caption="Number of participants by stress diagnosis and age")
```



Table: Number of participants by stress diagnosis and age

|Age.group |   No|  Yes| Prevalence|
|:---------|----:|----:|----------:|
|[18,30)   | 2461| 2014|       45.0|
|[30,40)   | 2530| 2147|       45.9|
|[40,50)   | 3217| 2808|       46.6|
|[50,60)   | 5007| 3764|       42.9|
|[60,70)   | 5744| 3566|       38.3|
|[70,80)   | 3053| 1899|       38.3|
|[80,90)   |  797|  511|       39.1|


``` r
glm(Stress~Age.group, 
    family="binomial",
    data=combined.data) -> age.glm

age.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of age group on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of age group on stress incidence

|term      | df| deviance| df.residual| residual.deviance|  p.value|
|:---------|--:|--------:|-----------:|-----------------:|--------:|
|NULL      | NA|       NA|       39517|             53838|       NA|
|Age.group |  6|      184|       39511|             53654| 4.75e-37|

``` r
age.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of age group on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of age group on stress incidence, exponentiated

|term             | estimate| std.error| statistic|  p.value|
|:----------------|--------:|---------:|---------:|--------:|
|(Intercept)      |     0.82|     0.030|     -6.67| 2.54e-11|
|Age.group[30,40) |     1.04|     0.042|      0.86| 3.87e-01|
|Age.group[40,50) |     1.07|     0.040|      1.63| 1.04e-01|
|Age.group[50,60) |     0.92|     0.037|     -2.30| 2.17e-02|
|Age.group[60,70) |     0.76|     0.037|     -7.50| 6.45e-14|
|Age.group[70,80) |     0.76|     0.042|     -6.55| 5.94e-11|
|Age.group[80,90) |     0.78|     0.064|     -3.80| 1.42e-04|

``` r
glm(Stress~age, data=combined.data) %>% 
  tidy(exponentiate=TRUE) %>%
  kable(caption="Binomial regression estimates of age (continuous) on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of age (continuous) on stress incidence, exponentiated

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |     1.67|     0.008|      61.8| 0.00e+00|
|age         |     1.00|     0.000|     -11.6| 6.38e-31|

## By Neighborhood Disadvantage

### Neighborhood Education


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(ped1_13_17_qrtl,Stress) %>%
  count %>%
  pivot_wider(id_cols=ped1_13_17_qrtl,
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.disadvantage


stress.disadvantage %>%
  ggplot(aes(y=Prevalence,x=ped1_13_17_qrtl)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/stress-type2-counts-education-1.png)<!-- -->

``` r
stress.disadvantage %>%
  knitr::kable(caption="Number of participants by stress neighborhood education")
```



Table: Number of participants by stress neighborhood education

| ped1_13_17_qrtl|   No|  Yes| Prevalence|
|---------------:|----:|----:|----------:|
|               1| 9669| 5775|       37.4|
|               2| 6767| 5159|       43.3|
|               3| 3910| 3671|       48.4|
|               4|  659|  747|       53.1|
|              NA| 1804| 1357|       42.9|


``` r
glm(Stress~ped1_13_17_qrtl, 
    family="binomial",
    data=combined.data) -> disadvantage.glm

disadvantage.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of neighborhood education group on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of neighborhood education group on stress incidence

|term            | df| deviance| df.residual| residual.deviance|  p.value|
|:---------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL            | NA|       NA|       36356|             49519|       NA|
|ped1_13_17_qrtl |  1|      339|       36355|             49180| 9.13e-76|

``` r
disadvantage.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of neighborhood education group on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of neighborhood education group on stress incidence, exponentiated

|term            | estimate| std.error| statistic|  p.value|
|:---------------|--------:|---------:|---------:|--------:|
|(Intercept)     |     0.48|     0.025|     -29.0| 0.00e+00|
|ped1_13_17_qrtl |     1.25|     0.012|      18.4| 2.15e-75|

### Neighborhood Affluence


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(affluence13_17_qrtl,Stress) %>%
  count %>%
  pivot_wider(id_cols=affluence13_17_qrtl,
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.disadvantage


stress.disadvantage %>%
  ggplot(aes(y=Prevalence,x=affluence13_17_qrtl)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/stress-type2-counts-affluence-1.png)<!-- -->

``` r
stress.disadvantage %>%
  knitr::kable(caption="Number of participants by stress neighborhood affluence")
```



Table: Number of participants by stress neighborhood affluence

| affluence13_17_qrtl|   No|  Yes| Prevalence|
|-------------------:|----:|----:|----------:|
|                   1| 3187| 3323|       51.0|
|                   2| 4613| 3946|       46.1|
|                   3| 5477| 3834|       41.2|
|                   4| 7728| 4249|       35.5|
|                  NA| 1804| 1357|       42.9|


``` r
glm(Stress~affluence13_17_qrtl, 
    family="binomial",
    data=combined.data) -> disadvantage.glm

disadvantage.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of neighborhood affluence group on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of neighborhood affluence group on stress incidence

|term                | df| deviance| df.residual| residual.deviance| p.value|
|:-------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                | NA|       NA|       36356|             49519|      NA|
|affluence13_17_qrtl |  1|      488|       36355|             49031|       0|

``` r
disadvantage.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of neighborhood affluence group on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of neighborhood affluence group on stress incidence, exponentiated

|term                | estimate| std.error| statistic| p.value|
|:-------------------|--------:|---------:|---------:|-------:|
|(Intercept)         |     1.31|     0.028|      9.43| 4.2e-21|
|affluence13_17_qrtl |     0.81|     0.010|    -21.99| 0.0e+00|

### Disadvantage


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(disadvantage13_17_qrtl,Stress) %>%
  count %>%
  pivot_wider(id_cols=disadvantage13_17_qrtl,
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.disadvantage


stress.disadvantage %>%
  ggplot(aes(y=Prevalence,x=disadvantage13_17_qrtl)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/stress-type2-counts-disadvantage-1.png)<!-- -->

``` r
stress.disadvantage %>%
  knitr::kable(caption="Number of participants by stress neighborhood disadvantage")
```



Table: Number of participants by stress neighborhood disadvantage

| disadvantage13_17_qrtl|   No|  Yes| Prevalence|
|----------------------:|----:|----:|----------:|
|                      1| 8765| 5177|       37.1|
|                      2| 6072| 4429|       42.2|
|                      3| 4032| 3564|       46.9|
|                      4| 2136| 2182|       50.5|
|                     NA| 1804| 1357|       42.9|


``` r
glm(Stress~disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> disadvantage.glm

disadvantage.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of neighborhood disadvantage group on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of neighborhood disadvantage group on stress incidence

|term                   | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                   | NA|       NA|       36356|             49519|       NA|
|disadvantage13_17_qrtl |  1|      337|       36355|             49182| 3.28e-75|

``` r
disadvantage.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of neighborhood disadvantage group on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of neighborhood disadvantage group on stress incidence, exponentiated

|term                   | estimate| std.error| statistic| p.value|
|:----------------------|--------:|---------:|---------:|-------:|
|(Intercept)            |     0.49|     0.024|     -29.4|   0e+00|
|disadvantage13_17_qrtl |     1.21|     0.010|      18.3|   7e-75|

## By Body Mass Index


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(BMI_cat.Ob.NonOb,Stress) %>%
  count %>%
  pivot_wider(id_cols=BMI_cat.Ob.NonOb,
              names_from=Stress,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.bmi

stress.bmi %>%
  ggplot(aes(y=Prevalence,x=BMI_cat.Ob.NonOb)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/stress-type2-counts-bmi-1.png)<!-- -->

``` r
stress.bmi %>%
  knitr::kable(caption="Number of participants by stress diagnosis and BMI category")
```



Table: Number of participants by stress diagnosis and BMI category

|BMI_cat.Ob.NonOb |    No|  Yes| Prevalence|
|:----------------|-----:|----:|----------:|
|Non-Obese        | 13526| 9246|       40.6|
|Obese            |  9283| 7463|       44.6|

## By Type 2 Diabetes Diagnosis


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Type2Diabetes,Stress) %>%
  count %>%
  pivot_wider(id_cols=Type2Diabetes,
              names_from=Stress,
              values_from = n,
              names_prefix='Type2Diabetes') %>% 
  rename("Yes"="Type2Diabetes1",
         "No"="Type2Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> stress.diabtes

stress.diabtes %>%
  ggplot(aes(y=Prevalence,x=Type2Diabetes)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent High Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/stress-type2-counts-t2d-1.png)<!-- -->

``` r
stress.diabtes %>%
  knitr::kable(caption="Number of participants by stress diagnosis and diabetes diagnosis")
```



Table: Number of participants by stress diagnosis and diabetes diagnosis

| Type2Diabetes|    No|   Yes| Prevalence|
|-------------:|-----:|-----:|----------:|
|             0| 19580| 13805|       41.4|
|             1|  3229|  2904|       47.4|


``` r
glm(Stress~Type2Diabetes, 
    family="binomial",
    data=combined.data) -> t2d.glm

t2d.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of type 2 diabetes diagnosis on stress incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of type 2 diabetes diagnosis on stress incidence

|term          | df| deviance| df.residual| residual.deviance|  p.value|
|:-------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL          | NA|       NA|       39517|             53838|       NA|
|Type2Diabetes |  1|       76|       39516|             53762| 3.03e-18|

``` r
t2d.glm %>% 
  tidy(exponentiate=TRUE) %>% 
  kable(caption="Binomial regression estimates of type 2 diabetes diagnosis on stress incidence, exponentiated", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of type 2 diabetes diagnosis on stress incidence, exponentiated

|term          | estimate| std.error| statistic|  p.value|
|:-------------|--------:|---------:|---------:|--------:|
|(Intercept)   |     0.71|     0.011|    -31.45| 0.00e+00|
|Type2Diabetes |     1.28|     0.028|      8.73| 2.58e-18|

``` r
glm(Stress~BMI, data=combined.data) %>% 
  tidy(exponentiate=TRUE) %>%
  kable(caption="Binomial regression estimates of BMI on stress incidence, exponentiated",
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of BMI on stress incidence, exponentiated

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |     1.39|     0.011|     31.21| 0.00e+00|
|BMI         |     1.00|     0.000|      8.83| 1.07e-18|

# Summary Table


``` r
rbind(stress.race %>% rename("Group"="Race.Ethnicity") %>%
        mutate(Category="Race.Ethnicity"),
      stress.gender %>% 
        rename("Group"="Gender") %>%
        mutate(Category="Gender"),
      stress.bmi %>% 
        rename("Group"="BMI_cat.Ob.NonOb") %>%
        mutate(Category="BMI"),
      stress.disadvantage %>%
        rename("Group"="disadvantage13_17_qrtl") %>%
        mutate(Category="SES") %>%
      mutate(Group=as.factor(Group)),
      stress.age %>% rename("Group"="Age.group") %>%
        mutate(Category="Age Group"), 
      stress.diabtes %>% rename("Group"="Type2Diabetes") %>%
        mutate(Category = "Type 2 Diabetes") %>%
        mutate(Group=as.factor(Group))) %>%
  mutate(Total=No+Yes) %>%
  ungroup %>%
  group_by(Category) %>%
  mutate(Percent = Total/sum(Total)*100) %>%
  select(Category, Group,Total,Percent, No,Yes,Prevalence) %>%
  rename(`Lower Stress`=No,
         `Higher Stress`=Yes)-> summary.table

# calculate category level chi-squared tests
# Step 1: Create the contingency table with counts
contingency_df <- 
  summary.table %>%
  select(Category, Group, `Lower Stress`, `Higher Stress`) 


# Load required packages


# Perform chi-squared test for each category using group_modify(), which
# accepts a data-frame return value and is not subject to dplyr's size-1
# constraint on summarise().
chisq.results <- contingency_df %>%
  group_by(Category) %>%
  group_modify(function(df, key) {
    contingency_table <- as.matrix(select(df, `Lower Stress`, `Higher Stress`))
    rownames(contingency_table) <- df$Group
    tryCatch(
      {
        test <- chisq.test(contingency_table)
        data.frame(chi_squared = as.numeric(test$statistic),
                   p_value     = test$p.value,
                   df          = as.numeric(test$parameter))
      },
      error = function(e) data.frame(chi_squared = NA_real_,
                                     p_value     = NA_real_,
                                     df          = NA_real_)
    )
  }) %>%
  ungroup()

kable(chisq.results, caption="Chi-squared tests for demographic variables by stress")
```



Table: Chi-squared tests for demographic variables by stress

|Category        | chi_squared| p_value| df|
|:---------------|-----------:|-------:|--:|
|Age Group       |       183.7|       0|  6|
|BMI             |        62.0|       0|  1|
|Gender          |        81.2|       0|  1|
|Race.Ethnicity  |        42.6|       0|  4|
|SES             |       339.5|       0|  4|
|Type 2 Diabetes |        76.2|       0|  1|

``` r
final_table <- summary.table %>%
  group_by(Category) %>% 
  mutate( row_num = row_number(), 
          max_row = n(), 
          p_value = if_else(row_num == max_row, 
                            chisq.results$p_value[match(Category, chisq.results$Category)],
                            NA_real_)) %>%
  select(Category, Group, Total,Percent,`Lower Stress`, `Higher Stress`, Prevalence,p_value) %>%
    rename(`Percent Higher Stress`=Prevalence,
         `Percent Group`=Percent)

kable(final_table, caption="Summary of demographic variables by stress incidence",
      digits = c(rep(0,3),1,0,0,1,99))
```



Table: Summary of demographic variables by stress incidence

|Category        |Group           | Total| Percent Group| Lower Stress| Higher Stress| Percent Higher Stress|  p_value|
|:---------------|:---------------|-----:|-------------:|------------:|-------------:|---------------------:|--------:|
|Race.Ethnicity  |White           | 35162|          89.0|        20424|         14738|                  41.9|       NA|
|Race.Ethnicity  |Asian           |   576|           1.5|          349|           227|                  39.4|       NA|
|Race.Ethnicity  |Black           |  1734|           4.4|          876|           858|                  49.5|       NA|
|Race.Ethnicity  |Hispanic/Latino |   776|           2.0|          429|           347|                  44.7|       NA|
|Race.Ethnicity  |Other           |  1270|           3.2|          731|           539|                  42.4| 1.24e-08|
|Gender          |F               | 20750|          52.5|        11534|          9216|                  44.4|       NA|
|Gender          |M               | 18768|          47.5|        11275|          7493|                  39.9| 2.01e-19|
|BMI             |Non-Obese       | 22772|          57.6|        13526|          9246|                  40.6|       NA|
|BMI             |Obese           | 16746|          42.4|         9283|          7463|                  44.6| 3.52e-15|
|SES             |1               | 13942|          35.3|         8765|          5177|                  37.1|       NA|
|SES             |2               | 10501|          26.6|         6072|          4429|                  42.2|       NA|
|SES             |3               |  7596|          19.2|         4032|          3564|                  46.9|       NA|
|SES             |4               |  4318|          10.9|         2136|          2182|                  50.5|       NA|
|SES             |NA              |  3161|           8.0|         1804|          1357|                  42.9| 3.29e-72|
|Age Group       |[18,30)         |  4475|          11.3|         2461|          2014|                  45.0|       NA|
|Age Group       |[30,40)         |  4677|          11.8|         2530|          2147|                  45.9|       NA|
|Age Group       |[40,50)         |  6025|          15.2|         3217|          2808|                  46.6|       NA|
|Age Group       |[50,60)         |  8771|          22.2|         5007|          3764|                  42.9|       NA|
|Age Group       |[60,70)         |  9310|          23.6|         5744|          3566|                  38.3|       NA|
|Age Group       |[70,80)         |  4952|          12.5|         3053|          1899|                  38.3|       NA|
|Age Group       |[80,90)         |  1308|           3.3|          797|           511|                  39.1| 5.56e-37|
|Type 2 Diabetes |0               | 33385|          84.5|        19580|         13805|                  41.4|       NA|
|Type 2 Diabetes |1               |  6133|          15.5|         3229|          2904|                  47.4| 2.60e-18|

``` r
write_csv(final_table, "Stress Demographics Table.csv")
```

# Session Information


``` r
sessionInfo()
```

```
## R version 4.4.3 (2025-02-28)
## Platform: x86_64-pc-linux-gnu
## Running under: Red Hat Enterprise Linux 8.10 (Ootpa)
## 
## Matrix products: default
## BLAS:   /sw/pkgs/arc/stacks/gcc/13.2.0/R/4.4.3/lib64/R/lib/libRblas.so 
## LAPACK: /sw/pkgs/arc/stacks/gcc/13.2.0/R/4.4.3/lib64/R/lib/libRlapack.so;  LAPACK version 3.12.0
## 
## locale:
##  [1] LC_CTYPE=en_US.UTF-8       LC_NUMERIC=C              
##  [3] LC_TIME=en_US.UTF-8        LC_COLLATE=en_US.UTF-8    
##  [5] LC_MONETARY=en_US.UTF-8    LC_MESSAGES=en_US.UTF-8   
##  [7] LC_PAPER=en_US.UTF-8       LC_NAME=C                 
##  [9] LC_ADDRESS=C               LC_TELEPHONE=C            
## [11] LC_MEASUREMENT=en_US.UTF-8 LC_IDENTIFICATION=C       
## 
## time zone: America/Detroit
## tzcode source: system (glibc)
## 
## attached base packages:
## [1] stats     graphics  grDevices utils     datasets  methods   base     
## 
## other attached packages:
## [1] broom_1.0.12  ggplot2_3.5.1 tidyr_1.3.1   dplyr_1.2.0   readr_2.1.5  
## [6] knitr_1.48   
## 
## loaded via a namespace (and not attached):
##  [1] bit_4.0.5         gtable_0.3.6      jsonlite_1.8.8    highr_0.11       
##  [5] crayon_1.5.3      compiler_4.4.3    tidyselect_1.2.1  stringr_1.5.1    
##  [9] parallel_4.4.3    jquerylib_0.1.4   scales_1.3.0      yaml_2.3.9       
## [13] fastmap_1.2.0     R6_2.5.1          labeling_0.4.3    generics_0.1.3   
## [17] backports_1.5.0   tibble_3.2.1      munsell_0.5.1     bslib_0.7.0      
## [21] pillar_1.9.0      tzdb_0.4.0        rlang_1.1.7       utf8_1.2.4       
## [25] stringi_1.8.4     cachem_1.1.0      xfun_0.45         sass_0.4.9       
## [29] bit64_4.0.5       cli_3.6.3         withr_3.0.0       magrittr_2.0.3   
## [33] digest_0.6.36     grid_4.4.3        vroom_1.6.5       hms_1.1.3        
## [37] lifecycle_1.0.5   vctrs_0.7.1       evaluate_0.24.0   glue_1.8.0       
## [41] farver_2.1.2      fansi_1.0.6       colorspace_2.1-0  rmarkdown_2.27   
## [45] purrr_1.0.2       tools_4.4.3       pkgconfig_2.0.3   htmltools_0.5.8.1
```
