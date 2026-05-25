---
title: "Association of and Stress with Type 2 Diabetes"
author: "Dave Bridges"
date: "July 29, 2025"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
---

## Purpose

To test the effect modification of stress on diabetes risk, including multivariable analyses.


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
library(broom)

input.file <- 'data-combined.csv'
combined.data <- read_csv(input.file)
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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:46:20 2026. This dataset has 39518 values.


``` r
library(forcats)
combined.data <- 
  combined.data %>%
  mutate(BMI_cat= factor(BMI_cat, 
                         levels=c("Underweight",
                                  "Normal",
                                  "Overweight",
                                  'Class I Obese',
                                  'Class II Obese',
                                  'Class III Obese'))) %>%
  mutate(BMI_cat.obese= factor(BMI_cat.obese, 
                               levels=c("Underweight",
                                        "Normal",
                                        "Overweight",
                                        'Obese'))) %>%
  mutate(BMI_cat.Ob.NonOb= factor(BMI_cat.Ob.NonOb, 
                                  levels=c("Non-Obese",
                                           'Obese'))) %>%
  mutate(Stress=relevel(as.factor(High.Stress),ref="Low")) %>% #set low as reference value
    mutate(Race.Ethnicity=relevel(as.factor(Race.Ethnicity),ref="White")) %>% #set white as reference value
  mutate(Stress.quartile=fct_recode(as.factor(Stress.quartile),
                                    "Q1"="(-0.016,4]",
                                    "Q2"="(4,8]",
                                    "Q3"="(8,12]",
                                    "Q4"="(12,16]")) %>%
    mutate(Stress.quartile= factor(Stress.quartile, 
                                  levels=c("Q1","Q2","Q3","Q4"))) 
```

# Effects of Stress on Diabetes Risk

Started with a crude model of:

$$\log \left( \frac{P(\text{Diabetes} = 1 \mid \text{Stress})}{1 - P(\text{Diabetes} = 1 \mid \text{Stress})} \right)
= \beta_0 + \beta_1 \times \text{Stress}$$


