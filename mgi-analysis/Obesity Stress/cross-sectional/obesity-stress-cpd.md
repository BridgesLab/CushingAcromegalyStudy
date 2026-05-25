---
title: "Association of Obesity and Stress with Chronic Pulmonary Disease"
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

To test the effect modification of obesity on the stress-cpd relationships.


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
  filter(!(is.na(ChronicPulmonaryDisease))) %>%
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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:50:00 2026. This dataset has 36650 values.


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

# Chronic Pulmonary Disease Complication Rates by BMI

Stratified diagnoses by various BMI categories

## Chronic Pulmonary Disease by BMI Category


``` r
#calculating cpd rates by bmi category
with(combined.data, table(ChronicPulmonaryDisease,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=ChronicPulmonaryDisease,
              values_from = Freq) %>%
  rename(ChronicPulmonaryDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=ChronicPulmonaryDisease+NonDisease) %>%
  mutate(Percent=ChronicPulmonaryDisease/Total*100) -> cpd.bmi.counts

kable(cpd.bmi.counts, caption="Chronic pulmonary disease rates by BMI category")
```



Table: Chronic pulmonary disease rates by BMI category

|BMI_cat         |Gender | NonDisease| ChronicPulmonaryDisease| Total| Percent|
|:---------------|:------|----------:|-----------------------:|-----:|-------:|
|Underweight     |F      |        183|                      65|   248|    26.2|
|Normal          |F      |       4280|                    1140|  5420|    21.0|
|Overweight      |F      |       4113|                    1209|  5322|    22.7|
|Class I Obese   |F      |       2806|                    1063|  3869|    27.5|
|Class II Obese  |F      |       1558|                     710|  2268|    31.3|
|Class III Obese |F      |       1374|                     790|  2164|    36.5|
|Underweight     |M      |         81|                      35|   116|    30.2|
|Normal          |M      |       2806|                     776|  3582|    21.7|
|Overweight      |M      |       5221|                    1206|  6427|    18.8|
|Class I Obese   |M      |       3480|                     858|  4338|    19.8|
|Class II Obese  |M      |       1486|                     403|  1889|    21.3|
|Class III Obese |M      |        741|                     266|  1007|    26.4|

``` r
library(ggplot2)

ggplot(cpd.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Chronic Pulmonary Disease",
       title="Effects of Chronic Stress on Chronic Pulmonary Disease Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/cpd-BMI-1.png)<!-- -->

## Chronic Pulmonary Disease Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating cpd rates by bmi category and stress
with(combined.data, table(ChronicPulmonaryDisease,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=ChronicPulmonaryDisease,
              values_from = Freq) %>%
  rename(ChronicPulmonaryDisease=`1`,
         NonChronicPulmonaryDisease=`0`) %>%
  mutate(Total=ChronicPulmonaryDisease+NonChronicPulmonaryDisease) %>%
  mutate(Percent=ChronicPulmonaryDisease/Total*100) -> cpd.bmi.stress.counts

library(ggplot2)

kable(cpd.bmi.stress.counts, caption="Chronic Pulmonary Disease rates by BMI category")
```



Table: Chronic Pulmonary Disease rates by BMI category

|BMI_cat         |Stress |Gender | NonChronicPulmonaryDisease| ChronicPulmonaryDisease| Total| Percent|
|:---------------|:------|:------|--------------------------:|-----------------------:|-----:|-------:|
|Underweight     |Low    |F      |                         90|                      26|   116|    22.4|
|Normal          |Low    |F      |                       2576|                     638|  3214|    19.9|
|Overweight      |Low    |F      |                       2407|                     634|  3041|    20.8|
|Class I Obese   |Low    |F      |                       1577|                     515|  2092|    24.6|
|Class II Obese  |Low    |F      |                        861|                     344|  1205|    28.5|
|Class III Obese |Low    |F      |                        714|                     370|  1084|    34.1|
|Underweight     |High   |F      |                         93|                      39|   132|    29.5|
|Normal          |High   |F      |                       1704|                     502|  2206|    22.8|
|Overweight      |High   |F      |                       1706|                     575|  2281|    25.2|
|Class I Obese   |High   |F      |                       1229|                     548|  1777|    30.8|
|Class II Obese  |High   |F      |                        697|                     366|  1063|    34.4|
|Class III Obese |High   |F      |                        660|                     420|  1080|    38.9|
|Underweight     |Low    |M      |                         39|                      14|    53|    26.4|
|Normal          |Low    |M      |                       1686|                     449|  2135|    21.0|
|Overweight      |Low    |M      |                       3318|                     698|  4016|    17.4|
|Class I Obese   |Low    |M      |                       2132|                     498|  2630|    18.9|
|Class II Obese  |Low    |M      |                        869|                     219|  1088|    20.1|
|Class III Obese |Low    |M      |                        400|                     130|   530|    24.5|
|Underweight     |High   |M      |                         42|                      21|    63|    33.3|
|Normal          |High   |M      |                       1120|                     327|  1447|    22.6|
|Overweight      |High   |M      |                       1903|                     508|  2411|    21.1|
|Class I Obese   |High   |M      |                       1348|                     360|  1708|    21.1|
|Class II Obese  |High   |M      |                        617|                     184|   801|    23.0|
|Class III Obese |High   |M      |                        341|                     136|   477|    28.5|

