---
title: "Association of Obesity and Stress with Hypertension"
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

To test the effect modification of obesity on the stress-hypertension relationships.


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
## chr  (22): DeID_PatientID, Gender, DeID_Survey_Date, DeID_EncounterID, DeID_...
## dbl  (20): age, Stress_d1, Survey.Year, CardiacArrhythmias, ChronicPulmonary...
## dttm  (1): Survey.Date
## 
## ℹ Use `spec()` to retrieve the full column specification for this data.
## ℹ Specify the column types or set `show_col_types = FALSE` to quiet this message.
```

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:49:33 2026. This dataset has 39518 values.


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

# Hypertension Complication Rates by BMI

Stratified diagnoses by various BMI categories

## Hypertension by BMI Category


``` r
#calculating hypertension rates by bmi category
with(combined.data, table(HypertensionAny,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=HypertensionAny,
              values_from = Freq) %>%
  rename(HypertensionAny=`1`,
         NonDisease=`0`) %>%
  mutate(Total=HypertensionAny+NonDisease) %>%
  mutate(Percent=HypertensionAny/Total*100) -> hypertension.bmi.counts

kable(hypertension.bmi.counts, caption="Liver disease rates by BMI category")
```



Table: Liver disease rates by BMI category

|BMI_cat         |Gender | NonDisease| HypertensionAny| Total| Percent|
|:---------------|:------|----------:|---------------:|-----:|-------:|
|Underweight     |F      |        193|              69|   262|    26.3|
|Normal          |F      |       4609|            1184|  5793|    20.4|
|Overweight      |F      |       3946|            1798|  5744|    31.3|
|Class I Obese   |F      |       2511|            1645|  4156|    39.6|
|Class II Obese  |F      |       1343|            1122|  2465|    45.5|
|Class III Obese |F      |       1158|            1172|  2330|    50.3|
|Underweight     |M      |         96|              28|   124|    22.6|
|Normal          |M      |       2725|            1151|  3876|    29.7|
|Overweight      |M      |       4187|            2786|  6973|    40.0|
|Class I Obese   |M      |       2232|            2418|  4650|    52.0|
|Class II Obese  |M      |        858|            1181|  2039|    57.9|
|Class III Obese |M      |        428|             678|  1106|    61.3|

``` r
library(ggplot2)

ggplot(hypertension.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Hypertension",
       title="Effects of Chronic Stress on Hypertension Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/hypertension-BMI-1.png)<!-- -->

## Hypertension Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating hypertension rates by bmi category and stress
with(combined.data, table(HypertensionAny,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=HypertensionAny,
              values_from = Freq) %>%
  rename(HypertensionAny=`1`,
         NonHypertensionAny=`0`) %>%
  mutate(Total=HypertensionAny+NonHypertensionAny) %>%
  mutate(Percent=HypertensionAny/Total*100) -> hypertension.bmi.stress.counts

library(ggplot2)

kable(hypertension.bmi.stress.counts, caption="Hypertension rates by BMI category")
```



Table: Hypertension rates by BMI category

|BMI_cat         |Stress |Gender | NonHypertensionAny| HypertensionAny| Total| Percent|
|:---------------|:------|:------|------------------:|---------------:|-----:|-------:|
|Underweight     |Low    |F      |                 87|              32|   119|    26.9|
|Normal          |Low    |F      |               2761|             662|  3423|    19.3|
|Overweight      |Low    |F      |               2281|             997|  3278|    30.4|
|Class I Obese   |Low    |F      |               1370|             876|  2246|    39.0|
|Class II Obese  |Low    |F      |                723|             573|  1296|    44.2|
|Class III Obese |Low    |F      |                575|             597|  1172|    50.9|
|Underweight     |High   |F      |                106|              37|   143|    25.9|
|Normal          |High   |F      |               1848|             522|  2370|    22.0|
|Overweight      |High   |F      |               1665|             801|  2466|    32.5|
|Class I Obese   |High   |F      |               1141|             769|  1910|    40.3|
|Class II Obese  |High   |F      |                620|             549|  1169|    47.0|
|Class III Obese |High   |F      |                583|             575|  1158|    49.7|
|Underweight     |Low    |M      |                 45|              13|    58|    22.4|
|Normal          |Low    |M      |               1648|             666|  2314|    28.8|
|Overweight      |Low    |M      |               2595|            1739|  4334|    40.1|
|Class I Obese   |Low    |M      |               1353|            1457|  2810|    51.9|
|Class II Obese  |Low    |M      |                492|             684|  1176|    58.2|
|Class III Obese |Low    |M      |                223|             360|   583|    61.8|
|Underweight     |High   |M      |                 51|              15|    66|    22.7|
|Normal          |High   |M      |               1077|             485|  1562|    31.1|
|Overweight      |High   |M      |               1592|            1047|  2639|    39.7|
|Class I Obese   |High   |M      |                879|             961|  1840|    52.2|
|Class II Obese  |High   |M      |                366|             497|   863|    57.6|
|Class III Obese |High   |M      |                205|             318|   523|    60.8|

``` r
ggplot(hypertension.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Hypertension",
       title="Effects of Chronic Stress on Hypertension Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/hypertension-complicated-BMI-stress-1.png)<!-- -->

### Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(HypertensionAny~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on hypertension", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on hypertension

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -1.09|     0.117|     -9.30| 1.36e-20|
|BMI_catNormal          |    -0.05|     0.120|     -0.44| 6.59e-01|
|BMI_catOverweight      |     0.52|     0.119|      4.36| 1.28e-05|
|BMI_catClass I Obese   |     0.94|     0.119|      7.86| 3.98e-15|
|BMI_catClass II Obese  |     1.14|     0.121|      9.39| 5.92e-21|
|BMI_catClass III Obese |     1.25|     0.122|     10.19| 2.17e-24|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on hypertension, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on hypertension, 

|term    | df| deviance| df.residual| residual.deviance| p.value|
|:-------|--:|--------:|-----------:|-----------------:|-------:|
|NULL    | NA|       NA|       39517|             52691|      NA|
|BMI_cat |  5|     1800|       39512|             50891|       0|

``` r
#adding in stress as a modifier
glm(HypertensionAny~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on hypertension, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on hypertension, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -1.08|     0.173|     -6.23| 4.54e-10|
|BMI_catNormal                     |    -0.12|     0.175|     -0.71| 4.80e-01|
|BMI_catOverweight                 |     0.50|     0.174|      2.86| 4.24e-03|
|BMI_catClass I Obese              |     0.92|     0.175|      5.27| 1.37e-07|
|BMI_catClass II Obese             |     1.11|     0.177|      6.26| 3.77e-10|
|BMI_catClass III Obese            |     1.26|     0.179|      7.02| 2.20e-12|
|StressHigh                        |    -0.03|     0.235|     -0.12| 9.02e-01|
|BMI_catNormal:StressHigh          |     0.16|     0.240|      0.68| 4.99e-01|
|BMI_catOverweight:StressHigh      |     0.04|     0.238|      0.17| 8.67e-01|
|BMI_catClass I Obese:StressHigh   |     0.03|     0.239|      0.12| 9.05e-01|
|BMI_catClass II Obese:StressHigh  |     0.05|     0.243|      0.22| 8.24e-01|
|BMI_catClass III Obese:StressHigh |    -0.03|     0.245|     -0.11| 9.10e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance| p.value|
|:--------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL           | NA|       NA|       39517|             52691|      NA|
|BMI_cat        |  5|     1800|       39512|             50891|   0.000|
|Stress         |  1|        2|       39511|             50889|   0.203|
|BMI_cat:Stress |  5|        7|       39506|             50882|   0.218|

``` r
#adding in age and gender as covariates as a modifier
glm(HypertensionAny~BMI_cat+Stress+Stress:BMI_cat+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on hypertension, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on hypertension, with stress as a modifier and age and  gender as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -4.22|     0.199|    -21.22| 1.00e-99|
|BMI_catNormal                     |    -0.35|     0.196|     -1.77| 7.68e-02|
|BMI_catOverweight                 |     0.09|     0.195|      0.44| 6.58e-01|
|BMI_catClass I Obese              |     0.58|     0.196|      2.97| 2.93e-03|
|BMI_catClass II Obese             |     0.90|     0.198|      4.55| 5.47e-06|
|BMI_catClass III Obese            |     1.30|     0.200|      6.52| 6.87e-11|
|StressHigh                        |    -0.01|     0.261|     -0.03| 9.77e-01|
|GenderM                           |     0.29|     0.023|     12.47| 1.02e-35|
|age                               |     0.06|     0.001|     69.52| 0.00e+00|
|BMI_catNormal:StressHigh          |     0.28|     0.266|      1.04| 3.00e-01|
|BMI_catOverweight:StressHigh      |     0.16|     0.264|      0.61| 5.44e-01|
|BMI_catClass I Obese:StressHigh   |     0.14|     0.265|      0.51| 6.09e-01|
|BMI_catClass II Obese:StressHigh  |     0.18|     0.269|      0.66| 5.08e-01|
|BMI_catClass III Obese:StressHigh |     0.09|     0.271|      0.33| 7.45e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on hypertension, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on hypertension, with stress as a modifier and age and gender as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             52691|       NA|
|BMI_cat        |  5|     1800|       39512|             50891| 0.00e+00|
|Stress         |  1|        2|       39511|             50889| 2.03e-01|
|Gender         |  1|      443|       39510|             50446| 2.70e-98|
|age            |  1|     6092|       39509|             44354| 0.00e+00|
|BMI_cat:Stress |  5|        6|       39504|             44348| 2.81e-01|

``` r
#adding in race and ethnicity
glm(HypertensionAny~BMI_cat+Stress+Stress:BMI_cat+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on hypertension, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on hypertension, with stress as a modifier and age, gender and race as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -4.11|     0.224|    -18.36| 2.92e-75|
|BMI_catNormal                     |    -0.36|     0.196|     -1.83| 6.71e-02|
|BMI_catOverweight                 |     0.07|     0.195|      0.37| 7.11e-01|
|BMI_catClass I Obese              |     0.56|     0.196|      2.87| 4.08e-03|
|BMI_catClass II Obese             |     0.88|     0.198|      4.44| 8.95e-06|
|BMI_catClass III Obese            |     1.27|     0.200|      6.35| 2.17e-10|
|StressHigh                        |    -0.01|     0.261|     -0.03| 9.76e-01|
|GenderM                           |     0.30|     0.024|     12.72| 4.54e-37|
|age                               |     0.06|     0.001|     69.64| 0.00e+00|
|Race.EthnicityBlack               |     0.55|     0.123|      4.46| 8.24e-06|
|Race.EthnicityHispanic/Latino     |    -0.32|     0.143|     -2.25| 2.46e-02|
|Race.EthnicityOther               |    -0.34|     0.129|     -2.66| 7.78e-03|
|Race.EthnicityWhite               |    -0.17|     0.111|     -1.55| 1.21e-01|
|BMI_catNormal:StressHigh          |     0.27|     0.267|      1.03| 3.03e-01|
|BMI_catOverweight:StressHigh      |     0.15|     0.265|      0.58| 5.63e-01|
|BMI_catClass I Obese:StressHigh   |     0.13|     0.266|      0.50| 6.20e-01|
|BMI_catClass II Obese:StressHigh  |     0.17|     0.269|      0.63| 5.26e-01|
|BMI_catClass III Obese:StressHigh |     0.08|     0.272|      0.31| 7.56e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on hypertension, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on hypertension, with stress as a modifier and age, gender and race as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       39517|             52691|       NA|
|BMI_cat        |  5|     1800|       39512|             50891| 0.00e+00|
|Stress         |  1|        2|       39511|             50889| 2.03e-01|
|Gender         |  1|      443|       39510|             50446| 2.70e-98|
|age            |  1|     6092|       39509|             44354| 0.00e+00|
|Race.Ethnicity |  4|      182|       39505|             44173| 3.54e-38|
|BMI_cat:Stress |  5|        6|       39500|             44166| 2.65e-01|

### Hypertension Rates by Quartiles


``` r
with(combined.data, table(HypertensionAny,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=HypertensionAny,
              values_from = Freq) %>%
  rename(HypertensionAny=`1`,
         NonDisease=`0`) %>%
  mutate(Total=HypertensionAny+NonDisease) %>%
  mutate(Percent=HypertensionAny/Total*100) -> hypertension.bmi.stress.quartile.counts

kable(hypertension.bmi.stress.quartile.counts, caption="Hypertension Rates by BMI and Stress Quartile")
```



Table: Hypertension Rates by BMI and Stress Quartile

|BMI_cat.obese |Stress.quartile |Gender | NonDisease| HypertensionAny| Total| Percent|
|:-------------|:---------------|:------|----------:|---------------:|-----:|-------:|
|Underweight   |(-0.016,4]      |F      |         69|              25|    94|    26.6|
|Normal        |(-0.016,4]      |F      |       2309|             555|  2864|    19.4|
|Overweight    |(-0.016,4]      |F      |       1926|             825|  2751|    30.0|
|Obese         |(-0.016,4]      |F      |       2197|            1705|  3902|    43.7|
|Underweight   |(12,16]         |F      |          5|               0|     5|     0.0|
|Normal        |(12,16]         |F      |         54|              22|    76|    28.9|
|Overweight    |(12,16]         |F      |         52|              20|    72|    27.8|
|Obese         |(12,16]         |F      |         91|              61|   152|    40.1|
|Underweight   |(4,8]           |F      |         87|              36|   123|    29.3|
|Normal        |(4,8]           |F      |       1742|             460|  2202|    20.9|
|Overweight    |(4,8]           |F      |       1526|             713|  2239|    31.8|
|Obese         |(4,8]           |F      |       2003|            1601|  3604|    44.4|
|Underweight   |(8,12]          |F      |         32|               8|    40|    20.0|
|Normal        |(8,12]          |F      |        504|             147|   651|    22.6|
|Overweight    |(8,12]          |F      |        442|             240|   682|    35.2|
|Obese         |(8,12]          |F      |        721|             572|  1293|    44.2|
|Underweight   |(-0.016,4]      |M      |         35|              11|    46|    23.9|
|Normal        |(-0.016,4]      |M      |       1409|             578|  1987|    29.1|
|Overweight    |(-0.016,4]      |M      |       2264|            1482|  3746|    39.6|
|Obese         |(-0.016,4]      |M      |       1735|            2138|  3873|    55.2|
|Underweight   |(12,16]         |M      |          3|               1|     4|    25.0|
|Normal        |(12,16]         |M      |         28|              19|    47|    40.4|
|Overweight    |(12,16]         |M      |         36|              22|    58|    37.9|
|Obese         |(12,16]         |M      |         39|              45|    84|    53.6|
|Underweight   |(4,8]           |M      |         42|              14|    56|    25.0|
|Normal        |(4,8]           |M      |       1024|             443|  1467|    30.2|
|Overweight    |(4,8]           |M      |       1551|            1067|  2618|    40.8|
|Obese         |(4,8]           |M      |       1347|            1661|  3008|    55.2|
|Underweight   |(8,12]          |M      |         16|               2|    18|    11.1|
|Normal        |(8,12]          |M      |        264|             111|   375|    29.6|
|Overweight    |(8,12]          |M      |        336|             215|   551|    39.0|
|Obese         |(8,12]          |M      |        397|             433|   830|    52.2|

``` r
ggplot(hypertension.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent HypertensionAny",
       title="Effects of Chronic Stress on Hypertension",
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.15,0.75))
```

![](figures/hypertension-BMI-stress-quartile-1.png)<!-- -->

## Hypertension Rates by Normal Obesity and Stress


``` r
#calculating hypertension rates by bmi category, stress and gender
with(combined.data, table(HypertensionAny,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=HypertensionAny,
              values_from = Freq) %>%
  rename(HypertensionAny=`1`,
         NonDisease=`0`) %>%
  mutate(Total=HypertensionAny+NonDisease) %>%
  mutate(Percent=HypertensionAny/Total*100) -> hypertension.bmi.stress.gender.counts

kable(hypertension.bmi.stress.gender.counts, caption="Hypertension Rates by BMI and Stress")
```



Table: Hypertension Rates by BMI and Stress

|BMI_cat.obese |Stress |Gender | NonDisease| HypertensionAny| Total| Percent|
|:-------------|:------|:------|----------:|---------------:|-----:|-------:|
|Underweight   |Low    |F      |         87|              32|   119|    26.9|
|Normal        |Low    |F      |       2761|             662|  3423|    19.3|
|Overweight    |Low    |F      |       2281|             997|  3278|    30.4|
|Obese         |Low    |F      |       2668|            2046|  4714|    43.4|
|Underweight   |High   |F      |        106|              37|   143|    25.9|
|Normal        |High   |F      |       1848|             522|  2370|    22.0|
|Overweight    |High   |F      |       1665|             801|  2466|    32.5|
|Obese         |High   |F      |       2344|            1893|  4237|    44.7|
|Underweight   |Low    |M      |         45|              13|    58|    22.4|
|Normal        |Low    |M      |       1648|             666|  2314|    28.8|
|Overweight    |Low    |M      |       2595|            1739|  4334|    40.1|
|Obese         |Low    |M      |       2068|            2501|  4569|    54.7|
|Underweight   |High   |M      |         51|              15|    66|    22.7|
|Normal        |High   |M      |       1077|             485|  1562|    31.1|
|Overweight    |High   |M      |       1592|            1047|  2639|    39.7|
|Obese         |High   |M      |       1450|            1776|  3226|    55.1|

``` r
ggplot(hypertension.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Hypertension",
       title="Effects of Chronic Stress on Hypertension",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/hypertension-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(HypertensionAny~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver disease", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver disease

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -1.09|     0.117|     -9.30| 1.36e-20|
|BMI_cat.obeseNormal     |    -0.05|     0.120|     -0.44| 6.59e-01|
|BMI_cat.obeseOverweight |     0.52|     0.119|      4.36| 1.28e-05|
|BMI_cat.obeseObese      |     1.05|     0.118|      8.91| 5.24e-19|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, 

|term          | df| deviance| df.residual| residual.deviance| p.value|
|:-------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL          | NA|       NA|       39517|             52691|      NA|
|BMI_cat.obese |  3|     1731|       39514|             50960|       0|

``` r
#adding in stress as a modifier
glm(HypertensionAny~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -1.08|     0.173|     -6.23| 4.54e-10|
|BMI_cat.obeseNormal                |    -0.12|     0.175|     -0.71| 4.80e-01|
|BMI_cat.obeseOverweight            |     0.50|     0.174|      2.86| 4.24e-03|
|BMI_cat.obeseObese                 |     1.04|     0.174|      5.96| 2.60e-09|
|StressHigh                         |    -0.03|     0.235|     -0.12| 9.02e-01|
|BMI_cat.obeseNormal:StressHigh     |     0.16|     0.240|      0.68| 4.99e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.04|     0.238|      0.17| 8.67e-01|
|BMI_cat.obeseObese:StressHigh      |     0.04|     0.237|      0.15| 8.79e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance| p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                 | NA|       NA|       39517|             52691|      NA|
|BMI_cat.obese        |  3|     1731|       39514|             50960|   0.000|
|Stress               |  1|        2|       39513|             50958|   0.122|
|BMI_cat.obese:Stress |  3|        5|       39510|             50952|   0.141|

``` r
#adding in age and gender as covariates as a modifier
glm(HypertensionAny~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier and age and  gender as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -4.14|     0.198|    -20.91| 4.22e-97|
|BMI_cat.obeseNormal                |    -0.34|     0.195|     -1.73| 8.35e-02|
|BMI_cat.obeseOverweight            |     0.10|     0.194|      0.52| 6.00e-01|
|BMI_cat.obeseObese                 |     0.81|     0.194|      4.19| 2.80e-05|
|StressHigh                         |    -0.01|     0.260|     -0.03| 9.75e-01|
|GenderM                            |     0.25|     0.023|     10.90| 1.11e-27|
|age                                |     0.06|     0.001|     68.91| 0.00e+00|
|BMI_cat.obeseNormal:StressHigh     |     0.27|     0.265|      1.03| 3.05e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.16|     0.263|      0.59| 5.54e-01|
|BMI_cat.obeseObese:StressHigh      |     0.16|     0.262|      0.61| 5.44e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier and age and gender as covarite

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       39517|             52691|       NA|
|BMI_cat.obese        |  3|     1731|       39514|             50960| 0.00e+00|
|Stress               |  1|        2|       39513|             50958| 1.22e-01|
|Gender               |  1|      401|       39512|             50556| 2.71e-89|
|age                  |  1|     5937|       39511|             44619| 0.00e+00|
|BMI_cat.obese:Stress |  3|        4|       39508|             44614| 2.35e-01|

``` r
#adding in race and ethnicity
glm(HypertensionAny~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -4.08|     0.223|    -18.24| 2.30e-74|
|BMI_cat.obeseNormal                |    -0.35|     0.196|     -1.80| 7.24e-02|
|BMI_cat.obeseOverweight            |     0.09|     0.194|      0.44| 6.59e-01|
|BMI_cat.obeseObese                 |     0.79|     0.194|      4.06| 4.97e-05|
|StressHigh                         |    -0.01|     0.260|     -0.04| 9.72e-01|
|GenderM                            |     0.26|     0.023|     11.21| 3.73e-29|
|age                                |     0.06|     0.001|     69.05| 0.00e+00|
|Race.EthnicityBlack                |     0.61|     0.122|      4.98| 6.28e-07|
|Race.EthnicityHispanic/Latino      |    -0.29|     0.142|     -2.04| 4.13e-02|
|Race.EthnicityOther                |    -0.29|     0.128|     -2.30| 2.17e-02|
|Race.EthnicityWhite                |    -0.13|     0.111|     -1.17| 2.42e-01|
|BMI_cat.obeseNormal:StressHigh     |     0.27|     0.266|      1.02| 3.07e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.15|     0.264|      0.57| 5.72e-01|
|BMI_cat.obeseObese:StressHigh      |     0.15|     0.263|      0.59| 5.56e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       39517|             52691|       NA|
|BMI_cat.obese        |  3|     1731|       39514|             50960| 0.00e+00|
|Stress               |  1|        2|       39513|             50958| 1.22e-01|
|Gender               |  1|      401|       39512|             50556| 2.71e-89|
|age                  |  1|     5937|       39511|             44619| 0.00e+00|
|Race.Ethnicity       |  4|      192|       39507|             44426| 1.63e-40|
|BMI_cat.obese:Stress |  3|        5|       39504|             44422| 2.09e-01|

# Hypertension Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(HypertensionAny,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=HypertensionAny,
              values_from = Freq) %>%
  rename(HypertensionAny=`1`,
         NonDisease=`0`) %>%
  mutate(Total=HypertensionAny+NonDisease) %>%
  mutate(Percent=HypertensionAny/Total*100) -> hypertension.BMI_cat.Ob.NonOb.stress.counts

kable(hypertension.BMI_cat.Ob.NonOb.stress.counts, caption="Hypertension Rates by Obese or not and Stress")
```



Table: Hypertension Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress |Gender | NonDisease| HypertensionAny| Total| Percent|
|:----------------|:------|:------|----------:|---------------:|-----:|-------:|
|Non-Obese        |Low    |F      |       5129|            1691|  6820|    24.8|
|Obese            |Low    |F      |       2668|            2046|  4714|    43.4|
|Non-Obese        |High   |F      |       3619|            1360|  4979|    27.3|
|Obese            |High   |F      |       2344|            1893|  4237|    44.7|
|Non-Obese        |Low    |M      |       4288|            2418|  6706|    36.1|
|Obese            |Low    |M      |       2068|            2501|  4569|    54.7|
|Non-Obese        |High   |M      |       2720|            1547|  4267|    36.3|
|Obese            |High   |M      |       1450|            1776|  3226|    55.1|

``` r
ggplot(hypertension.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Hypertension",
       title="Effects of Chronic Stress on Hypertension",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/hypertension-BMI-obese-nonobese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(HypertensionAny~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on hypertension

|term                  | estimate| std.error| statistic| p.value|
|:---------------------|--------:|---------:|---------:|-------:|
|(Intercept)           |   -0.809|     0.014|     -56.4|       0|
|BMI_cat.Ob.NonObObese |    0.772|     0.021|      36.6|       0|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, 

|term             | df| deviance| df.residual| residual.deviance| p.value|
|:----------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL             | NA|       NA|       39517|             52691|      NA|
|BMI_cat.Ob.NonOb |  1|     1355|       39516|             51336|       0|

``` r
#adding in stress as a modifier
glm(HypertensionAny~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier

|term                             | estimate| std.error| statistic| p.value|
|:--------------------------------|--------:|---------:|---------:|-------:|
|(Intercept)                      |   -0.829|     0.019|     -44.4|  0.0000|
|BMI_cat.Ob.NonObObese            |    0.789|     0.028|      28.2|  0.0000|
|StressHigh                       |    0.050|     0.029|       1.7|  0.0883|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.043|     0.043|      -1.0|  0.3188|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance| p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                    | NA|       NA|       39517|             52691|      NA|
|BMI_cat.Ob.NonOb        |  1|     1355|       39516|             51336|   0.000|
|Stress                  |  1|        2|       39515|             51334|   0.161|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       39514|             51333|   0.319|

``` r
#adding in age as covariate to separate age and sex effects
glm(HypertensionAny~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3a

obesity.glm3a %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -4.157|     0.053|    -77.98| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.876|     0.030|     28.77| 0.00e+00|
|StressHigh                       |    0.178|     0.032|      5.56| 2.70e-08|
|age                              |    0.059|     0.001|     71.14| 0.00e+00|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.039|     0.046|     -0.83| 4.04e-01|

``` r
anova(obesity.glm3a,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age as covarite

|term                    | df| deviance| df.residual| residual.deviance| p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                    | NA|       NA|       39517|             52691|      NA|
|BMI_cat.Ob.NonOb        |  1|     1355|       39516|             51336|   0.000|
|Stress                  |  1|        2|       39515|             51334|   0.161|
|age                     |  1|     6422|       39514|             44912|   0.000|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       39513|             44911|   0.404|

``` r
#adding in age and gender as covariates as a modifier
glm(HypertensionAny~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age and  gender as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age and  gender as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -4.238|     0.054|    -78.72| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.879|     0.031|     28.80| 0.00e+00|
|StressHigh                       |    0.187|     0.032|      5.85| 5.03e-09|
|GenderM                          |    0.282|     0.023|     12.24| 1.89e-34|
|age                              |    0.058|     0.001|     69.56| 0.00e+00|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.033|     0.046|     -0.72| 4.73e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age and gender as covarite

|term                    | df| deviance| df.residual| residual.deviance| p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL                    | NA|       NA|       39517|             52691|      NA|
|BMI_cat.Ob.NonOb        |  1|     1355|       39516|             51336|   0.000|
|Stress                  |  1|        2|       39515|             51334|   0.161|
|Gender                  |  1|      482|       39514|             50852|   0.000|
|age                     |  1|     6090|       39513|             44762|   0.000|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       39512|             44761|   0.474|

``` r
#adding in race and ethnicity
glm(HypertensionAny~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender and race as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender and race as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -4.224|     0.118|    -35.87| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.869|     0.031|     28.34| 0.00e+00|
|StressHigh                       |    0.181|     0.032|      5.65| 1.63e-08|
|GenderM                          |    0.289|     0.023|     12.51| 6.55e-36|
|age                              |    0.059|     0.001|     69.67| 0.00e+00|
|Race.EthnicityBlack              |    0.655|     0.122|      5.38| 7.60e-08|
|Race.EthnicityHispanic/Latino    |   -0.255|     0.142|     -1.80| 7.19e-02|
|Race.EthnicityOther              |   -0.259|     0.128|     -2.03| 4.28e-02|
|Race.EthnicityWhite              |   -0.092|     0.110|     -0.83| 4.04e-01|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.033|     0.047|     -0.72| 4.73e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender and race as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             52691|       NA|
|BMI_cat.Ob.NonOb        |  1|     1355|       39516|             51336| 0.00e+00|
|Stress                  |  1|        2|       39515|             51334| 1.61e-01|
|Gender                  |  1|      482|       39514|             50852| 0.00e+00|
|age                     |  1|     6090|       39513|             44762| 0.00e+00|
|Race.Ethnicity          |  4|      197|       39509|             44565| 1.82e-41|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       39508|             44564| 4.73e-01|

``` r
#adding in ses
glm(HypertensionAny~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender,  race and SES as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender,  race and SES as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -4.277|     0.119|    -36.08| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.864|     0.031|     28.13| 0.00e+00|
|StressHigh                       |    0.173|     0.032|      5.37| 7.78e-08|
|GenderM                          |    0.292|     0.023|     12.61| 1.89e-36|
|age                              |    0.059|     0.001|     69.74| 0.00e+00|
|Race.EthnicityBlack              |    0.584|     0.123|      4.75| 2.07e-06|
|Race.EthnicityHispanic/Latino    |   -0.279|     0.142|     -1.97| 4.93e-02|
|Race.EthnicityOther              |   -0.278|     0.128|     -2.17| 3.00e-02|
|Race.EthnicityWhite              |   -0.100|     0.110|     -0.91| 3.64e-01|
|disadvantage13_17_qrtl2          |    0.065|     0.029|      2.20| 2.77e-02|
|disadvantage13_17_qrtl3          |    0.093|     0.033|      2.84| 4.51e-03|
|disadvantage13_17_qrtl4          |    0.180|     0.042|      4.28| 1.88e-05|
|disadvantage13_17_qrtlNA         |    0.021|     0.045|      0.47| 6.37e-01|
|BMI_cat.Ob.NonObObese:StressHigh |   -0.034|     0.047|     -0.73| 4.66e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender,  race and SES as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on hypertension, with stress as a modifier and age, gender,  race and SES as covariates

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       39517|             52691|       NA|
|BMI_cat.Ob.NonOb        |  1|     1355|       39516|             51336| 0.00e+00|
|Stress                  |  1|        2|       39515|             51334| 1.61e-01|
|Gender                  |  1|      482|       39514|             50852| 0.00e+00|
|age                     |  1|     6090|       39513|             44762| 0.00e+00|
|Race.Ethnicity          |  4|      197|       39509|             44565| 1.82e-41|
|disadvantage13_17_qrtl  |  4|       22|       39505|             44543| 2.13e-04|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       39504|             44542| 4.66e-01|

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
|Low    |Non-Obese        |Asian           |   306|
|Low    |Non-Obese        |Black           |   393|
|Low    |Non-Obese        |Hispanic/Latino |   243|
|Low    |Non-Obese        |Other           |   433|
|Low    |Non-Obese        |White           | 12151|
|Low    |Obese            |Asian           |    43|
|Low    |Obese            |Black           |   483|
|Low    |Obese            |Hispanic/Latino |   186|
|Low    |Obese            |Other           |   298|
|Low    |Obese            |White           |  8273|
|High   |Non-Obese        |Asian           |   185|
|High   |Non-Obese        |Black           |   389|
|High   |Non-Obese        |Hispanic/Latino |   187|
|High   |Non-Obese        |Other           |   303|
|High   |Non-Obese        |White           |  8182|
|High   |Obese            |Asian           |    42|
|High   |Obese            |Black           |   469|
|High   |Obese            |Hispanic/Latino |   160|
|High   |Obese            |Other           |   236|
|High   |Obese            |White           |  6556|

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
|Low    |Non-Obese        |     25.2|     53.1|   3.00|   17.6| 13526| 13526|
|Low    |Obese            |     36.1|     54.6|   5.97|   14.7|  9283|  9283|
|High   |Non-Obese        |     25.1|     51.1|   3.15|   17.7|  9246|  9246|
|High   |Obese            |     36.7|     52.6|   6.24|   14.7|  7463|  7463|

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
|Low    |Non-Obese        |     25.2|     53.1|   3.00|   17.6| 13526| 13526|
|Low    |Obese            |     36.1|     54.6|   5.97|   14.7|  9283|  9283|
|High   |Non-Obese        |     25.1|     51.1|   3.15|   17.7|  9246|  9246|
|High   |Obese            |     36.7|     52.6|   6.24|   14.7|  7463|  7463|

# CSV Output


``` r
# Writes hypertension-comorbidity-results.csv: Obesity, Stress, and Obesity×Stress coefficients
# from the crude (obesity.glm2) and adjusted (obesity.glm4: + Gender + age + Race.Ethnicity)
# binary-BMI (Obese/Non-Obese) models. Combined into comorbidity_data.csv by
# multivariate-analysis-summary.Rmd.
terms.of.interest <- c("BMI_cat.Ob.NonObObese", "StressHigh", "BMI_cat.Ob.NonObObese:StressHigh")

bind_rows(
  obesity.glm2 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Crude"),
  obesity.glm4 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Adjusted")
) %>%
  mutate(Comorbidity = "Hypertension") %>%
  select(Comorbidity, model, term, estimate, std.error, p.value) -> hypertension.results

write_csv(hypertension.results, "hypertension-comorbidity-results.csv")
kable(hypertension.results,
      caption = "Key model coefficients from binary-BMI models for Hypertension",
      digits = c(0, 0, 0, 3, 3, 3))
```



Table: Key model coefficients from binary-BMI models for Hypertension

|Comorbidity  |model    |term                             | estimate| std.error| p.value|
|:------------|:--------|:--------------------------------|--------:|---------:|-------:|
|Hypertension |Crude    |BMI_cat.Ob.NonObObese            |    0.789|     0.028|   0.000|
|Hypertension |Crude    |StressHigh                       |    0.050|     0.029|   0.088|
|Hypertension |Crude    |BMI_cat.Ob.NonObObese:StressHigh |   -0.043|     0.043|   0.319|
|Hypertension |Adjusted |BMI_cat.Ob.NonObObese            |    0.869|     0.031|   0.000|
|Hypertension |Adjusted |StressHigh                       |    0.181|     0.032|   0.000|
|Hypertension |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |   -0.033|     0.047|   0.473|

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
