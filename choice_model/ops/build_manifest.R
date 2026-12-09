# Run from the repository root. Optional argument is the output JSON path.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
out <- if (length(args)) args else "rebaselining/manifest_v0.2.json"
stopifnot(file.exists("choice_model/R/00_params.R"))

run <- function(command, args = character()) {
  result <- system2(command, args, stdout = TRUE)
  if (!is.null(attr(result, "status"))) stop("Failed to run ", command, call. = FALSE)
  result
}
python <- "base_file/policyengine/.venv/bin/python"
if (!file.exists(python)) stop("PolicyEngine environment missing. Set it up from base_file/policyengine/requirements.txt.", call. = FALSE)
pe <- run(python, c("-c", shQuote("from importlib.metadata import version; print(version('policyengine-us'))")))

base_files <- list.files("data/processed/base_file", pattern = "[.]rds$", full.names = TRUE)
lookups <- list.files("choice_model/data", pattern = "[.]csv$", full.names = TRUE, recursive = TRUE)
cfg_path <- "choice_model/config/rebaseline_phase1.R"
cfg <- dget(cfg_path)
stopifnot(all(file.exists(c(cfg$overrides$base_file, cfg$overrides$wealth_file))), length(lookups) > 0L)
paths <- sort(c(base_files, lookups, cfg_path, "base_file/policyengine/requirements.txt"), method = "radix")
inputs <- data.frame(path = paths, sha256 = vapply(paths, function(path) {
  digest::digest(path, algo = "sha256", file = TRUE)
}, character(1)), row.names = NULL)

manifest <- list(version = "v0.2-foundation-candidate", git_sha = run("git", c("rev-parse", "HEAD")),
                 working_tree_dirty = length(run("git", c("status", "--porcelain"))) > 0L,
                 R = as.character(getRversion()), policyengine_us = pe,
                 config = cfg_path, inputs = inputs)
jsonlite::write_json(manifest, out, pretty = TRUE, auto_unbox = TRUE)
cat(sprintf("Wrote %s with %d input hashes.\n", out, nrow(inputs)))
