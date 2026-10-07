#!  /bin/bash
#SBATCH --job-name cushings-analyses
#SBATCH --nodes=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=350G
#SBATCH --time=48:00:00
# largemem is required: standard nodes are 122880 MB, below this request.
# largemem nodes are 56 cores / 1542144 MB, so there is a lot of room to raise
# --mem if this OOMs.  See the resource notes at the bottom of this file.
#SBATCH --partition=largemem
#SBATCH --account=davebrid0
#SBATCH --mail-user=davebrid@umich.edu
#SBATCH --mail-type=END,FAIL
#SBATCH --output=/home/%u/logs/%x-%j.log
#SBATCH --error=/home/%u/error_logs/error-%x-%j.log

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

# fail in the first ten seconds rather than the twelfth hour if the wrong R won
if [[ "$(command -v Rscript)" != "${CONDA_PREFIX:-/nonexistent}"* ]]; then
  echo "ERROR: Rscript resolved to $(command -v Rscript)"
  echo "       expected an Rscript inside ${CONDA_PREFIX:-<CONDA_PREFIX unset>}"
  exit 1
fi

quarto --version                  # quick sanity check
Rscript -e 'cat(R.version.string, "\n"); print(.libPaths())'
# no arrow: parquet is read through DuckDB, see read.controls() in the qmds
Rscript -e 'stopifnot(all(sapply(c("DBI","duckdb","tidyverse","MatchIt","cobalt","emmeans","cowplot","janitor","kableExtra","knitr","rmarkdown","broom","mgcv"), requireNamespace, quietly=TRUE)))'


echo "Running from $(pwd)"

# The control pool is the union of fifteen Data Direct pulls, combined by
# combine.slurm into controls/combined_data/.  That is a separate one-time job;
# this script assumes it has already run.
if [ ! -f controls/combined_data/combine-manifest.csv ]; then
  echo "ERROR: controls/combined_data/ is missing or incomplete."
  echo "Run 'sbatch combine.slurm' first."
  exit 1
fi

# stop at the first failing stage rather than running later documents against
# stale or partial inputs
set -euo pipefail

# --to html deliberately.  The qmds declare both html and pdf formats, and the
# pdf branch fails on this cluster: quarto's lualatex wants xltabular.sty, and
# tlmgr cannot fetch it because the local TeX Live (2024) predates the remote
# repository (2026).  That is a packaging problem, not an analysis one -- all R
# chunks have already executed by the time it bites -- but with `set -e` it
# aborts the job and stops later documents from running at all.
#
# Render pdfs separately on a machine with a current TeX Live if they are needed.
# The case data-cleaning documents run inside cases/ and read their inputs as
# bare filenames.  The two analysis documents live at the top level, reading
# cases/ and controls/combined_data/ explicitly, so that their output tables and
# figures land alongside the manuscript rather than inside cases/.
quarto render cases/procedure-date.qmd --execute --to html
quarto render cases/demographics_cleaning.qmd --execute --to html
quarto render cases/prior_lab_results.qmd --execute --to html
quarto render propensity_mapping.qmd --execute --to html
quarto render sensitivity_analyses.qmd --execute --to html

# ---------------------------------------------------------------------------
# Resource notes for the expanded control pool (>4.5M potential controls)
#
# The binding constraint is cases/propensity_mapping.qmd, which materialises
# control.labs = LabResults x EncounterAll x EncounterAnthropometricsBMI x
# ControlDemographics in memory before any filtering happens.  That object is
# roughly (control lab rows) x (all columns from four files), so peak RSS
# scales with the *product*, not the sum, of the inputs.
#
# Sized from the 2026-07-30 combine of 14 pulls / 948,345 controls:
#
#   EncounterAll                 205,152,243 rows   6.03 Gb parquet
#   EncounterAnthropometricsBMI  205,152,243 rows   6.01 Gb parquet
#   LabResults                    42,982,770 rows   1.28 Gb parquet
#   NursingStandardVitalSigns     60,631,113 rows   1.43 Gb parquet
#
# control.encounters.all is the first two joined, i.e. 205M rows held in memory
# before anything filters them.
#
# Measured: an early run peaked at 160.29 GB by chunk 14, and a later run hit
# OOM at 250G during the blood pressure section (chunk ~68).  That section is
# the true peak -- NursingStandardVitalSigns is 60.6M rows, larger than
# LabResults at 43M, and it joins the same 205M-row encounter table while the
# lab intermediates are still live.
#
# With the rm()s in place, job 15164499 peaked at 242.68 GB over 13h32m of wall
# clock -- and that was propensity_mapping.qmd alone, which failed at the pdf
# stage after all chunks had executed.  350G is that peak plus ~45% headroom;
# asking for more simply lengthens the queue on largemem.
#
# The 48h limit is because sensitivity_analyses.qmd had never actually run at
# the point those 13.5 hours were measured.  It repeats the same data-entry and
# adds its own matching across the alternative specifications, so the pipeline
# could plausibly need 24h+.  Trim once a complete run has been timed.
#
# If wall clock becomes the binding constraint, the two analysis documents are
# independent of each other and can be split into separate jobs that both
# depend on the case-cleaning stage (sbatch --dependency=afterok:<jobid>).
#
# If it OOMs, do NOT simply raise this again.  Materialising 205M rows to keep
# ~43M is the actual problem; push the encounter join into DuckDB so only
# encounters with a matching result are collected.  That is a change to the
# data-entry chunks of propensity_mapping.qmd and sensitivity_analyses.qmd,
# and should bring the job back under 120G, i.e. onto the standard partition.
#
# If this job OOMs, in order of effort:
#   1. Raise --mem and resubmit; largemem nodes have 1542144 MB, so 180G is a
#      small fraction of one node and there is plenty of headroom.
#   2. Pass `columns =` to read.controls() in the data-entry chunk so only the
#      fields actually used are read off disk.  This is the cheapest real fix.
#   3. Push the date-window and complete-demographics filters into DuckDB and
#      collect() only the survivors.  This changes no statistics but does
#      restructure the data-entry chunk, so it is worth confirming the row
#      counts first.
#
# Timing: the analyses themselves were ~1h on the old control pool.  Expect the
# I/O and joins to dominate now; 12h is deliberately generous for a first run.
# Check the actual elapsed time with `seff <jobid>` afterwards and trim.
# ---------------------------------------------------------------------------