``` r
with(combined.data, table(Type2Diabetes,Stress)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.stress.counts

library(ggplot2)

ggplot(diabetes.stress.counts,
       aes(y=Percent,
           fill=Stress,
           x=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-univariable-1.png)<!-- -->

``` r
kable(diabetes.stress.counts, caption="Diabetes rates by stress category")
```



Table: Diabetes rates by stress category

|Stress | NonDiabetes| Diabetes| Total| Percent|
|:------|-----------:|--------:|-----:|-------:|
|Low    |       19580|     3229| 22809|    14.2|
|High   |       13805|     2904| 16709|    17.4|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data) -> stress.glm1

library(broom)
stress.glm1 %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress on diabetes (exponentiated estimates)

|term        | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:-----------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept) |     0.16|     0.019|    -94.89| 0.00e+00|    0.159|     0.171|
|StressHigh  |     1.28|     0.028|      8.73| 2.58e-18|    1.208|     1.347|

## Adding in Obesity as a Covariate

Next added in obesity (obese vs non-obese) as a covariate


``` r
with(combined.data, table(Type2Diabetes,Stress,BMI_cat.Ob.NonOb)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.stress.obesity.counts

ggplot(diabetes.stress.obesity.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Stress",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-obesity-1.png)<!-- -->

``` r
kable(diabetes.stress.obesity.counts, caption="Diabetes rates by stress and obesity")
```



Table: Diabetes rates by stress and obesity

|Stress |BMI_cat.Ob.NonOb | NonDiabetes| Diabetes| Total| Percent|
|:------|:----------------|-----------:|--------:|-----:|-------:|
|Low    |Non-Obese        |       12329|     1197| 13526|    8.85|
|High   |Non-Obese        |        8324|      922|  9246|    9.97|
|Low    |Obese            |        7251|     2032|  9283|   21.89|
|High   |Obese            |        5481|     1982|  7463|   26.56|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress+BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> stress.glm2

library(broom)
stress.glm2 %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress and obesity on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress and obesity on diabetes (exponentiated estimates)

|term                  | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:---------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)           |     0.09|     0.026|    -90.52| 0.00e+00|    0.089|     0.099|
|StressHigh            |     1.23|     0.028|      7.29| 3.01e-13|    1.164|     1.301|
|BMI_cat.Ob.NonObObese |     3.05|     0.029|     38.28| 0.00e+00|    2.883|     3.232|

## Adding in Gender as a Covariate


``` r
with(combined.data, table(Type2Diabetes,Stress,BMI_cat.Ob.NonOb,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.stress.obesity.gender.counts

ggplot(diabetes.stress.obesity.gender.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  facet_grid(.~Gender) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Gender",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-obesity-gender-1.png)<!-- -->

``` r
kable(diabetes.stress.obesity.counts, caption="Diabetes rates by stress, obesity and gender")
```



Table: Diabetes rates by stress, obesity and gender

|Stress |BMI_cat.Ob.NonOb | NonDiabetes| Diabetes| Total| Percent|
|:------|:----------------|-----------:|--------:|-----:|-------:|
|Low    |Non-Obese        |       12329|     1197| 13526|    8.85|
|High   |Non-Obese        |        8324|      922|  9246|    9.97|
|Low    |Obese            |        7251|     2032|  9283|   21.89|
|High   |Obese            |        5481|     1982|  7463|   26.56|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress+BMI_cat.Ob.NonOb+Gender, 
    family="binomial",
    data=combined.data) -> stress.glm3

stress.glm3 %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, and gender on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, and gender on diabetes (exponentiated estimates)

|term                  | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:---------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)           |     0.08|     0.031|    -82.94| 0.00e+00|    0.072|     0.081|
|StressHigh            |     1.26|     0.029|      7.99| 1.37e-15|    1.188|     1.329|
|BMI_cat.Ob.NonObObese |     3.09|     0.029|     38.55| 0.00e+00|    2.916|     3.270|
|GenderM               |     1.48|     0.029|     13.60| 4.22e-42|    1.395|     1.560|

## Adding in Age as a Covariate


``` r
with(combined.data, table(Type2Diabetes,Stress,BMI_cat.Ob.NonOb,Gender,Age.group)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.stress.obesity.age.counts

ggplot(diabetes.stress.obesity.age.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  facet_grid(.~Age.group) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Age",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-obesity-age-1.png)<!-- -->

``` r
kable(diabetes.stress.obesity.counts, caption="Diabetes rates by stress, obesity and gender")
```



Table: Diabetes rates by stress, obesity and gender

|Stress |BMI_cat.Ob.NonOb | NonDiabetes| Diabetes| Total| Percent|
|:------|:----------------|-----------:|--------:|-----:|-------:|
|Low    |Non-Obese        |       12329|     1197| 13526|    8.85|
|High   |Non-Obese        |        8324|      922|  9246|    9.97|
|Low    |Obese            |        7251|     2032|  9283|   21.89|
|High   |Obese            |        5481|     1982|  7463|   26.56|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress+BMI_cat.Ob.NonOb+Gender+Age.group, 
    family="binomial",
    data=combined.data) -> stress.glm4

stress.glm4 %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, gender, and age on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, gender, and age on diabetes (exponentiated estimates)

|term                  | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:---------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)           |     0.01|     0.108|    -41.91| 0.00e+00|    0.009|     0.013|
|StressHigh            |     1.36|     0.029|     10.57| 4.22e-26|    1.288|     1.445|
|BMI_cat.Ob.NonObObese |     3.06|     0.030|     37.02| 0.00e+00|    2.882|     3.244|
|GenderM               |     1.27|     0.030|      8.02| 1.05e-15|    1.196|     1.342|
|Age.group[30,40)      |     2.46|     0.122|      7.39| 1.49e-13|    1.946|     3.140|
|Age.group[40,50)      |     5.11|     0.112|     14.54| 7.25e-48|    4.122|     6.402|
|Age.group[50,60)      |     7.58|     0.109|     18.62| 2.14e-77|    6.163|     9.445|
|Age.group[60,70)      |    10.94|     0.108|     22.17| 0.00e+00|    8.908|    13.606|
|Age.group[70,80)      |    14.04|     0.110|     23.99| 0.00e+00|   11.381|    17.534|
|Age.group[80,90)      |    13.58|     0.126|     20.76| 9.80e-96|   10.658|    17.452|

## Adding in Race/Ethnicity as a Covariate


``` r
with(combined.data, table(Type2Diabetes,Stress,BMI_cat.Ob.NonOb,Race.Ethnicity)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.stress.obesity.race.counts

ggplot(diabetes.stress.obesity.race.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  facet_grid(.~Race.Ethnicity) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Age",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-obesity-race-1.png)<!-- -->

``` r
kable(diabetes.stress.obesity.counts, caption="Diabetes rates by stress, obesity and gender")
```



Table: Diabetes rates by stress, obesity and gender

|Stress |BMI_cat.Ob.NonOb | NonDiabetes| Diabetes| Total| Percent|
|:------|:----------------|-----------:|--------:|-----:|-------:|
|Low    |Non-Obese        |       12329|     1197| 13526|    8.85|
|High   |Non-Obese        |        8324|      922|  9246|    9.97|
|Low    |Obese            |        7251|     2032|  9283|   21.89|
|High   |Obese            |        5481|     1982|  7463|   26.56|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress+BMI_cat.Ob.NonOb+Gender+Age.group+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> stress.glm5

stress.glm5 %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, gender, age, and race/ethnicity on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, gender, age, and race/ethnicity on diabetes (exponentiated estimates)

|term                          | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:-----------------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)                   |     0.01|     0.109|    -42.50| 0.00e+00|    0.008|     0.012|
|StressHigh                    |     1.36|     0.029|     10.39| 2.69e-25|    1.282|     1.439|
|BMI_cat.Ob.NonObObese         |     3.05|     0.030|     36.77| 0.00e+00|    2.877|     3.240|
|GenderM                       |     1.28|     0.030|      8.29| 1.14e-16|    1.206|     1.354|
|Age.group[30,40)              |     2.48|     0.122|      7.45| 9.24e-14|    1.963|     3.170|
|Age.group[40,50)              |     5.19|     0.112|     14.65| 1.43e-48|    4.183|     6.503|
|Age.group[50,60)              |     7.94|     0.109|     18.99| 2.09e-80|    6.447|     9.893|
|Age.group[60,70)              |    11.65|     0.108|     22.67| 0.00e+00|    9.480|    14.504|
|Age.group[70,80)              |    15.11|     0.111|     24.55| 0.00e+00|   12.235|    18.886|
|Age.group[80,90)              |    14.70|     0.126|     21.31| 0.00e+00|   11.527|    18.911|
|Race.EthnicityAsian           |     1.85|     0.138|      4.45| 8.64e-06|    1.399|     2.405|
|Race.EthnicityBlack           |     1.96|     0.064|     10.56| 4.53e-26|    1.725|     2.213|
|Race.EthnicityHispanic/Latino |     1.46|     0.108|      3.51| 4.53e-04|    1.176|     1.794|
|Race.EthnicityOther           |     1.05|     0.084|      0.63| 5.31e-01|    0.892|     1.241|

## Adding in Neighborhood SES as a Covariate

Used `disadvantage13_17_qrtl` as the variable


``` r
with(combined.data, table(Type2Diabetes,Stress,BMI_cat.Ob.NonOb,disadvantage13_17_qrtl)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.stress.obesity.ses.counts

ggplot(diabetes.stress.obesity.ses.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  facet_grid(.~disadvantage13_17_qrtl) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Age",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-obesity-ses-1.png)<!-- -->

``` r
kable(diabetes.stress.obesity.counts, caption="Diabetes rates by stress, obesity and gender")
```



Table: Diabetes rates by stress, obesity and gender

|Stress |BMI_cat.Ob.NonOb | NonDiabetes| Diabetes| Total| Percent|
|:------|:----------------|-----------:|--------:|-----:|-------:|
|Low    |Non-Obese        |       12329|     1197| 13526|    8.85|
|High   |Non-Obese        |        8324|      922|  9246|    9.97|
|Low    |Obese            |        7251|     2032|  9283|   21.89|
|High   |Obese            |        5481|     1982|  7463|   26.56|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress+BMI_cat.Ob.NonOb+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> stress.glm6

stress.glm6 %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, gender, age, and neighborhood SES on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, gender, age, and neighborhood SES on diabetes (exponentiated estimates)

|term                   | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:----------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)            |     0.01|     0.118|    -41.69| 0.00e+00|    0.006|     0.009|
|StressHigh             |     1.33|     0.031|      9.33| 1.04e-20|    1.254|     1.414|
|BMI_cat.Ob.NonObObese  |     2.99|     0.032|     34.81| 0.00e+00|    2.816|     3.186|
|GenderM                |     1.28|     0.031|      8.09| 5.73e-16|    1.208|     1.362|
|Age.group[30,40)       |     2.45|     0.127|      7.03| 2.09e-12|    1.915|     3.158|
|Age.group[40,50)       |     5.19|     0.117|     14.04| 8.95e-45|    4.149|     6.575|
|Age.group[50,60)       |     7.97|     0.114|     18.24| 2.69e-74|    6.419|    10.035|
|Age.group[60,70)       |    11.39|     0.113|     21.52| 0.00e+00|    9.184|    14.313|
|Age.group[70,80)       |    14.71|     0.115|     23.28| 0.00e+00|   11.802|    18.568|
|Age.group[80,90)       |    14.74|     0.131|     20.48| 3.10e-93|   11.443|    19.161|
|disadvantage13_17_qrtl |     1.21|     0.015|     12.79| 1.77e-37|    1.173|     1.243|

# Combined Summary of Multivariable Models


``` r
combined.model.data <-
  bind_rows(tidy(stress.glm1, exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
              mutate(Model="Unadjusted"),
            tidy(stress.glm2,exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
              mutate(Model="+ Obesity"),
            tidy(stress.glm3,exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
              mutate(Model="+ Gender"),
            tidy(stress.glm4,exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
              mutate(Model="+ Age"),
            tidy(stress.glm5,exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
              mutate(Model="+ Race/Ethnicity"),
            tidy(stress.glm6,exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
              mutate(Model="+ Neighborhood SES")) %>%
  filter(term=="StressHigh") %>%
  mutate(`OR [95% CI]` = paste(round(estimate,3),
                          " [",
                          round(conf.low,3),
                          "-",
                          round(conf.high,3),
                          "]",
                          sep="")) %>%
  select(Model,`OR [95% CI]`,p.value)

kable(combined.model.data,
      caption="Summary of multivariable models",
      digits =c(0,0,99))
```



Table: Summary of multivariable models

|Model              |OR [95% CI]         |  p.value|
|:------------------|:-------------------|--------:|
|Unadjusted         |1.276 [1.208-1.347] | 2.58e-18|
|+ Obesity          |1.231 [1.164-1.301] | 3.01e-13|
|+ Gender           |1.257 [1.188-1.329] | 1.37e-15|
|+ Age              |1.364 [1.288-1.445] | 4.22e-26|
|+ Race/Ethnicity   |1.358 [1.282-1.439] | 2.69e-25|
|+ Neighborhood SES |1.332 [1.254-1.414] | 1.04e-20|

``` r
write_csv(combined.model.data, 
          "Multivariable Analysis of Stress-Diabetes Associations.csv")
```

# Effect Modification by Obesity

Used the fully adjusted models to evaluate effect modification by obesity status


``` r
with(combined.data, table(Type2Diabetes,Stress,BMI_cat.Ob.NonOb)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) %>%
  mutate(Odds = Percent/100 / (1 - Percent/100))-> diabetes.stress.obesity.counts

# Reshape to wide format for easier OR calculation
diabetes.stress.obesity.counts.wide <- diabetes.stress.obesity.counts %>%
  select(Stress, BMI_cat.Ob.NonOb, Odds) %>%
  tidyr::pivot_wider(names_from = Stress, values_from = Odds)

# Compute odds ratios for stress within each obesity group
odds.ratios <- diabetes.stress.obesity.counts.wide %>%
  mutate(OR = High / Low) %>%
  mutate(Interaction_OR = if_else(BMI_cat.Ob.NonOb == "Obese", 
                                  OR / OR[BMI_cat.Ob.NonOb == "Non-Obese"], 
                                  NA_real_))

kable(odds.ratios, caption="Crude odds and odds ratios")
```



Table: Crude odds and odds ratios

|BMI_cat.Ob.NonOb |   Low|  High|   OR| Interaction_OR|
|:----------------|-----:|-----:|----:|--------------:|
|Non-Obese        | 0.097| 0.111| 1.14|             NA|
|Obese            | 0.280| 0.362| 1.29|           1.13|

``` r
ggplot(diabetes.stress.obesity.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Age",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position.inside = c(0.1,0.85))
```

![](figures/stress-diabetes-obesity-effect-modification-1.png)<!-- -->

``` r
kable(diabetes.stress.obesity.counts, caption="Diabetes rates by stress, obesity and gender")
```



Table: Diabetes rates by stress, obesity and gender

|Stress |BMI_cat.Ob.NonOb | NonDiabetes| Diabetes| Total| Percent|  Odds|
|:------|:----------------|-----------:|--------:|-----:|-------:|-----:|
|Low    |Non-Obese        |       12329|     1197| 13526|    8.85| 0.097|
|High   |Non-Obese        |        8324|      922|  9246|    9.97| 0.111|
|Low    |Obese            |        7251|     2032|  9283|   21.89| 0.280|
|High   |Obese            |        5481|     1982|  7463|   26.56| 0.362|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~Stress+BMI_cat.Ob.NonOb+Gender+Age.group+disadvantage13_17_qrtl+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> stress.em

stress.em %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, gender, age, and neighborhood SES with effect modification by obesity status on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, gender, age, and neighborhood SES with effect modification by obesity status on diabetes (exponentiated estimates)

|term                             | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:--------------------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)                      |     0.01|     0.119|    -41.01| 0.00e+00|    0.006|     0.009|
|StressHigh                       |     1.22|     0.049|      4.12| 3.78e-05|    1.112|     1.347|
|BMI_cat.Ob.NonObObese            |     2.81|     0.042|     24.54| 0.00e+00|    2.591|     3.057|
|GenderM                          |     1.28|     0.031|      8.12| 4.74e-16|    1.209|     1.363|
|Age.group[30,40)                 |     2.44|     0.127|      7.01| 2.39e-12|    1.911|     3.151|
|Age.group[40,50)                 |     5.18|     0.117|     14.02| 1.19e-44|    4.140|     6.562|
|Age.group[50,60)                 |     7.97|     0.114|     18.23| 2.73e-74|    6.420|    10.037|
|Age.group[60,70)                 |    11.39|     0.113|     21.52| 0.00e+00|    9.183|    14.312|
|Age.group[70,80)                 |    14.70|     0.115|     23.28| 0.00e+00|   11.797|    18.561|
|Age.group[80,90)                 |    14.75|     0.131|     20.49| 2.68e-93|   11.454|    19.180|
|disadvantage13_17_qrtl           |     1.21|     0.015|     12.80| 1.61e-37|    1.173|     1.243|
|StressHigh:BMI_cat.Ob.NonObObese |     1.15|     0.063|      2.21| 2.73e-02|    1.016|     1.298|

## Stratified Fully Adjusted Models in Support of Effect Modification


``` r
glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese")) -> stress.em.non.obese

stress.em.non.obese %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Participants with a BMI <30  Logistic regression of stress, gender, age, and neighborhood SES with effect modification by obesity status on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Participants with a BMI <30  Logistic regression of stress, gender, age, and neighborhood SES with effect modification by obesity status on diabetes (exponentiated estimates)

|term                   | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:----------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)            |     0.01|     0.179|    -28.81| 0.00e+00|    0.004|     0.008|
|StressHigh             |     1.25|     0.050|      4.50| 6.90e-06|    1.134|     1.377|
|GenderM                |     1.56|     0.050|      8.94| 4.05e-19|    1.418|     1.725|
|Age.group[30,40)       |     2.47|     0.204|      4.43| 9.57e-06|    1.667|     3.725|
|Age.group[40,50)       |     4.69|     0.186|      8.32| 8.61e-17|    3.297|     6.842|
|Age.group[50,60)       |     8.49|     0.174|     12.29| 1.02e-34|    6.121|    12.130|
|Age.group[60,70)       |    13.63|     0.171|     15.27| 1.26e-52|    9.896|    19.393|
|Age.group[70,80)       |    18.03|     0.173|     16.68| 1.78e-62|   13.022|    25.742|
|Age.group[80,90)       |    17.32|     0.188|     15.20| 3.76e-52|   12.127|    25.358|
|disadvantage13_17_qrtl |     1.21|     0.024|      8.16| 3.28e-16|    1.158|     1.271|

``` r
glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese")) -> stress.em.obese

stress.em.obese %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Participants with obesity.  Logistic regression of stress, gender, age, and neighborhood SES with effect modification by obesity status on diabetes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Participants with obesity.  Logistic regression of stress, gender, age, and neighborhood SES with effect modification by obesity status on diabetes (exponentiated estimates)

|term                   | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:----------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)            |     0.03|     0.156|    -23.50| 0.00e+00|    0.019|     0.034|
|StressHigh             |     1.38|     0.039|      8.25| 1.57e-16|    1.279|     1.491|
|GenderM                |     1.14|     0.039|      3.25| 1.14e-03|    1.052|     1.227|
|Age.group[30,40)       |     2.32|     0.166|      5.08| 3.72e-07|    1.692|     3.244|
|Age.group[40,50)       |     5.11|     0.154|     10.57| 4.07e-26|    3.817|     7.000|
|Age.group[50,60)       |     7.48|     0.151|     13.29| 2.58e-40|    5.621|    10.190|
|Age.group[60,70)       |     9.97|     0.151|     15.23| 2.25e-52|    7.496|    13.565|
|Age.group[70,80)       |    12.35|     0.155|     16.19| 5.59e-59|    9.207|    16.941|
|Age.group[80,90)       |    12.39|     0.192|     13.11| 3.01e-39|    8.549|    18.172|
|disadvantage13_17_qrtl |     1.20|     0.019|      9.50| 2.10e-21|    1.152|     1.241|
# Summary Table of Interaction Estimates


