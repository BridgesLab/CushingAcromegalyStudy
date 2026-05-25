---
title: "Association of Obesity and Stress with Liver Disease"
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

To test the effect modification of obesity on the stress-liver.disease relationships.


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
combined.data <- read_csv(input.file, na="-99") %>%
  filter(!(is.na(LiverDisease))) %>%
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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:49:20 2026. This dataset has 36650 values.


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
  mutate(Stress=relevel(as.factor(High.Stress),ref="Low")) #set low as reference value
```

# Liver Disease Complication Rates by BMI

Stratified diagnoses by various BMI categories

## Liver Disease by BMI Category


``` r
#calculating liver-disease rates by bmi category
with(combined.data, table(LiverDisease,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=LiverDisease,
              values_from = Freq) %>%
  rename(LiverDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=LiverDisease+NonDisease) %>%
  mutate(Percent=LiverDisease/Total*100) -> liver.disease.bmi.counts

kable(liver.disease.bmi.counts, caption="Liver disease rates by BMI category")
```



Table: Liver disease rates by BMI category

|BMI_cat         |Gender | NonDisease| LiverDisease| Total| Percent|
|:---------------|:------|----------:|------------:|-----:|-------:|
|Underweight     |F      |        214|           34|   248|   13.71|
|Normal          |F      |       4903|          517|  5420|    9.54|
|Overweight      |F      |       4786|          536|  5322|   10.07|
|Class I Obese   |F      |       3363|          506|  3869|   13.08|
|Class II Obese  |F      |       1969|          299|  2268|   13.18|
|Class III Obese |F      |       1815|          349|  2164|   16.13|
|Underweight     |M      |         95|           21|   116|   18.10|
|Normal          |M      |       3173|          409|  3582|   11.42|
|Overweight      |M      |       5733|          694|  6427|   10.80|
|Class I Obese   |M      |       3829|          509|  4338|   11.73|
|Class II Obese  |M      |       1633|          256|  1889|   13.55|
|Class III Obese |M      |        866|          141|  1007|   14.00|

``` r
library(ggplot2)

ggplot(liver.disease.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Liver Disease",
       title="Effects of Chronic Stress on Liver Disease Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/liver-disease-complicated-BMI-1.png)<!-- -->

## Liver Disease Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating liver.disease rates by bmi category and stress
with(combined.data, table(LiverDisease,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=LiverDisease,
              values_from = Freq) %>%
  rename(LiverDisease=`1`,
         NonLiverDisease=`0`) %>%
  mutate(Total=LiverDisease+NonLiverDisease) %>%
  mutate(Percent=LiverDisease/Total*100) -> liver.disease.bmi.stress.counts

library(ggplot2)

kable(liver.disease.bmi.stress.counts, caption="Liver Disease rates by BMI category")
```



Table: Liver Disease rates by BMI category

|BMI_cat         |Stress |Gender | NonLiverDisease| LiverDisease| Total| Percent|
|:---------------|:------|:------|---------------:|------------:|-----:|-------:|
|Underweight     |Low    |F      |             103|           13|   116|   11.21|
|Normal          |Low    |F      |            2924|          290|  3214|    9.02|
|Overweight      |Low    |F      |            2760|          281|  3041|    9.24|
|Class I Obese   |Low    |F      |            1845|          247|  2092|   11.81|
|Class II Obese  |Low    |F      |            1045|          160|  1205|   13.28|
|Class III Obese |Low    |F      |             921|          163|  1084|   15.04|
|Underweight     |High   |F      |             111|           21|   132|   15.91|
|Normal          |High   |F      |            1979|          227|  2206|   10.29|
|Overweight      |High   |F      |            2026|          255|  2281|   11.18|
|Class I Obese   |High   |F      |            1518|          259|  1777|   14.57|
|Class II Obese  |High   |F      |             924|          139|  1063|   13.08|
|Class III Obese |High   |F      |             894|          186|  1080|   17.22|
|Underweight     |Low    |M      |              44|            9|    53|   16.98|
|Normal          |Low    |M      |            1906|          229|  2135|   10.73|
|Overweight      |Low    |M      |            3600|          416|  4016|   10.36|
|Class I Obese   |Low    |M      |            2332|          298|  2630|   11.33|
|Class II Obese  |Low    |M      |             954|          134|  1088|   12.32|
|Class III Obese |Low    |M      |             462|           68|   530|   12.83|
|Underweight     |High   |M      |              51|           12|    63|   19.05|
|Normal          |High   |M      |            1267|          180|  1447|   12.44|
|Overweight      |High   |M      |            2133|          278|  2411|   11.53|
|Class I Obese   |High   |M      |            1497|          211|  1708|   12.35|
|Class II Obese  |High   |M      |             679|          122|   801|   15.23|
|Class III Obese |High   |M      |             404|           73|   477|   15.30|

``` r
ggplot(liver.disease.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Liver Disease",
       title="Effects of Chronic Stress on Liver Disease Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/liver.disease-complicated-BMI-stress-1.png)<!-- -->

### Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(LiverDisease~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver.disease", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver.disease

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -1.73|     0.146|    -11.79| 4.20e-32|
|BMI_catNormal          |    -0.44|     0.150|     -2.92| 3.46e-03|
|BMI_catOverweight      |    -0.42|     0.149|     -2.81| 4.92e-03|
|BMI_catClass I Obese   |    -0.23|     0.150|     -1.55| 1.22e-01|
|BMI_catClass II Obese  |    -0.14|     0.153|     -0.94| 3.47e-01|
|BMI_catClass III Obese |     0.03|     0.154|      0.17| 8.64e-01|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver.disease, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver.disease, 

|term    | df| deviance| df.residual| residual.deviance|  p.value|
|:-------|--:|--------:|-----------:|-----------------:|--------:|
|NULL    | NA|       NA|       36649|             26385|       NA|
|BMI_cat |  5|       93|       36644|             26292| 1.32e-18|

``` r
#adding in stress as a modifier
glm(LiverDisease~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver.disease, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver.disease, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -1.90|     0.229|     -8.31| 9.66e-17|
|BMI_catNormal                     |    -0.33|     0.233|     -1.42| 1.55e-01|
|BMI_catOverweight                 |    -0.31|     0.232|     -1.34| 1.79e-01|
|BMI_catClass I Obese              |    -0.14|     0.233|     -0.59| 5.56e-01|
|BMI_catClass II Obese             |    -0.02|     0.237|     -0.07| 9.41e-01|
|BMI_catClass III Obese            |     0.11|     0.239|      0.46| 6.46e-01|
|StressHigh                        |     0.31|     0.298|      1.03| 3.01e-01|
|BMI_catNormal:StressHigh          |    -0.15|     0.306|     -0.50| 6.15e-01|
|BMI_catOverweight:StressHigh      |    -0.15|     0.304|     -0.50| 6.18e-01|
|BMI_catClass I Obese:StressHigh   |    -0.13|     0.305|     -0.43| 6.69e-01|
|BMI_catClass II Obese:StressHigh  |    -0.21|     0.312|     -0.66| 5.07e-01|
|BMI_catClass III Obese:StressHigh |    -0.13|     0.314|     -0.42| 6.78e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             26385|       NA|
|BMI_cat        |  5|       93|       36644|             26292| 1.32e-18|
|Stress         |  1|       23|       36643|             26269| 1.48e-06|
|BMI_cat:Stress |  5|        1|       36638|             26268| 9.79e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(LiverDisease~BMI_cat+Stress+Stress:BMI_cat+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver.disease, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver.disease, with stress as a modifier and age and  gender as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -2.65|     0.236|    -11.23| 3.06e-29|
|BMI_catNormal                     |    -0.38|     0.235|     -1.64| 1.02e-01|
|BMI_catOverweight                 |    -0.43|     0.234|     -1.84| 6.64e-02|
|BMI_catClass I Obese              |    -0.26|     0.235|     -1.09| 2.75e-01|
|BMI_catClass II Obese             |    -0.12|     0.238|     -0.49| 6.25e-01|
|BMI_catClass III Obese            |     0.06|     0.241|      0.24| 8.14e-01|
|StressHigh                        |     0.32|     0.300|      1.06| 2.90e-01|
|GenderM                           |    -0.02|     0.033|     -0.59| 5.58e-01|
|age                               |     0.02|     0.001|     14.66| 1.17e-48|
|BMI_catNormal:StressHigh          |    -0.13|     0.308|     -0.44| 6.63e-01|
|BMI_catOverweight:StressHigh      |    -0.13|     0.306|     -0.43| 6.70e-01|
|BMI_catClass I Obese:StressHigh   |    -0.11|     0.307|     -0.37| 7.10e-01|
|BMI_catClass II Obese:StressHigh  |    -0.19|     0.313|     -0.60| 5.50e-01|
|BMI_catClass III Obese:StressHigh |    -0.10|     0.316|     -0.32| 7.46e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver.disease, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver.disease, with stress as a modifier and age and gender as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             26385|       NA|
|BMI_cat        |  5|       93|       36644|             26292| 1.32e-18|
|Stress         |  1|       23|       36643|             26269| 1.48e-06|
|Gender         |  1|        1|       36642|             26268| 2.77e-01|
|age            |  1|      222|       36641|             26046| 3.93e-50|
|BMI_cat:Stress |  5|        1|       36636|             26045| 9.82e-01|

``` r
#adding in race and ethnicity
glm(LiverDisease~BMI_cat+Stress+Stress:BMI_cat+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver.disease, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver.disease, with stress as a modifier and age, gender and race as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -2.63|     0.273|     -9.63| 5.74e-22|
|BMI_catNormal                     |    -0.39|     0.235|     -1.65| 9.92e-02|
|BMI_catOverweight                 |    -0.43|     0.234|     -1.85| 6.47e-02|
|BMI_catClass I Obese              |    -0.26|     0.235|     -1.11| 2.68e-01|
|BMI_catClass II Obese             |    -0.12|     0.239|     -0.49| 6.21e-01|
|BMI_catClass III Obese            |     0.05|     0.241|      0.22| 8.25e-01|
|StressHigh                        |     0.31|     0.300|      1.04| 3.00e-01|
|GenderM                           |    -0.02|     0.033|     -0.54| 5.89e-01|
|age                               |     0.02|     0.001|     14.65| 1.26e-48|
|Race.EthnicityBlack               |    -0.04|     0.167|     -0.23| 8.17e-01|
|Race.EthnicityHispanic/Latino     |     0.24|     0.184|      1.29| 1.98e-01|
|Race.EthnicityOther               |    -0.31|     0.179|     -1.74| 8.13e-02|
|Race.EthnicityWhite               |    -0.03|     0.148|     -0.20| 8.45e-01|
|BMI_catNormal:StressHigh          |    -0.13|     0.308|     -0.42| 6.76e-01|
|BMI_catOverweight:StressHigh      |    -0.12|     0.306|     -0.40| 6.85e-01|
|BMI_catClass I Obese:StressHigh   |    -0.11|     0.307|     -0.35| 7.25e-01|
|BMI_catClass II Obese:StressHigh  |    -0.18|     0.314|     -0.58| 5.62e-01|
|BMI_catClass III Obese:StressHigh |    -0.09|     0.316|     -0.29| 7.68e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver.disease, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver.disease, with stress as a modifier and age, gender and race as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             26385|       NA|
|BMI_cat        |  5|       93|       36644|             26292| 1.32e-18|
|Stress         |  1|       23|       36643|             26269| 1.48e-06|
|Gender         |  1|        1|       36642|             26268| 2.77e-01|
|age            |  1|      222|       36641|             26046| 3.93e-50|
|Race.Ethnicity |  4|       14|       36637|             26032| 8.55e-03|
|BMI_cat:Stress |  5|        1|       36632|             26032| 9.81e-01|

### Liver Disease Rates by Quartiles


``` r
with(combined.data, table(LiverDisease,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=LiverDisease,
              values_from = Freq) %>%
  rename(LiverDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=LiverDisease+NonDisease) %>%
  mutate(Percent=LiverDisease/Total*100) -> liver.disease.bmi.stress.quartile.counts

kable(liver.disease.bmi.stress.quartile.counts, caption="Liver Disease Rates by BMI and Stress Quartile")
```



Table: Liver Disease Rates by BMI and Stress Quartile

|BMI_cat.obese |Stress.quartile |Gender | NonDisease| LiverDisease| Total| Percent|
|:-------------|:---------------|:------|----------:|------------:|-----:|-------:|
|Underweight   |(-0.016,4]      |F      |         80|           11|    91|   12.09|
|Normal        |(-0.016,4]      |F      |       2452|          235|  2687|    8.75|
|Overweight    |(-0.016,4]      |F      |       2319|          235|  2554|    9.20|
|Obese         |(-0.016,4]      |F      |       3162|          472|  3634|   12.99|
|Underweight   |(12,16]         |F      |          3|            1|     4|   25.00|
|Normal        |(12,16]         |F      |         60|           13|    73|   17.81|
|Overweight    |(12,16]         |F      |         56|            7|    63|   11.11|
|Obese         |(12,16]         |F      |        118|           20|   138|   14.49|
|Underweight   |(4,8]           |F      |         98|           17|   115|   14.78|
|Normal        |(4,8]           |F      |       1847|          211|  2058|   10.25|
|Overweight    |(4,8]           |F      |       1850|          215|  2065|   10.41|
|Obese         |(4,8]           |F      |       2867|          480|  3347|   14.34|
|Underweight   |(8,12]          |F      |         33|            5|    38|   13.16|
|Normal        |(8,12]          |F      |        544|           58|   602|    9.63|
|Overweight    |(8,12]          |F      |        561|           79|   640|   12.34|
|Obese         |(8,12]          |F      |       1000|          182|  1182|   15.40|
|Underweight   |(-0.016,4]      |M      |         34|            8|    42|   19.05|
|Normal        |(-0.016,4]      |M      |       1648|          189|  1837|   10.29|
|Overweight    |(-0.016,4]      |M      |       3116|          361|  3477|   10.38|
|Obese         |(-0.016,4]      |M      |       3177|          435|  3612|   12.04|
|Underweight   |(12,16]         |M      |          4|            0|     4|    0.00|
|Normal        |(12,16]         |M      |         34|            7|    41|   17.07|
|Overweight    |(12,16]         |M      |         49|            8|    57|   14.04|
|Obese         |(12,16]         |M      |         72|            7|    79|    8.86|
|Underweight   |(4,8]           |M      |         48|            6|    54|   11.11|
|Normal        |(4,8]           |M      |       1196|          160|  1356|   11.80|
|Overweight    |(4,8]           |M      |       2127|          261|  2388|   10.93|
|Obese         |(4,8]           |M      |       2433|          360|  2793|   12.89|
|Underweight   |(8,12]          |M      |          9|            7|    16|   43.75|
|Normal        |(8,12]          |M      |        295|           53|   348|   15.23|
|Overweight    |(8,12]          |M      |        441|           64|   505|   12.67|
|Obese         |(8,12]          |M      |        646|          104|   750|   13.87|

``` r
ggplot(liver.disease.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent LiverDisease",
       title="Effects of Chronic Stress on Liver Disease",
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.15,0.75))
```

![](figures/liver.disease-complicated-BMI-stress-quartile-1.png)<!-- -->

## Liver Disease Rates by Normal Obesity and Stress


``` r
#calculating liver.disease rates by bmi category, stress and gender
with(combined.data, table(LiverDisease,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=LiverDisease,
              values_from = Freq) %>%
  rename(LiverDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=LiverDisease+NonDisease) %>%
  mutate(Percent=LiverDisease/Total*100) -> liver.disease.bmi.stress.gender.counts

kable(liver.disease.bmi.stress.gender.counts, caption="Liver Disease Rates by BMI and Stress")
```



Table: Liver Disease Rates by BMI and Stress

|BMI_cat.obese |Stress |Gender | NonDisease| LiverDisease| Total| Percent|
|:-------------|:------|:------|----------:|------------:|-----:|-------:|
|Underweight   |Low    |F      |        103|           13|   116|   11.21|
|Normal        |Low    |F      |       2924|          290|  3214|    9.02|
|Overweight    |Low    |F      |       2760|          281|  3041|    9.24|
|Obese         |Low    |F      |       3811|          570|  4381|   13.01|
|Underweight   |High   |F      |        111|           21|   132|   15.91|
|Normal        |High   |F      |       1979|          227|  2206|   10.29|
|Overweight    |High   |F      |       2026|          255|  2281|   11.18|
|Obese         |High   |F      |       3336|          584|  3920|   14.90|
|Underweight   |Low    |M      |         44|            9|    53|   16.98|
|Normal        |Low    |M      |       1906|          229|  2135|   10.73|
|Overweight    |Low    |M      |       3600|          416|  4016|   10.36|
|Obese         |Low    |M      |       3748|          500|  4248|   11.77|
|Underweight   |High   |M      |         51|           12|    63|   19.05|
|Normal        |High   |M      |       1267|          180|  1447|   12.44|
|Overweight    |High   |M      |       2133|          278|  2411|   11.53|
|Obese         |High   |M      |       2580|          406|  2986|   13.60|

``` r
ggplot(liver.disease.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Liver Disease",
       title="Effects of Chronic Stress on Liver Disease",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/liver.disease-complicated-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(LiverDisease~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver disease", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver disease

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -1.73|     0.146|    -11.79| 4.20e-32|
|BMI_cat.obeseNormal     |    -0.44|     0.150|     -2.92| 3.46e-03|
|BMI_cat.obeseOverweight |    -0.42|     0.149|     -2.81| 4.92e-03|
|BMI_cat.obeseObese      |    -0.15|     0.148|     -1.03| 3.05e-01|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, 

|term          | df| deviance| df.residual| residual.deviance| p.value|
|:-------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL          | NA|       NA|       36649|             26385|      NA|
|BMI_cat.obese |  3|       75|       36646|             26310| 3.9e-16|

``` r
#adding in stress as a modifier
glm(LiverDisease~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -1.90|     0.229|     -8.31| 9.66e-17|
|BMI_cat.obeseNormal                |    -0.33|     0.233|     -1.42| 1.55e-01|
|BMI_cat.obeseOverweight            |    -0.31|     0.232|     -1.34| 1.79e-01|
|BMI_cat.obeseObese                 |    -0.06|     0.231|     -0.24| 8.09e-01|
|StressHigh                         |     0.31|     0.298|      1.03| 3.01e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.15|     0.306|     -0.50| 6.15e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.15|     0.304|     -0.50| 6.18e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.14|     0.302|     -0.47| 6.40e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             26385|       NA|
|BMI_cat.obese        |  3|       75|       36646|             26310| 3.90e-16|
|Stress               |  1|       25|       36645|             26286| 6.87e-07|
|BMI_cat.obese:Stress |  3|        0|       36642|             26286| 9.65e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(LiverDisease~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier and age and  gender as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -2.63|     0.236|    -11.12| 9.67e-29|
|BMI_cat.obeseNormal                |    -0.38|     0.235|     -1.62| 1.04e-01|
|BMI_cat.obeseOverweight            |    -0.42|     0.234|     -1.80| 7.16e-02|
|BMI_cat.obeseObese                 |    -0.15|     0.232|     -0.65| 5.16e-01|
|StressHigh                         |     0.32|     0.300|      1.06| 2.90e-01|
|GenderM                            |    -0.04|     0.033|     -1.14| 2.55e-01|
|age                                |     0.02|     0.001|     14.35| 1.10e-46|
|BMI_cat.obeseNormal:StressHigh     |    -0.13|     0.308|     -0.44| 6.61e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.13|     0.306|     -0.43| 6.66e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.12|     0.303|     -0.40| 6.91e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier and age and gender as covarite

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             26385|       NA|
|BMI_cat.obese        |  3|       75|       36646|             26310| 3.90e-16|
|Stress               |  1|       25|       36645|             26286| 6.87e-07|
|Gender               |  1|        0|       36644|             26285| 5.38e-01|
|age                  |  1|      212|       36643|             26073| 4.89e-48|
|BMI_cat.obese:Stress |  3|        0|       36640|             26073| 9.75e-01|

``` r
#adding in race and ethnicity
glm(LiverDisease~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -2.61|     0.272|     -9.60| 8.38e-22|
|BMI_cat.obeseNormal                |    -0.38|     0.235|     -1.64| 1.02e-01|
|BMI_cat.obeseOverweight            |    -0.42|     0.234|     -1.82| 6.92e-02|
|BMI_cat.obeseObese                 |    -0.16|     0.233|     -0.67| 5.04e-01|
|StressHigh                         |     0.31|     0.300|      1.04| 3.01e-01|
|GenderM                            |    -0.04|     0.033|     -1.09| 2.74e-01|
|age                                |     0.02|     0.001|     14.34| 1.20e-46|
|Race.EthnicityBlack                |    -0.01|     0.167|     -0.06| 9.51e-01|
|Race.EthnicityHispanic/Latino      |     0.25|     0.184|      1.35| 1.78e-01|
|Race.EthnicityOther                |    -0.29|     0.179|     -1.64| 1.01e-01|
|Race.EthnicityWhite                |    -0.01|     0.148|     -0.09| 9.28e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.13|     0.308|     -0.42| 6.75e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.13|     0.306|     -0.41| 6.82e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.11|     0.303|     -0.37| 7.08e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on liver disease, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on liver disease, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             26385|       NA|
|BMI_cat.obese        |  3|       75|       36646|             26310| 3.90e-16|
|Stress               |  1|       25|       36645|             26286| 6.87e-07|
|Gender               |  1|        0|       36644|             26285| 5.38e-01|
|age                  |  1|      212|       36643|             26073| 4.89e-48|
|Race.Ethnicity       |  4|       13|       36639|             26060| 1.01e-02|
|BMI_cat.obese:Stress |  3|        0|       36636|             26060| 9.77e-01|

# Liver Disease Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(LiverDisease,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=LiverDisease,
              values_from = Freq) %>%
  rename(LiverDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=LiverDisease+NonDisease) %>%
  mutate(Percent=LiverDisease/Total*100) -> liver.disease.BMI_cat.Ob.NonOb.stress.counts

kable(liver.disease.BMI_cat.Ob.NonOb.stress.counts, caption="Liver Disease Rates by Obese or not and Stress")
```



Table: Liver Disease Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress |Gender | NonDisease| LiverDisease| Total| Percent|
|:----------------|:------|:------|----------:|------------:|-----:|-------:|
|Non-Obese        |Low    |F      |       5787|          584|  6371|    9.17|
|Obese            |Low    |F      |       3811|          570|  4381|   13.01|
|Non-Obese        |High   |F      |       4116|          503|  4619|   10.89|
|Obese            |High   |F      |       3336|          584|  3920|   14.90|
|Non-Obese        |Low    |M      |       5550|          654|  6204|   10.54|
|Obese            |Low    |M      |       3748|          500|  4248|   11.77|
|Non-Obese        |High   |M      |       3451|          470|  3921|   11.99|
|Obese            |High   |M      |       2580|          406|  2986|   13.60|

``` r
ggplot(liver.disease.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Liver Disease",
       title="Effects of Chronic Stress on Liver Disease",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/liver.disease-complicated-BMI-obese-nonobese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(LiverDisease~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease

|term                  | estimate| std.error| statistic|  p.value|
|:---------------------|--------:|---------:|---------:|--------:|
|(Intercept)           |    -2.15|     0.022|    -95.48| 0.00e+00|
|BMI_cat.Ob.NonObObese |     0.27|     0.033|      8.21| 2.27e-16|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, 

|term             | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL             | NA|       NA|       36649|             26385|       NA|
|BMI_cat.Ob.NonOb |  1|       67|       36648|             26318| 2.63e-16|

``` r
#adding in stress as a modifier
glm(LiverDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.215|     0.030|    -73.99| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.259|     0.044|      5.86| 4.70e-09|
|StressHigh                       |    0.163|     0.045|      3.60| 3.13e-04|
|BMI_cat.Ob.NonObObese:StressHigh |    0.004|     0.066|      0.06| 9.52e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             26385|       NA|
|BMI_cat.Ob.NonOb        |  1|       67|       36648|             26318| 2.63e-16|
|Stress                  |  1|       25|       36647|             26293| 4.78e-07|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36646|             26293| 9.52e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(LiverDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age and  gender as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age and  gender as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -3.013|     0.067|    -45.22| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.247|     0.044|      5.56| 2.69e-08|
|StressHigh                       |    0.192|     0.046|      4.22| 2.46e-05|
|GenderM                          |   -0.044|     0.033|     -1.32| 1.86e-01|
|age                              |    0.015|     0.001|     14.24| 4.97e-46|
|BMI_cat.Ob.NonObObese:StressHigh |    0.004|     0.066|      0.06| 9.54e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age and gender as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             26385|       NA|
|BMI_cat.Ob.NonOb        |  1|       67|       36648|             26318| 2.63e-16|
|Stress                  |  1|       25|       36647|             26293| 4.78e-07|
|Gender                  |  1|        0|       36646|             26293| 5.64e-01|
|age                     |  1|      209|       36645|             26083| 2.03e-47|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36644|             26083| 9.54e-01|

``` r
#adding in race and ethnicity
glm(LiverDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender and race as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender and race as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.997|     0.155|    -19.31| 4.59e-83|
|BMI_cat.Ob.NonObObese            |    0.246|     0.045|      5.53| 3.14e-08|
|StressHigh                       |    0.191|     0.046|      4.20| 2.64e-05|
|GenderM                          |   -0.042|     0.033|     -1.28| 2.00e-01|
|age                              |    0.015|     0.001|     14.24| 5.47e-46|
|Race.EthnicityBlack              |   -0.023|     0.167|     -0.14| 8.93e-01|
|Race.EthnicityHispanic/Latino    |    0.238|     0.184|      1.29| 1.96e-01|
|Race.EthnicityOther              |   -0.303|     0.179|     -1.69| 9.07e-02|
|Race.EthnicityWhite              |   -0.021|     0.148|     -0.14| 8.85e-01|
|BMI_cat.Ob.NonObObese:StressHigh |    0.005|     0.066|      0.07| 9.44e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender and race as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             26385|       NA|
|BMI_cat.Ob.NonOb        |  1|       67|       36648|             26318| 2.63e-16|
|Stress                  |  1|       25|       36647|             26293| 4.78e-07|
|Gender                  |  1|        0|       36646|             26293| 5.64e-01|
|age                     |  1|      209|       36645|             26083| 2.03e-47|
|Race.Ethnicity          |  4|       13|       36641|             26070| 1.00e-02|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36640|             26070| 9.44e-01|

``` r
#adding in ses
glm(LiverDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender,  race and SES as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender,  race and SES as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -2.988|     0.156|    -19.10| 2.58e-81|
|BMI_cat.Ob.NonObObese            |    0.247|     0.045|      5.54| 3.04e-08|
|StressHigh                       |    0.191|     0.046|      4.18| 2.90e-05|
|GenderM                          |   -0.041|     0.033|     -1.24| 2.15e-01|
|age                              |    0.015|     0.001|     14.31| 1.84e-46|
|Race.EthnicityBlack              |   -0.055|     0.168|     -0.32| 7.46e-01|
|Race.EthnicityHispanic/Latino    |    0.234|     0.184|      1.27| 2.03e-01|
|Race.EthnicityOther              |   -0.303|     0.179|     -1.69| 9.12e-02|
|Race.EthnicityWhite              |   -0.017|     0.148|     -0.12| 9.07e-01|
|disadvantage13_17_qrtl2          |   -0.065|     0.042|     -1.54| 1.24e-01|
|disadvantage13_17_qrtl3          |   -0.004|     0.046|     -0.09| 9.30e-01|
|disadvantage13_17_qrtl4          |    0.064|     0.059|      1.10| 2.72e-01|
|disadvantage13_17_qrtlNA         |   -0.091|     0.066|     -1.38| 1.67e-01|
|BMI_cat.Ob.NonObObese:StressHigh |    0.003|     0.066|      0.04| 9.65e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender,  race and SES as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on liver.disease, with stress as a modifier and age, gender,  race and SES as covariates

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             26385|       NA|
|BMI_cat.Ob.NonOb        |  1|       67|       36648|             26318| 2.63e-16|
|Stress                  |  1|       25|       36647|             26293| 4.78e-07|
|Gender                  |  1|        0|       36646|             26293| 5.64e-01|
|age                     |  1|      209|       36645|             26083| 2.03e-47|
|Race.Ethnicity          |  4|       13|       36641|             26070| 1.00e-02|
|disadvantage13_17_qrtl  |  4|        7|       36637|             26063| 1.46e-01|
|BMI_cat.Ob.NonOb:Stress |  1|        0|       36636|             26063| 9.65e-01|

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
# Writes liver-comorbidity-results.csv: Obesity, Stress, and Obesity×Stress coefficients
# from the crude (obesity.glm2) and adjusted (obesity.glm4: + Gender + age + Race.Ethnicity)
# binary-BMI (Obese/Non-Obese) models. Combined into comorbidity_data.csv by
# multivariate-analysis-summary.Rmd.
terms.of.interest <- c("BMI_cat.Ob.NonObObese", "StressHigh", "BMI_cat.Ob.NonObObese:StressHigh")

bind_rows(
  obesity.glm2 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Crude"),
  obesity.glm4 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Adjusted")
) %>%
  mutate(Comorbidity = "Liver Disease") %>%
  select(Comorbidity, model, term, estimate, std.error, p.value) -> liver.results

write_csv(liver.results, "liver-comorbidity-results.csv")
kable(liver.results,
      caption = "Key model coefficients from binary-BMI models for Liver Disease",
      digits = c(0, 0, 0, 3, 3, 3))
```



Table: Key model coefficients from binary-BMI models for Liver Disease

|Comorbidity   |model    |term                             | estimate| std.error| p.value|
|:-------------|:--------|:--------------------------------|--------:|---------:|-------:|
|Liver Disease |Crude    |BMI_cat.Ob.NonObObese            |    0.259|     0.044|   0.000|
|Liver Disease |Crude    |StressHigh                       |    0.163|     0.045|   0.000|
|Liver Disease |Crude    |BMI_cat.Ob.NonObObese:StressHigh |    0.004|     0.066|   0.952|
|Liver Disease |Adjusted |BMI_cat.Ob.NonObObese            |    0.246|     0.045|   0.000|
|Liver Disease |Adjusted |StressHigh                       |    0.191|     0.046|   0.000|
|Liver Disease |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |    0.005|     0.066|   0.944|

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
