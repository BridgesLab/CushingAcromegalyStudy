# read.R — download, read and QC full GWAS summary statistics into one standard format.
#
# Adapted (copied, not sourced) from the lab's AD robust-MR pipeline (PrecisionNutrition,
# alzheimers/pipeline/R/{fetch,read}.R, 2026-10-04) so this folder runs on its own.
#
# Standard format (data.table, one row per variant, effect allele = ea):
#   SNP chr pos ea oa eaf beta se p n

suppressPackageStartupMessages({ library(data.table); library(dplyr) })

# ---- download ---------------------------------------------------------------------------------
# Full sumstats via the OpenGWAS file endpoint (signed URLs from ieugwasr::gwasinfo_files()); needs
# an OpenGWAS token (OPENGWAS_JWT). OpenGWAS limits downloads to 20 datasets / 24 h / account.
# Skips a file that is already present and passes gzip -t.
fetch_opengwas_vcf <- function(id, dir) {
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  vcf <- file.path(dir, paste0(id, ".vcf.gz"))
  if (file.exists(vcf) && gz_ok(vcf)) return(vcf)
  urls <- ieugwasr::gwasinfo_files(id)[[1]]
  if (!length(urls)) stop("gwasinfo_files() returned no files for ", id)
  name_of <- function(u) basename(sub("[?].*$", "", u))
  old <- options(timeout = 7200); on.exit(options(old))
  for (u in urls) {
    dest <- file.path(dir, name_of(u)); tmp <- paste0(dest, ".part")
    utils::download.file(u, tmp, mode = "wb", quiet = TRUE, method = "libcurl")
    file.rename(tmp, dest)
  }
  if (!gz_ok(vcf)) stop("downloaded ", vcf, " is not a valid gzip file")
  vcf
}

gz_ok <- function(path) system2("gzip", c("-t", shQuote(path)), stdout = FALSE, stderr = FALSE) == 0

# ---- read -------------------------------------------------------------------------------------
# OpenGWAS GWAS-VCF. ES/SE/LP/AF/SS are FORMAT fields and the FORMAT string varies by row, so rows
# are split per distinct FORMAT string. ALT is the effect allele; LP is -log10(p). `keep_snps` (the
# LD panel's rsIDs) is applied in awk while streaming, so R never holds the full file.
read_gwas_vcf <- function(path, keep_snps = NULL) {
  stream <- paste("gunzip -c", shQuote(path), "| grep -v '^##'")
  n_total <- NA_real_
  if (!is.null(keep_snps)) {
    keyf <- tempfile(fileext = ".txt"); cnt <- tempfile(); on.exit(unlink(c(keyf, cnt)))
    writeLines(keep_snps, keyf)
    stream <- paste0(stream, " | awk -F'\\t' -v cnt=", shQuote(cnt),
                     " 'NR==FNR{k[$1];next} /^#/{print;next} {n++} ($3 in k){print}",
                     " END{print n > cnt}' ", shQuote(keyf), " -")
  }
  d <- fread(cmd = stream, sep = "\t", header = TRUE, select = c(1, 2, 3, 4, 5, 9, 10),
             colClasses = "character", showProgress = FALSE)
  if (!is.null(keep_snps)) n_total <- as.numeric(readLines(cnt))
  setnames(d, c("chr", "pos", "SNP", "oa", "ea", "fmt", "val"))
  out <- d[, {
    keys <- strsplit(fmt[1], ":", fixed = TRUE)[[1]]
    v <- tstrsplit(val, ":", fixed = TRUE); names(v) <- keys
    g <- function(k) if (k %in% keys) suppressWarnings(as.numeric(v[[k]])) else NA_real_
    list(SNP = SNP, chr = chr, pos = pos, ea = ea, oa = oa,
         beta = g("ES"), se = g("SE"), lp = g("LP"), eaf = g("AF"), n = g("SS"))
  }, by = fmt][, fmt := NULL]
  out[, `:=`(p = 10^(-lp), pos = as.integer(pos))][, lp := NULL]
  setattr(out, "n_total", n_total)
  out[]
}