``` r
interaction.summary.table <-
  diabetes.stress.obesity.counts %>%
  mutate(`Cases/Total`=paste0(Diabetes,"/",Total)) %>%
  select(BMI_cat.Ob.NonOb,Stress,`Cases/Total`) %>%
  pivot_wider(names_from=Stress, values_from=`Cases/Total`) %>%
  rename(BMI = BMI_cat.Ob.NonOb,
         `Lower Stress`=Low,
         `Higher Stress`=High) %>%
  mutate(`OR [95% CI]`=c(
    stress.em.non.obese %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate),
    stress.em.obese %>% tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
      select(estimate, conf.low, conf.high) %>%
      mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate)))

kable(interaction.summary.table, caption="Summary Table for Interaction Effects")
```



Table: Summary Table for Interaction Effects

|BMI       |Lower Stress |Higher Stress |OR [95% CI]      |
|:---------|:------------|:-------------|:----------------|
|Non-Obese |1197/13526   |922/9246      |1.25 [1.13-1.38] |
|Obese     |2032/9283    |1982/7463     |1.38 [1.28-1.49] |

``` r
write_csv(interaction.summary.table,"Obesity-Stress Interaction Table.csv")
```

# Interaction Effects Across Obesity Categories

Repeated this analysis across all BMI categories


