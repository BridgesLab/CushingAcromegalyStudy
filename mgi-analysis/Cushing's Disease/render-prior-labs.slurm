#!  /bin/bash
#SBATCH --job-name cushings-prior-labs
#SBATCH --nodes=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=36G
#SBATCH --time=02:00:00
# standard partition on purpose.  Unlike propensity_mapping.qmd and
# sensitivity_analyses.qmd, this document touches NO control data: it reads only
# the seven case CSVs listed below, uses no DuckDB and no parquet, and so never
# materialises the 205M-row encounter join that forces analysis.slurm onto
# largemem with 350G.  If this OOMs or runs long, check `seff <jobid>` and trim
# or raise -- but it should be minutes, not hours.
#SBATCH --partition=standard
#SBATCH --account=davebrid0
#SBATCH --mail-user=davebrid@umich.edu
#SBATCH --mail-type=END,FAIL
#SBATCH --output=/home/%u/logs/%x-%j.log
#SBATCH --error=/home/%u/error_logs/error-%x-%j.log

# Renders cases/prior_lab_results.qmd on its own.
#
# analysis.slurm renders all five documents and refuses to start unless
# controls/combined_data/ is already built, so it is the wrong tool for checking
# a change confined to the case-level lab analyses.  Use this to verify that
# document, then run analysis.slurm when the whole pipeline needs refreshing.

# Environment handling is copied from analysis.slurm deliberately -- see the
# comments there.  Both R and quarto come from the conda env; do NOT add
# `module load R`, because the site Rtidyverse library is built for R 4.4.0 /
# gcc 13.2.0 and cannot load into a newer R (undefined symbol: SETLENGTH).
module purge
module load python3.10-anaconda
source activate quarto-cushings
hash -r

# Stop any site or user library from leaking onto the path.
unset R_LIBS R_LIBS_SITE R_LIBS_USER

# fail in the first ten seconds rather than the twelfth hour if the wrong R won
if [[ "$(command -v Rscript)" != "${CONDA_PREFIX:-/nonexistent}"* ]]; then
  echo "ERROR: Rscript resolved to $(command -v Rscript)"
  echo "       expected an Rscript inside ${CONDA_PREFIX:-<CONDA_PREFIX unset>}"
  exit 1
fi

quarto --version
Rscript -e 'cat(R.version.string, "\n"); print(.libPaths())'

# Only what this document actually loads.  mgcv and broom matter most here: the
# nonlinearity reporting calls mgcv::gam() twice per analyte (REML for the
# reported fit, ML for the AIC comparison) and broom::tidy() for the terms table.
Rscript -e 'stopifnot(all(sapply(c("tidyverse","dplyr","readr","ggplot2","lubridate","knitr","rmarkdown","broom","mgcv"), requireNamespace, quietly=TRUE)))'
Rscript -e 'cat("mgcv", as.character(packageVersion("mgcv")), "| broom", as.character(packageVersion("broom")), "\n")'

set -euo pipefail

# Submit from mgi-analysis/Cushing's Disease/, as with analysis.slurm.  Slurm
# starts the job in the submit directory; $0 is not used to locate anything
# because sbatch may run a spooled copy of this script.
echo "Running from $(pwd)"
if [ ! -f cases/prior_lab_results.qmd ]; then
  echo "ERROR: cases/prior_lab_results.qmd not found from $(pwd)."
  echo "       Submit from mgi-analysis/Cushing's Disease/:"
  echo "         cd \"mgi-analysis/Cushing's Disease\" && sbatch render-prior-labs.slurm"
  exit 1
fi

# The document reads its inputs as bare filenames from inside cases/, so fail
# here with a clear message rather than inside a chunk.
missing=0
for f in EncounterAll.csv EncounterAnthropometricsBMI.csv DiagnosesComprehensiveAll.csv \
         ComorbiditiesCharlsonComprehensive.csv ComorbiditiesElixhauserComprehensive.csv \
         LabResults.csv CushingsDataClean.csv; do
  if [ ! -f "cases/$f" ]; then echo "MISSING: cases/$f"; missing=1; fi
done
if [ "$missing" -ne 0 ]; then
  echo "ERROR: case input files are missing from cases/; nothing rendered."
  exit 1
fi

# --to html deliberately: the qmd declares pdf as well, and the pdf branch fails
# on this cluster (quarto's lualatex wants xltabular.sty, and tlmgr cannot fetch
# it because the local TeX Live predates the remote repository).  All R chunks
# have executed by the time that bites, but `set -e` would still fail the job.
quarto render cases/prior_lab_results.qmd --execute --to html

echo "Done.  Check the GAM sections: each analyte should now report n, the"
echo "distinct BMI count, the k used, the EDF with its approximate p, and an"
echo "AIC verdict derived from delta AIC -- or state plainly that no smooth was"
echo "fitted.  LDL-C is the likeliest to fall into the skip path."
