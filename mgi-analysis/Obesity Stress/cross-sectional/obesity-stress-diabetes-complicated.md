---
title: "Association of Obesity and Stress with Diabetes with Complications"
author: "Dave Bridges"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
---

## Purpose

To test the effect modification of obesity on the stress-diabetes complications relationships.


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

input.file <- 'data-combined.csv'
combined.data <- read_csv(input.file, na="-99") %>%
  filter(!(is.na(DiabetesComplicated))) %>%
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

Loaded in the cleaned data from data-combined.csv. This script can be found in /nfs/turbo/precision-health/DataDirect/HUM00219435 - Obesity as a modifier of chronic psy/2023-03-14/2150 - Obesity and Stress - Cohort - DeID - 2023-03-14 and was most recently run on Wed May 20 21:49:06 2026. This dataset has 36650 values.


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
  
# need to clean race data
```

# Diabetes Complication Rates by BMI

Stratified diagnoses by various BMI categories

## Diabetes by BMI Category


``` r
#calculating diabetes rates by bmi category
with(combined.data, table(DiabetesComplicated,BMI_cat,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=DiabetesComplicated,
              values_from = Freq) %>%
  rename(DiabetesComplicated=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=DiabetesComplicated+NonDiabetes) %>%
  mutate(Percent=DiabetesComplicated/Total*100) -> diabetes.bmi.counts

kable(diabetes.bmi.counts, caption="Diabetes with complication rates by BMI category")
```



Table: Diabetes with complication rates by BMI category

|BMI_cat         |Gender | NonDiabetes| DiabetesComplicated| Total| Percent|
|:---------------|:------|-----------:|-------------------:|-----:|-------:|
|Underweight     |F      |         247|                   1|   248|   0.403|
|Normal          |F      |        5300|                 120|  5420|   2.214|
|Overweight      |F      |        5105|                 217|  5322|   4.077|
|Class I Obese   |F      |        3604|                 265|  3869|   6.849|
|Class II Obese  |F      |        2052|                 216|  2268|   9.524|
|Class III Obese |F      |        1879|                 285|  2164|  13.170|
|Underweight     |M      |         115|                   1|   116|   0.862|
|Normal          |M      |        3403|                 179|  3582|   4.997|
|Overweight      |M      |        6004|                 423|  6427|   6.582|
|Class I Obese   |M      |        3862|                 476|  4338|  10.973|
|Class II Obese  |M      |        1601|                 288|  1889|  15.246|
|Class III Obese |M      |         846|                 161|  1007|  15.988|

``` r
library(ggplot2)

ggplot(diabetes.bmi.counts,
       aes(y=Percent,
           x=BMI_cat)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Complicated Diabetes",
       title="Effects of Chronic Stress on Complicated Diabetes Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/diabetes-complicated-BMI-1.png)<!-- -->

## Diabetes Rate by BMI and Stress

This analysis uses all the BMI categories


``` r
#calculating diabetes rates by bmi category and stress
with(combined.data, table(DiabetesComplicated,BMI_cat,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=DiabetesComplicated,
              values_from = Freq) %>%
  rename(DiabetesComplicated=`1`,
         NonDiabetes=`0`) %>%
  mutate(Total=DiabetesComplicated+NonDiabetes) %>%
  mutate(Percent=DiabetesComplicated/Total*100) -> diabetes.bmi.stress.counts

library(ggplot2)

kable(diabetes.bmi.stress.counts, caption="Diabetes with complications rates by BMI category")
```



Table: Diabetes with complications rates by BMI category

|BMI_cat         |Stress |Gender | NonDiabetes| DiabetesComplicated| Total| Percent|
|:---------------|:------|:------|-----------:|-------------------:|-----:|-------:|
|Underweight     |Low    |F      |         116|                   0|   116|   0.000|
|Normal          |Low    |F      |        3162|                  52|  3214|   1.618|
|Overweight      |Low    |F      |        2932|                 109|  3041|   3.584|
|Class I Obese   |Low    |F      |        1987|                 105|  2092|   5.019|
|Class II Obese  |Low    |F      |        1114|                  91|  1205|   7.552|
|Class III Obese |Low    |F      |         964|                 120|  1084|  11.070|
|Underweight     |High   |F      |         131|                   1|   132|   0.758|
|Normal          |High   |F      |        2138|                  68|  2206|   3.083|
|Overweight      |High   |F      |        2173|                 108|  2281|   4.735|
|Class I Obese   |High   |F      |        1617|                 160|  1777|   9.004|
|Class II Obese  |High   |F      |         938|                 125|  1063|  11.759|
|Class III Obese |High   |F      |         915|                 165|  1080|  15.278|
|Underweight     |Low    |M      |          52|                   1|    53|   1.887|
|Normal          |Low    |M      |        2033|                 102|  2135|   4.778|
|Overweight      |Low    |M      |        3771|                 245|  4016|   6.101|
|Class I Obese   |Low    |M      |        2368|                 262|  2630|   9.962|
|Class II Obese  |Low    |M      |         934|                 154|  1088|  14.154|
|Class III Obese |Low    |M      |         457|                  73|   530|  13.774|
|Underweight     |High   |M      |          63|                   0|    63|   0.000|
|Normal          |High   |M      |        1370|                  77|  1447|   5.321|
|Overweight      |High   |M      |        2233|                 178|  2411|   7.383|
|Class I Obese   |High   |M      |        1494|                 214|  1708|  12.529|
|Class II Obese  |High   |M      |         667|                 134|   801|  16.729|
|Class III Obese |High   |M      |         389|                  88|   477|  18.449|

``` r
ggplot(diabetes.bmi.stress.counts,
       aes(y=Percent,
           x=BMI_cat,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       title="Effects of Chronic Stress on Diabetes Rates",
       x="") +
  theme_classic() +
  scale_fill_grey() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.85))
```

![](figures/diabetes-complicated-BMI-stress-1.png)<!-- -->

### Logistic Regressions for All Obese Categories

Ran a series of stepwise logistic regressions testing for obesity as a modifier of the effects of stress.


``` r
library(broom)
glm(DiabetesComplicated~BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes

|term                   | estimate| std.error| statistic|  p.value|
|:----------------------|--------:|---------:|---------:|--------:|
|(Intercept)            |    -5.20|     0.709|     -7.34| 2.22e-13|
|BMI_catNormal          |     1.83|     0.711|      2.57| 1.02e-02|
|BMI_catOverweight      |     2.34|     0.710|      3.30| 9.58e-04|
|BMI_catClass I Obese   |     2.89|     0.710|      4.07| 4.71e-05|
|BMI_catClass II Obese  |     3.22|     0.710|      4.53| 5.90e-06|
|BMI_catClass III Obese |     3.39|     0.711|      4.77| 1.85e-06|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, 

|term    | df| deviance| df.residual| residual.deviance| p.value|
|:-------|--:|--------:|-----------:|-----------------:|-------:|
|NULL    | NA|       NA|       36649|             18934|      NA|
|BMI_cat |  5|      692|       36644|             18242|       0|

``` r
#adding in stress as a modifier
glm(DiabetesComplicated~BMI_cat+Stress+Stress:BMI_cat, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -5.12|      1.00|     -5.11| 3.22e-07|
|BMI_catNormal                     |     1.61|      1.01|      1.60| 1.11e-01|
|BMI_catOverweight                 |     2.18|      1.00|      2.17| 2.97e-02|
|BMI_catClass I Obese              |     2.65|      1.00|      2.64| 8.31e-03|
|BMI_catClass II Obese             |     3.00|      1.00|      2.99| 2.83e-03|
|BMI_catClass III Obese            |     3.13|      1.01|      3.11| 1.87e-03|
|StressHigh                        |    -0.14|      1.42|     -0.10| 9.19e-01|
|BMI_catNormal:StressHigh          |     0.48|      1.42|      0.33| 7.38e-01|
|BMI_catOverweight:StressHigh      |     0.35|      1.42|      0.25| 8.05e-01|
|BMI_catClass I Obese:StressHigh   |     0.50|      1.42|      0.35| 7.25e-01|
|BMI_catClass II Obese:StressHigh  |     0.44|      1.42|      0.31| 7.55e-01|
|BMI_catClass III Obese:StressHigh |     0.50|      1.42|      0.35| 7.25e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             18934|       NA|
|BMI_cat        |  5|      692|       36644|             18242| 0.00e+00|
|Stress         |  1|       55|       36643|             18187| 1.16e-13|
|BMI_cat:Stress |  5|        2|       36638|             18184| 8.07e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(DiabetesComplicated~BMI_cat+Stress+Stress:BMI_cat+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -7.09|     1.008|     -7.03| 2.07e-12|
|BMI_catNormal                     |     1.47|     1.007|      1.46| 1.44e-01|
|BMI_catOverweight                 |     1.86|     1.006|      1.85| 6.42e-02|
|BMI_catClass I Obese              |     2.35|     1.006|      2.33| 1.97e-02|
|BMI_catClass II Obese             |     2.79|     1.006|      2.77| 5.61e-03|
|BMI_catClass III Obese            |     3.09|     1.007|      3.07| 2.13e-03|
|StressHigh                        |    -0.11|     1.419|     -0.08| 9.36e-01|
|GenderM                           |     0.41|     0.043|      9.51| 1.86e-21|
|age                               |     0.03|     0.001|     22.87| 0.00e+00|
|BMI_catNormal:StressHigh          |     0.51|     1.424|      0.36| 7.20e-01|
|BMI_catOverweight:StressHigh      |     0.41|     1.421|      0.29| 7.73e-01|
|BMI_catClass I Obese:StressHigh   |     0.56|     1.421|      0.40| 6.92e-01|
|BMI_catClass II Obese:StressHigh  |     0.50|     1.422|      0.35| 7.23e-01|
|BMI_catClass III Obese:StressHigh |     0.57|     1.423|      0.40| 6.88e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             18934|       NA|
|BMI_cat        |  5|      692|       36644|             18242| 0.00e+00|
|Stress         |  1|       55|       36643|             18187| 1.16e-13|
|Gender         |  1|      160|       36642|             18027| 1.12e-36|
|age            |  1|      577|       36641|             17450| 0.00e+00|
|BMI_cat:Stress |  5|        2|       36636|             17448| 7.94e-01|

``` r
#adding in race and ethnicity
glm(DiabetesComplicated~BMI_cat+Stress+Stress:BMI_cat+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covarites

|term                              | estimate| std.error| statistic|  p.value|
|:---------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                       |    -7.00|     1.031|     -6.80| 1.08e-11|
|BMI_catNormal                     |     1.45|     1.008|      1.44| 1.50e-01|
|BMI_catOverweight                 |     1.84|     1.006|      1.83| 6.79e-02|
|BMI_catClass I Obese              |     2.31|     1.006|      2.30| 2.15e-02|
|BMI_catClass II Obese             |     2.75|     1.007|      2.73| 6.24e-03|
|BMI_catClass III Obese            |     3.05|     1.007|      3.02| 2.49e-03|
|StressHigh                        |    -0.13|     1.419|     -0.09| 9.29e-01|
|GenderM                           |     0.42|     0.043|      9.74| 2.04e-22|
|age                               |     0.04|     0.002|     23.47| 0.00e+00|
|Race.EthnicityBlack               |     0.47|     0.241|      1.94| 5.23e-02|
|Race.EthnicityHispanic/Latino     |     0.30|     0.266|      1.14| 2.53e-01|
|Race.EthnicityOther               |    -0.30|     0.259|     -1.15| 2.49e-01|
|Race.EthnicityWhite               |    -0.18|     0.228|     -0.78| 4.34e-01|
|BMI_catNormal:StressHigh          |     0.52|     1.424|      0.36| 7.17e-01|
|BMI_catOverweight:StressHigh      |     0.41|     1.422|      0.29| 7.73e-01|
|BMI_catClass I Obese:StressHigh   |     0.57|     1.421|      0.40| 6.89e-01|
|BMI_catClass II Obese:StressHigh  |     0.51|     1.422|      0.36| 7.20e-01|
|BMI_catClass III Obese:StressHigh |     0.58|     1.423|      0.41| 6.81e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covarite

|term           | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL           | NA|       NA|       36649|             18934|       NA|
|BMI_cat        |  5|      692|       36644|             18242| 0.00e+00|
|Stress         |  1|       55|       36643|             18187| 1.16e-13|
|Gender         |  1|      160|       36642|             18027| 1.12e-36|
|age            |  1|      577|       36641|             17450| 0.00e+00|
|Race.Ethnicity |  4|       63|       36637|             17387| 6.04e-13|
|BMI_cat:Stress |  5|        3|       36632|             17384| 7.52e-01|

### Diabetes Rates by Quartiles


``` r
with(combined.data, table(DiabetesComplicated,BMI_cat.obese,Stress.quartile,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=DiabetesComplicated,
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
|Underweight   |(-0.016,4]      |F      |          91|        0|    91|    0.00|
|Normal        |(-0.016,4]      |F      |        2644|       43|  2687|    1.60|
|Overweight    |(-0.016,4]      |F      |        2466|       88|  2554|    3.45|
|Obese         |(-0.016,4]      |F      |        3379|      255|  3634|    7.02|
|Underweight   |(12,16]         |F      |           4|        0|     4|    0.00|
|Normal        |(12,16]         |F      |          69|        4|    73|    5.48|
|Overweight    |(12,16]         |F      |          58|        5|    63|    7.94|
|Obese         |(12,16]         |F      |         124|       14|   138|   10.14|
|Underweight   |(4,8]           |F      |         114|        1|   115|    0.87|
|Normal        |(4,8]           |F      |        1996|       62|  2058|    3.01|
|Overweight    |(4,8]           |F      |        1970|       95|  2065|    4.60|
|Obese         |(4,8]           |F      |        3001|      346|  3347|   10.34|
|Underweight   |(8,12]          |F      |          38|        0|    38|    0.00|
|Normal        |(8,12]          |F      |         591|       11|   602|    1.83|
|Overweight    |(8,12]          |F      |         611|       29|   640|    4.53|
|Obese         |(8,12]          |F      |        1031|      151|  1182|   12.78|
|Underweight   |(-0.016,4]      |M      |          41|        1|    42|    2.38|
|Normal        |(-0.016,4]      |M      |        1747|       90|  1837|    4.90|
|Overweight    |(-0.016,4]      |M      |        3273|      204|  3477|    5.87|
|Obese         |(-0.016,4]      |M      |        3201|      411|  3612|   11.38|
|Underweight   |(12,16]         |M      |           4|        0|     4|    0.00|
|Normal        |(12,16]         |M      |          37|        4|    41|    9.76|
|Overweight    |(12,16]         |M      |          51|        6|    57|   10.53|
|Obese         |(12,16]         |M      |          64|       15|    79|   18.99|
|Underweight   |(4,8]           |M      |          54|        0|    54|    0.00|
|Normal        |(4,8]           |M      |        1288|       68|  1356|    5.01|
|Overweight    |(4,8]           |M      |        2217|      171|  2388|    7.16|
|Obese         |(4,8]           |M      |        2411|      382|  2793|   13.68|
|Underweight   |(8,12]          |M      |          16|        0|    16|    0.00|
|Normal        |(8,12]          |M      |         331|       17|   348|    4.88|
|Overweight    |(8,12]          |M      |         463|       42|   505|    8.32|
|Obese         |(8,12]          |M      |         633|      117|   750|   15.60|

``` r
ggplot(diabetes.bmi.stress.quartile.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress.quartile)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       title="Effects of Chronic Stress on Diabetes",
       subtitle=paste(c(length(combined.data$DeID_PatientID), "Participants"), collapse=" "),
       x="") +
  theme_classic() +
  facet_grid(.~Gender) +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.15,0.75))
```

![](figures/diabetes-complicated-BMI-stress-quartile-1.png)<!-- -->

## Diabetes Rates by Normal Obesity and Stress


``` r
#calculating diabetes rates by bmi category, stress and gender
with(combined.data, table(DiabetesComplicated,BMI_cat.obese,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=DiabetesComplicated,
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
|Underweight   |Low    |F      |         116|        0|   116|   0.000|
|Normal        |Low    |F      |        3162|       52|  3214|   1.618|
|Overweight    |Low    |F      |        2932|      109|  3041|   3.584|
|Obese         |Low    |F      |        4065|      316|  4381|   7.213|
|Underweight   |High   |F      |         131|        1|   132|   0.758|
|Normal        |High   |F      |        2138|       68|  2206|   3.083|
|Overweight    |High   |F      |        2173|      108|  2281|   4.735|
|Obese         |High   |F      |        3470|      450|  3920|  11.480|
|Underweight   |Low    |M      |          52|        1|    53|   1.887|
|Normal        |Low    |M      |        2033|      102|  2135|   4.778|
|Overweight    |Low    |M      |        3771|      245|  4016|   6.101|
|Obese         |Low    |M      |        3759|      489|  4248|  11.511|
|Underweight   |High   |M      |          63|        0|    63|   0.000|
|Normal        |High   |M      |        1370|       77|  1447|   5.321|
|Overweight    |High   |M      |        2233|      178|  2411|   7.383|
|Obese         |High   |M      |        2550|      436|  2986|  14.601|

``` r
ggplot(diabetes.bmi.stress.gender.counts,
       aes(y=Percent,
           x=BMI_cat.obese,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       title="Effects of Chronic Stress on Diabetes",
       subtitle=paste(c(length(combined.data$DeID_PatientID), "Participants"), collapse=" "),
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/diabetes-complicated-BMI-obese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using the normal obesity categories not classes as the categorization


``` r
glm(DiabetesComplicated~BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes

|term                    | estimate| std.error| statistic|  p.value|
|:-----------------------|--------:|---------:|---------:|--------:|
|(Intercept)             |    -5.20|     0.709|     -7.34| 2.22e-13|
|BMI_cat.obeseNormal     |     1.83|     0.711|      2.57| 1.02e-02|
|BMI_cat.obeseOverweight |     2.34|     0.710|      3.30| 9.58e-04|
|BMI_cat.obeseObese      |     3.10|     0.709|      4.37| 1.27e-05|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, 

|term          | df| deviance| df.residual| residual.deviance| p.value|
|:-------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL          | NA|       NA|       36649|             18934|      NA|
|BMI_cat.obese |  3|      624|       36646|             18310|       0|

``` r
#adding in stress as a modifier
glm(DiabetesComplicated~BMI_cat.obese+Stress+Stress:BMI_cat.obese, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -5.12|      1.00|     -5.11| 3.22e-07|
|BMI_cat.obeseNormal                |     1.61|      1.01|      1.60| 1.11e-01|
|BMI_cat.obeseOverweight            |     2.18|      1.00|      2.17| 2.97e-02|
|BMI_cat.obeseObese                 |     2.85|      1.00|      2.84| 4.51e-03|
|StressHigh                         |    -0.14|      1.42|     -0.10| 9.19e-01|
|BMI_cat.obeseNormal:StressHigh     |     0.48|      1.42|      0.33| 7.38e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.35|      1.42|      0.25| 8.05e-01|
|BMI_cat.obeseObese:StressHigh      |     0.50|      1.42|      0.35| 7.23e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             18934|       NA|
|BMI_cat.obese        |  3|      624|       36646|             18310| 0.00e+00|
|Stress               |  1|       60|       36645|             18250| 1.06e-14|
|BMI_cat.obese:Stress |  3|        3|       36642|             18247| 4.60e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(DiabetesComplicated~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and  gender as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -6.96|     1.008|     -6.91| 4.87e-12|
|BMI_cat.obeseNormal                |     1.48|     1.007|      1.47| 1.41e-01|
|BMI_cat.obeseOverweight            |     1.89|     1.006|      1.88| 6.07e-02|
|BMI_cat.obeseObese                 |     2.63|     1.005|      2.62| 8.77e-03|
|StressHigh                         |    -0.12|     1.419|     -0.08| 9.35e-01|
|GenderM                            |     0.35|     0.042|      8.23| 1.88e-16|
|age                                |     0.03|     0.001|     22.07| 0.00e+00|
|BMI_cat.obeseNormal:StressHigh     |     0.51|     1.424|      0.36| 7.20e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.41|     1.421|      0.29| 7.75e-01|
|BMI_cat.obeseObese:StressHigh      |     0.57|     1.420|      0.40| 6.87e-01|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age and gender as covarite

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             18934|       NA|
|BMI_cat.obese        |  3|      624|       36646|             18310| 0.00e+00|
|Stress               |  1|       60|       36645|             18250| 1.06e-14|
|Gender               |  1|      133|       36644|             18117| 8.09e-31|
|age                  |  1|      533|       36643|             17584| 0.00e+00|
|BMI_cat.obese:Stress |  3|        3|       36640|             17581| 3.93e-01|

``` r
#adding in race and ethnicity
glm(DiabetesComplicated~BMI_cat.obese+Stress+Stress:BMI_cat.obese+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covarites

|term                               | estimate| std.error| statistic|  p.value|
|:----------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                        |    -6.94|     1.030|     -6.74| 1.58e-11|
|BMI_cat.obeseNormal                |     1.46|     1.007|      1.45| 1.48e-01|
|BMI_cat.obeseOverweight            |     1.86|     1.006|      1.85| 6.46e-02|
|BMI_cat.obeseObese                 |     2.59|     1.005|      2.58| 9.87e-03|
|StressHigh                         |    -0.13|     1.419|     -0.09| 9.27e-01|
|GenderM                            |     0.36|     0.042|      8.48| 2.23e-17|
|age                                |     0.03|     0.001|     22.68| 0.00e+00|
|Race.EthnicityBlack                |     0.56|     0.240|      2.33| 1.97e-02|
|Race.EthnicityHispanic/Latino      |     0.35|     0.266|      1.32| 1.88e-01|
|Race.EthnicityOther                |    -0.22|     0.259|     -0.83| 4.05e-01|
|Race.EthnicityWhite                |    -0.11|     0.228|     -0.49| 6.22e-01|
|BMI_cat.obeseNormal:StressHigh     |     0.52|     1.424|      0.36| 7.16e-01|
|BMI_cat.obeseOverweight:StressHigh |     0.41|     1.421|      0.29| 7.75e-01|
|BMI_cat.obeseObese:StressHigh      |     0.58|     1.420|      0.41| 6.83e-01|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obesity on diabetes, with stress as a modifier and age, gender and race as covariates

|term                 | df| deviance| df.residual| residual.deviance|  p.value|
|:--------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                 | NA|       NA|       36649|             18934|       NA|
|BMI_cat.obese        |  3|      624|       36646|             18310| 0.00e+00|
|Stress               |  1|       60|       36645|             18250| 1.06e-14|
|Gender               |  1|      133|       36644|             18117| 8.09e-31|
|age                  |  1|      533|       36643|             17584| 0.00e+00|
|Race.Ethnicity       |  4|       67|       36639|             17517| 1.17e-13|
|BMI_cat.obese:Stress |  3|        3|       36636|             17514| 3.53e-01|

# Diabetes Rates by Obese/Not Obese and Stress


``` r
with(combined.data, table(DiabetesComplicated,BMI_cat.Ob.NonOb,Stress,Gender)) %>% 
  data.frame %>%
  pivot_wider(names_from=DiabetesComplicated,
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
|Non-Obese        |Low    |F      |        6210|      161|  6371|    2.53|
|Obese            |Low    |F      |        4065|      316|  4381|    7.21|
|Non-Obese        |High   |F      |        4442|      177|  4619|    3.83|
|Obese            |High   |F      |        3470|      450|  3920|   11.48|
|Non-Obese        |Low    |M      |        5856|      348|  6204|    5.61|
|Obese            |Low    |M      |        3759|      489|  4248|   11.51|
|Non-Obese        |High   |M      |        3666|      255|  3921|    6.50|
|Obese            |High   |M      |        2550|      436|  2986|   14.60|

``` r
ggplot(diabetes.BMI_cat.Ob.NonOb.stress.counts,
       aes(y=Percent,
           x=BMI_cat.Ob.NonOb,
           fill=Stress)) +
  geom_bar(stat='identity',position='dodge') +
  labs(y="Percent Diabetes",
       title="Effects of Chronic Stress on Diabetes",
       subtitle=paste(c(length(combined.data$DeID_PatientID), "Participants"), collapse=" "),
       x="") +
  facet_grid(.~Gender) +
  theme_classic() +
  scale_fill_grey() +
  theme(text=element_text(size=16),
        axis.text.x=element_text(angle=90,vjust=0.5,hjust=1),
        legend.position = c(0.1,0.75))
```

![](figures/diabetes-complicated-BMI-obese-nonobese-1.png)<!-- -->

## Logistic Regressions for Obese/Non-Obese

Ran a series of logistic regressions using obese/non-obese as the categorization


``` r
glm(DiabetesComplicated~BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm1

obesity.glm1 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes

|term                  | estimate| std.error| statistic| p.value|
|:---------------------|--------:|---------:|---------:|-------:|
|(Intercept)           |    -3.07|     0.033|     -91.9|       0|
|BMI_cat.Ob.NonObObese |     0.96|     0.042|      22.9|       0|

``` r
anova(obesity.glm1,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, ", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, 

|term             | df| deviance| df.residual| residual.deviance| p.value|
|:----------------|--:|--------:|-----------:|-----------------:|-------:|
|NULL             | NA|       NA|       36649|             18934|      NA|
|BMI_cat.Ob.NonOb |  1|      549|       36648|             18385|       0|

``` r
#adding in stress as a modifier
glm(DiabetesComplicated~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb, 
    family="binomial",
    data=combined.data) -> obesity.glm2

obesity.glm2 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |    -3.17|     0.045|    -69.98| 0.00e+00|
|BMI_cat.Ob.NonObObese            |     0.89|     0.058|     15.25| 1.56e-52|
|StressHigh                       |     0.23|     0.067|      3.49| 4.88e-04|
|BMI_cat.Ob.NonObObese:StressHigh |     0.12|     0.085|      1.47| 1.41e-01|

``` r
anova(obesity.glm2,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             18934|       NA|
|BMI_cat.Ob.NonOb        |  1|      549|       36648|             18385| 0.00e+00|
|Stress                  |  1|       58|       36647|             18327| 2.58e-14|
|BMI_cat.Ob.NonOb:Stress |  1|        2|       36646|             18325| 1.41e-01|

``` r
#adding in age and gender as covariates as a modifier
glm(DiabetesComplicated~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age, 
    family="binomial",
    data=combined.data) -> obesity.glm3

obesity.glm3 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age and  gender as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age and  gender as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |    -5.26|     0.101|    -51.86| 0.00e+00|
|BMI_cat.Ob.NonObObese            |     0.90|     0.059|     15.21| 2.95e-52|
|StressHigh                       |     0.31|     0.068|      4.62| 3.92e-06|
|GenderM                          |     0.37|     0.042|      8.80| 1.31e-18|
|age                              |     0.03|     0.001|     22.42| 0.00e+00|
|BMI_cat.Ob.NonObObese:StressHigh |     0.15|     0.085|      1.70| 8.91e-02|

``` r
anova(obesity.glm3,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age and gender as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age and gender as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             18934|       NA|
|BMI_cat.Ob.NonOb        |  1|      549|       36648|             18385| 0.00e+00|
|Stress                  |  1|       58|       36647|             18327| 2.58e-14|
|Gender                  |  1|      150|       36646|             18178| 2.16e-34|
|age                     |  1|      552|       36645|             17626| 0.00e+00|
|BMI_cat.Ob.NonOb:Stress |  1|        3|       36644|             17623| 8.88e-02|

``` r
#adding in race and ethnicity
glm(DiabetesComplicated~BMI_cat.Ob.NonOb+Stress+Stress:BMI_cat.Ob.NonOb+Gender+age+Race.Ethnicity, 
    family="binomial",
    data=combined.data) -> obesity.glm4

obesity.glm4 %>%
  tidy() %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covarites", digits =c(0,2,3,2,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covarites

|term                             | estimate| std.error| statistic|  p.value|
|:--------------------------------|--------:|---------:|---------:|--------:|
|(Intercept)                      |    -5.30|     0.240|    -22.05| 0.00e+00|
|BMI_cat.Ob.NonObObese            |     0.88|     0.059|     14.92| 2.53e-50|
|StressHigh                       |     0.30|     0.068|      4.46| 8.29e-06|
|GenderM                          |     0.38|     0.042|      9.04| 1.55e-19|
|age                              |     0.03|     0.001|     23.01| 0.00e+00|
|Race.EthnicityBlack              |     0.60|     0.240|      2.51| 1.19e-02|
|Race.EthnicityHispanic/Latino    |     0.38|     0.266|      1.44| 1.50e-01|
|Race.EthnicityOther              |    -0.18|     0.258|     -0.70| 4.82e-01|
|Race.EthnicityWhite              |    -0.08|     0.228|     -0.35| 7.24e-01|
|BMI_cat.Ob.NonObObese:StressHigh |     0.15|     0.086|      1.76| 7.91e-02|

``` r
anova(obesity.glm4,test="Chisq") %>% tidy %>%
  kable(caption="Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covarite", digits =c(0,0,0,0,0,99))
```



Table: Logistic regression of obese vs non-obese on diabetes, with stress as a modifier and age, gender and race as covarite

|term                    | df| deviance| df.residual| residual.deviance|  p.value|
|:-----------------------|--:|--------:|-----------:|-----------------:|--------:|
|NULL                    | NA|       NA|       36649|             18934|       NA|
|BMI_cat.Ob.NonOb        |  1|      549|       36648|             18385| 0.00e+00|
|Stress                  |  1|       58|       36647|             18327| 2.58e-14|
|Gender                  |  1|      150|       36646|             18178| 2.16e-34|
|age                     |  1|      552|       36645|             17626| 0.00e+00|
|Race.Ethnicity          |  4|       68|       36641|             17557| 5.11e-14|
|BMI_cat.Ob.NonOb:Stress |  1|        3|       36640|             17554| 7.89e-02|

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
