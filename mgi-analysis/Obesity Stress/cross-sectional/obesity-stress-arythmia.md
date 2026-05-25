---
title: "Association of Obesity and Stress with Cardiac Arrythmia"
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

To test the effect modification of obesity on the stress-arrythmia relationships.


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
  filter(!(is.na(CardiacArrhythmias))) %>%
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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:50:12 2026. This dataset has 36650 values.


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

# Arrhythmias Rates by BMI

Stratified diagnoses by various BMI categories

## Arrhythmias by BMI Category


``` r
#calculating arrythmia rates by bmi category
with(combined.data, table(CardiacArrhythmias,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CardiacArrhythmias,
              values_from = Freq) %>%
  rename(CardiacArrhythmias=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CardiacArrhythmias+NonDisease) %>%
  mutate(Percent=CardiacArrhythmias/Total*100) -> arrythmia.bmi.counts

kable(arrythmia.bmi.counts, caption="Arrhythmias rates by BMI category")
```



Table: Arrhythmias rates by BMI category

|BMI_cat         |Gender | NonDisease| CardiacArrhythmias| Total| Percent|
|:---------------|:------|----------:|------------------:|-----:|-------:|
|Underweight     |F      |        176|                 72|   248|    29.0|
|Normal          |F      |       4235|               1185|  5420|    21.9|
|Overweight      |F      |       4150|               1172|  5322|    22.0|
|Class I Obese   |F      |       2900|                969|  3869|    25.0|
|Class II Obese  |F      |       1696|                572|  2268|    25.2|
|Class III Obese |F      |       1600|                564|  2164|    26.1|
|Underweight     |M      |         79|                 37|   116|    31.9|
|Normal          |M      |       2612|                970|  3582|    27.1|
|Overweight      |M      |       4566|               1861|  6427|    29.0|
|Class I Obese   |M      |       2996|               1342|  4338|    30.9|
|Class II Obese  |M      |       1277|                612|  1889|    32.4|
|Class III Obese |M      |        688|                319|  1007|    31.7|

``` r
library(ggplot2)

ggplot(arrythmia.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Arrhythmias",
       title="Effects of Chronic Stress on Arrhythmias Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/arrythmia-BMI-1.png)<!-- -->

## Arrhythmias Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating arrythmia rates by bmi category and stress
with(combined.data, table(CardiacArrhythmias,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CardiacArrhythmias,
              values_from = Freq) %>%
  rename(CardiacArrhythmias=`1`,
         NonCardiacArrhythmias=`0`) %>%
  mutate(Total=CardiacArrhythmias+NonCardiacArrhythmias) %>%
  mutate(Percent=CardiacArrhythmias/Total*100) -> arrythmia.bmi.stress.counts

library(ggplot2)

kable(arrythmia.bmi.stress.counts, caption="Arrhythmias rates by BMI category")
```



Table: Arrhythmias rates by BMI category

|BMI_cat         |Stress |Gender | NonCardiacArrhythmias| CardiacArrhythmias| Total| Percent|
|:---------------|:------|:------|---------------------:|------------------:|-----:|-------:|
|Underweight     |Low    |F      |                    80|                 36|   116|    31.0|
|Normal          |Low    |F      |                  2540|                674|  3214|    21.0|
|Overweight      |Low    |F      |                  2378|                663|  3041|    21.8|
|Class I Obese   |Low    |F      |                  1609|                483|  2092|    23.1|
|Class II Obese  |Low    |F      |                   894|                311|  1205|    25.8|
|Class III Obese |Low    |F      |                   811|                273|  1084|    25.2|
|Underweight     |High   |F      |                    96|                 36|   132|    27.3|
|Normal          |High   |F      |                  1695|                511|  2206|    23.2|
|Overweight      |High   |F      |                  1772|                509|  2281|    22.3|
|Class I Obese   |High   |F      |                  1291|                486|  1777|    27.3|
|Class II Obese  |High   |F      |                   802|                261|  1063|    24.6|
|Class III Obese |High   |F      |                   789|                291|  1080|    26.9|
|Underweight     |Low    |M      |                    38|                 15|    53|    28.3|
|Normal          |Low    |M      |                  1552|                583|  2135|    27.3|
|Overweight      |Low    |M      |                  2875|               1141|  4016|    28.4|
|Class I Obese   |Low    |M      |                  1843|                787|  2630|    29.9|
|Class II Obese  |Low    |M      |                   740|                348|  1088|    32.0|
|Class III Obese |Low    |M      |                   355|                175|   530|    33.0|
|Underweight     |High   |M      |                    41|                 22|    63|    34.9|
|Normal          |High   |M      |                  1060|                387|  1447|    26.7|
|Overweight      |High   |M      |                  1691|                720|  2411|    29.9|
|Class I Obese   |High   |M      |                  1153|                555|  1708|    32.5|
|Class II Obese  |High   |M      |                   537|                264|   801|    33.0|
|Class III Obese |High   |M      |                   333|                144|   477|    30.2|

