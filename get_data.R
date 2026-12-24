# Gets the data PROMPT needs. Run it from the top folder.
#
#   Rscript get_data.R                 what you have and what's missing; downloads nothing
#   Rscript get_data.R small           the population files, ready to score policies
#   Rscript get_data.R census          the Census survey file that the Medicare for America tables also read
#   Rscript get_data.R rebuild         the public source files, then builds the population files from them
#
#   --yes                              don't ask before downloading
#   --from=FOLDER                      take files from a folder on this computer instead of the internet
#   --download-only                    with rebuild: fetch the source files and stop
#
# data/sources.csv lists every file, where it comes from and its SHA-256. A download that doesn't match its SHA-256 is thrown away. Data files you
# already have are never replaced, and aren't checked again. If a download or a build breaks off, run the same command again.

args <- commandArgs(TRUE)
known <- c("small", "census", "rebuild", "--yes", "--download-only")
bad <- args[!(args %in% known | grepl("^--from=", args))]
if (length(bad)) stop("Unknown argument: ", paste(bad, collapse = ", "), ". See the top of get_data.R.", call. = FALSE)
if (!file.exists("data/sources.csv")) stop("Run this from the top folder of the repository.", call. = FALSE)
set <- intersect(c("small", "census", "rebuild"), args); if (length(set) > 1) stop("Pick one of small, census and rebuild.", call. = FALSE)
from <- sub("^--from=", "", grep("^--from=", args, value = TRUE))
if (length(from) && !dir.exists(from)) stop("No folder at ", from, call. = FALSE)

sources <- read.csv("data/sources.csv", colClasses = c(bytes = "numeric"))
mb <- function(b) if (b >= 1e9) sprintf("%.1f GB", b / 1e9) else sprintf("%.0f MB", max(1, b / 1e6))

# macOS and Linux both have one of these; R itself only gained sha256sum() in 4.5.
sha256 <- function(f) {
  if (exists("sha256sum", envir = asNamespace("tools"), inherits = FALSE)) return(unname(tools::sha256sum(f)))
  tool <- if (nzchar(Sys.which("shasum"))) c("shasum", "-a", "256") else if (nzchar(Sys.which("sha256sum"))) "sha256sum" else stop("Install shasum or sha256sum, or use R 4.5 or later.", call. = FALSE)
  h <- substr(system2(tool[1], c(tool[-1], shQuote(f)), stdout = TRUE)[1], 1, 64)
  if (!grepl("^[0-9a-f]{64}$", h)) stop("Couldn't compute the SHA-256 of ", f, call. = FALSE)
  h
}

# A source is in place when the file scoring or building reads is there. For a zip, that's the file inside it.
in_place <- function(s) file.exists(s$needed)

move <- function(a, b) if (!isTRUE(file.rename(a, b))) stop("Couldn't write ", b, ". Check that the folder can be written to.", call. = FALSE)

