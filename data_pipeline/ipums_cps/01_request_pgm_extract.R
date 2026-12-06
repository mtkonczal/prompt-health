# =============================================================================
# 01_request_pgm_extract.R
# Request, wait for, and download the IPUMS CPS ASEC extract that CBO's premium
# growth model (PGM) uses to build its age/sex cost index.
#
# Usage, from the cracking_HISIM2 project folder:
#   Rscript data_pipeline/ipums_cps/01_request_pgm_extract.R
#
# Needs IPUMS_API_KEY in .Renviron (read with Sys.getenv; never printed).
#
# WHAT IS REQUESTED
# Samples: every ASEC (March supplement) file from survey year 1988 to 2026.
#   CBO's Winter 2026 baseline used 1988-2025; 2026 is included so we can
#   build the index the next baseline will need.
# Variables: only what CBO's create_age_sex_index.do reads.
#   YEAR, SERIAL, MONTH, PERNUM, ASECFLAG, HFLAG  identifiers and flags
#   AGE, SEX                                      demographics
#   HCOVPRIV  any private coverage (CBO uses this for survey years before 2014)
#   PHINSUR   private coverage last year (CBO uses this from 2014 on)
#   HINSWT    health insurance weight (CBO's weight before 2014)
#   ASECWT    ASEC person weight (CBO's weight from 2014 on)
#
# OUTPUT
#   data/raw/ipums_cps/pgm_age_sex_<YYYY-MM-DD>/   IPUMS .dat.gz and .xml (DDI)
#   ...and in that folder: extract_definition.json, extract_info.txt
# A new dated folder is created on each run, so earlier pulls are never
# overwritten. IPUMS revises weights occasionally; the date records the vintage.
# =============================================================================

suppressPackageStartupMessages(library(ipumsr))

if (!nzchar(Sys.getenv("IPUMS_API_KEY"))) {
  stop("IPUMS_API_KEY is not set. Add it to ~/.Renviron and restart R.", call. = FALSE)
}

root <- normalizePath(".")
if (!dir.exists(file.path(root, "data_pipeline"))) {
  stop("Run this from the cracking_HISIM2 project folder.", call. = FALSE)
}

first_year <- 1988
last_year  <- 2026
samples <- sprintf("cps%d_03s", first_year:last_year)

# Confirm every requested sample exists before submitting.
available <- ipumsr::get_sample_info("cps")$name
missing <- setdiff(samples, available)
if (length(missing) > 0) stop("IPUMS does not list these samples: ", paste(missing, collapse = ", "), call. = FALSE)

variables <- c("YEAR", "SERIAL", "MONTH", "PERNUM", "ASECFLAG", "HFLAG",
               "AGE", "SEX", "HCOVPRIV", "PHINSUR", "HINSWT", "ASECWT")

extract <- ipumsr::define_extract_micro(
  collection = "cps",
  description = sprintf("cracking_HISIM2: PGM age/sex index, ASEC %d-%d", first_year, last_year),
  samples = samples,
  variables = variables,
  data_format = "fixed_width"
)

out_dir <- file.path(root, "data/raw/ipums_cps", paste0("pgm_age_sex_", format(Sys.Date(), "%Y-%m-%d")))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
ipumsr::save_extract_as_json(extract, file.path(out_dir, "extract_definition.json"))

cat("Submitting extract:", length(samples), "samples,", length(variables), "variables\n")
submitted <- ipumsr::submit_extract(extract)
cat("Extract number:", submitted$number, "\n")

writeLines(c(
  paste("Collection: cps"),
  paste("Extract number:", submitted$number),
  paste("Submitted:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  paste("Samples:", paste(range(samples), collapse = " to ")),
  paste("Variables:", paste(variables, collapse = ", "))
), file.path(out_dir, "extract_info.txt"))

cat("Waiting for IPUMS to build the extract (usually a few minutes)...\n")
ready <- ipumsr::wait_for_extract(submitted, timeout = 3600, verbose = FALSE)

ddi_path <- ipumsr::download_extract(ready, download_dir = out_dir, overwrite = FALSE, progress = FALSE)
cat("Downloaded:", paste(list.files(out_dir, pattern = "^cps_"), collapse = ", "), "\n")

cat(paste("Downloaded:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
    file = file.path(out_dir, "extract_info.txt"), sep = "\n", append = TRUE)
cat("Done. Files in", out_dir, "\n")
