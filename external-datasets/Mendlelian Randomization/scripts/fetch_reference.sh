#!/bin/bash
# fetch_reference.sh — populate data/cache/reference/ (gitignored) with the reference data:
#   EUR.{bed,bim,fam}         1000G EUR plink panel, the panel the OpenGWAS LD server clumps on
#   w_hm3.snplist             LDSC HapMap3 SNP list
#   eur_w_ld_chr/             LDSC EUR LD scores with .M_5_50 files (either the eur_w_ld_chr layout
#                             or the S-LDSC 1000G_Phase3 LDscore/ layout; read_ldscores() takes both)
#
# Usage (from the project folder):
#   bash scripts/fetch_reference.sh                   # download the 1000G panel; LDSC files from
#                                                     # the URLs in LDSC_URL / HM3_URL if set
#   bash scripts/fetch_reference.sh --from <dir>      # copy from an existing local copy instead
#                                                     # (<dir> holding EUR.*, w_hm3.snplist, eur_w_ld_chr/)
# The LDSC file host has moved more than once, so its URLs are not hard-coded: set
#   LDSC_URL=<.tgz of LD scores>  HM3_URL=<w_hm3.snplist(.gz)>
# Checksums of what was installed are written to data/cache/reference/MD5SUMS.
set -euo pipefail
cd "$(dirname "$0")/.."
REF=data/cache/reference
mkdir -p "$REF"

if [[ "${1:-}" == "--from" ]]; then
  SRC="${2:?--from needs a directory}"
  cp "$SRC"/EUR.bed "$SRC"/EUR.bim "$SRC"/EUR.fam "$REF/"
  cp "$SRC"/w_hm3.snplist "$REF/"
  mkdir -p "$REF/eur_w_ld_chr" && cp -R "$SRC"/eur_w_ld_chr/. "$REF/eur_w_ld_chr/"
else
  if [[ ! -s "$REF/EUR.bed" ]]; then
    curl -fL -o "$REF/1kg.v3.tgz" http://fileserve.mrcieu.ac.uk/ld/1kg.v3.tgz
    tar -xzf "$REF/1kg.v3.tgz" -C "$REF" EUR.bed EUR.bim EUR.fam && rm "$REF/1kg.v3.tgz"
  fi
  if [[ ! -s "$REF/w_hm3.snplist" ]]; then
    [[ -n "${HM3_URL:-}" ]] || { echo "Set HM3_URL (or use --from)"; exit 1; }
    curl -fL -o "$REF/hm3.download" "$HM3_URL"
    if gzip -t "$REF/hm3.download" 2>/dev/null; then gunzip -c "$REF/hm3.download" > "$REF/w_hm3.snplist"
    else mv "$REF/hm3.download" "$REF/w_hm3.snplist"; fi
    rm -f "$REF/hm3.download"
  fi
  if [[ ! -d "$REF/eur_w_ld_chr" ]]; then
    [[ -n "${LDSC_URL:-}" ]] || { echo "Set LDSC_URL (or use --from)"; exit 1; }
    mkdir -p "$REF/eur_w_ld_chr"
    curl -fL "$LDSC_URL" | tar -xz -C "$REF/eur_w_ld_chr"
  fi
fi
( cd "$REF" && find . -type f ! -name MD5SUMS -exec md5 -r {} \; 2>/dev/null || find . -type f ! -name MD5SUMS -exec md5sum {} \; ) > "$REF/MD5SUMS"
echo "reference data in $REF:"; ls -la "$REF"