fetch <- function(s) {
  dir.create(dirname(s$file), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(s$file) && sha256(s$file) != s$sha256) stop(s$file, " is already here but isn't the file PROMPT expects. Move it away and run this again.", call. = FALSE)
  if (!file.exists(s$file)) {
    part <- paste0(s$file, ".part"); on.exit(unlink(part)); local <- if (length(from)) file.path(from, basename(s$file)) else ""
    if (length(from)) {
      if (!file.exists(local)) stop("No ", basename(s$file), " in ", from, call. = FALSE)
      if (!file.copy(local, part, overwrite = TRUE)) stop("Couldn't copy ", local, call. = FALSE)
    } else {
      ok <- tryCatch(utils::download.file(s$url, part, mode = "wb", quiet = TRUE, headers = c(`User-Agent` = "Mozilla/5.0 (R)")) == 0, error = function(e) FALSE, warning = function(w) FALSE)
      if (!ok) stop("Couldn't download ", s$url, "\nTry again later, or save the file yourself as ", s$file, call. = FALSE)
    }
    if (sha256(part) != s$sha256) stop(basename(s$file), " doesn't match its SHA-256, so it wasn't kept. The publisher may have replaced it: ", s$url, call. = FALSE)
    move(part, s$file)
  }
  if (nzchar(s$unzip_to)) {
    # Unzip next to the final place, then move only what isn't there yet. The file in_place() looks for goes last, so a broken-off unpack is redone.
    tmp <- tempfile("unzip_", tmpdir = dirname(s$file)); on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
    only <- if (nzchar(s$unzip_only)) strsplit(s$unzip_only, ";", fixed = TRUE)[[1]]
    utils::unzip(s$file, files = only, exdir = tmp, unzip = if (nzchar(Sys.which("unzip"))) Sys.which("unzip") else "internal")
    fs <- list.files(tmp, recursive = TRUE); last <- normalizePath(file.path(s$unzip_to, fs), mustWork = FALSE) == normalizePath(s$needed, mustWork = FALSE)
    for (f in fs[order(last)]) {
      to <- file.path(s$unzip_to, f)
      if (!file.exists(to)) { dir.create(dirname(to), recursive = TRUE, showWarnings = FALSE); move(file.path(tmp, f), to) }
    }
  }
  if (!in_place(s)) stop("Unpacked ", s$file, " but ", s$needed, " isn't there.", call. = FALSE)
  cat("  ok ", s$needed, "\n")
}

status <- function(which) {
  d <- sources[sources$set == which, ]; d$here <- vapply(seq_len(nrow(d)), function(i) in_place(d[i, ]), TRUE); d
}
show <- function(which, title) {
  d <- status(which); cat("\n", title, "\n", sep = "")
  for (i in seq_len(nrow(d))) cat(sprintf("  %-8s %7s  %s\n", if (d$here[i]) "have" else "missing", mb(d$bytes[i]), d$what[i]))
}

steps <- c("base_file/run_base_file.R", "base_file/run_reweight.R", "base_file/run_marketplace_adjust.R", "base_file/build_v5.R", "base_file/build_v6.R",
           "choice_model/data_build/assign_rating_areas.R", "choice_model/data_build/build_synthetic_firms.R")
packages <- list(small = c("data.table", "Matrix"), census = "data.table",
                 rebuild = c("data.table", "Matrix", "dplyr", "readr", "tidyr", "purrr", "tibble", "haven", "readxl", "MASS", "nnet", "xml2", "rvest", "pdftools"))
missing_packages <- function(which) Filter(function(p) !requireNamespace(p, quietly = TRUE), packages[[which]])

if (!length(set)) {
  show("small", "To score policies (Rscript get_data.R small):"); show("census", "For the Medicare for America tables (Rscript get_data.R census):"); show("rebuild", "To build the population files yourself (Rscript get_data.R rebuild):")
  for (w in names(packages)) if (length(m <- missing_packages(w))) cat("\nR packages to install for ", w, ": ", paste(m, collapse = ", "), "\n", sep = "")
  cat("\nNothing was downloaded.\n"); quit(status = 0)
}

d <- status(set); todo <- d[!d$here, ]
unfinished <- "data/processed/base_file/rebuild_unfinished"   # there from the start of a build until it finishes, so a failed build can be run again
if (set == "small" && file.exists(unfinished)) stop("A rebuild was started here and didn't finish. Run get_data.R rebuild again, or move data/processed/base_file/ somewhere else and run this again.", call. = FALSE)
if (length(m <- missing_packages(set))) stop("Install these R packages first: install.packages(c(", paste0('"', m, '"', collapse = ", "), "))", call. = FALSE)
if (set == "rebuild") {
  final <- sources$needed[sources$set == "small"]
  if (!"--download-only" %in% args && any(file.exists(final)) && !file.exists(unfinished))
    stop("The population files are already here, and a rebuild would write over them. Rebuild in a fresh copy of the repository.", call. = FALSE)
}

