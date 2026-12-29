# =============================================================================
# 06b_pe_cache.R
# Cache PolicyEngine results. A full PolicyEngine run on the 2026 file takes
# about 35 minutes (mostly the marginal-tax-rate perturbation), so the base
# file reuses saved results when nothing PolicyEngine depends on has changed.
#
# The cache key is an md5 hash of: the person-level inputs PolicyEngine reads
# (including legal status), the Python runner, the R exporter, the tax_units/R
# code the exporter sources, the raw CPS person file, requirements.txt and the
# packages installed in the venv. Change any of them and the key changes,
# forcing a fresh run. Pass force = TRUE to rerun anyway.
#
# 0.4.2 added inputs to the key, so results cached by earlier versions are not
# reused: the next rebuild runs PolicyEngine again. Old cache files stay on disk.
# =============================================================================

pe_input_cols <- c("pid", "PH_SEQ", "A_LINENO", "PEPAR1", "PEPAR2", "A_AGE", "A_SEX", "PRCITSHP",
                   "PEINUSYR", "PRDISFLG", "PEDISEYE", "A_ENRLW", "A_FTPT", "GESTFIPS", "NOW_MCARE",
                   "PF_SEQ", "tu_id", "status_on_tax_return", "hiu_id", "wgt", "PTOTVAL", "legal_status", "lawful_present")

# Installed packages and versions, read from the venv's *.dist-info folder names
# (no Python call). pip, setuptools and wheel don't affect results.
pe_venv_packages <- function(root) {
  d <- Sys.glob(file.path(root, "base_file/policyengine/.venv/lib/python*/site-packages/*.dist-info"))
  sort(grep("^(pip|setuptools|wheel)-", basename(d), value = TRUE, invert = TRUE), method = "radix")
}

pe_cache_key <- function(p, root, raw_dir = NULL) {
  # Same default raw folder as add_taxes_eligibility().
  if (is.null(raw_dir)) raw_dir <- tail(sort(Sys.glob(file.path(root, "data/raw/census_asec/asec2026_*"))), 1)
  cps <- file.path(raw_dir, "csv", "pppub26.csv")
  if (length(cps) != 1 || !file.exists(cps)) stop("No ASEC 2026 person file (csv/pppub26.csv) to key the PolicyEngine cache on", call. = FALSE)
  cols <- intersect(pe_input_cols, names(p))
  x <- p[order(pid), ..cols]
  tmp <- tempfile(fileext = ".rds"); on.exit(unlink(tmp))
  saveRDS(x, tmp, compress = FALSE, version = 3)
  files <- c(file.path(root, c("base_file/policyengine/run_pe.py", "base_file/R/06_taxes_eligibility.R",
                               "base_file/policyengine/requirements.txt")),
             sort(list.files(file.path(root, "tax_units/R"), pattern = "\\.R$", full.names = TRUE), method = "radix"),
             cps)
  paste(c(unname(tools::md5sum(tmp)), unname(tools::md5sum(files)), pe_venv_packages(root)), collapse = "-") |>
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
    # Write beside the cache file, then rename, so an interrupted write can't
    # leave a partial file under the cache name.
    part <- tempfile("pe_part_", tmpdir = cache_dir, fileext = ".rds"); on.exit(unlink(part))
    saveRDS(res, part)
    if (!file.rename(part, cache_file)) stop("Couldn't write ", cache_file, call. = FALSE)
  }
  stopifnot(nrow(res) == nrow(p), setequal(res$pid, p$pid))
  drop <- intersect(setdiff(names(res), "pid"), names(p))
  if (length(drop) > 0) p[, (drop) := NULL]
  p <- merge(p, res, by = "pid", all.x = TRUE, sort = FALSE)
  data.table::setorder(p, PH_SEQ, A_LINENO)
  p[]
}