``` r
ggplot(arrythmia.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Arrhythmias",
       title="Effects of Chronic Stress on Arrhythmias Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/arrythmia-complicated-BMI-stress-1.png)<!-- -->

### Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(CardiacArrhythmias~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on arrythmia", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on arrythmia

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -0.85|     0.114|     -7.43| 1.11e-13|
|BMI_catNormal          |    -0.31|     0.117|     -2.61| 8.93e-03|
|BMI_catOverweight      |    -0.21|     0.116|     -1.77| 7.71e-02|
|BMI_catClass I Obese   |    -0.09|     0.117|     -0.74| 4.59e-01|
|BMI_catClass II Obese  |    -0.07|     0.119|     -0.59| 5.54e-01|
|BMI_catClass III Obese |    -0.10|     0.121|     -0.84| 3.99e-01|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on arrythmia, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on arrythmia, 

|term    | df| deviance| df.residual| residual.deviance|  p.value|
|:-------|--:|--------:|-----------:|-----------------:|--------:|
|NULL    | NA|       NA|       36649|             42307|       NA|
|BMI_cat |  5|       58|       36644|             42249| 2.59e-11|

``` r
#adding in stress as a modifier
glm(CardiacArrhythmias~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on arrythmia, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on arrythmia, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -0.84|     0.168|     -5.01| 5.56e-07|
|BMI_catNormal                     |    -0.34|     0.171|     -2.00| 4.54e-02|
|BMI_catOverweight                 |    -0.23|     0.170|     -1.35| 1.76e-01|
|BMI_catClass I Obese              |    -0.16|     0.171|     -0.94| 3.46e-01|
|BMI_catClass II Obese             |    -0.07|     0.174|     -0.40| 6.91e-01|
|BMI_catClass III Obese            |    -0.12|     0.177|     -0.67| 5.05e-01|
|StressHigh                        |    -0.02|     0.229|     -0.09| 9.28e-01|
|BMI_catNormal:StressHigh          |     0.08|     0.235|      0.34| 7.33e-01|
|BMI_catOverweight:StressHigh      |     0.05|     0.233|      0.23| 8.19e-01|
|BMI_catClass I Obese:StressHigh   |     0.17|     0.235|      0.71| 4.76e-01|
|BMI_catClass II Obese:StressHigh  |    -0.01|     0.240|     -0.03| 9.75e-01|
|BMI_catClass III Obese:StressHigh |     0.03|     0.243|      0.12| 9.03e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             42307|       NA|
|BMI_cat        |  5|       58|       36644|             42249| 2.59e-11|
|Stress         |  1|        5|       36643|             42244| 2.09e-02|
|BMI_cat:Stress |  5|        6|       36638|             42238| 3.49e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(CardiacArrhythmias~BMI_cat+Stress+Stress:BMI_cat+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on arrythmia, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on arrythmia, with stress as a modifier and age and  gender as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -2.19|     0.177|    -12.38| 3.42e-35|
|BMI_catNormal                     |    -0.48|     0.176|     -2.71| 6.75e-03|
|BMI_catOverweight                 |    -0.52|     0.175|     -2.96| 3.12e-03|
|BMI_catClass I Obese              |    -0.45|     0.176|     -2.54| 1.09e-02|
|BMI_catClass II Obese             |    -0.30|     0.179|     -1.67| 9.57e-02|
|BMI_catClass III Obese            |    -0.23|     0.182|     -1.26| 2.07e-01|
|StressHigh                        |    -0.02|     0.236|     -0.08| 9.36e-01|
|GenderM                           |     0.24|     0.025|      9.57| 1.10e-21|
|age                               |     0.03|     0.001|     33.29| 0.00e+00|
|BMI_catNormal:StressHigh          |     0.13|     0.241|      0.54| 5.88e-01|
|BMI_catOverweight:StressHigh      |     0.12|     0.240|      0.50| 6.20e-01|
|BMI_catClass I Obese:StressHigh   |     0.23|     0.241|      0.96| 3.38e-01|
|BMI_catClass II Obese:StressHigh  |     0.05|     0.246|      0.20| 8.38e-01|
|BMI_catClass III Obese:StressHigh |     0.10|     0.249|      0.39| 7.00e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on arrythmia, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on arrythmia, with stress as a modifier and age and gender as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             42307|       NA|
|BMI_cat        |  5|       58|       36644|             42249| 2.59e-11|
|Stress         |  1|        5|       36643|             42244| 2.09e-02|
|Gender         |  1|      178|       36642|             42066| 1.69e-40|
|age            |  1|     1183|       36641|             40883| 0.00e+00|
|BMI_cat:Stress |  5|        6|       36636|             40877| 3.26e-01|

``` r
#adding in race and ethnicity
glm(CardiacArrhythmias~BMI_cat+Stress+Stress:BMI_cat+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on arrythmia, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on arrythmia, with stress as a modifier and age, gender and race as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -2.52|     0.211|    -11.96| 6.05e-33|
|BMI_catNormal                     |    -0.48|     0.176|     -2.74| 6.18e-03|
|BMI_catOverweight                 |    -0.53|     0.175|     -3.02| 2.55e-03|
|BMI_catClass I Obese              |    -0.46|     0.176|     -2.63| 8.47e-03|
|BMI_catClass II Obese             |    -0.32|     0.179|     -1.76| 7.84e-02|
|BMI_catClass III Obese            |    -0.25|     0.182|     -1.39| 1.64e-01|
|StressHigh                        |    -0.03|     0.236|     -0.13| 8.99e-01|
|GenderM                           |     0.24|     0.025|      9.65| 4.95e-22|
|age                               |     0.03|     0.001|     32.82| 0.00e+00|
|Race.EthnicityBlack               |     0.57|     0.133|      4.26| 2.02e-05|
|Race.EthnicityHispanic/Latino     |     0.09|     0.156|      0.60| 5.48e-01|
|Race.EthnicityOther               |     0.06|     0.141|      0.42| 6.75e-01|
|Race.EthnicityWhite               |     0.35|     0.121|      2.91| 3.63e-03|
|BMI_catNormal:StressHigh          |     0.14|     0.242|      0.57| 5.68e-01|
|BMI_catOverweight:StressHigh      |     0.13|     0.240|      0.53| 5.97e-01|
|BMI_catClass I Obese:StressHigh   |     0.24|     0.242|      1.00| 3.18e-01|
|BMI_catClass II Obese:StressHigh  |     0.06|     0.246|      0.23| 8.17e-01|
|BMI_catClass III Obese:StressHigh |     0.11|     0.250|      0.43| 6.71e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on arrythmia, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on arrythmia, with stress as a modifier and age, gender and race as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             42307|       NA|
|BMI_cat        |  5|       58|       36644|             42249| 2.59e-11|
|Stress         |  1|        5|       36643|             42244| 2.09e-02|
|Gender         |  1|      178|       36642|             42066| 1.69e-40|
|age            |  1|     1183|       36641|             40883| 0.00e+00|
|Race.Ethnicity |  4|       47|       36637|             40836| 1.37e-09|
|BMI_cat:Stress |  5|        6|       36632|             40830| 3.06e-01|

### Arrhythmias Rates by Quartiles


``` r
with(combined.data, table(CardiacArrhythmias,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CardiacArrhythmias,
              values_from = Freq) %>%
  rename(CardiacArrhythmias=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CardiacArrhythmias+NonDisease) %>%
  mutate(Percent=CardiacArrhythmias/Total*100) -> arrythmia.bmi.stress.quartile.counts

kable(arrythmia.bmi.stress.quartile.counts, caption="Arrhythmias Rates by BMI and Stress Quartile")
```



Table: Arrhythmias Rates by BMI and Stress Quartile

|BMI_cat.obese |Stress.quartile |Gender | NonDisease| CardiacArrhythmias| Total| Percent|
|:-------------|:---------------|:------|----------:|------------------:|-----:|-------:|
|Underweight   |(-0.016,4]      |F      |         62|                 29|    91|    31.9|
|Normal        |(-0.016,4]      |F      |       2118|                569|  2687|    21.2|
|Overweight    |(-0.016,4]      |F      |       2000|                554|  2554|    21.7|
|Obese         |(-0.016,4]      |F      |       2751|                883|  3634|    24.3|
|Underweight   |(12,16]         |F      |          4|                  0|     4|     0.0|
|Normal        |(12,16]         |F      |         47|                 26|    73|    35.6|
|Overweight    |(12,16]         |F      |         45|                 18|    63|    28.6|
|Obese         |(12,16]         |F      |         95|                 43|   138|    31.2|
|Underweight   |(4,8]           |F      |         80|                 35|   115|    30.4|
|Normal        |(4,8]           |F      |       1605|                453|  2058|    22.0|
|Overweight    |(4,8]           |F      |       1627|                438|  2065|    21.2|
|Obese         |(4,8]           |F      |       2495|                852|  3347|    25.5|
|Underweight   |(8,12]          |F      |         30|                  8|    38|    21.1|
|Normal        |(8,12]          |F      |        465|                137|   602|    22.8|
|Overweight    |(8,12]          |F      |        478|                162|   640|    25.3|
|Obese         |(8,12]          |F      |        855|                327|  1182|    27.7|
|Underweight   |(-0.016,4]      |M      |         27|                 15|    42|    35.7|
|Normal        |(-0.016,4]      |M      |       1335|                502|  1837|    27.3|
|Overweight    |(-0.016,4]      |M      |       2488|                989|  3477|    28.4|
|Obese         |(-0.016,4]      |M      |       2499|               1113|  3612|    30.8|
|Underweight   |(12,16]         |M      |          3|                  1|     4|    25.0|
|Normal        |(12,16]         |M      |         33|                  8|    41|    19.5|
|Overweight    |(12,16]         |M      |         39|                 18|    57|    31.6|
|Obese         |(12,16]         |M      |         58|                 21|    79|    26.6|
|Underweight   |(4,8]           |M      |         39|                 15|    54|    27.8|
|Normal        |(4,8]           |M      |        989|                367|  1356|    27.1|
|Overweight    |(4,8]           |M      |       1691|                697|  2388|    29.2|
|Obese         |(4,8]           |M      |       1889|                904|  2793|    32.4|
|Underweight   |(8,12]          |M      |         10|                  6|    16|    37.5|
|Normal        |(8,12]          |M      |        255|                 93|   348|    26.7|
|Overweight    |(8,12]          |M      |        348|                157|   505|    31.1|
|Obese         |(8,12]          |M      |        515|                235|   750|    31.3|

``` r
ggplot(arrythmia.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent CardiacArrhythmias",
       title="Effects of Chronic Stress on Arrhythmias",
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.15,0.75))
```

![](figures/arrythmia-BMI-stress-quartile-1.png)<!-- -->

## Arrhythmias Rates by Normal Obesity and Stress


``` r
#calculating arrythmia rates by bmi category, stress and gender
with(combined.data, table(CardiacArrhythmias,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CardiacArrhythmias,
              values_from = Freq) %>%
  rename(CardiacArrhythmias=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CardiacArrhythmias+NonDisease) %>%
  mutate(Percent=CardiacArrhythmias/Total*100) -> arrythmia.bmi.stress.gender.counts

kable(arrythmia.bmi.stress.gender.counts, caption="Arrhythmias Rates by BMI and Stress")
```



Table: Arrhythmias Rates by BMI and Stress

|BMI_cat.obese |Stress |Gender | NonDisease| CardiacArrhythmias| Total| Percent|
|:-------------|:------|:------|----------:|------------------:|-----:|-------:|
|Underweight   |Low    |F      |         80|                 36|   116|    31.0|
|Normal        |Low    |F      |       2540|                674|  3214|    21.0|
|Overweight    |Low    |F      |       2378|                663|  3041|    21.8|
|Obese         |Low    |F      |       3314|               1067|  4381|    24.4|
|Underweight   |High   |F      |         96|                 36|   132|    27.3|
|Normal        |High   |F      |       1695|                511|  2206|    23.2|
|Overweight    |High   |F      |       1772|                509|  2281|    22.3|
|Obese         |High   |F      |       2882|               1038|  3920|    26.5|
|Underweight   |Low    |M      |         38|                 15|    53|    28.3|
|Normal        |Low    |M      |       1552|                583|  2135|    27.3|
|Overweight    |Low    |M      |       2875|               1141|  4016|    28.4|
|Obese         |Low    |M      |       2938|               1310|  4248|    30.8|
|Underweight   |High   |M      |         41|                 22|    63|    34.9|
|Normal        |High   |M      |       1060|                387|  1447|    26.7|
|Overweight    |High   |M      |       1691|                720|  2411|    29.9|
|Obese         |High   |M      |       2023|                963|  2986|    32.3|

``` r
ggplot(arrythmia.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Arrhythmias",
       title="Effects of Chronic Stress on Arrhythmias",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/arrythmia-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(CardiacArrhythmias~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on Arrhythmias", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on Arrhythmias

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -0.85|     0.114|     -7.43| 1.11e-13|
|BMI_cat.obeseNormal     |    -0.31|     0.117|     -2.61| 8.93e-03|
|BMI_cat.obeseOverweight |    -0.21|     0.116|     -1.77| 7.71e-02|
|BMI_cat.obeseObese      |    -0.09|     0.116|     -0.74| 4.60e-01|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Arrhythmias, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Arrhythmias, 

|term          | df| deviance| df.residual| residual.deviance|  p.value|
|:-------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL          | NA|       NA|       36649|             42307|       NA|
|BMI_cat.obese |  3|       58|       36646|             42249| 1.54e-12|

``` r
#adding in stress as a modifier
glm(CardiacArrhythmias~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on Arrhythmias, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on Arrhythmias, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -0.84|     0.168|     -5.01| 5.56e-07|
|BMI_cat.obeseNormal                |    -0.34|     0.171|     -2.00| 4.54e-02|
|BMI_cat.obeseOverweight            |    -0.23|     0.170|     -1.35| 1.76e-01|
|BMI_cat.obeseObese                 |    -0.13|     0.169|     -0.76| 4.49e-01|
|StressHigh                         |    -0.02|     0.229|     -0.09| 9.28e-01|
|BMI_cat.obeseNormal:StressHigh     |     0.08|     0.235|      0.34| 7.33e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.05|     0.233|      0.23| 8.19e-01|
|BMI_cat.obeseObese:StressHigh      |     0.09|     0.232|      0.39| 6.95e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Arrhythmias, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Arrhythmias, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             42307|       NA|
|BMI_cat.obese        |  3|       58|       36646|             42249| 1.54e-12|
|Stress               |  1|        5|       36645|             42244| 2.16e-02|
|BMI_cat.obese:Stress |  3|        1|       36642|             42244| 9.04e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(CardiacArrhythmias~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on Arrhythmias, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on Arrhythmias, with stress as a modifier and age and  gender as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -2.18|     0.177|    -12.32| 7.02e-35|
|BMI_cat.obeseNormal                |    -0.47|     0.176|     -2.70| 6.95e-03|
|BMI_cat.obeseOverweight            |    -0.51|     0.175|     -2.93| 3.35e-03|
|BMI_cat.obeseObese                 |    -0.36|     0.174|     -2.09| 3.66e-02|
|StressHigh                         |    -0.02|     0.236|     -0.08| 9.37e-01|
|GenderM                            |     0.23|     0.025|      9.26| 2.06e-20|
|age                                |     0.03|     0.001|     33.18| 0.00e+00|
|BMI_cat.obeseNormal:StressHigh     |     0.13|     0.241|      0.54| 5.89e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.12|     0.240|      0.49| 6.22e-01|
|BMI_cat.obeseObese:StressHigh      |     0.16|     0.239|      0.67| 5.03e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Arrhythmias, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Arrhythmias, with stress as a modifier and age and gender as covarite

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             42307|       NA|
|BMI_cat.obese        |  3|       58|       36646|             42249| 1.54e-12|
|Stress               |  1|        5|       36645|             42244| 2.16e-02|
|Gender               |  1|      177|       36644|             42068| 2.82e-40|
|age                  |  1|     1173|       36643|             40894| 0.00e+00|
|BMI_cat.obese:Stress |  3|        1|       36640|             40893| 8.19e-01|

``` r
#adding in race and ethnicity
glm(CardiacArrhythmias~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -2.51|     0.211|    -11.93| 7.80e-33|
|BMI_cat.obeseNormal                |    -0.48|     0.176|     -2.73| 6.32e-03|
|BMI_cat.obeseOverweight            |    -0.53|     0.175|     -3.00| 2.71e-03|
|BMI_cat.obeseObese                 |    -0.38|     0.175|     -2.19| 2.83e-02|
|StressHigh                         |    -0.03|     0.236|     -0.13| 8.99e-01|
|GenderM                            |     0.23|     0.025|      9.36| 8.05e-21|
|age                                |     0.03|     0.001|     32.72| 0.00e+00|
|Race.EthnicityBlack                |     0.58|     0.133|      4.35| 1.35e-05|
|Race.EthnicityHispanic/Latino      |     0.10|     0.155|      0.63| 5.26e-01|
|Race.EthnicityOther                |     0.07|     0.141|      0.48| 6.33e-01|
|Race.EthnicityWhite                |     0.36|     0.121|      2.96| 3.08e-03|
|BMI_cat.obeseNormal:StressHigh     |     0.14|     0.242|      0.57| 5.69e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.13|     0.240|      0.53| 5.99e-01|
|BMI_cat.obeseObese:StressHigh      |     0.17|     0.239|      0.71| 4.80e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Arrhythmias, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Arrhythmias, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             42307|       NA|
|BMI_cat.obese        |  3|       58|       36646|             42249| 1.54e-12|
|Stress               |  1|        5|       36645|             42244| 2.16e-02|
|Gender               |  1|      177|       36644|             42068| 2.82e-40|
|age                  |  1|     1173|       36643|             40894| 0.00e+00|
|Race.Ethnicity       |  4|       48|       36639|             40846| 8.27e-10|
|BMI_cat.obese:Stress |  3|        1|       36636|             40845| 8.03e-01|

# Arrhythmias Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(CardiacArrhythmias,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=CardiacArrhythmias,
              values_from = Freq) %>%
  rename(CardiacArrhythmias=`1`,
         NonDisease=`0`) %>%
  mutate(Total=CardiacArrhythmias+NonDisease) %>%
  mutate(Percent=CardiacArrhythmias/Total*100) -> arrythmia.BMI_cat.Ob.NonOb.stress.counts

kable(arrythmia.BMI_cat.Ob.NonOb.stress.counts, caption="Arrhythmias Rates by Obese or not and Stress")
```



Table: Arrhythmias Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress |Gender | NonDisease| CardiacArrhythmias| Total| Percent|
|:----------------|:------|:------|----------:|------------------:|-----:|-------:|
|Non-Obese        |Low    |F      |       4998|               1373|  6371|    21.6|
|Obese            |Low    |F      |       3314|               1067|  4381|    24.4|
|Non-Obese        |High   |F      |       3563|               1056|  4619|    22.9|
|Obese            |High   |F      |       2882|               1038|  3920|    26.5|
|Non-Obese        |Low    |M      |       4465|               1739|  6204|    28.0|
|Obese            |Low    |M      |       2938|               1310|  4248|    30.8|
|Non-Obese        |High   |M      |       2792|               1129|  3921|    28.8|
|Obese            |High   |M      |       2023|                963|  2986|    32.3|

``` r
ggplot(arrythmia.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Arrhythmias",
       title="Effects of Chronic Stress on Arrhythmias",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/arrythmia-BMI-obese-nonobese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(CardiacArrhythmias~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia

|term                  | estimate| std.error| statistic|  p.value|
|:---------------------|--------:|---------:|---------:|--------:|
|(Intercept)           |   -1.094|     0.016|    -68.92| 0.00e+00|
|BMI_cat.Ob.NonObObese |    0.159|     0.024|      6.64| 3.14e-11|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, 

|term             | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL             | NA|       NA|       36649|             42307|       NA|
|BMI_cat.Ob.NonOb |  1|       44|       36648|             42264| 3.32e-11|

``` r
#adding in stress as a modifier
glm(CardiacArrhythmias~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier

|term                             | estimate| std.error| statistic|    p.value|
|:--------------------------------|--------:|---------:|---------:|----------:|
|(Intercept)                      |   -1.112|     0.021|    -53.82| 0.00000000|
|BMI_cat.Ob.NonObObese            |    0.145|     0.032|      4.57| 0.00000488|
|StressHigh                       |    0.044|     0.032|      1.38| 0.16805779|
|BMI_cat.Ob.NonObObese:StressHigh |    0.026|     0.048|      0.54| 0.59046637|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             42307|       NA|
|BMI_cat.Ob.NonOb        |  1|       44|       36648|             42264| 3.32e-11|
|Stress                  |  1|        5|       36647|             42258| 1.93e-02|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36646|             42258| 5.90e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(CardiacArrhythmias~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age and  gender as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age and  gender as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.661|     0.050|    -53.23| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.126|     0.032|      3.90| 9.48e-05|
|StressHigh                       |    0.106|     0.033|      3.22| 1.29e-03|
|GenderM                          |    0.221|     0.024|      9.06| 1.25e-19|
|age                              |    0.026|     0.001|     33.07| 0.00e+00|
|BMI_cat.Ob.NonObObese:StressHigh |    0.034|     0.049|      0.69| 4.88e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age and gender as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             42307|       NA|
|BMI_cat.Ob.NonOb        |  1|       44|       36648|             42264| 3.32e-11|
|Stress                  |  1|        5|       36647|             42258| 1.93e-02|
|Gender                  |  1|      181|       36646|             42077| 2.29e-41|
|age                     |  1|     1168|       36645|             40908| 0.00e+00|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36644|             40908| 4.88e-01|

``` r
#adding in race and ethnicity
glm(CardiacArrhythmias~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender and race as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender and race as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.991|     0.127|    -23.62| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.117|     0.032|      3.62| 2.89e-04|
|StressHigh                       |    0.103|     0.033|      3.11| 1.84e-03|
|GenderM                          |    0.223|     0.024|      9.15| 5.96e-20|
|age                              |    0.026|     0.001|     32.59| 0.00e+00|
|Race.EthnicityBlack              |    0.566|     0.133|      4.25| 2.13e-05|
|Race.EthnicityHispanic/Latino    |    0.087|     0.155|      0.56| 5.77e-01|
|Race.EthnicityOther              |    0.057|     0.141|      0.40| 6.87e-01|
|Race.EthnicityWhite              |    0.350|     0.121|      2.88| 3.93e-03|
|BMI_cat.Ob.NonObObese:StressHigh |    0.035|     0.049|      0.71| 4.77e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender and race as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             42307|       NA|
|BMI_cat.Ob.NonOb        |  1|       44|       36648|             42264| 3.32e-11|
|Stress                  |  1|        5|       36647|             42258| 1.93e-02|
|Gender                  |  1|      181|       36646|             42077| 2.29e-41|
|age                     |  1|     1168|       36645|             40908| 0.00e+00|
|Race.Ethnicity          |  4|       48|       36641|             40861| 1.18e-09|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       36640|             40860| 4.77e-01|

``` r
#adding in ses
glm(CardiacArrhythmias~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender, race and SES as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender, race and SES as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.949|     0.127|    -23.14| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.122|     0.032|      3.77| 1.66e-04|
|StressHigh                       |    0.109|     0.033|      3.29| 1.01e-03|
|GenderM                          |    0.223|     0.024|      9.12| 7.40e-20|
|age                              |    0.026|     0.001|     32.48| 0.00e+00|
|Race.EthnicityBlack              |    0.578|     0.134|      4.30| 1.69e-05|
|Race.EthnicityHispanic/Latino    |    0.095|     0.156|      0.61| 5.43e-01|
|Race.EthnicityOther              |    0.066|     0.141|      0.47| 6.39e-01|
|Race.EthnicityWhite              |    0.356|     0.121|      2.93| 3.41e-03|
|disadvantage13_17_qrtl2          |   -0.072|     0.031|     -2.34| 1.90e-02|
|disadvantage13_17_qrtl3          |   -0.116|     0.035|     -3.33| 8.63e-04|
|disadvantage13_17_qrtl4          |   -0.046|     0.044|     -1.03| 3.03e-01|
|disadvantage13_17_qrtlNA         |   -0.062|     0.048|     -1.31| 1.89e-01|
|BMI_cat.Ob.NonObObese:StressHigh |    0.034|     0.049|      0.69| 4.89e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender, race and SES as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on arrythmia, with stress as a modifier and age, gender, race and SES as covariates

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             42307|       NA|
|BMI_cat.Ob.NonOb        |  1|       44|       36648|             42264| 3.32e-11|
|Stress                  |  1|        5|       36647|             42258| 1.93e-02|
|Gender                  |  1|      181|       36646|             42077| 2.29e-41|
|age                     |  1|     1168|       36645|             40908| 0.00e+00|
|Race.Ethnicity          |  4|       48|       36641|             40861| 1.18e-09|
|disadvantage13_17_qrtl  |  4|       13|       36637|             40848| 1.33e-02|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36636|             40848| 4.89e-01|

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
# Writes arrhythmia-comorbidity-results.csv: Obesity, Stress, and Obesity×Stress coefficients
# from the crude (obesity.glm2) and adjusted (obesity.glm4: + Gender + age + Race.Ethnicity)
# binary-BMI (Obese/Non-Obese) models. Combined into comorbidity_data.csv by
# multivariate-analysis-summary.Rmd.
terms.of.interest <- c("BMI_cat.Ob.NonObObese", "StressHigh", "BMI_cat.Ob.NonObObese:StressHigh")

bind_rows(
  obesity.glm2 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Crude"),
  obesity.glm4 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Adjusted")
) %>%
  mutate(Comorbidity = "Cardiac Arrhythmia") %>%
  select(Comorbidity, model, term, estimate, std.error, p.value) -> arrhythmia.results

write_csv(arrhythmia.results, "arrhythmia-comorbidity-results.csv")
kable(arrhythmia.results,
      caption = "Key model coefficients from binary-BMI models for Cardiac Arrhythmia",
      digits = c(0, 0, 0, 3, 3, 3))
```



Table: Key model coefficients from binary-BMI models for Cardiac Arrhythmia

|Comorbidity        |model    |term                             | estimate| std.error| p.value|
|:------------------|:--------|:--------------------------------|--------:|---------:|-------:|
|Cardiac Arrhythmia |Crude    |BMI_cat.Ob.NonObObese            |    0.145|     0.032|   0.000|
|Cardiac Arrhythmia |Crude    |StressHigh                       |    0.044|     0.032|   0.168|
|Cardiac Arrhythmia |Crude    |BMI_cat.Ob.NonObObese:StressHigh |    0.026|     0.048|   0.590|
|Cardiac Arrhythmia |Adjusted |BMI_cat.Ob.NonObObese            |    0.117|     0.032|   0.000|
|Cardiac Arrhythmia |Adjusted |StressHigh                       |    0.103|     0.033|   0.002|
|Cardiac Arrhythmia |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |    0.035|     0.049|   0.477|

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