# QC to the analysis set, each step counted for the attrition log:
#   rsID; biallelic SNV; finite beta, se > 0, p in (0, 1] (underflowed p floored, not dropped);
#   MAF >= maf_min where a frequency exists; one row per rsID (lowest p); in the LD panel.
qc_sumstats <- function(d, dataset, ref_snps, maf_min = 0.01, n_fixed = NA_real_) {
  steps <- list()
  note <- function(step) steps[[length(steps) + 1]] <<- tibble(dataset = dataset, step = step, n_variants = nrow(d))
  if (!is.na(attr(d, "n_total") %||% NA))
    steps[[1]] <- tibble(dataset = dataset, step = "variants in file", n_variants = attr(d, "n_total"))
  note("rsID in LD reference panel (filtered while reading)")
  d <- d[grepl("^rs[0-9]+$", SNP)];                                     note("rsID present")
  d[, `:=`(ea = toupper(ea), oa = toupper(oa))]
  d <- d[ea %chin% c("A", "C", "G", "T") & oa %chin% c("A", "C", "G", "T")]; note("biallelic SNV")
  n_floor <- d[is.finite(p) & p == 0, .N]
  d[is.finite(p) & p == 0, p := .Machine$double.xmin]
  d <- d[is.finite(beta) & is.finite(se) & se > 0 & is.finite(p) & p > 0 & p <= 1]
  note(paste0("valid beta/se/p", if (n_floor) sprintf(" [%d underflowed p floored]", n_floor) else ""))
  d <- d[is.na(eaf) | (eaf >= maf_min & eaf <= 1 - maf_min)];           note(paste0("MAF >= ", maf_min))
  setorder(d, p)
  d <- unique(d, by = "SNP");                                           note("unique rsID")
  d <- d[SNP %chin% ref_snps];                                          note("in LD reference panel")
  n_missing_n <- d[is.na(n), .N]
  if (!is.na(n_fixed)) d[is.na(n), n := n_fixed]
  setattr(d, "qc_log", bind_rows(steps) |>
            mutate(note = if (n_missing_n) sprintf("%d rows had no SS; filled with config n", n_missing_n) else NA_character_))
  d[]
}

load_gwas <- function(path, key, n, ref_snps, qc_cfg)
  qc_sumstats(read_gwas_vcf(path, keep_snps = ref_snps), key, ref_snps,
              maf_min = qc_cfg$maf_min, n_fixed = n)

read_bim <- function(bfile) {
  b <- fread(paste0(bfile, ".bim"), header = FALSE, select = c(1, 2, 4, 5, 6),
             col.names = c("chr", "SNP", "pos", "a1", "a2"), showProgress = FALSE)
  b[!duplicated(SNP)]
}

# ---- effect-scale check -----------------------------------------------------------------------
# For a continuous trait, se(beta) ~ sd_y / sqrt(2 N f (1 - f)), so sd_y_hat = median of
# se * sqrt(2 N f (1 - f)) over common, null-ish variants. sd_y_hat ~ 1 means betas are per SD of
# the trait (as OpenGWAS states for ukb-b). For an ordinal PHESANT trait this distinguishes a
# linear model on standardised values (~1) from raw category units (> 1) or a log-odds scale.
# Binary traits: reported for information only (log-OR scale has no sd_y).
scale_check <- function(g, key, type) {
  d <- g[!is.na(eaf) & eaf > 0.05 & eaf < 0.95 & p > 0.05 & !is.na(n)]
  sdy <- d[, se * sqrt(2 * n * eaf * (1 - eaf))]
  tibble(dataset = key, type = type, n_variants_used = nrow(d),
         sd_y_hat = stats::median(sdy), sd_y_iqr_lo = unname(stats::quantile(sdy, 0.25)),
         sd_y_iqr_hi = unname(stats::quantile(sdy, 0.75)),
         eaf_available = mean(!is.na(g$eaf)), n_median = stats::median(g$n, na.rm = TRUE),
         verdict = dplyr::case_when(
           type == "binary" ~ "binary: log-OR scale (sd_y not defined)",
           nrow(d) < 1000 ~ "too few variants with EAF to judge",
           abs(stats::median(sdy) - 1) < 0.1 ~ "per SD (consistent)",
           TRUE ~ sprintf("NOT per SD: implied sd_y = %.2f; check units", stats::median(sdy))))
}

# ---- LD scores (LDSC) -------------------------------------------------------------------------
# Accepts both the classic eur_w_ld_chr layout (1.l2.ldscore.gz) and the S-LDSC 1000G Phase 3
# layout (LDscore/LDscore.1.l2.ldscore.gz). Returns list(ld = data.frame(CHR, SNP, BP, L2), M).
read_ldscores <- function(dir) {
  if (!dir.exists(dir)) stop("LD score directory not found: ", dir, " (run scripts/fetch_reference.sh)")
  pick <- function(chr, suffix) {
    for (pat in c(sprintf("(^|\\.)%d\\.l2\\.%s$", chr, suffix), sprintf("(^|\\.)%d\\.l2\\.%s\\.gz$", chr, suffix))) {
      hits <- list.files(dir, pattern = pat, full.names = TRUE, recursive = TRUE)
      if (length(hits)) return(hits[1])
    }
    NA_character_
  }
  ld <- rbindlist(lapply(1:22, \(chr) {
    f <- pick(chr, "ldscore")
    if (is.na(f)) stop("no LD score file for chr", chr, " under ", dir)
    fread(f, showProgress = FALSE)
  }))
  m_files <- vapply(1:22, \(chr) pick(chr, "M_5_50"), character(1))
  if (anyNA(m_files)) stop("missing .M_5_50 files under ", dir)
  M <- sum(vapply(m_files, \(f) sum(as.numeric(readLines(f))), numeric(1)))
  list(ld = as.data.frame(ld[, .(CHR, SNP, BP, L2)]), M = M)
}