``` r
ggplot(cpd.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Chronic Pulmonary Disease",
       title="Effects of Chronic Stress on Chronic Pulmonary Disease Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/cpd-complicated-BMI-stress-1.png)<!-- -->

### Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(ChronicPulmonaryDisease~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on cpd", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on cpd

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -0.97|     0.117|     -8.27| 1.37e-16|
|BMI_catNormal          |    -0.34|     0.120|     -2.80| 5.04e-03|
|BMI_catOverweight      |    -0.38|     0.120|     -3.19| 1.44e-03|
|BMI_catClass I Obese   |    -0.21|     0.120|     -1.78| 7.43e-02|
|BMI_catClass II Obese  |    -0.04|     0.123|     -0.29| 7.73e-01|
|BMI_catClass III Obese |     0.28|     0.123|      2.24| 2.51e-02|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on cpd, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on cpd, 

|term    | df| deviance| df.residual| residual.deviance|  p.value|
|:-------|--:|--------:|-----------:|-----------------:|--------:|
|NULL    | NA|       NA|       36649|             39749|       NA|
|BMI_cat |  5|      266|       36644|             39483| 2.27e-55|

``` r
#adding in stress as a modifier
glm(ChronicPulmonaryDisease~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on cpd, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on cpd, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -1.17|     0.181|     -6.47| 9.79e-11|
|BMI_catNormal                     |    -0.20|     0.184|     -1.06| 2.89e-01|
|BMI_catOverweight                 |    -0.29|     0.184|     -1.57| 1.18e-01|
|BMI_catClass I Obese              |    -0.13|     0.184|     -0.69| 4.91e-01|
|BMI_catClass II Obese             |     0.05|     0.187|      0.26| 7.96e-01|
|BMI_catClass III Obese            |     0.37|     0.189|      1.96| 5.01e-02|
|StressHigh                        |     0.36|     0.238|      1.51| 1.31e-01|
|BMI_catNormal:StressHigh          |    -0.22|     0.244|     -0.90| 3.69e-01|
|BMI_catOverweight:StressHigh      |    -0.11|     0.243|     -0.43| 6.64e-01|
|BMI_catClass I Obese:StressHigh   |    -0.11|     0.244|     -0.43| 6.66e-01|
|BMI_catClass II Obese:StressHigh  |    -0.11|     0.249|     -0.44| 6.63e-01|
|BMI_catClass III Obese:StressHigh |    -0.15|     0.250|     -0.59| 5.57e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             39749|       NA|
|BMI_cat        |  5|      266|       36644|             39483| 2.27e-55|
|Stress         |  1|       80|       36643|             39403| 3.12e-19|
|BMI_cat:Stress |  5|        4|       36638|             39399| 5.72e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(ChronicPulmonaryDisease~BMI_cat+Stress+Stress:BMI_cat+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on cpd, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on cpd, with stress as a modifier and age and  gender as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -1.45|     0.186|     -7.84| 4.68e-15|
|BMI_catNormal                     |    -0.20|     0.185|     -1.07| 2.83e-01|
|BMI_catOverweight                 |    -0.28|     0.185|     -1.50| 1.33e-01|
|BMI_catClass I Obese              |    -0.12|     0.185|     -0.66| 5.12e-01|
|BMI_catClass II Obese             |     0.04|     0.188|      0.21| 8.31e-01|
|BMI_catClass III Obese            |     0.34|     0.190|      1.82| 6.93e-02|
|StressHigh                        |     0.37|     0.239|      1.53| 1.25e-01|
|GenderM                           |    -0.29|     0.026|    -11.42| 3.46e-30|
|age                               |     0.01|     0.001|      9.93| 3.20e-23|
|BMI_catNormal:StressHigh          |    -0.21|     0.245|     -0.87| 3.86e-01|
|BMI_catOverweight:StressHigh      |    -0.11|     0.244|     -0.46| 6.46e-01|
|BMI_catClass I Obese:StressHigh   |    -0.12|     0.245|     -0.48| 6.29e-01|
|BMI_catClass II Obese:StressHigh  |    -0.11|     0.250|     -0.45| 6.51e-01|
|BMI_catClass III Obese:StressHigh |    -0.14|     0.251|     -0.56| 5.75e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on cpd, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on cpd, with stress as a modifier and age and gender as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             39749|       NA|
|BMI_cat        |  5|      266|       36644|             39483| 2.27e-55|
|Stress         |  1|       80|       36643|             39403| 3.12e-19|
|Gender         |  1|      109|       36642|             39293| 1.32e-25|
|age            |  1|      100|       36641|             39194| 1.81e-23|
|BMI_cat:Stress |  5|        3|       36636|             39191| 7.07e-01|

``` r
#adding in race and ethnicity
glm(ChronicPulmonaryDisease~BMI_cat+Stress+Stress:BMI_cat+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on cpd, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on cpd, with stress as a modifier and age, gender and race as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -1.70|     0.215|     -7.89| 2.92e-15|
|BMI_catNormal                     |    -0.21|     0.185|     -1.13| 2.58e-01|
|BMI_catOverweight                 |    -0.29|     0.185|     -1.59| 1.11e-01|
|BMI_catClass I Obese              |    -0.15|     0.186|     -0.78| 4.34e-01|
|BMI_catClass II Obese             |     0.01|     0.189|      0.06| 9.48e-01|
|BMI_catClass III Obese            |     0.31|     0.190|      1.64| 1.02e-01|
|StressHigh                        |     0.36|     0.240|      1.49| 1.35e-01|
|GenderM                           |    -0.29|     0.026|    -11.33| 8.86e-30|
|age                               |     0.01|     0.001|     10.02| 1.24e-23|
|Race.EthnicityBlack               |     0.57|     0.128|      4.44| 9.05e-06|
|Race.EthnicityHispanic/Latino     |     0.13|     0.149|      0.87| 3.86e-01|
|Race.EthnicityOther               |     0.33|     0.135|      2.46| 1.39e-02|
|Race.EthnicityWhite               |     0.24|     0.117|      2.06| 3.92e-02|
|BMI_catNormal:StressHigh          |    -0.21|     0.245|     -0.85| 3.96e-01|
|BMI_catOverweight:StressHigh      |    -0.11|     0.244|     -0.44| 6.57e-01|
|BMI_catClass I Obese:StressHigh   |    -0.11|     0.245|     -0.46| 6.49e-01|
|BMI_catClass II Obese:StressHigh  |    -0.11|     0.250|     -0.42| 6.71e-01|
|BMI_catClass III Obese:StressHigh |    -0.13|     0.251|     -0.54| 5.92e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on cpd, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on cpd, with stress as a modifier and age, gender and race as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             39749|       NA|
|BMI_cat        |  5|      266|       36644|             39483| 2.27e-55|
|Stress         |  1|       80|       36643|             39403| 3.12e-19|
|Gender         |  1|      109|       36642|             39293| 1.32e-25|
|age            |  1|      100|       36641|             39194| 1.81e-23|
|Race.Ethnicity |  4|       41|       36637|             39153| 2.84e-08|
|BMI_cat:Stress |  5|        3|       36632|             39150| 7.04e-01|

### Chronic Pulmonary Disease Rates by Quartiles


``` r
with(combined.data, table(ChronicPulmonaryDisease,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=ChronicPulmonaryDisease,
              values_from = Freq) %>%
  rename(ChronicPulmonaryDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=ChronicPulmonaryDisease+NonDisease) %>%
  mutate(Percent=ChronicPulmonaryDisease/Total*100) -> cpd.bmi.stress.quartile.counts

kable(cpd.bmi.stress.quartile.counts, caption="Chronic Pulmonary Disease Rates by BMI and Stress Quartile")
```



Table: Chronic Pulmonary Disease Rates by BMI and Stress Quartile

|BMI_cat.obese |Stress.quartile |Gender | NonDisease| ChronicPulmonaryDisease| Total| Percent|
|:-------------|:---------------|:------|----------:|-----------------------:|-----:|-------:|
|Underweight   |(-0.016,4]      |F      |         70|                      21|    91|    23.1|
|Normal        |(-0.016,4]      |F      |       2155|                     532|  2687|    19.8|
|Overweight    |(-0.016,4]      |F      |       2029|                     525|  2554|    20.6|
|Obese         |(-0.016,4]      |F      |       2625|                    1009|  3634|    27.8|
|Underweight   |(12,16]         |F      |          4|                       0|     4|     0.0|
|Normal        |(12,16]         |F      |         46|                      27|    73|    37.0|
|Overweight    |(12,16]         |F      |         45|                      18|    63|    28.6|
|Obese         |(12,16]         |F      |         86|                      52|   138|    37.7|
|Underweight   |(4,8]           |F      |         84|                      31|   115|    27.0|
|Normal        |(4,8]           |F      |       1635|                     423|  2058|    20.6|
|Overweight    |(4,8]           |F      |       1580|                     485|  2065|    23.5|
|Obese         |(4,8]           |F      |       2290|                    1057|  3347|    31.6|
|Underweight   |(8,12]          |F      |         25|                      13|    38|    34.2|
|Normal        |(8,12]          |F      |        444|                     158|   602|    26.2|
|Overweight    |(8,12]          |F      |        459|                     181|   640|    28.3|
|Obese         |(8,12]          |F      |        737|                     445|  1182|    37.6|
|Underweight   |(-0.016,4]      |M      |         31|                      11|    42|    26.2|
|Normal        |(-0.016,4]      |M      |       1449|                     388|  1837|    21.1|
|Overweight    |(-0.016,4]      |M      |       2875|                     602|  3477|    17.3|
|Obese         |(-0.016,4]      |M      |       2899|                     713|  3612|    19.7|
|Underweight   |(12,16]         |M      |          3|                       1|     4|    25.0|
|Normal        |(12,16]         |M      |         31|                      10|    41|    24.4|
|Overweight    |(12,16]         |M      |         49|                       8|    57|    14.0|
|Obese         |(12,16]         |M      |         65|                      14|    79|    17.7|
|Underweight   |(4,8]           |M      |         38|                      16|    54|    29.6|
|Normal        |(4,8]           |M      |       1061|                     295|  1356|    21.8|
|Overweight    |(4,8]           |M      |       1914|                     474|  2388|    19.8|
|Obese         |(4,8]           |M      |       2195|                     598|  2793|    21.4|
|Underweight   |(8,12]          |M      |          9|                       7|    16|    43.8|
|Normal        |(8,12]          |M      |        265|                      83|   348|    23.9|
|Overweight    |(8,12]          |M      |        383|                     122|   505|    24.2|
|Obese         |(8,12]          |M      |        548|                     202|   750|    26.9|

``` r
ggplot(cpd.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent ChronicPulmonaryDisease",
       title="Effects of Chronic Stress on Chronic Pulmonary Disease",
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/cpd-BMI-stress-quartile-1.png)<!-- -->

## Chronic Pulmonary Disease Rates by Normal Obesity and Stress


``` r
#calculating cpd rates by bmi category, stress and gender
with(combined.data, table(ChronicPulmonaryDisease,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=ChronicPulmonaryDisease,
              values_from = Freq) %>%
  rename(ChronicPulmonaryDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=ChronicPulmonaryDisease+NonDisease) %>%
  mutate(Percent=ChronicPulmonaryDisease/Total*100) -> cpd.bmi.stress.gender.counts

kable(cpd.bmi.stress.gender.counts, caption="Chronic Pulmonary Disease Rates by BMI and Stress")
```



Table: Chronic Pulmonary Disease Rates by BMI and Stress

|BMI_cat.obese |Stress |Gender | NonDisease| ChronicPulmonaryDisease| Total| Percent|
|:-------------|:------|:------|----------:|-----------------------:|-----:|-------:|
|Underweight   |Low    |F      |         90|                      26|   116|    22.4|
|Normal        |Low    |F      |       2576|                     638|  3214|    19.9|
|Overweight    |Low    |F      |       2407|                     634|  3041|    20.8|
|Obese         |Low    |F      |       3152|                    1229|  4381|    28.1|
|Underweight   |High   |F      |         93|                      39|   132|    29.5|
|Normal        |High   |F      |       1704|                     502|  2206|    22.8|
|Overweight    |High   |F      |       1706|                     575|  2281|    25.2|
|Obese         |High   |F      |       2586|                    1334|  3920|    34.0|
|Underweight   |Low    |M      |         39|                      14|    53|    26.4|
|Normal        |Low    |M      |       1686|                     449|  2135|    21.0|
|Overweight    |Low    |M      |       3318|                     698|  4016|    17.4|
|Obese         |Low    |M      |       3401|                     847|  4248|    19.9|
|Underweight   |High   |M      |         42|                      21|    63|    33.3|
|Normal        |High   |M      |       1120|                     327|  1447|    22.6|
|Overweight    |High   |M      |       1903|                     508|  2411|    21.1|
|Obese         |High   |M      |       2306|                     680|  2986|    22.8|

``` r
ggplot(cpd.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Chronic Pulmonary Disease",
       title="Effects of Chronic Stress on Chronic Pulmonary Disease",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/cpd-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(ChronicPulmonaryDisease~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on Chronic pulmonary disease", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on Chronic pulmonary disease

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -0.97|     0.117|     -8.27| 1.37e-16|
|BMI_cat.obeseNormal     |    -0.34|     0.120|     -2.80| 5.04e-03|
|BMI_cat.obeseOverweight |    -0.38|     0.120|     -3.19| 1.44e-03|
|BMI_cat.obeseObese      |    -0.06|     0.119|     -0.49| 6.24e-01|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Chronic pulmonary disease, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Chronic pulmonary disease, 

|term          | df| deviance| df.residual| residual.deviance| p.value|
|:-------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL          | NA|       NA|       36649|             39749|      NA|
|BMI_cat.obese |  3|      153|       36646|             39596| 6.9e-33|

``` r
#adding in stress as a modifier
glm(ChronicPulmonaryDisease~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -1.17|     0.181|     -6.47| 9.79e-11|
|BMI_cat.obeseNormal                |    -0.20|     0.184|     -1.06| 2.89e-01|
|BMI_cat.obeseOverweight            |    -0.29|     0.184|     -1.57| 1.18e-01|
|BMI_cat.obeseObese                 |     0.02|     0.183|      0.12| 9.07e-01|
|StressHigh                         |     0.36|     0.238|      1.51| 1.31e-01|
|BMI_cat.obeseNormal:StressHigh     |    -0.22|     0.244|     -0.90| 3.69e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.11|     0.243|     -0.43| 6.64e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.10|     0.241|     -0.41| 6.84e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             39749|       NA|
|BMI_cat.obese        |  3|      153|       36646|             39596| 6.90e-33|
|Stress               |  1|       87|       36645|             39509| 1.13e-20|
|BMI_cat.obese:Stress |  3|        4|       36642|             39505| 2.33e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(ChronicPulmonaryDisease~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier and age and  gender as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -1.42|     0.186|     -7.67| 1.73e-14|
|BMI_cat.obeseNormal                |    -0.19|     0.185|     -1.05| 2.93e-01|
|BMI_cat.obeseOverweight            |    -0.27|     0.185|     -1.45| 1.48e-01|
|BMI_cat.obeseObese                 |     0.03|     0.184|      0.14| 8.89e-01|
|StressHigh                         |     0.37|     0.239|      1.53| 1.25e-01|
|GenderM                            |    -0.32|     0.025|    -12.45| 1.36e-35|
|age                                |     0.01|     0.001|      9.32| 1.14e-20|
|BMI_cat.obeseNormal:StressHigh     |    -0.21|     0.245|     -0.87| 3.83e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.11|     0.244|     -0.47| 6.38e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.11|     0.242|     -0.45| 6.55e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier and age and gender as covarite

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             39749|       NA|
|BMI_cat.obese        |  3|      153|       36646|             39596| 6.90e-33|
|Stress               |  1|       87|       36645|             39509| 1.13e-20|
|Gender               |  1|      133|       36644|             39376| 1.02e-30|
|age                  |  1|       88|       36643|             39289| 7.44e-21|
|BMI_cat.obese:Stress |  3|        3|       36640|             39285| 3.45e-01|

``` r
#adding in race and ethnicity
glm(ChronicPulmonaryDisease~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on liver diesease, with stress as a modifier and age, gender and race as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -1.69|     0.215|     -7.85| 4.31e-15|
|BMI_cat.obeseNormal                |    -0.21|     0.185|     -1.11| 2.65e-01|
|BMI_cat.obeseOverweight            |    -0.29|     0.185|     -1.55| 1.22e-01|
|BMI_cat.obeseObese                 |     0.00|     0.184|     -0.02| 9.86e-01|
|StressHigh                         |     0.36|     0.240|      1.49| 1.36e-01|
|GenderM                            |    -0.31|     0.026|    -12.34| 5.54e-35|
|age                                |     0.01|     0.001|      9.44| 3.75e-21|
|Race.EthnicityBlack                |     0.61|     0.128|      4.73| 2.24e-06|
|Race.EthnicityHispanic/Latino      |     0.15|     0.149|      0.98| 3.27e-01|
|Race.EthnicityOther                |     0.35|     0.135|      2.63| 8.42e-03|
|Race.EthnicityWhite                |     0.26|     0.117|      2.24| 2.50e-02|
|BMI_cat.obeseNormal:StressHigh     |    -0.21|     0.245|     -0.85| 3.94e-01|
|BMI_cat.obeseOverweight:StressHigh |    -0.11|     0.244|     -0.45| 6.51e-01|
|BMI_cat.obeseObese:StressHigh      |    -0.10|     0.242|     -0.42| 6.76e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on Chronic pulmonary disease, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             39749|       NA|
|BMI_cat.obese        |  3|      153|       36646|             39596| 6.90e-33|
|Stress               |  1|       87|       36645|             39509| 1.13e-20|
|Gender               |  1|      133|       36644|             39376| 1.02e-30|
|age                  |  1|       88|       36643|             39289| 7.44e-21|
|Race.Ethnicity       |  4|       45|       36639|             39243| 3.26e-09|
|BMI_cat.obese:Stress |  3|        3|       36636|             39240| 3.39e-01|

# Chronic Pulmonary Disease Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(ChronicPulmonaryDisease,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=ChronicPulmonaryDisease,
              values_from = Freq) %>%
  rename(ChronicPulmonaryDisease=`1`,
         NonDisease=`0`) %>%
  mutate(Total=ChronicPulmonaryDisease+NonDisease) %>%
  mutate(Percent=ChronicPulmonaryDisease/Total*100) -> cpd.BMI_cat.Ob.NonOb.stress.counts

kable(cpd.BMI_cat.Ob.NonOb.stress.counts, caption="Chronic Pulmonary Disease Rates by Obese or not and Stress")
```



Table: Chronic Pulmonary Disease Rates by Obese or not and Stress

|BMI_cat.Ob.NonOb |Stress |Gender | NonDisease| ChronicPulmonaryDisease| Total| Percent|
|:----------------|:------|:------|----------:|-----------------------:|-----:|-------:|
|Non-Obese        |Low    |F      |       5073|                    1298|  6371|    20.4|
|Obese            |Low    |F      |       3152|                    1229|  4381|    28.1|
|Non-Obese        |High   |F      |       3503|                    1116|  4619|    24.2|
|Obese            |High   |F      |       2586|                    1334|  3920|    34.0|
|Non-Obese        |Low    |M      |       5043|                    1161|  6204|    18.7|
|Obese            |Low    |M      |       3401|                     847|  4248|    19.9|
|Non-Obese        |High   |M      |       3065|                     856|  3921|    21.8|
|Obese            |High   |M      |       2306|                     680|  2986|    22.8|

``` r
ggplot(cpd.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Chronic Pulmonary Disease",
       title="Effects of Chronic Stress on Chronic Pulmonary Disease",
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = 'none')
```

![](figures/cpd-BMI-obese-nonobese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(ChronicPulmonaryDisease~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on cpd

|term                  | estimate| std.error| statistic|  p.value|
|:---------------------|--------:|---------:|---------:|--------:|
|(Intercept)           |   -1.326|     0.017|     -78.5| 0.00e+00|
|BMI_cat.Ob.NonObObese |    0.297|     0.025|      11.9| 6.93e-33|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on cpd, 

|term             | df| deviance| df.residual| residual.deviance|  p.value|
|:----------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL             | NA|       NA|       36649|             39749|       NA|
|BMI_cat.Ob.NonOb |  1|      142|       36648|             39607| 8.55e-33|

``` r
#adding in stress as a modifier
glm(ChronicPulmonaryDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -1.414|     0.022|    -62.91| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.265|     0.034|      7.85| 4.30e-15|
|StressHigh                       |    0.211|     0.034|      6.19| 6.09e-10|
|BMI_cat.Ob.NonObObese:StressHigh |    0.051|     0.050|      1.02| 3.10e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             39749|       NA|
|BMI_cat.Ob.NonOb        |  1|      142|       36648|             39607| 8.55e-33|
|Stress                  |  1|       88|       36647|             39518| 5.27e-21|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       36646|             39517| 3.10e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(ChronicPulmonaryDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age and  gender as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age and  gender as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -1.647|     0.048|    -34.44| 0.00e+00|
|BMI_cat.Ob.NonObObese            |    0.257|     0.034|      7.60| 2.98e-14|
|StressHigh                       |    0.216|     0.034|      6.29| 3.23e-10|
|GenderM                          |   -0.322|     0.025|    -12.69| 6.40e-37|
|age                              |    0.007|     0.001|      9.22| 3.09e-20|
|BMI_cat.Ob.NonObObese:StressHigh |    0.043|     0.050|      0.86| 3.88e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age and gender as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             39749|       NA|
|BMI_cat.Ob.NonOb        |  1|      142|       36648|             39607| 8.55e-33|
|Stress                  |  1|       88|       36647|             39518| 5.27e-21|
|Gender                  |  1|      136|       36646|             39382| 1.90e-31|
|age                     |  1|       86|       36645|             39296| 2.03e-20|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       36644|             39296| 3.88e-01|

``` r
#adding in race and ethnicity
glm(ChronicPulmonaryDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender and race as covarites", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender and race as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -1.916|     0.121|    -15.82| 2.36e-56|
|BMI_cat.Ob.NonObObese            |    0.244|     0.034|      7.20| 6.12e-13|
|StressHigh                       |    0.210|     0.034|      6.13| 8.79e-10|
|GenderM                          |   -0.320|     0.025|    -12.60| 2.03e-36|
|age                              |    0.007|     0.001|      9.32| 1.22e-20|
|Race.EthnicityBlack              |    0.594|     0.128|      4.65| 3.40e-06|
|Race.EthnicityHispanic/Latino    |    0.136|     0.148|      0.91| 3.61e-01|
|Race.EthnicityOther              |    0.345|     0.134|      2.57| 1.03e-02|
|Race.EthnicityWhite              |    0.253|     0.117|      2.17| 3.00e-02|
|BMI_cat.Ob.NonObObese:StressHigh |    0.045|     0.050|      0.91| 3.65e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender and race as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             39749|       NA|
|BMI_cat.Ob.NonOb        |  1|      142|       36648|             39607| 8.55e-33|
|Stress                  |  1|       88|       36647|             39518| 5.27e-21|
|Gender                  |  1|      136|       36646|             39382| 1.90e-31|
|age                     |  1|       86|       36645|             39296| 2.03e-20|
|Race.Ethnicity          |  4|       44|       36641|             39252| 5.10e-09|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       36640|             39251| 3.65e-01|

``` r
#adding in ses
glm(ChronicPulmonaryDisease~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity+disadvantage13_17_qrtl, 
    family="binomial",
    data=combined.data) -> obesity.glm5

obesity.glm5 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender, race and SES as covariates", digits =c(0,3,3,2,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender, race and SES as covariates

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |   -1.971|     0.122|    -16.14| 1.44e-58|
|BMI_cat.Ob.NonObObese            |    0.240|     0.034|      7.07| 1.59e-12|
|StressHigh                       |    0.201|     0.034|      5.83| 5.46e-09|
|GenderM                          |   -0.317|     0.025|    -12.46| 1.23e-35|
|age                              |    0.008|     0.001|      9.75| 1.78e-22|
|Race.EthnicityBlack              |    0.475|     0.129|      3.68| 2.36e-04|
|Race.EthnicityHispanic/Latino    |    0.106|     0.149|      0.71| 4.77e-01|
|Race.EthnicityOther              |    0.326|     0.135|      2.42| 1.54e-02|
|Race.EthnicityWhite              |    0.253|     0.117|      2.17| 3.04e-02|
|disadvantage13_17_qrtl2          |    0.000|     0.033|     -0.01| 9.88e-01|
|disadvantage13_17_qrtl3          |    0.052|     0.036|      1.45| 1.46e-01|
|disadvantage13_17_qrtl4          |    0.285|     0.043|      6.57| 5.19e-11|
|disadvantage13_17_qrtlNA         |    0.053|     0.049|      1.09| 2.76e-01|
|BMI_cat.Ob.NonObObese:StressHigh |    0.044|     0.050|      0.88| 3.79e-01|

``` r
anova(obesity.glm5,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender, race and SES as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on cpd, with stress as a modifier and age, gender, race and SES as covariates

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             39749|       NA|
|BMI_cat.Ob.NonOb        |  1|      142|       36648|             39607| 8.55e-33|
|Stress                  |  1|       88|       36647|             39518| 5.27e-21|
|Gender                  |  1|      136|       36646|             39382| 1.90e-31|
|age                     |  1|       86|       36645|             39296| 2.03e-20|
|Race.Ethnicity          |  4|       44|       36641|             39252| 5.10e-09|
|disadvantage13_17_qrtl  |  4|       47|       36637|             39204| 1.26e-09|
|BMI_cat.Ob.NonOb:Stress |  1|        1|       36636|             39204| 3.79e-01|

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
# Writes cpd-comorbidity-results.csv: Obesity, Stress, and Obesity×Stress coefficients
# from the crude (obesity.glm2) and adjusted (obesity.glm4: + Gender + age + Race.Ethnicity)
# binary-BMI (Obese/Non-Obese) models. Combined into comorbidity_data.csv by
# multivariate-analysis-summary.Rmd.
terms.of.interest <- c("BMI_cat.Ob.NonObObese", "StressHigh", "BMI_cat.Ob.NonObObese:StressHigh")

bind_rows(
  obesity.glm2 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Crude"),
  obesity.glm4 %>% tidy() %>% filter(term %in% terms.of.interest) %>% mutate(model = "Adjusted")
) %>%
  mutate(Comorbidity = "Chronic Pulmonary Disease") %>%
  select(Comorbidity, model, term, estimate, std.error, p.value) -> cpd.results

write_csv(cpd.results, "cpd-comorbidity-results.csv")
kable(cpd.results,
      caption = "Key model coefficients from binary-BMI models for Chronic Pulmonary Disease",
      digits = c(0, 0, 0, 3, 3, 3))
```



Table: Key model coefficients from binary-BMI models for Chronic Pulmonary Disease

|Comorbidity               |model    |term                             | estimate| std.error| p.value|
|:-------------------------|:--------|:--------------------------------|--------:|---------:|-------:|
|Chronic Pulmonary Disease |Crude    |BMI_cat.Ob.NonObObese            |    0.265|     0.034|   0.000|
|Chronic Pulmonary Disease |Crude    |StressHigh                       |    0.211|     0.034|   0.000|
|Chronic Pulmonary Disease |Crude    |BMI_cat.Ob.NonObObese:StressHigh |    0.051|     0.050|   0.310|
|Chronic Pulmonary Disease |Adjusted |BMI_cat.Ob.NonObObese            |    0.244|     0.034|   0.000|
|Chronic Pulmonary Disease |Adjusted |StressHigh                       |    0.210|     0.034|   0.000|
|Chronic Pulmonary Disease |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |    0.045|     0.050|   0.365|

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