``` r
glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat=="Underweight")) -> stress.em.1

glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat=="Normal")) -> stress.em.2

glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat=="Overweight")) -> stress.em.3

glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat=="Class I Obese")) -> stress.em.4

glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat=="Class II Obese")) -> stress.em.5

glm(Type2Diabetes~Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat=="Class III Obese")) -> stress.em.6

diabetes.stress.obesity.class.counts <-
  with(combined.data, table(Type2Diabetes,Stress,BMI_cat)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) %>%
  mutate(Odds = Percent/100 / (1 - Percent/100))

interaction.summary.table.class <-
  diabetes.stress.obesity.class.counts %>%
  mutate(`Cases/Total`=paste0(Diabetes,"/",Total)) %>%
  select(BMI_cat,`Cases/Total`,Stress) %>%
  pivot_wider(names_from=Stress, values_from=`Cases/Total`) %>%
  rename(BMI = BMI_cat,
         `Lower Stress`=Low,
         `Higher Stress`=High) %>%
  mutate(`OR [95% CI]`=c(
    stress.em.1 %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate),
    stress.em.2 %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate),
    stress.em.3 %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate),
    stress.em.4 %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate),
    stress.em.5 %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate),
    stress.em.6 %>% 
           tidy(exponentiate = T, conf.int = T, conf.level=0.95) %>% filter(term=="StressHigh") %>%
           select(estimate, conf.low, conf.high) %>%
           mutate(Estimate = paste0(round(estimate,2), " [", round(conf.low,2),"-",round(conf.high,2),"]")) %>%
      pull(Estimate)))

kable(interaction.summary.table.class, caption="Summary Table for Interaction Effects")
```



