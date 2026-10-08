# utils.R — small shared helpers: config tables, attrition rows, CSV writing, plink2 lookup.

suppressPackageStartupMessages({ library(data.table); library(dplyr); library(tidyr); library(purrr) })

`%||%` <- function(a, b) if (is.null(a)) b else a

dataset_table <- function(cfg) {
  imap(cfg$datasets, \(d, key) tibble(
    key = key, id = d$id, label = d$label, n = d$sample_size, type = d$type, unit = d$unit,
    cohorts = paste(d$cohorts, collapse = "+"), covariates = d$covariates %||% NA_character_,
    case_definition = d$case_definition %||% NA_character_)) |>
    bind_rows()
}

association_table <- function(cfg) {
  map(cfg$associations, \(a) tibble(stage = a$stage, exposure = a$exposure, outcome = a$outcome,
                                    note = a$note %||% NA_character_)) |>
    bind_rows() |>
    mutate(assoc_id = paste(exposure, outcome, sep = "__"))
}

mvmr_table <- function(cfg)
  map(cfg$mvmr, as_tibble) |> bind_rows()

# One attrition record. `snps` are the variants REMOVED at this step.
attr_row <- function(assoc, set, step, n_after, snps = character())
  tibble(association = assoc, instrument_set = set, step = step, n_after = as.integer(n_after),
         n_removed = length(snps),
         removed = if (length(snps)) paste(sort(unique(snps)), collapse = ";") else NA_character_)

write_csv_target <- function(x, path) {
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  # A method family that has not run yet (CAUSE before the Great Lakes run) gives a 0-column table,
  # which readr does not write at all; write an explicit placeholder instead.
  if (!ncol(x)) x <- tibble(note = "not run yet (e.g. CAUSE before the Great Lakes run)")
  readr::write_csv(x, path)
  path
}

meta_cols <- function(assoc_id, exposure, outcome)
  tibble(assoc_id = assoc_id, exposure = exposure, outcome = outcome)

# plink2 binary: PLINK2_BIN env var (Great Lakes) > config > PATH. Must be a build with --clump.
resolve_plink2 <- function(cfg_path = NULL) {
  for (cand in c(Sys.getenv("PLINK2_BIN"), cfg_path, unname(Sys.which("plink2")))) {
    if (!is.null(cand) && nzchar(cand)) {
      cand <- path.expand(cand)
      ok <- tryCatch(any(grepl("PLINK v2", suppressWarnings(system2(cand, "--version", stdout = TRUE, stderr = TRUE)))),
                     error = function(e) FALSE)
      if (ok) return(cand)
    }
  }
  stop("no working plink2 found: set PLINK2_BIN or paths$plink2 in config.yml")
}

# Package versions for the log (plan: "log package versions").
package_versions <- function(pk = c("TwoSampleMR", "MRAPSS", "cause", "MRBEE", "GRAPPLE", "MRPRESSO",
                                    "MVMR", "ieugwasr", "loo", "data.table", "dplyr", "targets")) {
  tibble(package = pk,
         version = map_chr(pk, \(p) tryCatch(as.character(utils::packageVersion(p)),
                                             error = function(e) NA_character_)),
         R = R.version.string, host = Sys.info()[["nodename"]], date = as.character(Sys.Date()))
}
