---
title: "Association of Obesity and Stress with Cardiac Congestive Heart Failure"
author: "Dave Bridges"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
editor: visual
---

## Purpose

To test the effect modification of obesity on the stress-chf relationships.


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
library(knitr)

input.file <- 'data-combined.csv'
combined.data <- read_csv(input.file, na="-99")%>%
  filter(!(is.na(CongestiveHeartFailure))) %>%
  filter(!(is.na(Stress))) %>%
  filter(Stress!="NA")
```

```
## Rows: 39518 Columns: 43
```

```
## ── Column specification ────────────────────────────────────────────────────────
## Delimiter: ","
## chr  (22): DeID_PatientID, Gender, DeID_Survey_Date, DeID_EncounterID, DeID_...
## dbl  (20): age, Stress_d1, Survey.Year, CardiacArrhythmias, ChronicPulmonary...
## dttm  (1): Survey.Date
## 
## ℹ Use `spec()` to retrieve the full column specification for this data.
## ℹ Specify the column types or set `show_col_types = FALSE` to quiet this message.
```

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:49:46 2026. This dataset has 36650 values.


``` r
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
  mutate(Stress=relevel(as.factor(High.Stress),ref="Low"))  #set low as reference value
```

# Congestive Heart Failure Rates by BMI

Stratified diagnoses by various BMI categories

## Congestive Heart Failure by BMI Category


``` r
#calculating chf rates by bmi category
with(combined.data, table(CongestiveHeartFailure,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CongestiveHeartFailure,
              values_from = Freq) %>%
  rename(CongestiveHeartFailure=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CongestiveHeartFailure+NonDisease) %>%
  mutate(Percent=CongestiveHeartFailure/Total*100) -> chf.bmi.counts

kable(chf.bmi.counts, caption="Congestive Heart Failure rates by BMI category")
```



Table: Congestive Heart Failure rates by BMI category

|BMI_cat         |Gender | NonDisease| CongestiveHeartFailure| Total| Percent|
|:---------------|:------|----------:|----------------------:|-----:|-------:|
|Underweight     |F      |        237|                     11|   248|    4.43|
|Normal          |F      |       5167|                    253|  5420|    4.67|
|Overweight      |F      |       5055|                    267|  5322|    5.02|
|Class I Obese   |F      |       3640|                    229|  3869|    5.92|
|Class II Obese  |F      |       2103|                    165|  2268|    7.28|
|Class III Obese |F      |       1965|                    199|  2164|    9.20|
|Underweight     |M      |        108|                      8|   116|    6.90|
|Normal          |M      |       3310|                    272|  3582|    7.59|
|Overweight      |M      |       5847|                    580|  6427|    9.02|
|Class I Obese   |M      |       3893|                    445|  4338|   10.26|
|Class II Obese  |M      |       1630|                    259|  1889|   13.71|
|Class III Obese |M      |        855|                    152|  1007|   15.09|

``` r
library(ggplot2)

ggplot(chf.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Congestive Heart Failure",
       title="Effects of Chronic Stress on Congestive Heart Failure Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/chf-BMI-1.png)<!-- -->

## Congestive Heart Failure Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating chf rates by bmi category and stress
with(combined.data, table(CongestiveHeartFailure,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CongestiveHeartFailure,
              values_from = Freq) %>%
  rename(CongestiveHeartFailure=`1`,
         NonCongestiveHeartFailure=`0`) %>%
  mutate(Total=CongestiveHeartFailure+NonCongestiveHeartFailure) %>%
  mutate(Percent=CongestiveHeartFailure/Total*100) -> chf.bmi.stress.counts

library(ggplot2)

kable(chf.bmi.stress.counts, caption="Congestive Heart Failure rates by BMI category")
```



Table: Congestive Heart Failure rates by BMI category

|BMI_cat         |Stress |Gender | NonCongestiveHeartFailure| CongestiveHeartFailure| Total| Percent|
|:---------------|:------|:------|-------------------------:|----------------------:|-----:|-------:|
|Underweight     |Low    |F      |                       112|                      4|   116|    3.45|
|Normal          |Low    |F      |                      3069|                    145|  3214|    4.51|
|Overweight      |Low    |F      |                      2912|                    129|  3041|    4.24|
|Class I Obese   |Low    |F      |                      1982|                    110|  2092|    5.26|
|Class II Obese  |Low    |F      |                      1129|                     76|  1205|    6.31|
|Class III Obese |Low    |F      |                       989|                     95|  1084|    8.76|
|Underweight     |High   |F      |                       125|                      7|   132|    5.30|
|Normal          |High   |F      |                      2098|                    108|  2206|    4.90|
|Overweight      |High   |F      |                      2143|                    138|  2281|    6.05|
|Class I Obese   |High   |F      |                      1658|                    119|  1777|    6.70|
|Class II Obese  |High   |F      |                       974|                     89|  1063|    8.37|
|Class III Obese |High   |F      |                       976|                    104|  1080|    9.63|
|Underweight     |Low    |M      |                        49|                      4|    53|    7.55|
|Normal          |Low    |M      |                      1976|                    159|  2135|    7.45|
|Overweight      |Low    |M      |                      3702|                    314|  4016|    7.82|
|Class I Obese   |Low    |M      |                      2389|                    241|  2630|    9.16|
|Class II Obese  |Low    |M      |                       943|                    145|  1088|   13.33|
|Class III Obese |Low    |M      |                       445|                     85|   530|   16.04|
|Underweight     |High   |M      |                        59|                      4|    63|    6.35|
|Normal          |High   |M      |                      1334|                    113|  1447|    7.81|
|Overweight      |High   |M      |                      2145|                    266|  2411|   11.03|
|Class I Obese   |High   |M      |                      1504|                    204|  1708|   11.94|
|Class II Obese  |High   |M      |                       687|                    114|   801|   14.23|
|Class III Obese |High   |M      |                       410|                     67|   477|   14.05|

``` r
ggplot(chf.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Congestive Heart Failure",
       title="Effects of Chronic Stress on Congestive Heart Failure Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/chf-complicated-BMI-stress-1.png)<!-- -->

### Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(CongestiveHeartFailure~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on chf", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on chf

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -2.90|     0.236|    -12.30| 8.71e-35|
|BMI_catNormal          |     0.12|     0.240|      0.49| 6.25e-01|
|BMI_catOverweight      |     0.34|     0.238|      1.44| 1.49e-01|
|BMI_catClass I Obese   |     0.49|     0.239|      2.03| 4.23e-02|
|BMI_catClass II Obese  |     0.72|     0.241|      3.00| 2.68e-03|
|BMI_catClass III Obese |     0.82|     0.242|      3.36| 7.66e-04|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on chf, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on chf, 

|term    | df| deviance| df.residual| residual.deviance|  p.value|
|:-------|--:|--------:|-----------:|-----------------:|--------:|
|NULL    | NA|       NA|       36649|             19981|       NA|
|BMI_cat |  5|      137|       36644|             19844| 8.32e-28|

``` r
#adding in stress as a modifier
glm(CongestiveHeartFailure~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on chf, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on chf, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -3.00|     0.362|     -8.29| 1.15e-16|
|BMI_catNormal                     |     0.19|     0.367|      0.53| 5.99e-01|
|BMI_catOverweight                 |     0.30|     0.366|      0.82| 4.14e-01|
|BMI_catClass I Obese              |     0.48|     0.366|      1.31| 1.90e-01|
|BMI_catClass II Obese             |     0.76|     0.369|      2.07| 3.85e-02|
|BMI_catClass III Obese            |     0.93|     0.371|      2.50| 1.24e-02|
|StressHigh                        |     0.18|     0.477|      0.39| 6.98e-01|
|BMI_catNormal:StressHigh          |    -0.12|     0.486|     -0.24| 8.07e-01|
|BMI_catOverweight:StressHigh      |     0.16|     0.482|      0.32| 7.46e-01|
|BMI_catClass I Obese:StressHigh   |     0.06|     0.484|      0.12| 9.08e-01|
|BMI_catClass II Obese:StressHigh  |    -0.05|     0.488|     -0.10| 9.20e-01|
|BMI_catClass III Obese:StressHigh |    -0.20|     0.490|     -0.41| 6.80e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             19981|       NA|
|BMI_cat        |  5|      137|       36644|             19844| 8.32e-28|
|Stress         |  1|       24|       36643|             19821| 1.20e-06|
|BMI_cat:Stress |  5|       10|       36638|             19810| 6.65e-02|

``` r
#adding in age and gender as covariates as a modifier
glm(CongestiveHeartFailure~BMI_cat+Stress+Stress:BMI_cat+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on chf, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on chf, with stress as a modifier and age and  gender as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -5.63|     0.381|    -14.78| 1.85e-49|
|BMI_catNormal                     |     0.03|     0.375|      0.07| 9.41e-01|
|BMI_catOverweight                 |    -0.10|     0.373|     -0.26| 7.96e-01|
|BMI_catClass I Obese              |     0.11|     0.374|      0.29| 7.73e-01|
|BMI_catClass II Obese             |     0.51|     0.377|      1.35| 1.77e-01|
|BMI_catClass III Obese            |     0.90|     0.378|      2.38| 1.72e-02|
|StressHigh                        |     0.24|     0.486|      0.49| 6.21e-01|
|GenderM                           |     0.47|     0.042|     11.29| 1.39e-29|
|age                               |     0.05|     0.001|     30.57| 0.00e+00|
|BMI_catNormal:StressHigh          |    -0.10|     0.495|     -0.19| 8.46e-01|
|BMI_catOverweight:StressHigh      |     0.22|     0.492|      0.45| 6.51e-01|
|BMI_catClass I Obese:StressHigh   |     0.11|     0.493|      0.23| 8.17e-01|
|BMI_catClass II Obese:StressHigh  |     0.00|     0.498|      0.01| 9.94e-01|
|BMI_catClass III Obese:StressHigh |    -0.14|     0.500|     -0.29| 7.74e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on chf, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on chf, with stress as a modifier and age and gender as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             19981|       NA|
|BMI_cat        |  5|      137|       36644|             19844| 8.32e-28|
|Stress         |  1|       24|       36643|             19821| 1.20e-06|
|Gender         |  1|      232|       36642|             19589| 2.03e-52|
|age            |  1|     1089|       36641|             18500| 0.00e+00|
|BMI_cat:Stress |  5|       12|       36636|             18488| 4.06e-02|

``` r
#adding in race and ethnicity
glm(CongestiveHeartFailure~BMI_cat+Stress+Stress:BMI_cat+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on chf, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on chf, with stress as a modifier and age, gender and race as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -5.82|     0.444|    -13.12| 2.51e-39|
|BMI_catNormal                     |     0.01|     0.375|      0.04| 9.69e-01|
|BMI_catOverweight                 |    -0.11|     0.373|     -0.31| 7.60e-01|
|BMI_catClass I Obese              |     0.08|     0.374|      0.23| 8.21e-01|
|BMI_catClass II Obese             |     0.48|     0.377|      1.28| 2.01e-01|
|BMI_catClass III Obese            |     0.86|     0.379|      2.28| 2.25e-02|
|StressHigh                        |     0.23|     0.487|      0.48| 6.30e-01|
|GenderM                           |     0.47|     0.042|     11.42| 3.27e-30|
|age                               |     0.05|     0.001|     30.65| 0.00e+00|
|Race.EthnicityBlack               |     0.68|     0.252|      2.71| 6.71e-03|
|Race.EthnicityHispanic/Latino     |     0.11|     0.293|      0.39| 6.99e-01|
|Race.EthnicityOther               |     0.12|     0.264|      0.44| 6.61e-01|
|Race.EthnicityWhite               |     0.15|     0.239|      0.65| 5.16e-01|
|BMI_catNormal:StressHigh          |    -0.09|     0.495|     -0.19| 8.53e-01|
|BMI_catOverweight:StressHigh      |     0.22|     0.492|      0.45| 6.54e-01|
|BMI_catClass I Obese:StressHigh   |     0.12|     0.494|      0.23| 8.14e-01|
|BMI_catClass II Obese:StressHigh  |     0.00|     0.498|      0.01| 9.94e-01|
|BMI_catClass III Obese:StressHigh |    -0.14|     0.500|     -0.28| 7.81e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on chf, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on chf, with stress as a modifier and age, gender and race as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             19981|       NA|
|BMI_cat        |  5|      137|       36644|             19844| 8.32e-28|
|Stress         |  1|       24|       36643|             19821| 1.20e-06|
|Gender         |  1|      232|       36642|             19589| 2.03e-52|
|age            |  1|     1089|       36641|             18500| 0.00e+00|
|Race.Ethnicity |  4|       34|       36637|             18465| 6.67e-07|
|BMI_cat:Stress |  5|       11|       36632|             18454| 4.72e-02|

### Congestive Heart Failure Rates by Quartiles


``` r
with(combined.data, table(CongestiveHeartFailure,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CongestiveHeartFailure,
              values_from = Freq) %>%
  rename(CongestiveHeartFailure=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CongestiveHeartFailure+NonDisease) %>%
  mutate(Percent=CongestiveHeartFailure/Total*100) -> chf.bmi.stress.quartile.counts

kable(chf.bmi.stress.quartile.counts, caption="Congestive Heart Failure Rates by BMI and Stress Quartile")
```



Table: Congestive Heart Failure Rates by BMI and Stress Quartile

|BMI_cat.obese |Stress.quartile |Gender | NonDisease| CongestiveHeartFailure| Total| Percent|
|:-------------|:---------------|:------|----------:|----------------------:|-----:|-------:|
|Underweight   |(-0.016,4]      |F      |         88|                      3|    91|    3.30|
|Normal        |(-0.016,4]      |F      |       2568|                    119|  2687|    4.43|
|Overweight    |(-0.016,4]      |F      |       2451|                    103|  2554|    4.03|
|Obese         |(-0.016,4]      |F      |       3401|                    233|  3634|    6.41|
|Underweight   |(12,16]         |F      |          4|                      0|     4|    0.00|
|Normal        |(12,16]         |F      |         66|                      7|    73|    9.59|
|Overweight    |(12,16]         |F      |         60|                      3|    63|    4.76|
|Obese         |(12,16]         |F      |        122|                     16|   138|   11.59|
|Underweight   |(4,8]           |F      |        107|                      8|   115|    6.96|
|Normal        |(4,8]           |F      |       1958|                    100|  2058|    4.86|
|Overweight    |(4,8]           |F      |       1953|                    112|  2065|    5.42|
|Obese         |(4,8]           |F      |       3104|                    243|  3347|    7.26|
|Underweight   |(8,12]          |F      |         38|                      0|    38|    0.00|
|Normal        |(8,12]          |F      |        575|                     27|   602|    4.49|
|Overweight    |(8,12]          |F      |        591|                     49|   640|    7.66|
|Obese         |(8,12]          |F      |       1081|                    101|  1182|    8.54|
|Underweight   |(-0.016,4]      |M      |         39|                      3|    42|    7.14|
|Normal        |(-0.016,4]      |M      |       1697|                    140|  1837|    7.62|
|Overweight    |(-0.016,4]      |M      |       3212|                    265|  3477|    7.62|
|Obese         |(-0.016,4]      |M      |       3214|                    398|  3612|   11.02|
|Underweight   |(12,16]         |M      |          4|                      0|     4|    0.00|
|Normal        |(12,16]         |M      |         37|                      4|    41|    9.76|
|Overweight    |(12,16]         |M      |         50|                      7|    57|   12.28|
|Obese         |(12,16]         |M      |         73|                      6|    79|    7.59|
|Underweight   |(4,8]           |M      |         49|                      5|    54|    9.26|
|Normal        |(4,8]           |M      |       1253|                    103|  1356|    7.60|
|Overweight    |(4,8]           |M      |       2143|                    245|  2388|   10.26|
|Obese         |(4,8]           |M      |       2441|                    352|  2793|   12.60|
|Underweight   |(8,12]          |M      |         16|                      0|    16|    0.00|
|Normal        |(8,12]          |M      |        323|                     25|   348|    7.18|
|Overweight    |(8,12]          |M      |        442|                     63|   505|   12.47|
|Obese         |(8,12]          |M      |        650|                    100|   750|   13.33|

``` r
ggplot(chf.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent CongestiveHeartFailure",
       title="Effects of Chronic Stress on Congestive Heart Failure",
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.15,0.75))
```

![](figures/chf-BMI-stress-quartile-1.png)<!-- -->

## Congestive Heart Failure Rates by Normal Obesity and Stress


``` r
#calculating chf rates by bmi category, stress and gender
with(combined.data, table(CongestiveHeartFailure,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CongestiveHeartFailure,
              values_from = Freq) %>%
  rename(CongestiveHeartFailure=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CongestiveHeartFailure+NonDisease) %>%
  mutate(Percent=CongestiveHeartFailure/Total*100) -> chf.bmi.stress.gender.counts

kable(chf.bmi.stress.gender.counts, caption="Congestive Heart Failure Rates by BMI and Stress")
```



Table: Congestive Heart Failure Rates by BMI and Stress

|BMI_cat.obese |Stress |Gender | NonDisease| CongestiveHeartFailure| Total| Percent|
|:-------------|:------|:------|----------:|----------------------:|-----:|-------:|
|Underweight   |Low    |F      |        112|                      4|   116|    3.45|
|Normal        |Low    |F      |       3069|                    145|  3214|    4.51|
|Overweight    |Low    |F      |       2912|                    129|  3041|    4.24|
|Obese         |Low    |F      |       4100|                    281|  4381|    6.41|
|Underweight   |High   |F      |        125|                      7|   132|    5.30|
|Normal        |High   |F      |       2098|                    108|  2206|    4.90|
|Overweight    |High   |F      |       2143|                    138|  2281|    6.05|
|Obese         |High   |F      |       3608|                    312|  3920|    7.96|
|Underweight   |Low    |M      |         49|                      4|    53|    7.55|
|Normal        |Low    |M      |       1976|                    159|  2135|    7.45|
|Overweight    |Low    |M      |       3702|                    314|  4016|    7.82|
|Obese         |Low    |M      |       3777|                    471|  4248|   11.09|
|Underweight   |High   |M      |         59|                      4|    63|    6.35|
|Normal        |High   |M      |       1334|                    113|  1447|    7.81|
|Overweight    |High   |M      |       2145|                    266|  2411|   11.03|
|Obese         |High   |M      |       2601|                    385|  2986|   12.89|

``` r
ggplot(chf.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Congestive Heart Failure",
       title="Effects of Chronic Stress on Congestive Heart Failure",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/chf-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(CongestiveHeartFailure~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on Congestive Heart Failure", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on Congestive Heart Failure

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -2.90|     0.236|    -12.30| 8.71e-35|
|BMI_cat.obeseNormal     |     0.12|     0.240|      0.49| 6.25e-01|
|BMI_cat.obeseOverweight |     0.34|     0.238|      1.44| 1.49e-01|
|BMI_cat.obeseObese      |     0.62|     0.237|      2.63| 8.45e-03|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Congestive Heart Failure, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Congestive Heart Failure, 

|term          | df| deviance| df.residual| residual.deviance|  p.value|
|:-------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL          | NA|       NA|       36649|             19981|       NA|
|BMI_cat.obese |  3|      110|       36646|             19871| 1.15e-23|

``` r
#adding in stress as a modifier
glm(CongestiveHeartFailure~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -3.00|     0.362|     -8.29| 1.15e-16|
|BMI_cat.obeseNormal                |     0.19|     0.367|      0.53| 5.99e-01|
|BMI_cat.obeseOverweight            |     0.30|     0.366|      0.82| 4.14e-01|
|BMI_cat.obeseObese                 |     0.65|     0.364|      1.79| 7.30e-02|
|StressHigh                         |     0.18|     0.477|      0.39| 6.98e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.12|     0.486|     -0.24| 8.07e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.16|     0.482|      0.32| 7.46e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.02|     0.480|     -0.05| 9.62e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             19981|       NA|
|BMI_cat.obese        |  3|      110|       36646|             19871| 1.15e-23|
|Stress               |  1|       25|       36645|             19846| 4.90e-07|
|BMI_cat.obese:Stress |  3|        7|       36642|             19840| 8.88e-02|

``` r
#adding in age and gender as covariates as a modifier
glm(CongestiveHeartFailure~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier and age and  gender as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -5.54|     0.380|    -14.57| 4.23e-48|
|BMI_cat.obeseNormal                |     0.04|     0.374|      0.10| 9.23e-01|
|BMI_cat.obeseOverweight            |    -0.08|     0.373|     -0.21| 8.34e-01|
|BMI_cat.obeseObese                 |     0.38|     0.371|      1.03| 3.01e-01|
|StressHigh                         |     0.24|     0.486|      0.49| 6.24e-01|
|GenderM                            |     0.43|     0.041|     10.34| 4.79e-25|
|age                                |     0.04|     0.001|     30.08| 0.00e+00|
|BMI_cat.obeseNormal:StressHigh     |    -0.10|     0.495|     -0.19| 8.47e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.22|     0.491|      0.45| 6.55e-01|
|BMI_cat.obeseObese:StressHigh      |     0.04|     0.489|      0.09| 9.28e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier and age and gender as covarite

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             19981|       NA|
|BMI_cat.obese        |  3|      110|       36646|             19871| 1.15e-23|
|Stress               |  1|       25|       36645|             19846| 4.90e-07|
|Gender               |  1|      213|       36644|             19633| 3.74e-48|
|age                  |  1|     1047|       36643|             18587| 0.00e+00|
|BMI_cat.obese:Stress |  3|        8|       36640|             18579| 5.40e-02|

``` r
#adding in race and ethnicity
glm(CongestiveHeartFailure~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -5.77|     0.443|    -13.02| 9.05e-39|
|BMI_cat.obeseNormal                |     0.02|     0.374|      0.06| 9.52e-01|
|BMI_cat.obeseOverweight            |    -0.10|     0.373|     -0.26| 7.95e-01|
|BMI_cat.obeseObese                 |     0.35|     0.372|      0.96| 3.40e-01|
|StressHigh                         |     0.23|     0.486|      0.48| 6.34e-01|
|GenderM                            |     0.43|     0.041|     10.48| 1.03e-25|
|age                                |     0.04|     0.001|     30.17| 0.00e+00|
|Race.EthnicityBlack                |     0.75|     0.252|      2.97| 3.00e-03|
|Race.EthnicityHispanic/Latino      |     0.14|     0.293|      0.49| 6.23e-01|
|Race.EthnicityOther                |     0.17|     0.264|      0.64| 5.22e-01|
|Race.EthnicityWhite                |     0.19|     0.238|      0.82| 4.14e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.09|     0.495|     -0.18| 8.53e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.22|     0.492|      0.44| 6.58e-01|
|BMI_cat.obeseObese:StressHigh      |     0.05|     0.489|      0.09| 9.26e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Congestive Heart Failure, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             19981|       NA|
|BMI_cat.obese        |  3|      110|       36646|             19871| 1.15e-23|
|Stress               |  1|       25|       36645|             19846| 4.90e-07|
|Gender               |  1|      213|       36644|             19633| 3.74e-48|
|age                  |  1|     1047|       36643|             18587| 0.00e+00|
|Race.Ethnicity       |  4|       37|       36639|             18549| 1.50e-07|
|BMI_cat.obese:Stress |  3|        7|       36636|             18542| 6.18e-02|

# Congestive Heart Failure Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(CongestiveHeartFailure,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CongestiveHeartFailure,
              values_from = Freq) %>%
  rename(CongestiveHeartFailure=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CongestiveHeartFailure+NonDisease) %>%
  mutate(Percent=CongestiveHeartFailure/Total*100) -> chf.BMI_cat.Ob.NonOb.stress.counts

kable(chf.BMI_cat.Ob.NonOb.stress.counts, caption="Congestive Heart Failure Rates by Obese or not and Stress")
```



Table: Congestive Heart Failure Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress |Gender | NonDisease| CongestiveHeartFailure| Total| Percent|
|:----------------|:------|:------|----------:|----------------------:|-----:|-------:|
|Non-Obese        |Low    |F      |       6093|                    278|  6371|    4.36|
|Obese            |Low    |F      |       4100|                    281|  4381|    6.41|
|Non-Obese        |High   |F      |       4366|                    253|  4619|    5.48|
|Obese            |High   |F      |       3608|                    312|  3920|    7.96|
|Non-Obese        |Low    |M      |       5727|                    477|  6204|    7.69|
|Obese            |Low    |M      |       3777|                    471|  4248|   11.09|
|Non-Obese        |High   |M      |       3538|                    383|  3921|    9.77|
|Obese            |High   |M      |       2601|                    385|  2986|   12.89|

``` r
ggplot(chf.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Congestive Heart Failure",
       title="Effects of Chronic Stress on Congestive Heart Failure",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/chf-BMI-obese-nonobese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(CongestiveHeartFailure~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on chf", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on chf

|term                  | estimate| std.error| statistic|  p.value|
|:---------------------|--------:|---------:|---------:|--------:|
|(Intercept)           |   -2.652|     0.028|    -95.59| 0.00e+00|
|BMI_cat.Ob.NonObObese |    0.378|     0.039|      9.65| 4.97e-22|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on chf, 

|term             | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL             | NA|       NA|       36649|             19981|       NA|
|BMI_cat.Ob.NonOb |  1|       93|       36648|             19888| 5.54e-22|

``` r
#adding in stress as a modifier
glm(CongestiveHeartFailure~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.751|     0.038|    -73.28| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.402|     0.054|      7.51| 6.06e-14|
|StressHigh                       |    0.231|     0.056|      4.14| 3.44e-05|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.069|     0.078|     -0.88| 3.80e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             19981|       NA|
|BMI_cat.Ob.NonOb        |  1|       93|       36648|             19888| 5.54e-22|
|Stress                  |  1|       25|       36647|             19864| 6.25e-07|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       36646|             19863| 3.80e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(CongestiveHeartFailure~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier and age and  gender as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier and age and  gender as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -5.568|     0.101|    -55.25| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.416|     0.054|      7.64| 2.23e-14|
|StressHigh                       |    0.335|     0.057|      5.89| 3.90e-09|
|GenderM                          |    0.426|     0.041|     10.41| 2.26e-25|
|age                              |    0.044|     0.001|     30.12| 0.00e+00|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.053|     0.080|     -0.66| 5.08e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier and age and gender as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             19981|       NA|
|BMI_cat.Ob.NonOb        |  1|       93|       36648|             19888| 5.54e-22|
|Stress                  |  1|       25|       36647|             19864| 6.25e-07|
|Gender                  |  1|      223|       36646|             19640| 1.87e-50|
|age                     |  1|     1054|       36645|             18587| 0.00e+00|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36644|             18586| 5.08e-01|

``` r
#adding in race and ethnicity
glm(CongestiveHeartFailure~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier and age, gender and race as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier and age, gender and race as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -5.820|     0.251|    -23.18| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.404|     0.055|      7.40| 1.34e-13|
|StressHigh                       |    0.329|     0.057|      5.77| 7.81e-09|
|GenderM                          |    0.431|     0.041|     10.54| 5.75e-26|
|age                              |    0.045|     0.001|     30.21| 0.00e+00|
|Race.EthnicityBlack              |    0.749|     0.252|      2.98| 2.92e-03|
|Race.EthnicityHispanic/Latino    |    0.142|     0.293|      0.48| 6.29e-01|
|Race.EthnicityOther              |    0.169|     0.264|      0.64| 5.21e-01|
|Race.EthnicityWhite              |    0.194|     0.238|      0.81| 4.16e-01|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.052|     0.080|     -0.65| 5.16e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on chf, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on chf, with stress as a modifier and age, gender and race as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             19981|       NA|
|BMI_cat.Ob.NonOb        |  1|       93|       36648|             19888| 5.54e-22|
|Stress                  |  1|       25|       36647|             19864| 6.25e-07|
|Gender                  |  1|      223|       36646|             19640| 1.87e-50|
|age                     |  1|     1054|       36645|             18587| 0.00e+00|
|Race.Ethnicity          |  4|       37|       36641|             18549| 1.43e-07|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36640|             18549| 5.16e-01|

``` r
#adding in ses
glm(CongestiveHeartFailure~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on congestive heart failure, with stress as a modifier and age, gender, race and SES as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on congestive heart failure, with stress as a modifier and age, gender, race and SES as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -5.885|     0.252|    -23.32| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.399|     0.055|      7.30| 2.90e-13|
|StressHigh                       |    0.320|     0.057|      5.60| 2.13e-08|
|GenderM                          |    0.436|     0.041|     10.64| 2.00e-26|
|age                              |    0.045|     0.001|     30.34| 0.00e+00|
|Race.EthnicityBlack              |    0.647|     0.254|      2.55| 1.08e-02|
|Race.EthnicityHispanic/Latino    |    0.107|     0.293|      0.36| 7.15e-01|
|Race.EthnicityOther              |    0.145|     0.264|      0.55| 5.83e-01|
|Race.EthnicityWhite              |    0.183|     0.239|      0.77| 4.43e-01|
|disadvantage13_17_qrtl2          |    0.076|     0.051|      1.47| 1.41e-01|
|disadvantage13_17_qrtl3          |    0.086|     0.057|      1.50| 1.33e-01|
|disadvantage13_17_qrtl4          |    0.250|     0.072|      3.48| 4.98e-04|
|disadvantage13_17_qrtlNA         |    0.025|     0.080|      0.32| 7.49e-01|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.052|     0.080|     -0.65| 5.19e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on congestive heart failure, with stress as a modifier and age, gender, race and SES as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on congestive heart failure, with stress as a modifier and age, gender, race and SES as covariates

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             19981|       NA|
|BMI_cat.Ob.NonOb        |  1|       93|       36648|             19888| 5.54e-22|
|Stress                  |  1|       25|       36647|             19864| 6.25e-07|
|Gender                  |  1|      223|       36646|             19640| 1.87e-50|
|age                     |  1|     1054|       36645|             18587| 0.00e+00|
|Race.Ethnicity          |  4|       37|       36641|             18549| 1.43e-07|
|disadvantage13_17_qrtl  |  4|       12|       36637|             18537| 1.42e-02|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36636|             18536| 5.19e-01|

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
|Low    |Non-Obese        | 12575|
|Low    |Obese            |  8629|
|High   |Non-Obese        |  8540|
|High   |Obese            |  6906|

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
|Low    |Non-Obese        |F      | 6371|
|Low    |Non-Obese        |M      | 6204|
|Low    |Obese            |F      | 4381|
|Low    |Obese            |M      | 4248|
|High   |Non-Obese        |F      | 4619|
|High   |Non-Obese        |M      | 3921|
|High   |Obese            |F      | 3920|
|High   |Obese            |M      | 2986|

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
|Low    |Non-Obese        |Asian           |   293|
|Low    |Non-Obese        |Black           |   360|
|Low    |Non-Obese        |Hispanic/Latino |   223|
|Low    |Non-Obese        |Other           |   402|
|Low    |Non-Obese        |White           | 11297|
|Low    |Obese            |Asian           |    41|
|Low    |Obese            |Black           |   457|
|Low    |Obese            |Hispanic/Latino |   177|
|Low    |Obese            |Other           |   279|
|Low    |Obese            |White           |  7675|
|High   |Non-Obese        |Asian           |   170|
|High   |Non-Obese        |Black           |   367|
|High   |Non-Obese        |Hispanic/Latino |   169|
|High   |Non-Obese        |Other           |   280|
|High   |Non-Obese        |White           |  7554|
|High   |Obese            |Asian           |    41|
|High   |Obese            |Black           |   446|
|High   |Obese            |Hispanic/Latino |   147|
|High   |Obese            |Other           |   219|
|High   |Obese            |White           |  6053|

``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb) %>%
    filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  summarize_at(c('BMI','age'), list(mean=~mean(.x,na.rm=T),
                                    sd=~sd(.x,na.rm=T),
                                    n=~length(.x)))%>%
  knitr::kable(caption="Average BMI and age of participants by group")
```



Table: Average BMI and age of participants by group

|Stress |BMI_cat.Ob.NonOb | BMI_mean| age_mean| BMI_sd| age_sd| BMI_n| age_n|
|:------|:----------------|--------:|--------:|------:|------:|-----:|-----:|
|Low    |Non-Obese        |     25.2|     53.2|   3.00|   17.6| 12575| 12575|
|Low    |Obese            |     36.1|     54.6|   5.98|   14.7|  8629|  8629|
|High   |Non-Obese        |     25.1|     51.2|   3.16|   17.7|  8540|  8540|
|High   |Obese            |     36.7|     52.6|   6.21|   14.7|  6906|  6906|

``` r
combined.data %>%
  group_by(Stress,BMI_cat.Ob.NonOb) %>%
  summarize_at(c('BMI','age'), list(mean=~mean(.x,na.rm=T),
                                    sd=~sd(.x,na.rm=T),
                                    n=~length(.x)))%>%
  filter(!(is.na(Stress))) %>%
  filter(!(is.na(BMI_cat.Ob.NonOb))) %>%
  knitr::kable(caption="Average BMI and age of participants by group,complete cases")
```



Table: Average BMI and age of participants by group,complete cases

|Stress |BMI_cat.Ob.NonOb | BMI_mean| age_mean| BMI_sd| age_sd| BMI_n| age_n|
|:------|:----------------|--------:|--------:|------:|------:|-----:|-----:|
|Low    |Non-Obese        |     25.2|     53.2|   3.00|   17.6| 12575| 12575|
|Low    |Obese            |     36.1|     54.6|   5.98|   14.7|  8629|  8629|
|High   |Non-Obese        |     25.1|     51.2|   3.16|   17.7|  8540|  8540|
|High   |Obese            |     36.7|     52.6|   6.21|   14.7|  6906|  6906|

# CSV Output


``` r
# Writes chf-comorbidity-results.csv: Obesity, Stress, and Obesity×Stress coefficients
# from the crude (obesity.glm2) and adjusted (obesity.glm4: + Gender + age + Race.Ethnicity)
# binary-BMI (Obese/Non-Obese) models. Combined into comorbidity_data.csv by
# multivariate-analysis-summary.Rmd.
terms.of.interest <- c("BMI_cat.Ob.NonObObese", "StressHigh", "BMI_cat.Ob.NonObObese:StressHigh")

bind_rows(
  obesity.glm2 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Crude"),
  obesity.glm4 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Adjusted")
) %>%
  mutate(Comorbidity = "Congestive Heart Failure") %>%
  select(Comorbidity, model, term, estimate, std.error, p.value) -> chf.results

write_csv(chf.results, "chf-comorbidity-results.csv")
kable(chf.results,
      caption = "Key model coefficients from binary-BMI models for Congestive Heart Failure",
      digits = c(0, 0, 0, 3, 3, 3))
```



Table: Key model coefficients from binary-BMI models for Congestive Heart Failure

|Comorbidity              |model    |term                             | estimate| std.error| p.value|
|:------------------------|:--------|:--------------------------------|--------:|---------:|-------:|
|Congestive Heart Failure |Crude    |BMI_cat.Ob.NonObObese            |    0.402|     0.054|   0.000|
|Congestive Heart Failure |Crude    |StressHigh                       |    0.231|     0.056|   0.000|
|Congestive Heart Failure |Crude    |BMI_cat.Ob.NonObObese:StressHigh |   -0.069|     0.078|   0.380|
|Congestive Heart Failure |Adjusted |BMI_cat.Ob.NonObObese            |    0.404|     0.055|   0.000|
|Congestive Heart Failure |Adjusted |StressHigh                       |    0.329|     0.057|   0.000|
|Congestive Heart Failure |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |   -0.052|     0.080|   0.516|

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
##  [5] compiler_4.4.3    crayon_1.5.3      tidyselect_1.2.1  stringr_1.5.1    
##  [9] parallel_4.4.3    jquerylib_0.1.4   scales_1.3.0      yaml_2.3.9       
## [13] fastmap_1.2.0     R6_2.5.1          labeling_0.4.3    generics_0.1.3   
## [17] backports_1.5.0   tibble_3.2.1      munsell_0.5.1     bslib_0.7.0      
## [21] pillar_1.9.0      tzdb_0.4.0        rlang_1.1.7       utf8_1.2.4       
## [25] stringi_1.8.4     cachem_1.1.0      xfun_0.45         sass_0.4.9       
## [29] bit64_4.0.5       cli_3.6.3         withr_3.0.0       magrittr_2.0.3   
## [33] digest_0.6.36     grid_4.4.3        vroom_1.6.5       hms_1.1.3        
## [37] lifecycle_1.0.5   vctrs_0.7.1       evaluate_0.24.0   glue_1.8.0       
## [41] farver_2.1.2      colorspace_2.1-0  fansi_1.0.6       rmarkdown_2.27   
## [45] purrr_1.0.2       tools_4.4.3       pkgconfig_2.0.3   htmltools_0.5.8.1
```
