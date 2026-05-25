---
title: "Summary of Demographic Factors for Type 2 Diabetes Diagnosis"
author: "Dave Bridges"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
---

## Purpose

To define covariates for stress-obesity relationships, referring to associations with the outcome (diabetes risk).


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
  filter(Stress!="NA")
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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:46:14 2026. This dataset has 39518 values.

Performed univariate analyses on the categorical associations with diabetes incidence. Treated both age and BMI as both linear and categorical variables.

## By Race and Ethnicity


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Race.Ethnicity,Type2Diabetes) %>%
  count %>%
  pivot_wider(id_cols=Race.Ethnicity,
              names_from=Type2Diabetes,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> diabetes.race

diabetes.race %>%
  ggplot(aes(y=Prevalence,x=Race.Ethnicity)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/diabetes-type2-counts-race-ethnicity-1.png)<!-- -->

``` r
diabetes.race %>%
  knitr::kable(caption="Number of participants by diabetes diagnosis and race/ethnicity",
               digits =c(0,2,3,2,99))
```



Table: Number of participants by diabetes diagnosis and race/ethnicity

|Race.Ethnicity  |    No|  Yes| Prevalence|
|:---------------|-----:|----:|----------:|
|White           | 29802| 5360|       15.2|
|Asian           |   508|   68|       11.8|
|Black           |  1338|  396|       22.8|
|Hispanic/Latino |   657|  119|       15.3|
|Other           |  1080|  190|       15.0|


``` r
library(broom)
glm(Type2Diabetes~Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> race.glm

race.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of ethicity on diabetes incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of ethicity on diabetes incidence

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             34113|       NA|
|Race.Ethnicity |  4|       72|       39513|             34041| 7.14e-15|

``` r
race.glm %>% 
  tidy %>% 
  kable(caption="Binomial regression estimates of ethicity on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of ethicity on diabetes incidence

|term                          | estimate| std.error| statistic|  p.value|
|:-----------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                   |    -1.72|     0.015|   -115.63| 0.00e+00|
|Race.EthnicityAsian           |    -0.30|     0.130|     -2.27| 2.31e-02|
|Race.EthnicityBlack           |     0.50|     0.059|      8.43| 3.51e-17|
|Race.EthnicityHispanic/Latino |     0.01|     0.101|      0.07| 9.44e-01|
|Race.EthnicityOther           |    -0.02|     0.080|     -0.28| 7.83e-01|

## By Gender


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Gender,Type2Diabetes) %>%
  count %>%
  pivot_wider(id_cols=Gender,
              names_from=Type2Diabetes,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> 
  diabetes.gender

diabetes.gender %>%
  ggplot(aes(y=Prevalence,x=Gender)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/diabetes-type2-counts-gender-1.png)<!-- -->

``` r
diabetes.gender %>% 
  knitr::kable(caption="Number of participants by diabetes diagnosis and gender",
               digits =c(0,2,3,2,99))
```



Table: Number of participants by diabetes diagnosis and gender

|Gender |    No|  Yes| Prevalence|
|:------|-----:|----:|----------:|
|F      | 17973| 2777|       13.4|
|M      | 15412| 3356|       17.9|

## Interaction Between Gender and BMI

Modelling shows a significant interaction between BMI and gender with respect to diabetes risk


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Gender,Type2Diabetes,BMI_cat.Ob.NonOb) %>%
  count %>%
  pivot_wider(id_cols=c(Gender,BMI_cat.Ob.NonOb),
              names_from=Type2Diabetes,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> 
  diabetes.gender.bmi

glm(Type2Diabetes~Gender+BMI_cat.Ob.NonOb+BMI_cat.Ob.NonOb:Gender, 
    family="binomial",
    data=combined.data) -> gender.bmi.glm

kable(diabetes.gender.bmi, caption="Prevalence of diabetes by obesity and gender")
```



Table: Prevalence of diabetes by obesity and gender

|Gender |BMI_cat.Ob.NonOb |    No|  Yes| Prevalence|
|:------|:----------------|-----:|----:|----------:|
|F      |Non-Obese        | 10976|  823|       6.97|
|F      |Obese            |  6997| 1954|      21.83|
|M      |Non-Obese        |  9677| 1296|      11.81|
|M      |Obese            |  5735| 2060|      26.43|

``` r
gender.bmi.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of gender:BMI interaction on diabetes incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of gender:BMI interaction on diabetes incidence

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             34113|       NA|
|Gender                  |  1|      152|       39516|             33961| 6.51e-35|
|BMI_cat.Ob.NonOb        |  1|     1594|       39515|             32368| 0.00e+00|
|Gender:BMI_cat.Ob.NonOb |  1|       31|       39514|             32337| 2.52e-08|

``` r
gender.bmi.glm %>% 
  tidy %>% 
  kable(caption="Binomial regression estimates of gender:BMI on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of gender:BMI on diabetes incidence

|term                          | estimate| std.error| statistic|  p.value|
|:-----------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                   |    -2.59|     0.036|    -71.68| 0.00e+00|
|GenderM                       |     0.58|     0.047|     12.42| 2.04e-35|
|BMI_cat.Ob.NonObObese         |     1.31|     0.044|     29.69| 0.00e+00|
|GenderM:BMI_cat.Ob.NonObObese |    -0.33|     0.059|     -5.55| 2.81e-08|


``` r
diabetes.gender.bmi %>%
  ggplot(aes(y=Prevalence,x=Gender,fill=BMI_cat.Ob.NonOb)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/diabetes-type2-counts-gender-bmi-1.png)<!-- -->



``` r
library(broom)
glm(Type2Diabetes~Gender, 
    family="binomial",
    data=combined.data) -> gender.glm

gender.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of gender on diabetes incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of gender on diabetes incidence

|term   | df| deviance| df.residual| residual.deviance|  p.value|
|:------|--:|--------:|-----------:|-----------------:|--------:|
|NULL   | NA|       NA|       39517|             34113|       NA|
|Gender |  1|      152|       39516|             33961| 6.51e-35|

``` r
gender.glm %>% 
  tidy %>% 
  kable(caption="Binomial regression estimates of gender on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of gender on diabetes incidence

|term        | estimate| std.error| statistic| p.value|
|:-----------|--------:|---------:|---------:|-------:|
|(Intercept) |    -1.87|     0.020|     -91.6| 0.0e+00|
|GenderM     |     0.34|     0.028|      12.3| 9.5e-35|

## By Age


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(Age.group,Type2Diabetes) %>%
  count %>%
  pivot_wider(id_cols=Age.group,
              names_from=Type2Diabetes,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> diabetes.age


diabetes.age %>%
  ggplot(aes(y=Prevalence,x=Age.group)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/diabetes-type2-counts-age-1.png)<!-- -->

``` r
diabetes.age %>%
  knitr::kable(caption="Number of participants by diabetes diagnosis and age")
```



Table: Number of participants by diabetes diagnosis and age

|Age.group |   No|  Yes| Prevalence|
|:---------|----:|----:|----------:|
|[18,30)   | 4381|   94|       2.10|
|[30,40)   | 4398|  279|       5.96|
|[40,50)   | 5289|  736|      12.22|
|[50,60)   | 7313| 1458|      16.62|
|[60,70)   | 7268| 2042|      21.93|
|[70,80)   | 3709| 1243|      25.10|
|[80,90)   | 1027|  281|      21.48|


``` r
glm(Type2Diabetes~Age.group, 
    family="binomial",
    data=combined.data) -> age.glm

age.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of age group on diabetes incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of age group on diabetes incidence

|term      | df| deviance| df.residual| residual.deviance| p.value|
|:---------|--:|--------:|-----------:|-----------------:|-------:|
|NULL      | NA|       NA|       39517|             34113|      NA|
|Age.group |  6|     1986|       39511|             32127|       0|

``` r
age.glm %>% 
  tidy %>% 
  kable(caption="Binomial regression estimates of age group on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of age group on diabetes incidence

|term             | estimate| std.error| statistic|  p.value|
|:----------------|--------:|---------:|---------:|--------:|
|(Intercept)      |    -3.84|     0.104|    -36.86| 0.00e+00|
|Age.group[30,40) |     1.08|     0.121|      8.95| 3.62e-19|
|Age.group[40,50) |     1.87|     0.111|     16.78| 3.40e-63|
|Age.group[50,60) |     2.23|     0.108|     20.62| 1.86e-94|
|Age.group[60,70) |     2.57|     0.107|     23.99| 0.00e+00|
|Age.group[70,80) |     2.75|     0.109|     25.15| 0.00e+00|
|Age.group[80,90) |     2.55|     0.124|     20.52| 1.58e-93|

``` r
glm(Type2Diabetes~age, data=combined.data) %>% 
  tidy %>%
  kable(caption="Binomial regression estimates of age (continuous) on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of age (continuous) on diabetes incidence

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |    -0.08|     0.006|     -13.3| 2.41e-40|
|age         |     0.00|     0.000|      41.1| 0.00e+00|

## By Neighborhood Disadvantage


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(disadvantage13_17_qrtl,Type2Diabetes) %>%
  count %>%
  pivot_wider(id_cols=disadvantage13_17_qrtl,
              names_from=Type2Diabetes,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0")%>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> diabetes.disadvantage


diabetes.disadvantage %>%
  ggplot(aes(y=Prevalence,x=disadvantage13_17_qrtl)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/diabetes-type2-counts-disadvantage-1.png)<!-- -->

``` r
diabetes.disadvantage %>%
  knitr::kable(caption="Number of participants by diabetes neighborhood disadvantage")
```



Table: Number of participants by diabetes neighborhood disadvantage

| disadvantage13_17_qrtl|    No|  Yes| Prevalence|
|----------------------:|-----:|----:|----------:|
|                      1| 12124| 1818|       13.0|
|                      2|  8799| 1702|       16.2|
|                      3|  6256| 1340|       17.6|
|                      4|  3485|  833|       19.3|
|                     NA|  2721|  440|       13.9|


``` r
glm(Type2Diabetes~disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> disadvantage.glm

disadvantage.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of neighborhood disadvantage group on diabetes incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of neighborhood disadvantage group on diabetes incidence

|term                   | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                   | NA|       NA|       36356|             31555|       NA|
|disadvantage13_17_qrtl |  1|      132|       36355|             31423| 1.21e-30|

``` r
disadvantage.glm %>% 
  tidy %>% 
  kable(caption="Binomial regression estimates of neighborhood disadvantage group on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of neighborhood disadvantage group on diabetes incidence

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -2.02|     0.033|     -60.9| 0.00e+00|
|disadvantage13_17_qrtl |     0.16|     0.014|      11.6| 5.45e-31|

## By Body Mass Index


``` r
combined.data %>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  group_by(BMI_cat,Type2Diabetes) %>%
  count %>%
  pivot_wider(id_cols=BMI_cat,
              names_from=Type2Diabetes,
              values_from = n,
              names_prefix='Diabetes') %>%
  rename("Yes"="Diabetes1",
         "No"="Diabetes0") %>%
  mutate(Prevalence=Yes/(Yes+No)*100) -> diabetes.bmi

diabetes.bmi %>%
  ggplot(aes(y=Prevalence,x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))  
```

![](figures/diabetes-type2-counts-bmi-1.png)<!-- -->

``` r
diabetes.bmi %>%
  knitr::kable(caption="Number of participants by diabetes diagnosis and BMI category")
```



Table: Number of participants by diabetes diagnosis and BMI category

|BMI_cat         |    No|  Yes| Prevalence|
|:---------------|-----:|----:|----------:|
|Underweight     |   377|    9|       2.33|
|Normal          |  9052|  617|       6.38|
|Overweight      | 11224| 1493|      11.74|
|Class I Obese   |  7086| 1720|      19.53|
|Class II Obese  |  3307| 1197|      26.58|
|Class III Obese |  2339| 1097|      31.93|


``` r
glm(Type2Diabetes~BMI_cat, 
    family="binomial",
    data=combined.data) -> bmi.glm

bmi.glm %>% 
  anova(test="Chisq") %>% 
  tidy %>% 
  kable(caption="Binomial regression of BMI group on diabetes incidence",
        digits =c(0,0,0,0,0,99))
```



Table: Binomial regression of BMI group on diabetes incidence

|term    | df| deviance| df.residual| residual.deviance| p.value|
|:-------|--:|--------:|-----------:|-----------------:|-------:|
|NULL    | NA|       NA|       39517|             34113|      NA|
|BMI_cat |  5|     2021|       39512|             32092|       0|

``` r
bmi.glm %>% 
  tidy %>% 
  kable(caption="Binomial regression estimates of BMI group on diabetes incidence", 
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of BMI group on diabetes incidence

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -3.74|     0.337|    -11.07| 1.68e-28|
|BMI_catNormal          |     1.05|     0.340|      3.09| 2.02e-03|
|BMI_catOverweight      |     1.72|     0.338|      5.08| 3.85e-07|
|BMI_catClass I Obese   |     2.32|     0.338|      6.85| 7.16e-12|
|BMI_catClass II Obese  |     2.72|     0.339|      8.02| 1.05e-15|
|BMI_catClass III Obese |     2.98|     0.339|      8.78| 1.67e-18|

``` r
glm(Type2Diabetes~BMI, data=combined.data) %>% 
  tidy %>%
  kable(caption="Binomial regression estimates of BMI on diabetes incidence",
        digits =c(0,2,3,2,99))
```



Table: Binomial regression estimates of BMI on diabetes incidence

|term        | estimate| std.error| statistic| p.value|
|:-----------|--------:|---------:|---------:|-------:|
|(Intercept) |    -0.19|     0.008|     -24.6|       0|
|BMI         |     0.01|     0.000|      46.4|       0|

# Summary Table


``` r
rbind(diabetes.race %>% rename("Group"="Race.Ethnicity"),
      diabetes.gender %>% rename("Group"="Gender"),
      diabetes.bmi %>% rename("Group"="BMI_cat"),
      diabetes.disadvantage %>% rename("Group"="disadvantage13_17_qrtl") %>%
        mutate(Group=as.factor(Group)),
      diabetes.age %>% rename("Group"="Age.group")) %>%
  mutate(Total=No+Yes) %>%
  select(Group,Total,No,Yes,Prevalence)-> summary.table

kable(summary.table, caption="Summary of demographic variables by diabetes incidence")
```



Table: Summary of demographic variables by diabetes incidence

|Group           | Total|    No|  Yes| Prevalence|
|:---------------|-----:|-----:|----:|----------:|
|White           | 35162| 29802| 5360|      15.24|
|Asian           |   576|   508|   68|      11.81|
|Black           |  1734|  1338|  396|      22.84|
|Hispanic/Latino |   776|   657|  119|      15.34|
|Other           |  1270|  1080|  190|      14.96|
|F               | 20750| 17973| 2777|      13.38|
|M               | 18768| 15412| 3356|      17.88|
|Underweight     |   386|   377|    9|       2.33|
|Normal          |  9669|  9052|  617|       6.38|
|Overweight      | 12717| 11224| 1493|      11.74|
|Class I Obese   |  8806|  7086| 1720|      19.53|
|Class II Obese  |  4504|  3307| 1197|      26.58|
|Class III Obese |  3436|  2339| 1097|      31.93|
|1               | 13942| 12124| 1818|      13.04|
|2               | 10501|  8799| 1702|      16.21|
|3               |  7596|  6256| 1340|      17.64|
|4               |  4318|  3485|  833|      19.29|
|NA              |  3161|  2721|  440|      13.92|
|[18,30)         |  4475|  4381|   94|       2.10|
|[30,40)         |  4677|  4398|  279|       5.96|
|[40,50)         |  6025|  5289|  736|      12.22|
|[50,60)         |  8771|  7313| 1458|      16.62|
|[60,70)         |  9310|  7268| 2042|      21.93|
|[70,80)         |  4952|  3709| 1243|      25.10|
|[80,90)         |  1308|  1027|  281|      21.48|

``` r
write_csv(summary.table, "Type 2 Diabetes Demographics Table.csv")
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