cat("\n", if (nrow(todo)) sprintf("To download: %d files, %s.", nrow(todo), mb(sum(todo$bytes))) else "Every file is already here.", "\n", sep = "")
if (nrow(todo)) cat(paste0("  ", todo$what, " (", todo$publisher, ")", collapse = "\n"), "\n", sep = "")
cat(if (set == "small") "Scoring one policy then takes 2 to 5 minutes and 5 to 7 GB of memory.\n" else if (set == "census") "Space on disk: about 450 MB.\n" else
  "Space on disk: about 5 GB, including Python and PolicyEngine. The build takes about half an hour on a recent laptop, mostly PolicyEngine, and about 5 GB of memory.\n")
if (!"--yes" %in% args && (nrow(todo) || (set == "rebuild" && !"--download-only" %in% args))) {
  cat("Go ahead? [y/N] "); a <- readLines(file("stdin"), 1L)
  if (!length(a)) { cat("\nNo answer, so nothing was downloaded. To go ahead without being asked, add --yes.\n"); quit(status = 1) }
  if (!tolower(a) %in% c("y", "yes")) { cat("Stopped. Nothing was downloaded.\n"); quit(status = 0) }
}
options(timeout = max(3600, getOption("timeout")))
for (i in seq_len(nrow(todo))) fetch(todo[i, ])
if (set != "rebuild" || "--download-only" %in% args) { cat("\nDone. README.md shows what to run next.\n"); quit(status = 0) }

# ---- Build ---------------------------------------------------------------------------------------------------------------------------------
venv <- "base_file/policyengine/.venv/bin/python"
is_313 <- function(py) nzchar(py) && any(grepl("^Python 3[.]13[.]", suppressWarnings(system2(py, "--version", stdout = TRUE, stderr = TRUE))))
if (file.exists(venv) && !is_313(venv)) stop("base_file/policyengine/.venv uses another version of Python, and PolicyEngine needs 3.13. Move that folder away and run this again.", call. = FALSE)
if (!file.exists(venv)) {
  py <- Filter(is_313, Sys.which(c("python3.13", "python3")))[1]
  if (is.na(py)) stop("PolicyEngine needs Python 3.13. Install it and run this again.", call. = FALSE)
  cat("Setting up PolicyEngine in base_file/policyengine/.venv\n")
  if (system2(py, c("-m", "venv", "base_file/policyengine/.venv")) != 0) stop("Couldn't set up Python. See base_file/policyengine/README.md.", call. = FALSE)
}
# Every time, so an install that broke off gets finished. It takes a few seconds when everything is there.
if (system2(venv, c("-m", "pip", "install", "-q", "-r", "base_file/policyengine/requirements.txt")) != 0)
  stop("Couldn't install PolicyEngine. It needs Python 3.13 and an internet connection. See base_file/policyengine/README.md.", call. = FALSE)
dir.create("data/processed/base_file", recursive = TRUE, showWarnings = FALSE); file.create(unfinished); log_dir <- "data/processed/build_logs"; dir.create(log_dir, showWarnings = FALSE)
Sys.setenv(OMP_NUM_THREADS = "1", VECLIB_MAXIMUM_THREADS = "1")
writeLines(c(R.version.string, system2(venv, "--version", stdout = TRUE), vapply(packages$rebuild, function(p) paste(p, utils::packageVersion(p)), ""), grep("^policyengine", system2(venv, c("-m", "pip", "freeze"), stdout = TRUE), value = TRUE)), file.path(log_dir, "versions.txt"))
for (s in steps) {
  log <- file.path(log_dir, sub("[.]R$", ".log", basename(s))); cat(format(Sys.time(), "%H:%M"), s, "\n")
  if (system2(file.path(R.home("bin"), "Rscript"), s, stdout = log, stderr = log) != 0) stop(s, " failed. The last lines of ", log, ":\n", paste(utils::tail(readLines(log), 8), collapse = "\n"), call. = FALSE)
}
unlink(unfinished)
cat("\nDone. The population files are in data/processed/base_file/. To check them: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R\n")
