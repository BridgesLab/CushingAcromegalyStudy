---
title: "Association of Obesity and Stress with Type 2 Diabetes"
author: "Dave Bridges"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
---

## Purpose

To test the effect modification of obesity on the stress-diabetes relationships.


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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:48:31 2026. This dataset has 39518 values.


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
  
# need to clean race data
```

# Diabetes Rates by BMI

Stratified diagnoses by various BMI categories

## Diabetes by BMI Category


``` r
#calculating diabetes rates by bmi category
with(combined.data, table(Type2Diabetes,BMI_cat)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.bmi.counts

kable(diabetes.bmi.counts, caption="Diabetes rates by BMI category not including gender")
```



Table: Diabetes rates by BMI category not including gender

|BMI_cat         | NonDiabetes| Diabetes| Total| Percent|
|:---------------|-----------:|--------:|-----:|-------:|
|Underweight     |         377|        9|   386|    2.33|
|Normal          |        9052|      617|  9669|    6.38|
|Overweight      |       11224|     1493| 12717|   11.74|
|Class I Obese   |        7086|     1720|  8806|   19.53|
|Class II Obese  |        3307|     1197|  4504|   26.58|
|Class III Obese |        2339|     1097|  3436|   31.93|

``` r
library(ggplot2)

ggplot(diabetes.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Obesity",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/type2-diabetes-BMI-1.png)<!-- -->

``` r
#calculating diabetes rates by bmi category by gender
with(combined.data, table(Type2Diabetes,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.bmi.counts

kable(diabetes.bmi.counts, caption="Diabetes rates by BMI category")
```



Table: Diabetes rates by BMI category

|BMI_cat         |Gender | NonDiabetes| Diabetes| Total| Percent|
|:---------------|:------|-----------:|--------:|-----:|-------:|
|Underweight     |F      |         256|        6|   262|    2.29|
|Normal          |F      |        5523|      270|  5793|    4.66|
|Overweight      |F      |        5197|      547|  5744|    9.52|
|Class I Obese   |F      |        3477|      679|  4156|   16.34|
|Class II Obese  |F      |        1896|      569|  2465|   23.08|
|Class III Obese |F      |        1624|      706|  2330|   30.30|
|Underweight     |M      |         121|        3|   124|    2.42|
|Normal          |M      |        3529|      347|  3876|    8.95|
|Overweight      |M      |        6027|      946|  6973|   13.57|
|Class I Obese   |M      |        3609|     1041|  4650|   22.39|
|Class II Obese  |M      |        1411|      628|  2039|   30.80|
|Class III Obese |M      |         715|      391|  1106|   35.35|

``` r
ggplot(diabetes.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Gender",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/type2-diabetes-BMI-2.png)<!-- -->

## Diabetes Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating diabetes rates by bmi category and stress
with(combined.data, table(Type2Diabetes,BMI_cat,Stress)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.bmi.stress.counts

library(ggplot2)

kable(diabetes.bmi.stress.counts, caption="Diabetes rates by BMI category")
```



Table: Diabetes rates by BMI category

|BMI_cat         |Stress | NonDiabetes| Diabetes| Total| Percent|
|:---------------|:------|-----------:|--------:|-----:|-------:|
|Underweight     |Low    |         174|        3|   177|    1.70|
|Normal          |Low    |        5401|      336|  5737|    5.86|
|Overweight      |Low    |        6754|      858|  7612|   11.27|
|Class I Obese   |Low    |        4151|      905|  5056|   17.90|
|Class II Obese  |Low    |        1866|      606|  2472|   24.52|
|Class III Obese |Low    |        1234|      521|  1755|   29.69|
|Underweight     |High   |         203|        6|   209|    2.87|
|Normal          |High   |        3651|      281|  3932|    7.15|
|Overweight      |High   |        4470|      635|  5105|   12.44|
|Class I Obese   |High   |        2935|      815|  3750|   21.73|
|Class II Obese  |High   |        1441|      591|  2032|   29.09|
|Class III Obese |High   |        1105|      576|  1681|   34.27|

``` r
ggplot(diabetes.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Obesity",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/type2-diabetes-BMI-stress-1.png)<!-- -->


``` r
#calculating diabetes rates by bmi category and stress
with(combined.data, table(Type2Diabetes,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.bmi.stress.counts

library(ggplot2)

kable(diabetes.bmi.stress.counts, caption="Diabetes rates by BMI category")
```



Table: Diabetes rates by BMI category

|BMI_cat         |Stress |Gender | NonDiabetes| Diabetes| Total| Percent|
|:---------------|:------|:------|-----------:|--------:|-----:|-------:|
|Underweight     |Low    |F      |         116|        3|   119|    2.52|
|Normal          |Low    |F      |        3283|      140|  3423|    4.09|
|Overweight      |Low    |F      |        2995|      283|  3278|    8.63|
|Class I Obese   |Low    |F      |        1934|      312|  2246|   13.89|
|Class II Obese  |Low    |F      |        1026|      270|  1296|   20.83|
|Class III Obese |Low    |F      |         843|      329|  1172|   28.07|
|Underweight     |High   |F      |         140|        3|   143|    2.10|
|Normal          |High   |F      |        2240|      130|  2370|    5.49|
|Overweight      |High   |F      |        2202|      264|  2466|   10.71|
|Class I Obese   |High   |F      |        1543|      367|  1910|   19.21|
|Class II Obese  |High   |F      |         870|      299|  1169|   25.58|
|Class III Obese |High   |F      |         781|      377|  1158|   32.56|
|Underweight     |Low    |M      |          58|        0|    58|    0.00|
|Normal          |Low    |M      |        2118|      196|  2314|    8.47|
|Overweight      |Low    |M      |        3759|      575|  4334|   13.27|
|Class I Obese   |Low    |M      |        2217|      593|  2810|   21.10|
|Class II Obese  |Low    |M      |         840|      336|  1176|   28.57|
|Class III Obese |Low    |M      |         391|      192|   583|   32.93|
|Underweight     |High   |M      |          63|        3|    66|    4.54|
|Normal          |High   |M      |        1411|      151|  1562|    9.67|
|Overweight      |High   |M      |        2268|      371|  2639|   14.06|
|Class I Obese   |High   |M      |        1392|      448|  1840|   24.35|
|Class II Obese  |High   |M      |         571|      292|   863|   33.84|
|Class III Obese |High   |M      |         324|      199|   523|   38.05|

``` r
ggplot(diabetes.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="BMI Categories",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/type2-diabetes-BMI-stress-sex-1.png)<!-- -->


# Diabetes Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(Type2Diabetes,BMI_cat.Ob.NonOb,Stress)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.BMI_cat.Ob.NonOb.stress.counts

kable(diabetes.BMI_cat.Ob.NonOb.stress.counts, caption="Diabetes Rates by Obese or not and Stress")
```



Table: Diabetes Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress | NonDiabetes| Diabetes| Total| Percent|
|:----------------|:------|-----------:|--------:|-----:|-------:|
|Non-Obese        |Low    |       12329|     1197| 13526|    8.85|
|Obese            |Low    |        7251|     2032|  9283|   21.89|
|Non-Obese        |High   |        8324|      922|  9246|    9.97|
|Obese            |High   |        5481|     1982|  7463|   26.56|

``` r
ggplot(diabetes.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Obesity",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/type2-diabetes-BMI-obese-nonobese-1.png)<!-- -->


``` r
with(combined.data, table(Type2Diabetes,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.BMI_cat.Ob.NonOb.stress.counts

kable(diabetes.BMI_cat.Ob.NonOb.stress.counts, caption="Diabetes Rates by Obese or not and Stress")
```



Table: Diabetes Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress |Gender | NonDiabetes| Diabetes| Total| Percent|
|:----------------|:------|:------|-----------:|--------:|-----:|-------:|
|Non-Obese        |Low    |F      |        6394|      426|  6820|    6.25|
|Obese            |Low    |F      |        3803|      911|  4714|   19.32|
|Non-Obese        |High   |F      |        4582|      397|  4979|    7.97|
|Obese            |High   |F      |        3194|     1043|  4237|   24.62|
|Non-Obese        |Low    |M      |        5935|      771|  6706|   11.50|
|Obese            |Low    |M      |        3448|     1121|  4569|   24.54|
|Non-Obese        |High   |M      |        3742|      525|  4267|   12.30|
|Obese            |High   |M      |        2287|      939|  3226|   29.11|

``` r
ggplot(diabetes.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Gender",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/type2-diabetes-BMI-obese-nonobese-sex-1.png)<!-- -->


``` r
with(combined.data, table(Type2Diabetes,BMI_cat.Ob.NonOb,Stress,Race.Ethnicity)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.BMI_cat.Ob.NonOb.stress.counts

ggplot(diabetes.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Race and Ethnicity",
       x="") +
  facet_grid(.~Race.Ethnicity) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = "none")
```

![](figures/type2-diabetes-BMI-obese-nonobese-race-1.png)<!-- -->

# Stratified by Neighborhood Disadvantage


``` r
with(combined.data, table(Type2Diabetes,BMI_cat.Ob.NonOb,Stress,disadvantage13_17_qrtl)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.BMI_cat.Ob.NonOb.stress.counts

ggplot(diabetes.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Neighborhood Disadvantage",
       x="") +
  facet_grid(.~disadvantage13_17_qrtl) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = "none")
```

![](figures/type2-diabetes-BMI-obese-nonobese-disadvantage-1.png)<!-- -->


## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(Type2Diabetes~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes

|term                  | estimate| std.error| statistic| p.value|
|:---------------------|--------:|---------:|---------:|-------:|
|(Intercept)           |    -2.28|     0.023|     -99.8|       0|
|BMI_cat.Ob.NonObObese |     1.12|     0.029|      38.5|       0|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, 

|term             | df| deviance| df.residual| residual.deviance| p.value|
|:----------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL             | NA|       NA|       39517|             34113|      NA|
|BMI_cat.Ob.NonOb |  1|     1570|       39516|             32543|       0|

``` r
#adding in stress as a modifier, this is model 1
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier

|term                             | estimate| std.error| statistic| p.value|
|:--------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                      |   -2.332|     0.030|    -77.03| 0.00000|
|BMI_cat.Ob.NonObObese            |    1.060|     0.039|     26.95| 0.00000|
|StressHigh                       |    0.132|     0.046|      2.86| 0.00422|
|BMI_cat.Ob.NonObObese:StressHigh |    0.123|     0.059|      2.10| 0.03570|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             34113|       NA|
|BMI_cat.Ob.NonOb        |  1|     1570|       39516|             32543| 0.00e+00|
|Stress                  |  1|       53|       39515|             32490| 3.30e-13|
|BMI_cat.Ob.NonOb:Stress |  1|        4|       39514|             32486| 3.56e-02|

``` r
#adding in age 
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age as a covariate", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age as a covariate

|term                             | estimate| std.error| statistic|    p.value|
|:--------------------------------|--------:|---------:|---------:|----------:|
|(Intercept)                      |   -4.756|     0.072|    -66.05| 0.00000000|
|BMI_cat.Ob.NonObObese            |    1.098|     0.040|     27.24| 0.00000000|
|StressHigh                       |    0.212|     0.047|      4.50| 0.00000674|
|age                              |    0.042|     0.001|     40.01| 0.00000000|
|BMI_cat.Ob.NonObObese:StressHigh |    0.146|     0.060|      2.42| 0.01535965|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age and gender as covariate", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age and gender as covariate

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             34113|       NA|
|BMI_cat.Ob.NonOb        |  1|     1570|       39516|             32543| 0.00e+00|
|Stress                  |  1|       53|       39515|             32490| 3.30e-13|
|age                     |  1|     1833|       39514|             30657| 0.00e+00|
|BMI_cat.Ob.NonOb:Stress |  1|        6|       39513|             30651| 1.53e-02|

``` r
#adding in sex and obesity x sex
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+BMI_cat.Ob.NonOb:Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -4.957|     0.077|    -64.54| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    1.311|     0.054|     24.39| 0.00e+00|
|StressHigh                       |    0.230|     0.047|      4.87| 1.14e-06|
|GenderM                          |    0.457|     0.048|      9.59| 9.18e-22|
|age                              |    0.041|     0.001|     38.79| 0.00e+00|
|BMI_cat.Ob.NonObObese:StressHigh |    0.131|     0.060|      2.17| 2.97e-02|
|BMI_cat.Ob.NonObObese:GenderM    |   -0.371|     0.061|     -6.12| 9.51e-10|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariate", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariate

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             34113|       NA|
|BMI_cat.Ob.NonOb        |  1|     1570|       39516|             32543| 0.00e+00|
|Stress                  |  1|       53|       39515|             32490| 3.30e-13|
|Gender                  |  1|      186|       39514|             32304| 2.35e-42|
|age                     |  1|     1708|       39513|             30596| 0.00e+00|
|BMI_cat.Ob.NonOb:Stress |  1|        6|       39512|             30590| 1.17e-02|
|BMI_cat.Ob.NonOb:Gender |  1|       38|       39511|             30552| 8.33e-10|

``` r
#adding in race and ethnicity
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+BMI_cat.Ob.NonOb:Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -5.096|     0.079|    -64.76| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    1.302|     0.054|     24.13| 0.00e+00|
|StressHigh                       |    0.223|     0.047|      4.72| 2.35e-06|
|GenderM                          |    0.459|     0.048|      9.60| 7.71e-22|
|age                              |    0.042|     0.001|     39.63| 0.00e+00|
|Race.EthnicityAsian              |    0.601|     0.137|      4.38| 1.20e-05|
|Race.EthnicityBlack              |    0.668|     0.063|     10.57| 4.07e-26|
|Race.EthnicityHispanic/Latino    |    0.364|     0.107|      3.40| 6.62e-04|
|Race.EthnicityOther              |    0.044|     0.084|      0.52| 6.05e-01|
|BMI_cat.Ob.NonObObese:StressHigh |    0.134|     0.060|      2.22| 2.66e-02|
|BMI_cat.Ob.NonObObese:GenderM    |   -0.359|     0.061|     -5.91| 3.35e-09|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariate", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covariate

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             34113|       NA|
|BMI_cat.Ob.NonOb        |  1|     1570|       39516|             32543| 0.00e+00|
|Stress                  |  1|       53|       39515|             32490| 3.30e-13|
|Gender                  |  1|      186|       39514|             32304| 2.35e-42|
|age                     |  1|     1708|       39513|             30596| 0.00e+00|
|Race.Ethnicity          |  4|      128|       39509|             30469| 1.27e-26|
|BMI_cat.Ob.NonOb:Stress |  1|        7|       39508|             30462| 1.07e-02|
|BMI_cat.Ob.NonOb:Gender |  1|       35|       39507|             30427| 2.98e-09|

``` r
#adding in neighborhood disadvantage
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+BMI_cat.Ob.NonOb:Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm6

obesity.glm6 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender, race, neighborhood disadvantage as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender, race, neighborhood disadvantage as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -5.445|     0.090|    -60.82| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    1.282|     0.056|     22.84| 0.00e+00|
|StressHigh                       |    0.212|     0.049|      4.29| 1.78e-05|
|GenderM                          |    0.454|     0.050|      9.13| 6.97e-20|
|age                              |    0.043|     0.001|     38.60| 0.00e+00|
|Race.EthnicityAsian              |    0.625|     0.143|      4.36| 1.27e-05|
|Race.EthnicityBlack              |    0.491|     0.068|      7.21| 5.47e-13|
|Race.EthnicityHispanic/Latino    |    0.360|     0.111|      3.25| 1.14e-03|
|Race.EthnicityOther              |    0.013|     0.088|      0.15| 8.83e-01|
|disadvantage13_17_qrtl           |    0.159|     0.015|     10.45| 1.45e-25|
|BMI_cat.Ob.NonObObese:StressHigh |    0.124|     0.063|      1.97| 4.94e-02|
|BMI_cat.Ob.NonObObese:GenderM    |   -0.340|     0.063|     -5.38| 7.29e-08|

``` r
anova(obesity.glm6,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender, race, and neighborhood disadvantage as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender, race, and neighborhood disadvantage as covariates

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36356|             31555|       NA|
|BMI_cat.Ob.NonOb        |  1|     1444|       36355|             30111| 0.00e+00|
|Stress                  |  1|       54|       36354|             30058| 2.57e-13|
|Gender                  |  1|      169|       36353|             29889| 1.37e-38|
|age                     |  1|     1572|       36352|             28317| 0.00e+00|
|Race.Ethnicity          |  4|      122|       36348|             28195| 2.37e-25|
|disadvantage13_17_qrtl  |  1|      111|       36347|             28084| 5.35e-26|
|BMI_cat.Ob.NonOb:Stress |  1|        5|       36346|             28079| 2.44e-02|
|BMI_cat.Ob.NonOb:Gender |  1|       29|       36345|             28050| 6.64e-08|

``` r
obesity.glm6 %>%
  tidy(exponentiate=T) %>%
  kable(caption="Exponentiated logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender, race, neighborhood disadvantage as covariates", digits =c(0,3,3,2,99))
```



Table: Exponentiated logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender, race, neighborhood disadvantage as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |    0.004|     0.090|    -60.82| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    3.602|     0.056|     22.84| 0.00e+00|
|StressHigh                       |    1.236|     0.049|      4.29| 1.78e-05|
|GenderM                          |    1.575|     0.050|      9.13| 6.97e-20|
|age                              |    1.044|     0.001|     38.60| 0.00e+00|
|Race.EthnicityAsian              |    1.867|     0.143|      4.36| 1.27e-05|
|Race.EthnicityBlack              |    1.633|     0.068|      7.21| 5.47e-13|
|Race.EthnicityHispanic/Latino    |    1.434|     0.111|      3.25| 1.14e-03|
|Race.EthnicityOther              |    1.013|     0.088|      0.15| 8.83e-01|
|disadvantage13_17_qrtl           |    1.173|     0.015|     10.45| 1.45e-25|
|BMI_cat.Ob.NonObObese:StressHigh |    1.131|     0.063|      1.97| 4.94e-02|
|BMI_cat.Ob.NonObObese:GenderM    |    0.712|     0.063|     -5.38| 7.29e-08|

### Effects of Stress in Lean vs Obese Groups


``` r
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
   tidy %>%
  kable(caption="Logistic regression of effects of stress in people with obesity", digits=c(0,3,3,2,99))
```



Table: Logistic regression of effects of stress in people with obesity

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |   -1.272|     0.025|    -50.68| 0.00e+00|
|StressHigh  |    0.255|     0.036|      7.02| 2.14e-12|

``` r
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
  tidy %>%
  kable(caption="Logistic regression of effects of stress in people with obesity", digits=c(0,3,3,2,99))
```



Table: Logistic regression of effects of stress in people with obesity

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |   -1.272|     0.025|    -50.68| 0.00e+00|
|StressHigh  |    0.255|     0.036|      7.02| 2.14e-12|

``` r
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
  tidy(exponentiate=T) %>%
  kable(caption="Logistic regression of effects of stress in people with obesity (exponentiated)", digits=c(0,3,3,2,99))
```



Table: Logistic regression of effects of stress in people with obesity (exponentiated)

|term        | estimate| std.error| statistic|  p.value|
|:-----------|--------:|---------:|---------:|--------:|
|(Intercept) |     0.28|     0.025|    -50.68| 0.00e+00|
|StressHigh  |     1.29|     0.036|      7.02| 2.14e-12|

``` r
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  anova(test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of effects of stress in people without obesity", digits=c(0,3,3,2,99))
```



Table: Logistic regression of effects of stress in people without obesity

|term   | df| deviance| df.residual| residual.deviance| p.value|
|:------|--:|--------:|-----------:|-----------------:|-------:|
|NULL   | NA|       NA|       22771|             14098|      NA|
|Stress |  1|     8.14|       22770|             14090|       0|

``` r
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  tidy %>%
  kable(caption="Logistic regression of effects of stress in people without obesity", digits=c(0,3,3,2,99))
```



Table: Logistic regression of effects of stress in people without obesity

|term        | estimate| std.error| statistic| p.value|
|:-----------|--------:|---------:|---------:|-------:|
|(Intercept) |   -2.332|     0.030|    -77.03| 0.00000|
|StressHigh  |    0.132|     0.046|      2.86| 0.00422|

``` r
glm(Type2Diabetes~Stress, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  tidy(exponentiate=T) %>%
  kable(caption="Logistic regression of effects of stress in people without obesity (exponentiated)", digits=c(0,3,3,2,99))
```



Table: Logistic regression of effects of stress in people without obesity (exponentiated)

|term        | estimate| std.error| statistic| p.value|
|:-----------|--------:|---------:|---------:|-------:|
|(Intercept) |    0.097|     0.030|    -77.03| 0.00000|
|StressHigh  |    1.141|     0.046|      2.86| 0.00422|

### Testing for the Interaction Between Gender and Obesity-BMI

Used the final fully adjusted model to test if gender modifies the relationships between BMI and obesity on diabetes rates.  

First did this by adding in a complete interaction model and comparing to the complete model.


``` r
gender.int.model.null <- glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) 

gender.int.model <- glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+Gender:BMI_cat.Ob.NonOb+Gender:Stress+Gender:Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) 


anova(gender.int.model,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with gender and stress as a modifier and age, gender and race as covariate")
```



Table: Logistic regression of obese vs non-obese on diabetes, with gender and stress as a modifier and age, gender and race as covariate

|term                           | df| deviance| df.residual| residual.deviance| p.value|
|:------------------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                           | NA|       NA|       39517|             34113|      NA|
|BMI_cat.Ob.NonOb               |  1| 1570.129|       39516|             32543|   0.000|
|Stress                         |  1|   53.020|       39515|             32490|   0.000|
|Gender                         |  1|  186.017|       39514|             32304|   0.000|
|age                            |  1| 1707.702|       39513|             30596|   0.000|
|Race.Ethnicity                 |  4|  127.596|       39509|             30469|   0.000|
|BMI_cat.Ob.NonOb:Stress        |  1|    6.508|       39508|             30462|   0.011|
|BMI_cat.Ob.NonOb:Gender        |  1|   35.199|       39507|             30427|   0.000|
|Stress:Gender                  |  1|    2.405|       39506|             30425|   0.121|
|BMI_cat.Ob.NonOb:Stress:Gender |  1|    0.908|       39505|             30424|   0.341|

``` r
gender.int.model %>%
  tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with gender and stress as a modifier and age, gender and race as covariate")
```



Table: Logistic regression of obese vs non-obese on diabetes, with gender and stress as a modifier and age, gender and race as covariate

|term                                     | estimate| std.error| statistic| p.value|
|:----------------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                              |   -5.140|     0.083|   -61.674|   0.000|
|BMI_cat.Ob.NonObObese                    |    1.334|     0.064|    20.987|   0.000|
|StressHigh                               |    0.320|     0.074|     4.342|   0.000|
|GenderM                                  |    0.531|     0.064|     8.277|   0.000|
|age                                      |    0.042|     0.001|    39.614|   0.000|
|Race.EthnicityAsian                      |    0.604|     0.137|     4.394|   0.000|
|Race.EthnicityBlack                      |    0.668|     0.063|    10.573|   0.000|
|Race.EthnicityHispanic/Latino            |    0.366|     0.107|     3.421|   0.001|
|Race.EthnicityOther                      |    0.044|     0.084|     0.526|   0.599|
|BMI_cat.Ob.NonObObese:StressHigh         |    0.061|     0.091|     0.674|   0.500|
|BMI_cat.Ob.NonObObese:GenderM            |   -0.409|     0.082|    -4.957|   0.000|
|StressHigh:GenderM                       |   -0.164|     0.096|    -1.706|   0.088|
|BMI_cat.Ob.NonObObese:StressHigh:GenderM |    0.116|     0.122|     0.953|   0.341|

``` r
anova(gender.int.model.null,gender.int.model,test="Chisq") %>% 
  kable(caption="Chi squared test of model with and without a gender interaction term",
        digits=c(0,0,0,0,99))
```



Table: Chi squared test of model with and without a gender interaction term

| Resid. Df| Resid. Dev| Df| Deviance| Pr(>Chi)|
|---------:|----------:|--:|--------:|--------:|
|     39508|      30462| NA|       NA|       NA|
|     39505|      30424|  3|       39|  2.2e-08|

Then did this asking for gender moderation of the stress effect only in each obese category using a stratification approach


``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Gender, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
   tidy %>%
  kable(caption="Logistic regression of effects of gender on stress in people with obesity")
```



Table: Logistic regression of effects of gender on stress in people with obesity

|term                          | estimate| std.error| statistic| p.value|
|:-----------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                   |   -3.619|     0.091|   -39.773|   0.000|
|age                           |    0.039|     0.001|    27.463|   0.000|
|Race.EthnicityAsian           |    0.189|     0.280|     0.677|   0.498|
|Race.EthnicityBlack           |    0.537|     0.077|     6.962|   0.000|
|Race.EthnicityHispanic/Latino |    0.362|     0.131|     2.768|   0.006|
|Race.EthnicityOther           |   -0.029|     0.109|    -0.265|   0.791|
|StressHigh                    |    0.375|     0.053|     7.112|   0.000|
|GenderM                       |    0.131|     0.052|     2.514|   0.012|
|StressHigh:GenderM            |   -0.048|     0.075|    -0.646|   0.519|

``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Gender, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
  tidy %>%
  kable(caption="Logistic regression of effects of gender on stress in people with obesity")
```



Table: Logistic regression of effects of gender on stress in people with obesity

|term                          | estimate| std.error| statistic| p.value|
|:-----------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                   |   -3.619|     0.091|   -39.773|   0.000|
|age                           |    0.039|     0.001|    27.463|   0.000|
|Race.EthnicityAsian           |    0.189|     0.280|     0.677|   0.498|
|Race.EthnicityBlack           |    0.537|     0.077|     6.962|   0.000|
|Race.EthnicityHispanic/Latino |    0.362|     0.131|     2.768|   0.006|
|Race.EthnicityOther           |   -0.029|     0.109|    -0.265|   0.791|
|StressHigh                    |    0.375|     0.053|     7.112|   0.000|
|GenderM                       |    0.131|     0.052|     2.514|   0.012|
|StressHigh:GenderM            |   -0.048|     0.075|    -0.646|   0.519|

``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Gender, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  anova(test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of effects of gender on stress in people without obesity")
```



Table: Logistic regression of effects of gender on stress in people without obesity

|term           | df| deviance| df.residual| residual.deviance| p.value|
|:--------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL           | NA|       NA|       22771|             14098|      NA|
|age            |  1|   981.78|       22770|             13116|   0.000|
|Race.Ethnicity |  4|    85.76|       22766|             13030|   0.000|
|Stress         |  1|    19.56|       22765|             13011|   0.000|
|Gender         |  1|    89.50|       22764|             12921|   0.000|
|Stress:Gender  |  1|     2.92|       22763|             12918|   0.088|

``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Gender, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  tidy %>%
  kable(caption="Logistic regression of effects of gender on stress in people without obesity")
```



Table: Logistic regression of effects of gender on stress in people without obesity

|term                          | estimate| std.error| statistic| p.value|
|:-----------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                   |   -5.388|     0.113|    -47.58|   0.000|
|age                           |    0.046|     0.002|     28.52|   0.000|
|Race.EthnicityAsian           |    0.797|     0.157|      5.08|   0.000|
|Race.EthnicityBlack           |    0.917|     0.107|      8.58|   0.000|
|Race.EthnicityHispanic/Latino |    0.359|     0.187|      1.92|   0.056|
|Race.EthnicityOther           |    0.162|     0.132|      1.23|   0.220|
|StressHigh                    |    0.324|     0.074|      4.38|   0.000|
|GenderM                       |    0.523|     0.064|      8.12|   0.000|
|StressHigh:GenderM            |   -0.165|     0.097|     -1.71|   0.088|

Based on this added a Gender:BMI term to all models

### Testing for the Interaction Between Black Race and Obesity-BMI

First did this by adding an interaction term to the complete model


``` r
race.int.model.null <- glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) 

race.int.model <- glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+Race.Ethnicity:BMI_cat.Ob.NonOb+Race.Ethnicity:Stress+Race.Ethnicity:Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) 

race.int.model %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with gender and race as a modifier and age, gender and race as covariate")
```



Table: Logistic regression of obese vs non-obese on diabetes, with gender and race as a modifier and age, gender and race as covariate

|term                                                           | estimate| std.error| statistic| p.value|
|:--------------------------------------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                                                    |   -4.964|     0.075|   -66.007|   0.000|
|BMI_cat.Ob.NonObObese                                          |    1.123|     0.043|    26.229|   0.000|
|StressHigh                                                     |    0.190|     0.051|     3.769|   0.000|
|GenderM                                                        |    0.237|     0.030|     7.987|   0.000|
|age                                                            |    0.042|     0.001|    39.536|   0.000|
|Race.EthnicityAsian                                            |    0.695|     0.200|     3.475|   0.001|
|Race.EthnicityBlack                                            |    0.835|     0.151|     5.512|   0.000|
|Race.EthnicityHispanic/Latino                                  |   -0.185|     0.329|    -0.563|   0.574|
|Race.EthnicityOther                                            |    0.143|     0.171|     0.839|   0.402|
|BMI_cat.Ob.NonObObese:StressHigh                               |    0.150|     0.064|     2.330|   0.020|
|BMI_cat.Ob.NonObObese:Race.EthnicityAsian                      |   -0.850|     0.496|    -1.712|   0.087|
|BMI_cat.Ob.NonObObese:Race.EthnicityBlack                      |   -0.345|     0.188|    -1.833|   0.067|
|BMI_cat.Ob.NonObObese:Race.EthnicityHispanic/Latino            |    0.505|     0.378|     1.335|   0.182|
|BMI_cat.Ob.NonObObese:Race.EthnicityOther                      |   -0.346|     0.232|    -1.491|   0.136|
|StressHigh:Race.EthnicityAsian                                 |    0.072|     0.314|     0.230|   0.818|
|StressHigh:Race.EthnicityBlack                                 |    0.097|     0.211|     0.459|   0.646|
|StressHigh:Race.EthnicityHispanic/Latino                       |    0.812|     0.401|     2.025|   0.043|
|StressHigh:Race.EthnicityOther                                 |    0.041|     0.266|     0.155|   0.877|
|BMI_cat.Ob.NonObObese:StressHigh:Race.EthnicityAsian           |    0.600|     0.662|     0.907|   0.364|
|BMI_cat.Ob.NonObObese:StressHigh:Race.EthnicityBlack           |    0.067|     0.261|     0.258|   0.796|
|BMI_cat.Ob.NonObObese:StressHigh:Race.EthnicityHispanic/Latino |   -0.660|     0.479|    -1.378|   0.168|
|BMI_cat.Ob.NonObObese:StressHigh:Race.EthnicityOther           |    0.322|     0.345|     0.934|   0.350|

``` r
race.int.model %>% anova %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with gender and race as a modifier and age, gender and race as covariate")
```



Table: Logistic regression of obese vs non-obese on diabetes, with gender and race as a modifier and age, gender and race as covariate

|term                                   | df| deviance| df.residual| residual.deviance| p.value|
|:--------------------------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                                   | NA|       NA|       39517|             34113|      NA|
|BMI_cat.Ob.NonOb                       |  1|  1570.13|       39516|             32543|   0.000|
|Stress                                 |  1|    53.02|       39515|             32490|   0.000|
|Gender                                 |  1|   186.02|       39514|             32304|   0.000|
|age                                    |  1|  1707.70|       39513|             30596|   0.000|
|Race.Ethnicity                         |  4|   127.60|       39509|             30469|   0.000|
|BMI_cat.Ob.NonOb:Stress                |  1|     6.51|       39508|             30462|   0.011|
|BMI_cat.Ob.NonOb:Race.Ethnicity        |  4|     9.02|       39504|             30453|   0.061|
|Stress:Race.Ethnicity                  |  4|     6.04|       39500|             30447|   0.196|
|BMI_cat.Ob.NonOb:Stress:Race.Ethnicity |  4|     3.80|       39496|             30443|   0.434|

``` r
anova(race.int.model.null,race.int.model) %>% 
  kable(caption="Chi squared test of model with and without a gender interaction term")
```



Table: Chi squared test of model with and without a gender interaction term

| Resid. Df| Resid. Dev| Df| Deviance| Pr(>Chi)|
|---------:|----------:|--:|--------:|--------:|
|     39508|      30462| NA|       NA|       NA|
|     39496|      30443| 12|     18.9|    0.092|

Then did this asking about racial moderation of the stress effect only in each obese category using a stratification approach


``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Race.Ethnicity, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
  anova(test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of effects of race on stress in people with obesity")
```



Table: Logistic regression of effects of race on stress in people with obesity

|term                  | df| deviance| df.residual| residual.deviance| p.value|
|:---------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                  | NA|       NA|       16745|             18445|      NA|
|age                   |  1|   813.62|       16744|             17632|   0.000|
|Race.Ethnicity        |  4|    52.44|       16740|             17579|   0.000|
|Stress                |  1|    85.00|       16739|             17494|   0.000|
|Gender                |  1|     8.11|       16738|             17486|   0.004|
|Race.Ethnicity:Stress |  4|     5.23|       16734|             17481|   0.265|

``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Race.Ethnicity, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Obese"))  %>%
  tidy %>%
  kable(caption="Logistic regression of effects of race on stress in people with obesity")
```



Table: Logistic regression of effects of race on stress in people with obesity

|term                                     | estimate| std.error| statistic| p.value|
|:----------------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                              |   -3.596|     0.089|   -40.260|   0.000|
|age                                      |    0.039|     0.001|    27.480|   0.000|
|Race.EthnicityAsian                      |   -0.188|     0.452|    -0.416|   0.678|
|Race.EthnicityBlack                      |    0.450|     0.112|     4.010|   0.000|
|Race.EthnicityHispanic/Latino            |    0.284|     0.186|     1.528|   0.127|
|Race.EthnicityOther                      |   -0.203|     0.156|    -1.296|   0.195|
|StressHigh                               |    0.324|     0.040|     8.088|   0.000|
|GenderM                                  |    0.107|     0.038|     2.833|   0.005|
|Race.EthnicityAsian:StressHigh           |    0.670|     0.579|     1.157|   0.247|
|Race.EthnicityBlack:StressHigh           |    0.168|     0.153|     1.098|   0.272|
|Race.EthnicityHispanic/Latino:StressHigh |    0.155|     0.261|     0.595|   0.552|
|Race.EthnicityOther:StressHigh           |    0.354|     0.218|     1.621|   0.105|

``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Race.Ethnicity, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  anova(test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of effects of race on stress in people without obesity")
```



Table: Logistic regression of effects of race on stress in people without obesity

|term                  | df| deviance| df.residual| residual.deviance| p.value|
|:---------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                  | NA|       NA|       22771|             14098|      NA|
|age                   |  1|   981.78|       22770|             13116|   0.000|
|Race.Ethnicity        |  4|    85.76|       22766|             13030|   0.000|
|Stress                |  1|    19.56|       22765|             13011|   0.000|
|Gender                |  1|    89.50|       22764|             12921|   0.000|
|Race.Ethnicity:Stress |  4|     4.03|       22760|             12917|   0.402|

``` r
glm(Type2Diabetes~age+Race.Ethnicity+Stress+Gender+Stress:Race.Ethnicity, 
    family="binomial",
    data=combined.data %>% filter(BMI_cat.Ob.NonOb=="Non-Obese"))  %>%
  tidy %>%
  kable(caption="Logistic regression of effects of race on stress in people without obesity")
```



Table: Logistic regression of effects of race on stress in people without obesity

|term                                     | estimate| std.error| statistic| p.value|
|:----------------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                              |   -5.329|     0.110|   -48.416|   0.000|
|age                                      |    0.046|     0.002|    28.469|   0.000|
|Race.EthnicityAsian                      |    0.768|     0.202|     3.798|   0.000|
|Race.EthnicityBlack                      |    0.866|     0.153|     5.663|   0.000|
|Race.EthnicityHispanic/Latino            |   -0.106|     0.331|    -0.321|   0.748|
|Race.EthnicityOther                      |    0.143|     0.172|     0.834|   0.404|
|StressHigh                               |    0.207|     0.051|     4.066|   0.000|
|GenderM                                  |    0.449|     0.048|     9.346|   0.000|
|Race.EthnicityAsian:StressHigh           |    0.061|     0.317|     0.192|   0.848|
|Race.EthnicityBlack:StressHigh           |    0.102|     0.213|     0.481|   0.631|
|Race.EthnicityHispanic/Latino:StressHigh |    0.765|     0.404|     1.893|   0.058|
|Race.EthnicityOther:StressHigh           |    0.037|     0.268|     0.138|   0.890|

Finally did this using only Black and White as comparator groups to simplify.


``` r
race.int.model.null <- glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity %in% c("White","Black"))) 

race.int.model <- glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age+Race.Ethnicity+Race.Ethnicity:BMI_cat.Ob.NonOb+Race.Ethnicity:Stress+Race.Ethnicity:Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity %in% c("White","Black"))) 

race.int.model %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with gender and race as a modifier and age, gender and race as covariate, using white/black race only")
```



Table: Logistic regression of obese vs non-obese on diabetes, with gender and race as a modifier and age, gender and race as covariate, using white/black race only

|term                                                 | estimate| std.error| statistic| p.value|
|:----------------------------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                                          |   -5.088|     0.082|   -62.158|   0.000|
|BMI_cat.Ob.NonObObese                                |    1.333|     0.057|    23.432|   0.000|
|StressHigh                                           |    0.201|     0.051|     3.973|   0.000|
|GenderM                                              |    0.474|     0.050|     9.539|   0.000|
|age                                                  |    0.042|     0.001|    37.903|   0.000|
|Race.EthnicityBlack                                  |    0.840|     0.152|     5.527|   0.000|
|BMI_cat.Ob.NonObObese:StressHigh                     |    0.129|     0.065|     2.000|   0.046|
|BMI_cat.Ob.NonObObese:GenderM                        |   -0.362|     0.063|    -5.747|   0.000|
|BMI_cat.Ob.NonObObese:Race.EthnicityBlack            |   -0.371|     0.189|    -1.967|   0.049|
|StressHigh:Race.EthnicityBlack                       |    0.097|     0.212|     0.456|   0.648|
|BMI_cat.Ob.NonObObese:StressHigh:Race.EthnicityBlack |    0.073|     0.262|     0.279|   0.780|

``` r
anova(race.int.model.null,race.int.model) %>% 
  kable(caption="Chi squared test of model with and without a race interaction term, using white/black race only")
```



Table: Chi squared test of model with and without a race interaction term, using white/black race only

| Resid. Df| Resid. Dev| Df| Deviance| Pr(>Chi)|
|---------:|----------:|--:|--------:|--------:|
|     36888|      28523| NA|       NA|       NA|
|     36885|      28515|  3|     7.72|    0.052|

# Subgroup Analyses

Stratified these analyses to get moderating estimates by racial group and gender


``` r
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> model.full

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity == "White")) -> model.white

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity == "Black")) -> model.black

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity == "Hispanic/Latino")) -> model.hisp

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity == "Asian")) -> model.asian

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data %>% filter(Race.Ethnicity == "Other")) -> model.other

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Race.Ethnicity+age, 
    family="binomial",
    data=combined.data %>% filter(Gender == "F")) -> model.female

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Race.Ethnicity+age, 
    family="binomial",
    data=combined.data %>% filter(Gender == "M")) -> model.male

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Race.Ethnicity+age+Gender+Gender:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data %>% filter(disadvantage13_17_qrtl == "1")) -> model.ses.1

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Race.Ethnicity+age+Gender+Gender:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data %>% filter(disadvantage13_17_qrtl == "2")) -> model.ses.2

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Race.Ethnicity+age+Gender+Gender:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data %>% filter(disadvantage13_17_qrtl == "3")) -> model.ses.3

glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Race.Ethnicity+age+Gender+Gender:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data %>% filter(disadvantage13_17_qrtl == "4")) -> model.ses.4

bind_rows(model.full %>% tidy %>% mutate(Group="All"),
          model.white %>% tidy %>% mutate(Group="White"),
          model.black  %>% tidy %>% mutate(Group="Black"),
          model.hisp  %>% tidy %>% mutate(Group="Hispanic/Latino"),
          model.asian %>% tidy  %>% mutate(Group="Asian"),
          model.other  %>% tidy %>% mutate(Group="Other"),
          model.male  %>% tidy %>% mutate(Group="Male"),
          model.female  %>% tidy %>% mutate(Group="Female"),
          model.ses.1  %>% tidy %>% mutate(Group="SES 1"),
          model.ses.2  %>% tidy %>% mutate(Group="SES 2"),
          model.ses.3  %>% tidy %>% mutate(Group="SES 3"),
          model.ses.4  %>% tidy %>% mutate(Group="SES 4")) %>%
  filter(term=="BMI_cat.Ob.NonObObese:StressHigh") %>%
  mutate(Group = factor(Group, levels=c("All","Female","Male",
                                        "White","Black","Hispanic/Latino","Asian","Other",
                                        "SES 1", "SES 2", "SES 3","SES 4"))) %>%
  select(-term) -> subgroup.analyses

subgroup.analyses %>%
  kable(caption="Stratified BMI:Stress interaction terms by race/ethnicity and gender")
```



Table: Stratified BMI:Stress interaction terms by race/ethnicity and gender

| estimate| std.error| statistic| p.value|Group           |
|--------:|---------:|---------:|-------:|:---------------|
|    0.134|     0.060|     2.217|   0.027|All             |
|    0.126|     0.065|     1.954|   0.051|White           |
|    0.234|     0.254|     0.920|   0.358|Black           |
|   -0.381|     0.489|    -0.778|   0.436|Hispanic/Latino |
|    0.846|     0.689|     1.227|   0.220|Asian           |
|    0.432|     0.337|     1.280|   0.200|Other           |
|    0.177|     0.082|     2.161|   0.031|Male            |
|    0.059|     0.091|     0.654|   0.513|Female          |
|    0.079|     0.111|     0.711|   0.477|SES 1           |
|    0.083|     0.115|     0.718|   0.473|SES 2           |
|    0.247|     0.131|     1.892|   0.059|SES 3           |
|    0.083|     0.173|     0.479|   0.632|SES 4           |

``` r
ggplot(subgroup.analyses, aes(y=estimate,
                              ymin=estimate-std.error*1.96,
                              ymax=estimate+std.error*1.96,
                              x=Group)) +
  geom_point() +
  geom_errorbar() +
  geom_hline(yintercept=0,lty=2)+
  theme_classic() +
  labs(y="Estimate of Stress:Obesity Interaction",
       x="")+
  theme(text=element_text(size=16),
        axis.text.x = element_text(angle = 90, vjust = 0.5, hjust=1))
```

![](figures/type2-subgroup-stratified-analyses-1.png)<!-- -->

# Sensitivity Analyses

Ran a series of sensitivities analyses, for diferent groupings of BMI or stress.

## Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(Type2Diabetes~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -3.74|     0.337|    -11.07| 1.68e-28|
|BMI_catNormal          |     1.05|     0.340|      3.09| 2.02e-03|
|BMI_catOverweight      |     1.72|     0.338|      5.08| 3.85e-07|
|BMI_catClass I Obese   |     2.32|     0.338|      6.85| 7.16e-12|
|BMI_catClass II Obese  |     2.72|     0.339|      8.02| 1.05e-15|
|BMI_catClass III Obese |     2.98|     0.339|      8.78| 1.67e-18|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, 

|term    | df| deviance| df.residual| residual.deviance| p.value|
|:-------|--:|--------:|-----------:|-----------------:|-------:|
|NULL    | NA|       NA|       39517|             34113|      NA|
|BMI_cat |  5|     2021|       39512|             32092|       0|

``` r
#adding in stress as a modifier
glm(Type2Diabetes~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -4.06|     0.582|     -6.97| 3.07e-12|
|BMI_catNormal                     |     1.28|     0.585|      2.19| 2.82e-02|
|BMI_catOverweight                 |     2.00|     0.583|      3.42| 6.18e-04|
|BMI_catClass I Obese              |     2.54|     0.583|      4.35| 1.36e-05|
|BMI_catClass II Obese             |     2.94|     0.584|      5.03| 5.00e-07|
|BMI_catClass III Obese            |     3.20|     0.585|      5.47| 4.47e-08|
|StressHigh                        |     0.54|     0.715|      0.75| 4.51e-01|
|BMI_catNormal:StressHigh          |    -0.33|     0.719|     -0.45| 6.50e-01|
|BMI_catOverweight:StressHigh      |    -0.43|     0.717|     -0.60| 5.51e-01|
|BMI_catClass I Obese:StressHigh   |    -0.30|     0.717|     -0.41| 6.78e-01|
|BMI_catClass II Obese:StressHigh  |    -0.31|     0.718|     -0.43| 6.70e-01|
|BMI_catClass III Obese:StressHigh |    -0.33|     0.718|     -0.46| 6.48e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             34113|       NA|
|BMI_cat        |  5|     2021|       39512|             32092| 0.00e+00|
|Stress         |  1|       48|       39511|             32045| 5.23e-12|
|BMI_cat:Stress |  5|        4|       39506|             32041| 6.04e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~BMI_cat+Stress+Stress:BMI_cat+Gender+BMI_cat:Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covariates", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covariates

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -6.51|     0.637|    -10.22| 1.58e-24|
|BMI_catNormal                     |     1.02|     0.637|      1.59| 1.11e-01|
|BMI_catOverweight                 |     1.74|     0.635|      2.73| 6.28e-03|
|BMI_catClass I Obese              |     2.33|     0.635|      3.67| 2.44e-04|
|BMI_catClass II Obese             |     2.83|     0.636|      4.45| 8.41e-06|
|BMI_catClass III Obese            |     3.33|     0.636|      5.23| 1.65e-07|
|StressHigh                        |     0.59|     0.720|      0.82| 4.10e-01|
|GenderM                           |     0.30|     0.722|      0.41| 6.79e-01|
|age                               |     0.04|     0.001|     39.50| 0.00e+00|
|BMI_catNormal:StressHigh          |    -0.30|     0.725|     -0.41| 6.83e-01|
|BMI_catOverweight:StressHigh      |    -0.38|     0.722|     -0.53| 5.98e-01|
|BMI_catClass I Obese:StressHigh   |    -0.25|     0.722|     -0.34| 7.33e-01|
|BMI_catClass II Obese:StressHigh  |    -0.24|     0.723|     -0.34| 7.35e-01|
|BMI_catClass III Obese:StressHigh |    -0.26|     0.724|     -0.37| 7.15e-01|
|BMI_catNormal:GenderM             |     0.31|     0.727|      0.43| 6.67e-01|
|BMI_catOverweight:GenderM         |    -0.04|     0.724|     -0.05| 9.60e-01|
|BMI_catClass I Obese:GenderM      |    -0.06|     0.724|     -0.09| 9.31e-01|
|BMI_catClass II Obese:GenderM     |    -0.07|     0.725|     -0.09| 9.26e-01|
|BMI_catClass III Obese:GenderM    |    -0.18|     0.726|     -0.25| 8.01e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covariate", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covariate

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             34113|       NA|
|BMI_cat        |  5|     2021|       39512|             32092| 0.00e+00|
|Stress         |  1|       48|       39511|             32045| 5.23e-12|
|Gender         |  1|      206|       39510|             31838| 8.85e-47|
|age            |  1|     1788|       39509|             30050| 0.00e+00|
|BMI_cat:Stress |  5|        4|       39504|             30046| 5.51e-01|
|BMI_cat:Gender |  5|       20|       39499|             30025| 1.04e-03|

``` r
#adding in race and ethnicity
glm(Type2Diabetes~BMI_cat+Stress+Stress:BMI_cat+Gender+BMI_cat:Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -6.65|     0.637|    -10.43| 1.83e-25|
|BMI_catNormal                     |     1.01|     0.638|      1.58| 1.14e-01|
|BMI_catOverweight                 |     1.73|     0.636|      2.72| 6.49e-03|
|BMI_catClass I Obese              |     2.32|     0.635|      3.65| 2.62e-04|
|BMI_catClass II Obese             |     2.83|     0.636|      4.45| 8.74e-06|
|BMI_catClass III Obese            |     3.31|     0.636|      5.20| 1.97e-07|
|StressHigh                        |     0.60|     0.720|      0.83| 4.06e-01|
|GenderM                           |     0.31|     0.722|      0.44| 6.63e-01|
|age                               |     0.04|     0.001|     40.34| 0.00e+00|
|Race.EthnicityAsian               |     0.74|     0.138|      5.34| 9.13e-08|
|Race.EthnicityBlack               |     0.63|     0.064|      9.80| 1.09e-22|
|Race.EthnicityHispanic/Latino     |     0.40|     0.108|      3.68| 2.34e-04|
|Race.EthnicityOther               |     0.03|     0.085|      0.39| 6.93e-01|
|BMI_catNormal:StressHigh          |    -0.30|     0.725|     -0.42| 6.76e-01|
|BMI_catOverweight:StressHigh      |    -0.39|     0.722|     -0.55| 5.84e-01|
|BMI_catClass I Obese:StressHigh   |    -0.26|     0.722|     -0.36| 7.22e-01|
|BMI_catClass II Obese:StressHigh  |    -0.26|     0.723|     -0.35| 7.24e-01|
|BMI_catClass III Obese:StressHigh |    -0.27|     0.724|     -0.37| 7.09e-01|
|BMI_catNormal:GenderM             |     0.29|     0.727|      0.40| 6.87e-01|
|BMI_catOverweight:GenderM         |    -0.05|     0.725|     -0.06| 9.48e-01|
|BMI_catClass I Obese:GenderM      |    -0.07|     0.724|     -0.09| 9.25e-01|
|BMI_catClass II Obese:GenderM     |    -0.08|     0.726|     -0.11| 9.14e-01|
|BMI_catClass III Obese:GenderM    |    -0.18|     0.727|     -0.24| 8.09e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariate", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariate

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             34113|       NA|
|BMI_cat        |  5|     2021|       39512|             32092| 0.00e+00|
|Stress         |  1|       48|       39511|             32045| 5.23e-12|
|Gender         |  1|      206|       39510|             31838| 8.85e-47|
|age            |  1|     1788|       39509|             30050| 0.00e+00|
|Race.Ethnicity |  4|      122|       39505|             29927| 1.62e-25|
|BMI_cat:Stress |  5|        4|       39500|             29923| 5.13e-01|
|BMI_cat:Gender |  5|       19|       39495|             29905| 2.29e-03|

``` r
#adding in neighborhood
glm(Type2Diabetes~BMI_cat+Stress+Stress:BMI_cat+Gender+BMI_cat:Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -7.44|     0.779|     -9.55| 1.27e-21|
|BMI_catNormal                     |     1.51|     0.778|      1.94| 5.25e-02|
|BMI_catOverweight                 |     2.19|     0.776|      2.82| 4.81e-03|
|BMI_catClass I Obese              |     2.78|     0.776|      3.58| 3.40e-04|
|BMI_catClass II Obese             |     3.27|     0.777|      4.21| 2.51e-05|
|BMI_catClass III Obese            |     3.76|     0.777|      4.84| 1.30e-06|
|StressHigh                        |     1.03|     0.828|      1.24| 2.14e-01|
|GenderM                           |     0.51|     0.748|      0.69| 4.93e-01|
|age                               |     0.05|     0.001|     39.26| 0.00e+00|
|Race.EthnicityAsian               |     0.76|     0.144|      5.27| 1.34e-07|
|Race.EthnicityBlack               |     0.47|     0.069|      6.80| 1.02e-11|
|Race.EthnicityHispanic/Latino     |     0.40|     0.112|      3.56| 3.76e-04|
|Race.EthnicityOther               |     0.00|     0.089|      0.05| 9.60e-01|
|disadvantage13_17_qrtl            |     0.15|     0.015|      9.49| 2.37e-21|
|BMI_catNormal:StressHigh          |    -0.76|     0.833|     -0.91| 3.63e-01|
|BMI_catOverweight:StressHigh      |    -0.83|     0.831|     -1.00| 3.18e-01|
|BMI_catClass I Obese:StressHigh   |    -0.71|     0.830|     -0.86| 3.91e-01|
|BMI_catClass II Obese:StressHigh  |    -0.69|     0.832|     -0.84| 4.04e-01|
|BMI_catClass III Obese:StressHigh |    -0.72|     0.832|     -0.87| 3.85e-01|
|BMI_catNormal:GenderM             |     0.08|     0.754|      0.11| 9.12e-01|
|BMI_catOverweight:GenderM         |    -0.24|     0.751|     -0.32| 7.48e-01|
|BMI_catClass I Obese:GenderM      |    -0.25|     0.751|     -0.33| 7.42e-01|
|BMI_catClass II Obese:GenderM     |    -0.28|     0.752|     -0.37| 7.08e-01|
|BMI_catClass III Obese:GenderM    |    -0.36|     0.753|     -0.47| 6.36e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates

|term                   | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                   | NA|       NA|       36356|             31555|       NA|
|BMI_cat                |  5|     1854|       36351|             29702| 0.00e+00|
|Stress                 |  1|       49|       36350|             29653| 3.06e-12|
|Gender                 |  1|      190|       36349|             29463| 3.73e-43|
|age                    |  1|     1651|       36348|             27812| 0.00e+00|
|Race.Ethnicity         |  4|      118|       36344|             27695| 1.70e-24|
|disadvantage13_17_qrtl |  1|       91|       36343|             27603| 1.25e-21|
|BMI_cat:Stress         |  5|        4|       36338|             27599| 5.70e-01|
|BMI_cat:Gender         |  5|       15|       36333|             27584| 8.44e-03|

### Diabetes Rates by Quartiles


``` r
with(combined.data, table(Type2Diabetes,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.bmi.stress.quartile.counts

kable(diabetes.bmi.stress.quartile.counts, caption="Diabetes Rates by BMI and Stress Quartile")
```



Table: Diabetes Rates by BMI and Stress Quartile

|BMI_cat.obese |Stress.quartile |Gender | NonDiabetes| Diabetes| Total| Percent|
|:-------------|:---------------|:------|-----------:|--------:|-----:|-------:|
|Underweight   |Q1              |F      |          91|        3|    94|    3.19|
|Normal        |Q1              |F      |        2745|      119|  2864|    4.16|
|Overweight    |Q1              |F      |        2515|      236|  2751|    8.58|
|Obese         |Q1              |F      |        3158|      744|  3902|   19.07|
|Underweight   |Q2              |F      |         123|        0|   123|    0.00|
|Normal        |Q2              |F      |        2086|      116|  2202|    5.27|
|Overweight    |Q2              |F      |        2016|      223|  2239|    9.96|
|Obese         |Q2              |F      |        2772|      832|  3604|   23.09|
|Underweight   |Q3              |F      |          37|        3|    40|    7.50|
|Normal        |Q3              |F      |         624|       27|   651|    4.15|
|Overweight    |Q3              |F      |         602|       80|   682|   11.73|
|Obese         |Q3              |F      |         949|      344|  1293|   26.61|
|Underweight   |Q4              |F      |           5|        0|     5|    0.00|
|Normal        |Q4              |F      |          68|        8|    76|   10.53|
|Overweight    |Q4              |F      |          64|        8|    72|   11.11|
|Obese         |Q4              |F      |         118|       34|   152|   22.37|
|Underweight   |Q1              |M      |          46|        0|    46|    0.00|
|Normal        |Q1              |M      |        1820|      167|  1987|    8.40|
|Overweight    |Q1              |M      |        3256|      490|  3746|   13.08|
|Obese         |Q1              |M      |        2929|      944|  3873|   24.37|
|Underweight   |Q2              |M      |          54|        2|    56|    3.57|
|Normal        |Q2              |M      |        1333|      134|  1467|    9.13|
|Overweight    |Q2              |M      |        2266|      352|  2618|   13.45|
|Obese         |Q2              |M      |        2168|      840|  3008|   27.93|
|Underweight   |Q3              |M      |          17|        1|    18|    5.56|
|Normal        |Q3              |M      |         338|       37|   375|    9.87|
|Overweight    |Q3              |M      |         462|       89|   551|   16.15|
|Obese         |Q3              |M      |         581|      249|   830|   30.00|
|Underweight   |Q4              |M      |           4|        0|     4|    0.00|
|Normal        |Q4              |M      |          38|        9|    47|   19.15|
|Overweight    |Q4              |M      |          43|       15|    58|   25.86|
|Obese         |Q4              |M      |          57|       27|    84|   32.14|

``` r
ggplot(diabetes.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Quartiles of Stress",
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.15,0.75))
```

![](figures/type2-diabetes-BMI-stress-quartile-1.png)<!-- -->

## Diabetes Rates by Normal Obesity and Stress


``` r
#calculating diabetes rates by bmi category, stress and gender
with(combined.data, table(Type2Diabetes,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=Type2Diabetes,
              values_from = Freq) %>%
  rename(Diabetes=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=Diabetes+NonDiabetes) %>%
  mutate(Percent=Diabetes/Total*100) -> diabetes.bmi.stress.gender.counts

kable(diabetes.bmi.stress.gender.counts, caption="Diabetes Rates by BMI and Stress")
```



Table: Diabetes Rates by BMI and Stress

|BMI_cat.obese |Stress |Gender | NonDiabetes| Diabetes| Total| Percent|
|:-------------|:------|:------|-----------:|--------:|-----:|-------:|
|Underweight   |Low    |F      |         116|        3|   119|    2.52|
|Normal        |Low    |F      |        3283|      140|  3423|    4.09|
|Overweight    |Low    |F      |        2995|      283|  3278|    8.63|
|Obese         |Low    |F      |        3803|      911|  4714|   19.32|
|Underweight   |High   |F      |         140|        3|   143|    2.10|
|Normal        |High   |F      |        2240|      130|  2370|    5.49|
|Overweight    |High   |F      |        2202|      264|  2466|   10.71|
|Obese         |High   |F      |        3194|     1043|  4237|   24.62|
|Underweight   |Low    |M      |          58|        0|    58|    0.00|
|Normal        |Low    |M      |        2118|      196|  2314|    8.47|
|Overweight    |Low    |M      |        3759|      575|  4334|   13.27|
|Obese         |Low    |M      |        3448|     1121|  4569|   24.54|
|Underweight   |High   |M      |          63|        3|    66|    4.54|
|Normal        |High   |M      |        1411|      151|  1562|    9.67|
|Overweight    |High   |M      |        2268|      371|  2639|   14.06|
|Obese         |High   |M      |        2287|      939|  3226|   29.11|

``` r
ggplot(diabetes.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Prevalence of Type 2 Diabetes",
       title="Gender",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/type2-diabetes-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obesity Categories

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(Type2Diabetes~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -3.74|     0.337|    -11.07| 1.68e-28|
|BMI_cat.obeseNormal     |     1.05|     0.340|      3.09| 2.02e-03|
|BMI_cat.obeseOverweight |     1.72|     0.338|      5.08| 3.85e-07|
|BMI_cat.obeseObese      |     2.58|     0.338|      7.64| 2.16e-14|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, 

|term          | df| deviance| df.residual| residual.deviance| p.value|
|:-------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL          | NA|       NA|       39517|             34113|      NA|
|BMI_cat.obese |  3|     1793|       39514|             32320|       0|

``` r
#adding in stress as a modifier
glm(Type2Diabetes~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -4.06|     0.582|     -6.97| 3.07e-12|
|BMI_cat.obeseNormal                |     1.28|     0.585|      2.19| 2.82e-02|
|BMI_cat.obeseOverweight            |     2.00|     0.583|      3.42| 6.18e-04|
|BMI_cat.obeseObese                 |     2.79|     0.583|      4.78| 1.71e-06|
|StressHigh                         |     0.54|     0.715|      0.75| 4.51e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.33|     0.719|     -0.45| 6.50e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.43|     0.717|     -0.60| 5.51e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.28|     0.715|     -0.40| 6.91e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       39517|             34113|       NA|
|BMI_cat.obese        |  3|     1793|       39514|             32320| 0.00e+00|
|Stress               |  1|       55|       39513|             32265| 9.53e-14|
|BMI_cat.obese:Stress |  3|        5|       39510|             32260| 1.83e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(Type2Diabetes~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+BMI_cat.obese:Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covariates", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covariates

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -6.36|     0.636|    -10.00| 1.51e-23|
|BMI_cat.obeseNormal                |     1.01|     0.637|      1.58| 1.13e-01|
|BMI_cat.obeseOverweight            |     1.73|     0.635|      2.72| 6.43e-03|
|BMI_cat.obeseObese                 |     2.73|     0.633|      4.31| 1.60e-05|
|StressHigh                         |     0.59|     0.719|      0.82| 4.14e-01|
|GenderM                            |     0.29|     0.721|      0.40| 6.91e-01|
|age                                |     0.04|     0.001|     38.21| 0.00e+00|
|BMI_cat.obeseNormal:StressHigh     |    -0.29|     0.724|     -0.41| 6.85e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.38|     0.721|     -0.53| 6.00e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.23|     0.720|     -0.32| 7.53e-01|
|BMI_cat.obeseNormal:GenderM        |     0.33|     0.726|      0.45| 6.50e-01|
|BMI_cat.obeseOverweight:GenderM    |    -0.02|     0.724|     -0.02| 9.80e-01|
|BMI_cat.obeseObese:GenderM         |    -0.20|     0.722|     -0.28| 7.83e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covariate", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covariate

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       39517|             34113|       NA|
|BMI_cat.obese        |  3|     1793|       39514|             32320| 0.00e+00|
|Stress               |  1|       55|       39513|             32265| 9.53e-14|
|Gender               |  1|      153|       39512|             32112| 3.93e-35|
|age                  |  1|     1647|       39511|             30464| 0.00e+00|
|BMI_cat.obese:Stress |  3|        6|       39508|             30458| 1.08e-01|
|BMI_cat.obese:Gender |  3|       34|       39505|             30424| 1.64e-07|

``` r
#adding in race and ethnicity
glm(Type2Diabetes~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+BMI_cat.obese:Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -6.49|     0.637|    -10.20| 1.93e-24|
|BMI_cat.obeseNormal                |     1.00|     0.637|      1.57| 1.16e-01|
|BMI_cat.obeseOverweight            |     1.72|     0.635|      2.71| 6.72e-03|
|BMI_cat.obeseObese                 |     2.72|     0.634|      4.29| 1.80e-05|
|StressHigh                         |     0.59|     0.719|      0.82| 4.11e-01|
|GenderM                            |     0.30|     0.722|      0.42| 6.76e-01|
|age                                |     0.04|     0.001|     39.08| 0.00e+00|
|Race.EthnicityAsian                |     0.65|     0.138|      4.72| 2.35e-06|
|Race.EthnicityBlack                |     0.65|     0.063|     10.37| 3.43e-25|
|Race.EthnicityHispanic/Latino      |     0.37|     0.107|      3.43| 6.01e-04|
|Race.EthnicityOther                |     0.05|     0.084|      0.54| 5.92e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.30|     0.724|     -0.41| 6.79e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.39|     0.721|     -0.54| 5.87e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.23|     0.720|     -0.33| 7.44e-01|
|BMI_cat.obeseNormal:GenderM        |     0.31|     0.727|      0.43| 6.70e-01|
|BMI_cat.obeseOverweight:GenderM    |    -0.03|     0.724|     -0.04| 9.71e-01|
|BMI_cat.obeseObese:GenderM         |    -0.20|     0.723|     -0.28| 7.81e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       39517|             34113|       NA|
|BMI_cat.obese        |  3|     1793|       39514|             32320| 0.00e+00|
|Stress               |  1|       55|       39513|             32265| 9.53e-14|
|Gender               |  1|      153|       39512|             32112| 3.93e-35|
|age                  |  1|     1647|       39511|             30464| 0.00e+00|
|Race.Ethnicity       |  4|      126|       39507|             30338| 2.35e-26|
|BMI_cat.obese:Stress |  3|        6|       39504|             30332| 9.34e-02|
|BMI_cat.obese:Gender |  3|       32|       39501|             30300| 5.32e-07|

``` r
glm(Type2Diabetes~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+BMI_cat.obese:Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -7.32|     0.778|     -9.41| 5.04e-21|
|BMI_cat.obeseNormal                |     1.50|     0.778|      1.93| 5.32e-02|
|BMI_cat.obeseOverweight            |     2.18|     0.776|      2.81| 4.93e-03|
|BMI_cat.obeseObese                 |     3.17|     0.775|      4.10| 4.20e-05|
|StressHigh                         |     1.02|     0.828|      1.23| 2.18e-01|
|GenderM                            |     0.50|     0.748|      0.67| 5.06e-01|
|age                                |     0.04|     0.001|     38.11| 0.00e+00|
|Race.EthnicityAsian                |     0.67|     0.144|      4.68| 2.84e-06|
|Race.EthnicityBlack                |     0.48|     0.068|      7.05| 1.83e-12|
|Race.EthnicityHispanic/Latino      |     0.36|     0.111|      3.27| 1.09e-03|
|Race.EthnicityOther                |     0.02|     0.088|      0.18| 8.58e-01|
|disadvantage13_17_qrtl             |     0.16|     0.015|     10.45| 1.44e-25|
|BMI_cat.obeseNormal:StressHigh     |    -0.75|     0.833|     -0.91| 3.65e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.83|     0.830|     -0.99| 3.20e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.69|     0.829|     -0.83| 4.08e-01|
|BMI_cat.obeseNormal:GenderM        |     0.10|     0.753|      0.13| 8.93e-01|
|BMI_cat.obeseOverweight:GenderM    |    -0.22|     0.750|     -0.29| 7.71e-01|
|BMI_cat.obeseObese:GenderM         |    -0.38|     0.749|     -0.51| 6.09e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender, race and neighborhood as covariates

|term                   | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                   | NA|       NA|       36356|             31555|       NA|
|BMI_cat.obese          |  3|     1637|       36353|             29919| 0.00e+00|
|Stress                 |  1|       56|       36352|             29863| 6.92e-14|
|Gender                 |  1|      140|       36351|             29723| 2.69e-32|
|age                    |  1|     1520|       36350|             28202| 0.00e+00|
|Race.Ethnicity         |  4|      121|       36346|             28082| 3.83e-25|
|disadvantage13_17_qrtl |  1|      112|       36345|             27970| 4.42e-26|
|BMI_cat.obese:Stress   |  3|        5|       36342|             27965| 1.41e-01|
|BMI_cat.obese:Gender   |  3|       27|       36339|             27938| 6.91e-06|


## Logistic Regressions for Obese/Non-Obese - Stress as Linear Covariate

Ran a series of logistic regressions using obese/non-obese as the categorization, but now using stress as a linear covariate


``` r
glm(Type2Diabetes~BMI_cat.Ob.NonOb+Stress_d1+Stress_d1:BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+BMI_cat.Ob.NonOb:Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with continuous stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with continuous stress as a modifier

|term                            | estimate| std.error| statistic|  p.value|
|:-------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                     |    -5.59|     0.095|    -58.60| 0.00e+00|
|BMI_cat.Ob.NonObObese           |     1.28|     0.068|     18.74| 2.25e-78|
|Stress_d1                       |     0.04|     0.007|      5.77| 7.87e-09|
|GenderM                         |     0.46|     0.050|      9.26| 2.03e-20|
|age                             |     0.04|     0.001|     38.93| 0.00e+00|
|Race.EthnicityAsian             |     0.63|     0.143|      4.41| 1.05e-05|
|Race.EthnicityBlack             |     0.50|     0.068|      7.32| 2.42e-13|
|Race.EthnicityHispanic/Latino   |     0.35|     0.111|      3.20| 1.39e-03|
|Race.EthnicityOther             |     0.02|     0.088|      0.17| 8.63e-01|
|disadvantage13_17_qrtl          |     0.15|     0.015|     10.13| 4.11e-24|
|BMI_cat.Ob.NonObObese:Stress_d1 |     0.01|     0.009|      1.21| 2.28e-01|
|BMI_cat.Ob.NonObObese:GenderM   |    -0.34|     0.063|     -5.39| 7.12e-08|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with continuous stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with continuous stress as a modifier

|term                       | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                       | NA|       NA|       36356|             31555|       NA|
|BMI_cat.Ob.NonOb           |  1|     1444|       36355|             30111| 0.00e+00|
|Stress_d1                  |  1|       48|       36354|             30063| 4.06e-12|
|Gender                     |  1|      172|       36353|             29891| 2.22e-39|
|age                        |  1|     1609|       36352|             28282| 0.00e+00|
|Race.Ethnicity             |  4|      122|       36348|             28159| 1.85e-25|
|disadvantage13_17_qrtl     |  1|      104|       36347|             28055| 1.66e-24|
|BMI_cat.Ob.NonOb:Stress_d1 |  1|        3|       36346|             28052| 1.06e-01|
|BMI_cat.Ob.NonOb:Gender    |  1|       29|       36345|             28023| 6.49e-08|

## Logistic Regressions for Obese/Non-Obese - Stress as Discrete Covariate

Ran a series of logistic regressions using obese/non-obese as the categorization, but now using stress as a non-linear discrete covariate


``` r
glm(Type2Diabetes~BMI_cat.Ob.NonOb+as.factor(Stress_d1)+as.factor(Stress_d1):BMI_cat.Ob.NonOb+Gender+BMI_cat.Ob.NonOb:Gender+Gender:BMI_cat.Ob.NonOb+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier

|term                                         | estimate| std.error| statistic|  p.value|
|:--------------------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                                  |    -5.49|     0.110|    -49.91| 0.00e+00|
|BMI_cat.Ob.NonObObese                        |     1.26|     0.100|     12.62| 1.71e-36|
|as.factor(Stress_d1)1                        |    -0.12|     0.105|     -1.13| 2.59e-01|
|as.factor(Stress_d1)2                        |    -0.01|     0.105|     -0.06| 9.54e-01|
|as.factor(Stress_d1)3                        |    -0.06|     0.116|     -0.48| 6.31e-01|
|as.factor(Stress_d1)4                        |     0.08|     0.104|      0.81| 4.18e-01|
|as.factor(Stress_d1)5                        |     0.06|     0.108|      0.55| 5.80e-01|
|as.factor(Stress_d1)6                        |     0.07|     0.109|      0.64| 5.23e-01|
|as.factor(Stress_d1)7                        |     0.24|     0.108|      2.21| 2.73e-02|
|as.factor(Stress_d1)8                        |     0.10|     0.096|      0.99| 3.20e-01|
|as.factor(Stress_d1)9                        |     0.19|     0.133|      1.43| 1.53e-01|
|as.factor(Stress_d1)10                       |     0.49|     0.147|      3.34| 8.42e-04|
|as.factor(Stress_d1)11                       |     0.24|     0.208|      1.17| 2.41e-01|
|as.factor(Stress_d1)12                       |     0.67|     0.228|      2.94| 3.27e-03|
|as.factor(Stress_d1)13                       |     0.97|     0.273|      3.54| 3.95e-04|
|as.factor(Stress_d1)14                       |     1.50|     0.314|      4.78| 1.75e-06|
|as.factor(Stress_d1)15                       |     0.61|     0.628|      0.98| 3.29e-01|
|as.factor(Stress_d1)16                       |     0.90|     0.645|      1.40| 1.63e-01|
|GenderM                                      |     0.46|     0.050|      9.30| 1.41e-20|
|age                                          |     0.04|     0.001|     38.96| 0.00e+00|
|Race.EthnicityAsian                          |     0.64|     0.143|      4.47| 7.81e-06|
|Race.EthnicityBlack                          |     0.51|     0.068|      7.42| 1.20e-13|
|Race.EthnicityHispanic/Latino                |     0.36|     0.111|      3.22| 1.27e-03|
|Race.EthnicityOther                          |     0.02|     0.088|      0.22| 8.28e-01|
|disadvantage13_17_qrtl                       |     0.15|     0.015|      9.99| 1.67e-23|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)1  |     0.04|     0.138|      0.28| 7.81e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)2  |     0.04|     0.139|      0.29| 7.73e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)3  |     0.16|     0.149|      1.09| 2.74e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)4  |    -0.11|     0.137|     -0.79| 4.29e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)5  |     0.08|     0.140|      0.57| 5.70e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)6  |     0.20|     0.140|      1.42| 1.56e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)7  |     0.13|     0.140|      0.93| 3.52e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)8  |     0.14|     0.124|      1.13| 2.58e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)9  |     0.28|     0.165|      1.72| 8.60e-02|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)10 |     0.13|     0.187|      0.67| 5.00e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)11 |     0.29|     0.249|      1.16| 2.45e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)12 |     0.02|     0.286|      0.07| 9.48e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)13 |    -0.24|     0.359|     -0.68| 4.96e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)14 |    -1.18|     0.466|     -2.53| 1.16e-02|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)15 |     0.05|     0.720|      0.06| 9.49e-01|
|BMI_cat.Ob.NonObObese:as.factor(Stress_d1)16 |    -0.37|     0.843|     -0.44| 6.60e-01|
|BMI_cat.Ob.NonObObese:GenderM                |    -0.34|     0.063|     -5.41| 6.34e-08|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier

|term                                  | df| deviance| df.residual| residual.deviance|  p.value|
|:-------------------------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                                  | NA|       NA|       36356|             31555|       NA|
|BMI_cat.Ob.NonOb                      |  1|     1444|       36355|             30111| 0.00e+00|
|as.factor(Stress_d1)                  | 16|       74|       36339|             30037| 1.96e-09|
|Gender                                |  1|      172|       36338|             29866| 3.31e-39|
|age                                   |  1|     1615|       36337|             28251| 0.00e+00|
|Race.Ethnicity                        |  4|      123|       36333|             28128| 1.02e-25|
|disadvantage13_17_qrtl                |  1|      102|       36332|             28025| 4.52e-24|
|BMI_cat.Ob.NonOb:as.factor(Stress_d1) | 16|       20|       36316|             28005| 2.29e-01|
|BMI_cat.Ob.NonOb:Gender               |  1|       29|       36315|             27976| 5.77e-08|


## Logistic Regressions for Obese/Non-Obese - Stress as Quartile

Ran a series of logistic regressions using obese/non-obese as the categorization, but now using stress as a quartile.


``` r
glm(Type2Diabetes~BMI_cat.Ob.NonOb+as.factor(Stress.quartile)+as.factor(Stress.quartile):BMI_cat.Ob.NonOb+Gender+Gender:BMI_cat.Ob.NonOb+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier

|term                                               | estimate| std.error| statistic|  p.value|
|:--------------------------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                                        |    -5.50|     0.091|    -60.24| 0.00e+00|
|BMI_cat.Ob.NonObObese                              |     1.28|     0.059|     21.51| 0.00e+00|
|as.factor(Stress.quartile)Q2                       |     0.13|     0.053|      2.43| 1.50e-02|
|as.factor(Stress.quartile)Q3                       |     0.35|     0.082|      4.33| 1.48e-05|
|as.factor(Stress.quartile)Q4                       |     1.11|     0.185|      5.99| 2.13e-09|
|GenderM                                            |     0.46|     0.050|      9.28| 1.70e-20|
|age                                                |     0.04|     0.001|     38.95| 0.00e+00|
|Race.EthnicityAsian                                |     0.65|     0.143|      4.51| 6.52e-06|
|Race.EthnicityBlack                                |     0.51|     0.068|      7.42| 1.20e-13|
|Race.EthnicityHispanic/Latino                      |     0.36|     0.111|      3.24| 1.20e-03|
|Race.EthnicityOther                                |     0.02|     0.088|      0.22| 8.23e-01|
|disadvantage13_17_qrtl                             |     0.15|     0.015|     10.09| 5.90e-24|
|BMI_cat.Ob.NonObObese:as.factor(Stress.quartile)Q2 |     0.12|     0.068|      1.73| 8.43e-02|
|BMI_cat.Ob.NonObObese:as.factor(Stress.quartile)Q3 |     0.18|     0.101|      1.81| 7.01e-02|
|BMI_cat.Ob.NonObObese:as.factor(Stress.quartile)Q4 |    -0.52|     0.245|     -2.10| 3.54e-02|
|BMI_cat.Ob.NonObObese:GenderM                      |    -0.34|     0.063|     -5.43| 5.73e-08|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with discrete stress as a modifier

|term                                        | df| deviance| df.residual| residual.deviance|  p.value|
|:-------------------------------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                                        | NA|       NA|       36356|             31555|       NA|
|BMI_cat.Ob.NonOb                            |  1|     1444|       36355|             30111| 0.00e+00|
|as.factor(Stress.quartile)                  |  3|       55|       36352|             30056| 7.11e-12|
|Gender                                      |  1|      173|       36351|             29884| 1.89e-39|
|age                                         |  1|     1610|       36350|             28274| 0.00e+00|
|Race.Ethnicity                              |  4|      125|       36346|             28149| 5.47e-26|
|disadvantage13_17_qrtl                      |  1|      104|       36345|             28045| 1.88e-24|
|BMI_cat.Ob.NonOb:as.factor(Stress.quartile) |  3|       11|       36342|             28034| 9.33e-03|
|BMI_cat.Ob.NonOb:Gender                     |  1|       30|       36341|             28004| 5.21e-08|

## Logistic Regressions for BMI as a Continuous Variable

Ran a series of logistic regressions using BMI as a linear covariate


``` r
glm(Type2Diabetes~BMI+Stress+Stress:BMI+Gender+Gender:BMI+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of BMI as a continuous variable on diabetes.", digits =c(0,2,3,2,99))
```



Table: Logistic regression of BMI as a continuous variable on diabetes.

|term                          | estimate| std.error| statistic|  p.value|
|:-----------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                   |    -7.61|     0.142|    -53.47| 0.00e+00|
|BMI                           |     0.09|     0.003|     25.73| 0.00e+00|
|StressHigh                    |     0.14|     0.135|      1.05| 2.91e-01|
|GenderM                       |     0.33|     0.137|      2.43| 1.49e-02|
|age                           |     0.05|     0.001|     40.04| 0.00e+00|
|Race.EthnicityAsian           |     0.73|     0.143|      5.13| 2.91e-07|
|Race.EthnicityBlack           |     0.49|     0.069|      7.05| 1.78e-12|
|Race.EthnicityHispanic/Latino |     0.40|     0.112|      3.54| 4.01e-04|
|Race.EthnicityOther           |     0.01|     0.089|      0.07| 9.46e-01|
|disadvantage13_17_qrtl        |     0.14|     0.015|      9.22| 3.00e-20|
|BMI:StressHigh                |     0.00|     0.004|      1.08| 2.79e-01|
|BMI:GenderM                   |     0.00|     0.004|     -0.18| 8.57e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of BMI as a continuous variable on diabetes.", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of BMI as a continuous variable on diabetes.

|term                   | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                   | NA|       NA|       36356|             31555|       NA|
|BMI                    |  1|     1697|       36355|             29858| 0.00e+00|
|Stress                 |  1|       46|       36354|             29813| 1.38e-11|
|Gender                 |  1|      228|       36353|             29584| 1.47e-51|
|age                    |  1|     1744|       36352|             27841| 0.00e+00|
|Race.Ethnicity         |  4|      118|       36348|             27723| 1.69e-24|
|disadvantage13_17_qrtl |  1|       84|       36347|             27639| 4.07e-20|
|BMI:Stress             |  1|        1|       36346|             27638| 2.75e-01|
|BMI:Gender             |  1|        0|       36345|             27637| 8.57e-01|


# Summary of Covariates

Stratified data by stress and obesity status and summarized data


``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb) %>%
  count %>%
  knitr::kable(caption="Number of participants by group")
```



Table: Number of participants by group

|Stress |BMI_cat.Ob.NonOb |     n|
|:------|:----------------|-----:|
|Low    |Non-Obese        | 13526|
|Low    |Obese            |  9283|
|High   |Non-Obese        |  9246|
|High   |Obese            |  7463|

``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb,Gender) %>%
  count %>%
    filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  knitr::kable(caption="Number of participants by group and gender")
```



Table: Number of participants by group and gender

|Stress |BMI_cat.Ob.NonOb |Gender |    n|
|:------|:----------------|:------|----:|
|Low    |Non-Obese        |F      | 6820|
|Low    |Non-Obese        |M      | 6706|
|Low    |Obese            |F      | 4714|
|Low    |Obese            |M      | 4569|
|High   |Non-Obese        |F      | 4979|
|High   |Non-Obese        |M      | 4267|
|High   |Obese            |F      | 4237|
|High   |Obese            |M      | 3226|

``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb,Race.Ethnicity) %>%
  count %>%
    filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  knitr::kable(caption="Number of participants by group and race/ethnicity")
```



Table: Number of participants by group and race/ethnicity

|Stress |BMI_cat.Ob.NonOb |Race.Ethnicity  |     n|
|:------|:----------------|:---------------|-----:|
|Low    |Non-Obese        |White           | 12151|
|Low    |Non-Obese        |Asian           |   306|
|Low    |Non-Obese        |Black           |   393|
|Low    |Non-Obese        |Hispanic/Latino |   243|
|Low    |Non-Obese        |Other           |   433|
|Low    |Obese            |White           |  8273|
|Low    |Obese            |Asian           |    43|
|Low    |Obese            |Black           |   483|
|Low    |Obese            |Hispanic/Latino |   186|
|Low    |Obese            |Other           |   298|
|High   |Non-Obese        |White           |  8182|
|High   |Non-Obese        |Asian           |   185|
|High   |Non-Obese        |Black           |   389|
|High   |Non-Obese        |Hispanic/Latino |   187|
|High   |Non-Obese        |Other           |   303|
|High   |Obese            |White           |  6556|
|High   |Obese            |Asian           |    42|
|High   |Obese            |Black           |   469|
|High   |Obese            |Hispanic/Latino |   160|
|High   |Obese            |Other           |   236|

``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb) %>%
    filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  summarize_at(c('BMI','age','Stress_d1'), list(mean=~mean(.x,na.rm=T),
                                    sd=~sd(.x,na.rm=T),
                                    n=~length(.x)))%>%
  knitr::kable(caption="Average BMI, stress and age of participants by group")
```



Table: Average BMI, stress and age of participants by group

|Stress |BMI_cat.Ob.NonOb | BMI_mean| age_mean| Stress_d1_mean| BMI_sd| age_sd| Stress_d1_sd| BMI_n| age_n| Stress_d1_n|
|:------|:----------------|--------:|--------:|--------------:|------:|------:|------------:|-----:|-----:|-----------:|
|Low    |Non-Obese        |     25.2|     53.1|           2.33|   3.00|   17.6|         1.74| 13526| 13526|       13526|
|Low    |Obese            |     36.1|     54.6|           2.44|   5.97|   14.7|         1.75|  9283|  9283|        9283|
|High   |Non-Obese        |     25.1|     51.1|           8.04|   3.15|   17.7|         1.78|  9246|  9246|        9246|
|High   |Obese            |     36.7|     52.6|           8.16|   6.24|   14.7|         1.85|  7463|  7463|        7463|

``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb) %>%
  summarize_at(c('BMI','age','Stress_d1'), list(mean=~mean(.x,na.rm=T),
                                    sd=~sd(.x,na.rm=T),
                                    n=~length(.x)))%>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  knitr::kable(caption="Average BMI,stress and age of participants by group,complete cases")
```



Table: Average BMI,stress and age of participants by group,complete cases

|Stress |BMI_cat.Ob.NonOb | BMI_mean| age_mean| Stress_d1_mean| BMI_sd| age_sd| Stress_d1_sd| BMI_n| age_n| Stress_d1_n|
|:------|:----------------|--------:|--------:|--------------:|------:|------:|------------:|-----:|-----:|-----------:|
|Low    |Non-Obese        |     25.2|     53.1|           2.33|   3.00|   17.6|         1.74| 13526| 13526|       13526|
|Low    |Obese            |     36.1|     54.6|           2.44|   5.97|   14.7|         1.75|  9283|  9283|        9283|
|High   |Non-Obese        |     25.1|     51.1|           8.04|   3.15|   17.7|         1.78|  9246|  9246|        9246|
|High   |Obese            |     36.7|     52.6|           8.16|   6.24|   14.7|         1.85|  7463|  7463|        7463|


# CSV Output


``` r
# Writes multivariate_data.csv: BMI×Stress interaction term (BMI_cat.Ob.NonObObese:StressHigh)
# across the 5 stepwise models for Type 2 Diabetes.
# Models are re-specified here explicitly because obesity.glm* variables are overwritten
# by later sensitivity analysis chunks.
library(purrr)

stepwise.models <- list(
  "T2D ~ Obesity * Stress" =
    glm(Type2Diabetes ~ BMI_cat.Ob.NonOb + Stress + Stress:BMI_cat.Ob.NonOb,
        family = "binomial", data = combined.data),
  "Model 1 + Age" =
    glm(Type2Diabetes ~ BMI_cat.Ob.NonOb + Stress + Stress:BMI_cat.Ob.NonOb + age,
        family = "binomial", data = combined.data),
  "Model 2 + Gender * Obesity" =
    glm(Type2Diabetes ~ BMI_cat.Ob.NonOb + Stress + Stress:BMI_cat.Ob.NonOb + Gender + BMI_cat.Ob.NonOb:Gender + age,
        family = "binomial", data = combined.data),
  "Model 3 + Race/Ethnicity" =
    glm(Type2Diabetes ~ BMI_cat.Ob.NonOb + Stress + Stress:BMI_cat.Ob.NonOb + Gender + BMI_cat.Ob.NonOb:Gender + age + Race.Ethnicity,
        family = "binomial", data = combined.data),
  "Model 4 + SES" =
    glm(Type2Diabetes ~ BMI_cat.Ob.NonOb + Stress + Stress:BMI_cat.Ob.NonOb + Gender + BMI_cat.Ob.NonOb:Gender + age + Race.Ethnicity + disadvantage13_17_qrtl,
        family = "binomial", data = combined.data)
)

multivariate.results <- imap_dfr(stepwise.models, function(model, name) {
  model %>%
    tidy() %>%
    filter(term == "BMI_cat.Ob.NonObObese:StressHigh") %>%
    select(estimate, std.error, p.value) %>%
    mutate(Model = name)
}) %>%
  select(Model, beta = estimate, se = std.error, `p-value` = p.value)

write_csv(multivariate.results, "multivariate_data.csv")
kable(multivariate.results,
      caption = "Obesity×Stress interaction term (BMI_cat.Ob.NonObObese:StressHigh) across stepwise models for Type 2 Diabetes",
      digits = c(0, 3, 3, 3))
```



Table: Obesity×Stress interaction term (BMI_cat.Ob.NonObObese:StressHigh) across stepwise models for Type 2 Diabetes

|Model                      |  beta|    se| p-value|
|:--------------------------|-----:|-----:|-------:|
|T2D ~ Obesity * Stress     | 0.123| 0.059|   0.036|
|Model 1 + Age              | 0.146| 0.060|   0.015|
|Model 2 + Gender * Obesity | 0.131| 0.060|   0.030|
|Model 3 + Race/Ethnicity   | 0.134| 0.060|   0.027|
|Model 4 + SES              | 0.124| 0.063|   0.049|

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
## [1] purrr_1.0.2   ggplot2_3.5.1 forcats_1.0.0 broom_1.0.12  tidyr_1.3.1  
## [6] dplyr_1.2.0   readr_2.1.5   knitr_1.48   
## 
## loaded via a namespace (and not attached):
##  [1] bit_4.0.5         gtable_0.3.6      jsonlite_1.8.8    highr_0.11       
##  [5] compiler_4.4.3    crayon_1.5.3      tidyselect_1.2.1  stringr_1.5.1    
##  [9] parallel_4.4.3    jquerylib_0.1.4   scales_1.3.0      yaml_2.3.9       
## [13] fastmap_1.2.0     R6_2.5.1          labeling_0.4.3    generics_0.1.3   
## [17] backports_1.5.0   tibble_3.2.1      munsell_0.5.1     bslib_0.7.0      
## [21] pillar_1.9.0      tzdb_0.4.0        rlang_1.1.7       utf8_1.2.4       
## [25] stringi_1.8.4     cachem_1.1.0      xfun_0.45         sass_0.4.9       
## [29] bit64_4.0.5       cli_3.6.3         withr_3.0.0       magrittr_2.0.3   
## [33] grid_4.4.3        digest_0.6.36     vroom_1.6.5       hms_1.1.3        
## [37] lifecycle_1.0.5   vctrs_0.7.1       evaluate_0.24.0   glue_1.8.0       
## [41] farver_2.1.2      colorspace_2.1-0  fansi_1.0.6       rmarkdown_2.27   
## [45] tools_4.4.3       pkgconfig_2.0.3   htmltools_0.5.8.1
```
