---
title: "Summary of Multivariat Analysis"
author: "Dave Bridges"
date: "2024-01-26"
output:
  html_document:
    highlight: tango
    keep_md: yes
    number_sections: yes
    toc: yes
---

## Purpose

To plot summary of multivariate models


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

input.file <- 'multivariate_data.csv'
mv.data <- read_csv(input.file)
```

```
## Rows: 5 Columns: 4
```

```
## ── Column specification ────────────────────────────────────────────────────────
## Delimiter: ","
## chr (1): Model
## dbl (3): beta, se, p-value
## 
## ℹ Use `spec()` to retrieve the full column specification for this data.
## ℹ Specify the column types or set `show_col_types = FALSE` to quiet this message.
```
# Model Plots


``` r
ggplot(mv.data,
       aes(y=Model,
       x=beta,
       xmin=beta-se*1.96,
       xmax=beta+se*1.96)) +
  geom_point() +
  geom_errorbarh() +
  geom_vline(xintercept=0,lty=2) +
  labs(x="Obesity×Stress Interaction (log-OR)",
       y="Model",
       title="Obesity×Stress Interaction Across Stepwise Models for Type 2 Diabetes") +
  theme_classic()
```

![](figures/multivariate-plots-1.png)<!-- -->

# Comorbidity Summary

Reads the per-disease CSV files written by each comorbidity script and assembles `comorbidity_data.csv`.


``` r
comorbidity.files <- c(
  "arrhythmia-comorbidity-results.csv",
  "chf-comorbidity-results.csv",
  "cpd-comorbidity-results.csv",
  "hypertension-comorbidity-results.csv",
  "liver-comorbidity-results.csv"
)

comorbidity.data <- lapply(comorbidity.files, read_csv) %>% bind_rows()

comorbidity.data %>%
  kable(caption = "Obesity, Stress, and Obesity×Stress coefficients by comorbidity and model",
        digits = c(0, 0, 0, 3, 3, 3))
```



Table: Obesity, Stress, and Obesity×Stress coefficients by comorbidity and model

|Comorbidity               |model    |term                             | estimate| std.error| p.value|
|:-------------------------|:--------|:--------------------------------|--------:|---------:|-------:|
|Cardiac Arrhythmia        |Crude    |BMI_cat.Ob.NonObObese            |    0.145|     0.032|   0.000|
|Cardiac Arrhythmia        |Crude    |StressHigh                       |    0.044|     0.032|   0.168|
|Cardiac Arrhythmia        |Crude    |BMI_cat.Ob.NonObObese:StressHigh |    0.026|     0.048|   0.590|
|Cardiac Arrhythmia        |Adjusted |BMI_cat.Ob.NonObObese            |    0.117|     0.032|   0.000|
|Cardiac Arrhythmia        |Adjusted |StressHigh                       |    0.103|     0.033|   0.002|
|Cardiac Arrhythmia        |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |    0.035|     0.049|   0.477|
|Congestive Heart Failure  |Crude    |BMI_cat.Ob.NonObObese            |    0.402|     0.054|   0.000|
|Congestive Heart Failure  |Crude    |StressHigh                       |    0.231|     0.056|   0.000|
|Congestive Heart Failure  |Crude    |BMI_cat.Ob.NonObObese:StressHigh |   -0.069|     0.078|   0.380|
|Congestive Heart Failure  |Adjusted |BMI_cat.Ob.NonObObese            |    0.404|     0.055|   0.000|
|Congestive Heart Failure  |Adjusted |StressHigh                       |    0.329|     0.057|   0.000|
|Congestive Heart Failure  |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |   -0.052|     0.080|   0.516|
|Chronic Pulmonary Disease |Crude    |BMI_cat.Ob.NonObObese            |    0.265|     0.034|   0.000|
|Chronic Pulmonary Disease |Crude    |StressHigh                       |    0.211|     0.034|   0.000|
|Chronic Pulmonary Disease |Crude    |BMI_cat.Ob.NonObObese:StressHigh |    0.051|     0.050|   0.310|
|Chronic Pulmonary Disease |Adjusted |BMI_cat.Ob.NonObObese            |    0.244|     0.034|   0.000|
|Chronic Pulmonary Disease |Adjusted |StressHigh                       |    0.210|     0.034|   0.000|
|Chronic Pulmonary Disease |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |    0.045|     0.050|   0.365|
|Hypertension              |Crude    |BMI_cat.Ob.NonObObese            |    0.789|     0.028|   0.000|
|Hypertension              |Crude    |StressHigh                       |    0.050|     0.029|   0.088|
|Hypertension              |Crude    |BMI_cat.Ob.NonObObese:StressHigh |   -0.043|     0.043|   0.319|
|Hypertension              |Adjusted |BMI_cat.Ob.NonObObese            |    0.869|     0.031|   0.000|
|Hypertension              |Adjusted |StressHigh                       |    0.181|     0.032|   0.000|
|Hypertension              |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |   -0.033|     0.047|   0.473|
|Liver Disease             |Crude    |BMI_cat.Ob.NonObObese            |    0.259|     0.044|   0.000|
|Liver Disease             |Crude    |StressHigh                       |    0.163|     0.045|   0.000|
|Liver Disease             |Crude    |BMI_cat.Ob.NonObObese:StressHigh |    0.004|     0.066|   0.952|
|Liver Disease             |Adjusted |BMI_cat.Ob.NonObObese            |    0.246|     0.045|   0.000|
|Liver Disease             |Adjusted |StressHigh                       |    0.191|     0.046|   0.000|
|Liver Disease             |Adjusted |BMI_cat.Ob.NonObObese:StressHigh |    0.005|     0.066|   0.944|

``` r
write_csv(comorbidity.data, "comorbidity_data.csv")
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
## [1] ggplot2_3.5.1 tidyr_1.3.1   dplyr_1.2.0   readr_2.1.5   knitr_1.48   
## 
## loaded via a namespace (and not attached):
##  [1] bit_4.0.5         gtable_0.3.6      jsonlite_1.8.8    highr_0.11       
##  [5] crayon_1.5.3      compiler_4.4.3    tidyselect_1.2.1  parallel_4.4.3   
##  [9] jquerylib_0.1.4   scales_1.3.0      yaml_2.3.9        fastmap_1.2.0    
## [13] R6_2.5.1          labeling_0.4.3    generics_0.1.3    tibble_3.2.1     
## [17] munsell_0.5.1     bslib_0.7.0       pillar_1.9.0      tzdb_0.4.0       
## [21] rlang_1.1.7       utf8_1.2.4        cachem_1.1.0      xfun_0.45        
## [25] sass_0.4.9        bit64_4.0.5       cli_3.6.3         withr_3.0.0      
## [29] magrittr_2.0.3    digest_0.6.36     grid_4.4.3        vroom_1.6.5      
## [33] hms_1.1.3         lifecycle_1.0.5   vctrs_0.7.1       evaluate_0.24.0  
## [37] glue_1.8.0        farver_2.1.2      fansi_1.0.6       colorspace_2.1-0 
## [41] rmarkdown_2.27    purrr_1.0.2       tools_4.4.3       pkgconfig_2.0.3  
## [45] htmltools_0.5.8.1
```
