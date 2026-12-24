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
#   --check                            with small: check the population files against their SHA-256, download nothing
#
# data/sources.csv lists every file, where it comes from and its SHA-256. A download that doesn't match its SHA-256 is thrown away. Files you already
# have are checked too, and never replaced: if one is wrong, this stops and says which. If a download or a build breaks off, run the same command again.

args <- commandArgs(TRUE)
known <- c("small", "census", "rebuild", "--yes", "--download-only", "--check")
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

# The files a source provides, with their sizes. For a zip, every file inside it that the build reads.
members <- function(s) {
  z <- utils::unzip(s$file, list = TRUE); z <- z[!grepl("/$", z$Name), ]
  if (nzchar(s$unzip_only)) z <- z[z$Name %in% strsplit(s$unzip_only, ";", fixed = TRUE)[[1]], ]
  data.frame(name = z$Name, path = file.path(s$unzip_to, z$Name), bytes = z$Length)
}
# A finished rebuild records the SHA-256 of what it made, because those files carry a time stamp and never match the published ones.
rebuilt <- "data/processed/base_file/rebuilt.csv"
good_sha <- function(s) c(s$sha256, if (file.exists(rebuilt)) with(read.csv(rebuilt), sha256[file == s$needed]))
# "have", "missing", or "wrong": there, but not the file PROMPT expects. Unpacked files are compared by size here, and byte for byte in fetch().
state <- function(s) {
  if (!file.exists(s$file)) return("missing")
  if (!sha256(s$file) %in% good_sha(s)) return("wrong")
  if (!nzchar(s$unzip_to)) return("have")
  m <- members(s); if (!all(file.exists(m$path))) "missing" else if (any(file.size(m$path) != m$bytes)) "wrong" else "have"
}

move <- function(a, b) if (!isTRUE(file.rename(a, b))) stop("Couldn't write ", b, ". Check that the folder can be written to.", call. = FALSE)

not_expected <- function(bad) paste0("Not the file PROMPT expects: ", paste(bad, collapse = ", "), ". Move it away and run this again.")
wrong_message <- function(s) {
  bad <- s$file
  if (nzchar(s$unzip_to) && sha256(s$file) == s$sha256) { m <- members(s); bad <- m$path[file.exists(m$path) & file.size(m$path) != m$bytes] }
  not_expected(bad)
}

fetch <- function(s) {
  dir.create(dirname(s$file), recursive = TRUE, showWarnings = FALSE)
  if (!file.exists(s$file)) {
    part <- tempfile("download_", tmpdir = dirname(s$file)); on.exit(unlink(part)); local <- if (length(from)) file.path(from, basename(s$file)) else ""
    if (length(from)) {
      if (!file.exists(local)) stop("No ", basename(s$file), " in ", from, call. = FALSE)
      if (!file.copy(local, part, overwrite = TRUE)) stop("Couldn't copy ", local, call. = FALSE)
    } else {
      ok <- tryCatch(utils::download.file(s$url, part, mode = "wb", quiet = TRUE, headers = c(`User-Agent` = "Mozilla/5.0 (R)")) == 0, error = function(e) FALSE, warning = function(w) FALSE)
      if (!ok) stop("Couldn't download ", s$url, "\nTry again later. If you have the file, put it in a folder and add --from=FOLDER.", call. = FALSE)
    }
    if (sha256(part) != s$sha256) stop(basename(s$file), " doesn't match its SHA-256, so it wasn't kept. The publisher may have replaced it: ", s$url, call. = FALSE)
    move(part, s$file)
  }
  if (nzchar(s$unzip_to)) {
    # Unzip next to the final place and check the sizes. Files already there must match what's in the zip; the rest are moved into place.
    tmp <- tempfile("unzip_", tmpdir = dirname(s$file)); on.exit(unlink(tmp, recursive = TRUE), add = TRUE); m <- members(s)
    utils::unzip(s$file, files = if (nzchar(s$unzip_only)) m$name, exdir = tmp, unzip = if (nzchar(Sys.which("unzip"))) Sys.which("unzip") else "internal")
    if (!identical(as.numeric(file.size(file.path(tmp, m$name))), as.numeric(m$bytes))) stop("Couldn't unpack all of ", s$file, ". Check that the disk isn't full, then run this again.", call. = FALSE)
    old <- file.exists(m$path); same <- unname(tools::md5sum(m$path[old])) == unname(tools::md5sum(file.path(tmp, m$name[old])))
    if (!all(same %in% TRUE)) stop(not_expected(m$path[old][!same %in% TRUE]), call. = FALSE)
    for (k in which(!old)) { dir.create(dirname(m$path[k]), recursive = TRUE, showWarnings = FALSE); move(file.path(tmp, m$name[k]), m$path[k]) }
  }
  if (state(s) != "have") stop(wrong_message(s), call. = FALSE)
  cat("  ok ", s$needed, "\n")
}

