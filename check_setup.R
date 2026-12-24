# Checks that this computer can run PROMPT. Run it from the top folder: Rscript check_setup.R
# It changes nothing. Each line says ok, or what to do.
if (!file.exists("choice_model/settings.R")) stop("Run this from the top folder of the repository.", call. = FALSE)
problems <- 0L
say <- function(ok, good, fix) { cat(if (ok) "ok      " else "FIX     ", if (ok) good else fix, "\n", sep = ""); if (!ok) problems <<- problems + 1L }

say(getRversion() >= "4.2", paste("R", getRversion()), paste0("R ", getRversion(), " is too old. Install 4.2 or later; results were made with 4.4."))
need <- c("data.table", "Matrix"); miss <- Filter(function(p) !requireNamespace(p, quietly = TRUE), need)
say(!length(miss), "R packages for scoring: data.table, Matrix", paste0("Run install.packages(c(", paste0('"', miss, '"', collapse = ", "), "))"))

sources <- read.csv("data/sources.csv"); small <- sources$needed[sources$set == "small"]; here <- file.exists(small)
say(all(here), "population files", "Population files missing. Run: Rscript get_data.R small")
# Files you rebuilt yourself differ from the published ones by a few bytes, because they carry a time stamp.
if (all(here)) say(all(abs(file.size(small) / sources$bytes[sources$set == "small"] - 1) < 0.001), "population files are complete",
                   "The population files differ in size from the published ones. Fine if you rebuilt them; otherwise move them away and run: Rscript get_data.R small")

mem <- tryCatch(as.numeric(if (Sys.info()[["sysname"]] == "Darwin") system2("sysctl", c("-n", "hw.memsize"), stdout = TRUE) else
  sub("\\D*(\\d+).*", "\\1", grep("^MemTotal", readLines("/proc/meminfo"), value = TRUE))) * (if (Sys.info()[["sysname"]] == "Darwin") 1 else 1024) / 1e9, error = function(e) NA_real_, warning = function(w) NA_real_)
if (is.na(mem)) cat("?       Couldn't read this computer's memory. Scoring needs about 5 GB free.\n") else
  say(mem >= 8, sprintf("%.0f GB of memory: run %d at a time", mem, max(1L, min(4L, as.integer(mem %/% 8)))), sprintf("%.0f GB of memory is too little. Scoring needs about 5 GB free.", mem))

optional <- c(readxl = "rebuilding the population files", haven = "rebuilding the population files"); lack <- names(optional)[!vapply(names(optional), requireNamespace, NA, quietly = TRUE)]
for (p in lack) cat("note    ", p, " isn't installed. You need it only for ", optional[[p]], ".\n", sep = "")
if (!nzchar(Sys.which("pandoc"))) cat("note    pandoc isn't installed. You need it only to rebuild prompt_report.html.\n")

if (problems) { cat("\n", problems, " to fix.\n", sep = ""); quit(status = 1) }
cat("\nReady. To check that your copy gives the right answer (about 3 minutes):\n  OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R --cases=credits_permanent\n")
