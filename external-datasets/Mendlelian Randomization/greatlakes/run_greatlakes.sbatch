#!/bin/bash
# run_greatlakes.sbatch — run the targets pipeline on Great Lakes.
#
# This job is the CONTROLLER: it runs targets::tar_make(), does light work itself, and submits
# heavy targets (LDSC pairs, MR-APSS, CAUSE, classical suites with MR-PRESSO, mediation Monte Carlo)
# as separate Slurm jobs through crew.cluster with the resources in config.yml (greatlakes:).
# Submit from the project folder (the one holding _targets.R):
#   mkdir -p ~/logs logs && sbatch greatlakes/run_greatlakes.sbatch
# Re-submitting resumes: targets already up to date are skipped.
#
# The OpenGWAS downloads (gwas_file_* targets) need a token and are done on the Mac; transfer
# data/cache/ first and verify with greatlakes/check_transfer.sh (see README).

#SBATCH --job-name=stress_t2d_mr
#SBATCH --account=davebrid0
#SBATCH --partition=standard
#SBATCH --nodes=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=32G
#SBATCH --time=24:00:00
#SBATCH --output=/home/%u/logs/%x_%j.out
#SBATCH --error=/home/%u/logs/%x_%j.err
#SBATCH --mail-type=END,FAIL
#SBATCH --mail-user=davebrid@umich.edu

set -uo pipefail

module purge 2>/dev/null || true
for m in R gcc; do
  module load "$m" 2>/dev/null && echo "loaded module: $m" || echo "no module: $m (try: module spider $m)"
done

# plink2 from ~/bin, NOT a module: the cluster's newest plink2 module (2.00a4) has no --clump.
PLINK2_BIN="${PLINK2_BIN:-$HOME/bin/plink2}"
export PLINK2_BIN
[[ -x "${PLINK2_BIN}" ]] || { echo "FATAL: ${PLINK2_BIN} not found or not executable"; exit 1; }
"${PLINK2_BIN}" --help clump 2>&1 | grep -q -- "--clump-p1" \
  || { echo "FATAL: ${PLINK2_BIN} has no --clump ($("${PLINK2_BIN}" --version | head -1))"; exit 1; }
export PIPELINE_PROFILE=greatlakes

cd "${SLURM_SUBMIT_DIR}"
mkdir -p logs
# Fail early if the transferred VCFs are missing: the gwas_file targets would otherwise try to
# download without a token.
for id in $(Rscript -e 'cat(sapply(yaml::read_yaml("config.yml")$datasets, `[[`, "id"))'); do
  [[ -s "data/cache/gwas/${id}.vcf.gz" ]] || { echo "FATAL: data/cache/gwas/${id}.vcf.gz missing; transfer it from the Mac"; exit 1; }
done

echo "Started $(date) on $(hostname); plink2 = ${PLINK2_BIN}"
Rscript -e 'targets::tar_make()'
status=$?
Rscript -e 'print(targets::tar_progress_summary()); m <- targets::tar_meta(fields = error, complete_only = TRUE); print(m[!is.na(m$error), ])'
echo "Finished $(date), tar_make exit ${status}"
exit ${status}