Table: Summary Table for Interaction Effects

|BMI             |Lower Stress |Higher Stress |OR [95% CI]       |
|:---------------|:------------|:-------------|:-----------------|
|Underweight     |3/177        |6/209         |3.32 [0.71-23.87] |
|Normal          |336/5737     |281/3932      |1.32 [1.1-1.57]   |
|Overweight      |858/7612     |635/5105      |1.23 [1.09-1.38]  |
|Class I Obese   |905/5056     |815/3750      |1.38 [1.23-1.55]  |
|Class II Obese  |606/2472     |591/2032      |1.38 [1.19-1.59]  |
|Class III Obese |521/1755     |576/1681      |1.34 [1.15-1.56]  |

``` r
write_csv(interaction.summary.table.class, "Obesity-Stress Interaction Table by Class.csv")

glm(Type2Diabetes~Stress+BMI_cat+Gender+Age.group+disadvantage13_17_qrtl+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> stress.em.class

stress.em.class %>% anova %>% tidy %>% kable(caption="Omnibus ANOVA for all six obesity classes")
```



Table: Omnibus ANOVA for all six obesity classes

|term                   | df| deviance| df.residual| residual.deviance| p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                   | NA|       NA|       36356|             31555|      NA|
|Stress                 |  1|    76.31|       36355|             31479|    0.00|
|BMI_cat                |  5|  1825.96|       36350|             29653|    0.00|
|Gender                 |  1|   189.68|       36349|             29463|    0.00|
|Age.group              |  6|  1719.03|       36343|             27744|    0.00|
|disadvantage13_17_qrtl |  1|   135.12|       36342|             27609|    0.00|
|Stress:BMI_cat         |  5|     3.86|       36337|             27605|    0.57|