status <- function(which) {
  d <- sources[sources$set == which, ]; d$state <- vapply(seq_len(nrow(d)), function(i) state(d[i, ]), ""); d
}
show <- function(which, title) {
  d <- status(which); cat("\n", title, "\n", sep = "")
  for (i in seq_len(nrow(d))) cat(sprintf("  %-8s %7s  %s\n", d$state[i], mb(d$bytes[i]), d$what[i]))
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

building <- set == "rebuild" && !"--download-only" %in% args
if (building) {
  # One rebuild at a time. Creating a folder either works or fails, so two can't both get the lock. One left by a build that was killed is taken over.
  lock <- "data/build_lock"; pid <- file.path(lock, "pid")
  if (file.exists(pid) && !isTRUE(tools::pskill(as.integer(readLines(pid, 1L)), 0L))) unlink(lock, recursive = TRUE)
  if (!dir.create(lock, showWarnings = FALSE)) stop("Another rebuild is running in this folder. If you're sure none is, delete ", lock, " and run this again.", call. = FALSE)
  writeLines(as.character(Sys.getpid()), pid); invisible(reg.finalizer(globalenv(), function(e) unlink("data/build_lock", recursive = TRUE), onexit = TRUE))
}
d <- status(set); todo <- d[d$state == "missing", ]
if ("--check" %in% args) { cat(sprintf("%-8s %s\n", d$state, d$needed), sep = ""); quit(status = if (all(d$state == "have")) 0 else 1) }
unfinished <- "data/processed/base_file/rebuild_unfinished"   # there from the start of a build until it finishes, so a failed build can be run again
if (set == "small" && file.exists(unfinished)) stop("A rebuild was started here and didn't finish. Run get_data.R rebuild again, or move data/processed/base_file/ somewhere else and run this again.", call. = FALSE)
if (length(m <- missing_packages(set))) stop("Install these R packages first: install.packages(c(", paste0('"', m, '"', collapse = ", "), "))", call. = FALSE)
if (set == "rebuild") {
  # The build writes many files here, not only the three that scoring reads, so it starts only where there's nothing to lose.
  if (building && !file.exists(unfinished) && length(list.files("data/processed", recursive = TRUE)))
    stop("data/processed/ already has files in it, and a rebuild could write over them. Rebuild in a fresh copy of the repository.", call. = FALSE)
}
if (any(d$state == "wrong")) stop(paste(vapply(which(d$state == "wrong"), function(i) wrong_message(d[i, ]), ""), collapse = "\n"), call. = FALSE)

cat("\n", if (nrow(todo)) sprintf("To download: %d files, %s.", nrow(todo), mb(sum(todo$bytes))) else "Every file is already here.", "\n", sep = "")
if (nrow(todo)) cat(paste0("  ", todo$what, " (", todo$publisher, ")", collapse = "\n"), "\n", sep = "")
cat(if (set == "small") "Scoring one policy then takes 2 to 5 minutes and 5 to 7 GB of memory.\n" else if (set == "census") "Space on disk: about 450 MB.\n" else
  "Space on disk: about 5 GB, including Python and PolicyEngine. The build takes about half an hour on a recent laptop, mostly PolicyEngine, and about 5 GB of memory.\n")
if (!"--yes" %in% args && (nrow(todo) || building)) {
  cat("Go ahead? [y/N] "); a <- readLines(file("stdin"), 1L)
  if (!length(a)) { cat("\nNo answer, so nothing was downloaded. To go ahead without being asked, add --yes.\n"); quit(status = 1) }
  if (!tolower(a) %in% c("y", "yes")) { cat("Stopped. Nothing was downloaded.\n"); quit(status = 0) }
}
options(timeout = max(3600, getOption("timeout")))
for (i in seq_len(nrow(d))) fetch(d[i, ])   # files already here too: that checks the unpacked ones against the zip
if (!building) { cat("\nDone. README.md shows what to run next.\n"); quit(status = 0) }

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
dir.create("data/processed/base_file", recursive = TRUE, showWarnings = FALSE); log_dir <- "data/processed/build_logs"; dir.create(log_dir, showWarnings = FALSE)
# The build also rewrites the tables in base_file/output/. Keep a copy of them as they were before the first try.
if (!file.exists(unfinished) && !all(file.copy("base_file/output", log_dir, recursive = TRUE))) stop("Couldn't copy base_file/output/ to ", log_dir, ", so nothing was built.", call. = FALSE)
if (!file.exists(unfinished) && !file.create(unfinished)) stop("Couldn't write to data/processed/base_file/.", call. = FALSE)
Sys.setenv(OMP_NUM_THREADS = "1", VECLIB_MAXIMUM_THREADS = "1")
writeLines(c(R.version.string, system2(venv, "--version", stdout = TRUE), vapply(packages$rebuild, function(p) paste(p, utils::packageVersion(p)), ""), grep("^policyengine", system2(venv, c("-m", "pip", "freeze"), stdout = TRUE), value = TRUE)), file.path(log_dir, "versions.txt"))
for (s in steps) {
  log <- file.path(log_dir, sub("[.]R$", ".log", basename(s))); cat(format(Sys.time(), "%H:%M"), s, "\n")
  if (system2(file.path(R.home("bin"), "Rscript"), s, stdout = log, stderr = log) != 0) stop(s, " failed. The last lines of ", log, ":\n", paste(utils::tail(readLines(log), 8), collapse = "\n"), call. = FALSE)
}
final <- sources$needed[sources$set == "small"]
write.csv(data.frame(file = final, sha256 = vapply(final, sha256, "")), rebuilt, row.names = FALSE); unlink(unfinished)
cat("\nDone. The tables in base_file/output/ were rewritten; the earlier ones are in data/processed/build_logs/output/. The population files are in data/processed/base_file/. To check them: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R\n")
