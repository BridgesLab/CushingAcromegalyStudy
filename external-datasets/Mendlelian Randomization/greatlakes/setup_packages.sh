#!/bin/bash
# setup_packages.sh — one-time R package setup on Great Lakes (run on a login node).
#   bash greatlakes/setup_packages.sh
# Versions actually used are logged by the pipeline (results/package_versions.csv); the Mac's
# versions are pinned in renv.lock.
set -euo pipefail
module load R gcc

Rscript -e 'install.packages(c("targets","tarchetypes","crew","crew.cluster","qs2","data.table","tidyverse","yaml","remotes","R.utils","mvtnorm","MASS","RJSONIO","RUnit"), repos="https://cloud.r-project.org")'
Rscript -e 'install.packages("MRPRESSO", repos = c("https://mrcieu.r-universe.dev", "https://cloud.r-project.org"))'
# haploR is archived on CRAN; GRAPPLE imports it.
Rscript -e 'remotes::install_version("haploR", repos = "https://cloud.r-project.org", upgrade = "never")'
Rscript -e 'remotes::install_github(c("MRCIEU/TwoSampleMR","stephenslab/mixsqp","stephens999/ashr","jean997/cause","WSpiller/MVMR","noahlorinczcomi/MRBEE","YangLabHKUST/MR-APSS","jingshuw/GRAPPLE"), upgrade = "never")'
# CAUSE 1.2.0 indexes loo_compare() positionally; loo >= 2.10 breaks it.
Rscript -e 'remotes::install_version("loo", version = "2.4.1", repos = "https://cloud.r-project.org")'

# plink2 with --clump (the cluster modules lack it):
if [[ ! -x "$HOME/bin/plink2" ]]; then
  echo "Install plink2 into ~/bin (current release from https://www.cog-genomics.org/plink/2.0/):"
  echo "  mkdir -p ~/bin && cd ~/bin && wget <linux_x86_64 zip URL> && unzip -o <zip> plink2"
fi
Rscript -e 'for (p in c("cause","MRAPSS","MRBEE","MVMR","GRAPPLE","TwoSampleMR","loo")) cat(p, as.character(packageVersion(p)), "\n")'
