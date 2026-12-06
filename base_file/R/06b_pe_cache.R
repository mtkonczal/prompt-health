# =============================================================================
# 06b_pe_cache.R
# Cache PolicyEngine results. A full PolicyEngine run on the 2026 file takes
# about 35 minutes (mostly the marginal-tax-rate perturbation), so the base
# file reuses saved results when nothing PolicyEngine depends on has changed.
#
# The cache key is an md5 hash of: the person-level inputs PolicyEngine reads
# (including legal status), the Python runner, and the R exporter. Change any of
# them and the key changes, forcing a fresh run. Pass force = TRUE to rerun anyway.
# =============================================================================

pe_input_cols <- c("pid", "PH_SEQ", "A_LINENO", "PEPAR1", "PEPAR2", "A_AGE", "A_SEX", "PRCITSHP",
                   "PEINUSYR", "PRDISFLG", "PEDISEYE", "A_ENRLW", "A_FTPT", "GESTFIPS", "NOW_MCARE",
                   "PF_SEQ", "tu_id", "status_on_tax_return", "hiu_id", "wgt", "PTOTVAL", "legal_status")

pe_cache_key <- function(p, root) {
  cols <- intersect(pe_input_cols, names(p))
  x <- p[order(pid), ..cols]
  tmp <- tempfile(fileext = ".rds"); on.exit(unlink(tmp))
  saveRDS(x, tmp, compress = FALSE, version = 3)
  files <- file.path(root, c("base_file/policyengine/run_pe.py", "base_file/R/06_taxes_eligibility.R",
                             "base_file/policyengine/requirements.txt"))
  paste(c(unname(tools::md5sum(tmp)), unname(tools::md5sum(files))), collapse = "-") |>
    charToRaw() |> (\(r) digest_md5(r))()
}

# md5 of a raw vector without extra packages: write to a temp file and hash it.
digest_md5 <- function(r) {
  tmp <- tempfile(); on.exit(unlink(tmp))
  writeBin(r, tmp)
  unname(tools::md5sum(tmp))
}

add_taxes_eligibility_cached <- function(p, root, force = FALSE, verbose = TRUE) {
  cache_dir <- file.path(root, "data/processed/base_file/policyengine")
  dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
  key <- pe_cache_key(p, root)
  cache_file <- file.path(cache_dir, paste0("pe_results_", key, ".rds"))
  if (!force && file.exists(cache_file)) {
    if (verbose) cat("  PolicyEngine: using cached results", basename(cache_file), "\n")
    res <- readRDS(cache_file)
  } else {
    if (verbose) cat("  PolicyEngine: running (about 35 minutes)...\n")
    out <- add_taxes_eligibility(data.table::copy(p), root)
    pe_cols <- grep("^pe_", names(out), value = TRUE)
    res <- out[, c("pid", pe_cols), with = FALSE]
    saveRDS(res, cache_file)
  }
  stopifnot(nrow(res) == nrow(p), setequal(res$pid, p$pid))
  drop <- intersect(setdiff(names(res), "pid"), names(p))
  if (length(drop) > 0) p[, (drop) := NULL]
  p <- merge(p, res, by = "pid", all.x = TRUE, sort = FALSE)
  data.table::setorder(p, PH_SEQ, A_LINENO)
  p[]
}