``` r
stress.em.class %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, gender, age, and neighborhood SES with effect modification by obesity status on diabetes.  This analysis uses all six obesity classes (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, gender, age, and neighborhood SES with effect modification by obesity status on diabetes.  This analysis uses all six obesity classes (exponentiated estimates)

|term                              | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:---------------------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)                       |     0.00|     0.722|     -9.35| 8.73e-21|    0.000|     0.004|
|StressHigh                        |     2.62|     0.827|      1.16| 2.45e-01|    0.587|    18.132|
|BMI_catNormal                     |     4.75|     0.715|      2.18| 2.93e-02|    1.496|    28.920|
|BMI_catOverweight                 |     7.65|     0.714|      2.85| 4.37e-03|    2.418|    46.482|
|BMI_catClass I Obese              |    13.42|     0.714|      3.64| 2.76e-04|    4.240|    81.530|
|BMI_catClass II Obese             |    21.00|     0.715|      4.26| 2.04e-05|    6.624|   127.730|
|BMI_catClass III Obese            |    33.69|     0.715|      4.92| 8.71e-07|   10.610|   204.995|
|GenderM                           |     1.34|     0.031|      9.23| 2.75e-20|    1.257|     1.422|
|Age.group[30,40)                  |     2.30|     0.128|      6.50| 7.91e-11|    1.797|     2.970|
|Age.group[40,50)                  |     4.91|     0.118|     13.50| 1.66e-41|    3.920|     6.227|
|Age.group[50,60)                  |     7.77|     0.114|     17.91| 9.97e-72|    6.244|     9.785|
|Age.group[60,70)                  |    11.35|     0.114|     21.37| 0.00e+00|    9.142|    14.284|
|Age.group[70,80)                  |    15.08|     0.116|     23.35| 0.00e+00|   12.079|    19.059|
|Age.group[80,90)                  |    15.70|     0.132|     20.85| 1.45e-96|   12.168|    20.430|
|disadvantage13_17_qrtl            |     1.19|     0.015|     11.68| 1.63e-31|    1.156|     1.225|
|StressHigh:BMI_catNormal          |     0.50|     0.831|     -0.83| 4.05e-01|    0.072|     2.254|
|StressHigh:BMI_catOverweight      |     0.47|     0.829|     -0.92| 3.57e-01|    0.067|     2.087|
|StressHigh:BMI_catClass I Obese   |     0.52|     0.829|     -0.78| 4.33e-01|    0.075|     2.337|
|StressHigh:BMI_catClass II Obese  |     0.54|     0.830|     -0.75| 4.56e-01|    0.077|     2.418|
|StressHigh:BMI_catClass III Obese |     0.52|     0.830|     -0.78| 4.36e-01|    0.075|     2.351|

## Nonlinear BMI-Diabetes Relationship

Rather than categories i used a nonlinear spline relationship using actual BMI.  We modeled the association between body mass index (BMI) and diabetes risk using natural cubic splines to flexibly capture potential nonlinear relationships. Specifically, BMI was included as a natural cubic spline with 3 degrees of freedom `(ns(BMI, df = 3))`. Natural cubic splines allow the relationship between BMI and the log-odds of diabetes to vary smoothly across the range of BMI values without imposing a strict linear form, while constraining the function to be linear beyond the boundary knots to ensure stable estimates at extreme BMI values.


``` r
library(splines)
glm(Type2Diabetes~ns(BMI,df=3)*Stress+Gender+Age.group+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> stress.em.nl

stress.em.nl %>% anova %>% tidy %>% kable(caption="Omnibus ANOVA for all a nonlinear obesity relationship")
```



Table: Omnibus ANOVA for all a nonlinear obesity relationship

|term                   | df| deviance| df.residual| residual.deviance| p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                   | NA|       NA|       36356|             31555|      NA|
|ns(BMI, df = 3)        |  3|  1941.75|       36353|             29614|    0.00|
|Stress                 |  1|    46.13|       36352|             29567|    0.00|
|Gender                 |  1|   194.74|       36351|             29373|    0.00|
|Age.group              |  6|  1743.45|       36345|             27629|    0.00|
|disadvantage13_17_qrtl |  1|   127.67|       36344|             27502|    0.00|
|ns(BMI, df = 3):Stress |  3|     2.26|       36341|             27499|    0.52|

``` r
stress.em.nl %>%
  tidy(exponentiate=T, conf.int = TRUE, conf.level = 0.95) %>%
  kable(caption="Logistic regression of stress, obesity, gender, age, and neighborhood SES with effect modification by obesity status on diabetes.  This analysis uses a nonlinear BMI-diabetes relationship (exponentiated estimates)", digits =c(0,2,3,2,99,3,3))
```



Table: Logistic regression of stress, obesity, gender, age, and neighborhood SES with effect modification by obesity status on diabetes.  This analysis uses a nonlinear BMI-diabetes relationship (exponentiated estimates)

|term                        | estimate| std.error| statistic|  p.value| conf.low| conf.high|
|:---------------------------|--------:|---------:|---------:|--------:|--------:|---------:|
|(Intercept)                 |     0.00|     0.349|    -17.95| 4.65e-72|    0.001|     0.004|
|ns(BMI, df = 3)1            |   143.07|     0.217|     22.83| 0.00e+00|   94.136|   220.629|
|ns(BMI, df = 3)2            |    44.68|     1.056|      3.60| 3.19e-04|    5.298|   328.931|
|ns(BMI, df = 3)3            |     0.87|     1.468|     -0.10| 9.22e-01|    0.040|    12.169|
|StressHigh                  |     1.65|     0.469|      1.07| 2.85e-01|    0.657|     4.135|
|GenderM                     |     1.35|     0.032|      9.44| 3.86e-21|    1.266|     1.433|
|Age.group[30,40)            |     2.28|     0.128|      6.41| 1.50e-10|    1.777|     2.941|
|Age.group[40,50)            |     4.88|     0.118|     13.42| 4.83e-41|    3.897|     6.198|
|Age.group[50,60)            |     7.77|     0.115|     17.87| 1.94e-71|    6.247|     9.802|
|Age.group[60,70)            |    11.45|     0.114|     21.39| 0.00e+00|    9.218|    14.419|
|Age.group[70,80)            |    15.38|     0.117|     23.46| 0.00e+00|   12.317|    19.459|
|Age.group[80,90)            |    16.01|     0.132|     20.96| 1.66e-97|   12.408|    20.858|
|disadvantage13_17_qrtl      |     1.19|     0.015|     11.36| 6.60e-30|    1.151|     1.220|
|ns(BMI, df = 3)1:StressHigh |     1.36|     0.322|      0.95| 3.45e-01|    0.721|     2.543|
|ns(BMI, df = 3)2:StressHigh |     0.43|     1.556|     -0.54| 5.91e-01|    0.021|     9.412|
|ns(BMI, df = 3)3:StressHigh |     0.35|     2.224|     -0.47| 6.39e-01|    0.005|    29.319|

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
## [1] splines   stats     graphics  grDevices utils     datasets  methods  
## [8] base     
## 
## other attached packages:
## [1] ggplot2_3.5.1 forcats_1.0.0 broom_1.0.12  tidyr_1.3.1   dplyr_1.2.0  
## [6] readr_2.1.5   knitr_1.48   
## 
## loaded via a namespace (and not attached):
##  [1] sass_0.4.9        utf8_1.2.4        generics_0.1.3    stringi_1.8.4    
##  [5] hms_1.1.3         digest_0.6.36     magrittr_2.0.3    evaluate_0.24.0  
##  [9] grid_4.4.3        fastmap_1.2.0     jsonlite_1.8.8    backports_1.5.0  
## [13] purrr_1.0.2       fansi_1.0.6       scales_1.3.0      jquerylib_0.1.4  
## [17] cli_3.6.3         rlang_1.1.7       crayon_1.5.3      bit64_4.0.5      
## [21] munsell_0.5.1     withr_3.0.0       cachem_1.1.0      yaml_2.3.9       
## [25] tools_4.4.3       parallel_4.4.3    tzdb_0.4.0        colorspace_2.1-0 
## [29] vctrs_0.7.1       R6_2.5.1          lifecycle_1.0.5   stringr_1.5.1    
## [33] bit_4.0.5         vroom_1.6.5       pkgconfig_2.0.3   pillar_1.9.0     
## [37] bslib_0.7.0       gtable_0.3.6      glue_1.8.0        xfun_0.45        
## [41] tibble_3.2.1      tidyselect_1.2.1  highr_0.11        farver_2.1.2     
## [45] htmltools_0.5.8.1 rmarkdown_2.27    labeling_0.4.3    compiler_4.4.3
```
