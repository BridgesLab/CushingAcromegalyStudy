#!/bin/sh
# Fetch the GSE153120 adipocyte ChIP bigwigs (Roh 2020, PMID 32992037).
# GEO deposits bigwigs only for this series -- no peak files, no ChIP count matrix.
# Run from the HFD-H3K27ac directory.  Files are gitignored via *.bw.
set -e
mkdir -p data/bigwig
cd data/bigwig
base=https://ftp.ncbi.nlm.nih.gov/geo/samples/GSM4634nnn
while IFS=' ' read -r gsm tag; do
  [ -z "$gsm" ] && continue
  f="${gsm}_${tag}_deduplicated.bw"
  if [ ! -s "$f" ]; then
    echo "fetching $f"
    curl -sS -o "$f" "$base/$gsm/suppl/$f"
  fi
done <<'EOF'
GSM4634563 H3K27ac_EPI_NCD_001
GSM4634564 H3K27ac_EPI_NCD_002
GSM4634565 H3K27ac_EPI_NCD_003
GSM4634566 H3K27ac_EPI_HFD_001
GSM4634567 H3K27ac_EPI_HFD_002
GSM4634568 PPARG_EPI_NCD_003
GSM4634569 PPARG_EPI_HFD_002
EOF
ls -la
