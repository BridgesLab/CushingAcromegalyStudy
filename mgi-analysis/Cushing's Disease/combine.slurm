#!  /bin/bash
#SBATCH --job-name cushings-combine-controls
#SBATCH --nodes=1
#SBATCH --cpus-per-task=8
# standard nodes on Armis2 are 24 cores / 122880 MB, so 120G is the ceiling for
# this partition.  The 2026-07-30 run used exactly 100.00 GB of a 100G request,
# i.e. it was pinned at the cap, so this asks for the rest of the node.
#SBATCH --mem=118G
#SBATCH --time=08:00:00
#SBATCH --account=davebrid0
#SBATCH --partition=standard
#SBATCH --mail-user=davebrid@umich.edu
#SBATCH --mail-type=END,FAIL
#SBATCH --output=/home/%u/logs/%x-%j.log
#SBATCH --error=/home/%u/error_logs/error-%x-%j.log

# One-time union and de-duplication of the fifteen control pulls into
# controls/combined_data/*.parquet.  This does not need to be re-run when an
# analysis changes -- only when the control data are re-pulled.
#
# 8 cpus x 16G = 128G total, which DuckDB is told about via
# duckdb.memory.limit in combine-controls.qmd.  DuckDB streams the CSVs and
# spills to temp_directory, so this is a throughput knob rather than a hard
# requirement; it will still finish with less, just more slowly.

# Both R and quarto come from the conda env.  Do NOT add `module load R`: the
# site R modules carry an Rtidyverse library built for R 4.4.0 / gcc 13.2.0,
# which cannot load into a newer R (undefined symbol: SETLENGTH).  The conda
# prefix is a single ABI-consistent tree, which avoids that entirely.
module purge
module load python3.10-anaconda
source activate quarto-cushings
hash -r

# Stop any site or user library from leaking onto the path.  A stale .so built
# against a different R is what breaks tidyverse here, and it fails at load
# time rather than install time, so it is worth being explicit.
unset R_LIBS R_LIBS_SITE R_LIBS_USER

# fail in the first ten seconds rather than the sixth hour if the wrong R won
if [[ "$(command -v Rscript)" != "${CONDA_PREFIX:-/nonexistent}"* ]]; then
  echo "ERROR: Rscript resolved to $(command -v Rscript)"
  echo "       expected an Rscript inside ${CONDA_PREFIX:-<CONDA_PREFIX unset>}"
  exit 1
fi

quarto --version                  # quick sanity check
Rscript -e 'cat(R.version.string, "\n"); print(.libPaths())'
# note: no arrow here.  combine-controls.qmd reads and writes parquet through
# DuckDB, so the combine can run before arrow is sorted out.
Rscript -e 'stopifnot(all(sapply(c("DBI","duckdb","tidyverse","knitr","rmarkdown"), requireNamespace, quietly=TRUE)))'

echo "Running from $(pwd)"

# DuckDB spills here when a sort or aggregate exceeds memory_limit.  This must
# be on scratch: the intermediates are comparable in size to the inputs and
# would blow through a /home quota.  Set DUCKDB_TMP to override the guesses.
set -euo pipefail

if [ -z "${DUCKDB_TMP:-}" ]; then
  export DUCKDB_TMP=/scratch/davebrid_root/davebrid0/$USER/duckdb_tmp
fi

if [ -z "${DUCKDB_TMP:-}" ]; then
  echo "ERROR: could not find a scratch directory for DuckDB spill files."
  echo "       Set DUCKDB_TMP to a writable path on scratch and resubmit."
  exit 1
fi

mkdir -p "$DUCKDB_TMP"
if [ ! -w "$DUCKDB_TMP" ]; then
  echo "ERROR: DUCKDB_TMP=$DUCKDB_TMP is not writable"
  exit 1
fi
case "$DUCKDB_TMP" in
  "$HOME"/*) echo "WARNING: DUCKDB_TMP is under \$HOME; spill files may exceed your quota" ;;
esac
echo "DuckDB spill directory: $DUCKDB_TMP ($(df -h --output=avail "$DUCKDB_TMP" | tail -1) available)"

# --to html: the pdf branch cannot build on this cluster (lualatex wants
# xltabular.sty and the local TeX Live 2024 cannot fetch from the 2026 repo).
# This document happens not to trip it today, but a wider table would.
quarto render controls/combine-controls.qmd --execute --to html

echo "Combine finished.  Row counts are in controls/combined_data/combine-manifest.csv"
cat controls/combined_data/combine-manifest.csv
