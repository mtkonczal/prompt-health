# =============================================================================
# check_projection_identity.R   (NewPath Phase 1)
# check_defaults_identity.R covers the 2026 base year only. The Phase 1 changes to pov_scale, proj_parts,
# emp_reweight, esi_share_g and run_projection.R bite only in projection years, so this script runs
# choice_model/run_projection.R in a reference tree and in this tree and compares every output row.
#
#   Fixture mode (fast default; zero git dependency):
#     Rscript choice_model/tests/check_projection_identity.R [years=2027,2028] --fixtures=<dir> [--references=<dir>] [--keep=<dir>]
#   Live reference mode (compares against an in-tree reference snapshot, e.g. choice_model/tests/reference/a6a3986/R):
#     Rscript choice_model/tests/check_projection_identity.R <ref_R_dir> [years=2027,2028] [--write-fixtures=<dir>] [--references=<dir>] [--keep=<dir>]
#   --references   directory to use as references/ in both scratch trees (needs code_releases/github/premium-growth-model,
#                  which is git-ignored and absent from worktrees; default: ./references)
#   --keep         where to build the scratch trees and keep logs/CSVs (default: a temporary directory)
#   --preset       preset passed to every run_projection.R run in this tree and the reference (default s14: the frozen pre-D72
#                  configuration the fixtures in tests/fixtures/ and the a6a3986 reference hold). D72: --preset=d72 with
#                  --fixtures=choice_model/tests/fixtures/d72 checks the new default. A NEW baseline with no reference:
#                  Rscript choice_model/tests/check_projection_identity.R none [years] --preset=d72 --write-fixtures=<dir>
# Three comparisons, years x scenarios baseline, perm_hh (enhanced credits, household premium loop), perm_offers (with offer drops):
#   1. REF with HISIM_PROJ_PTC_FULL=1 vs NEW: every row identical, old ptc_outlay_* / d_ptc_nominal_b -> new ptc_ownmkt_only_* /
#      d_ptc_ownmkt_only_nominal_b, old ptc_full_* -> new ptc_full_*. Covers coverage by group, benchmark and tier factors, R,
#      offers lost, alignment constants, both PTC measures.
#   2. REF with no switches (the old default path, no eo_setup) vs NEW: every old row identical after the rename; the only rows new
#      has in addition are the ptc_full_* ones. Shows computing eo_setup every year leaves all other outputs unchanged.
#   3. Switches: REF with HISIM_PROJ_PARTS=pop,income HISIM_ESI_SHARE_G=0.005 HISIM_EMP_REWEIGHT=1 vs NEW with
#      --parts=pop,income --set=esi_share_g=0.005,emp_reweight=TRUE (first year only, baseline only).
# Identity = exact equality of the written numbers. Runs are sequential (one R process at a time); takes tens of minutes.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
a <- commandArgs(trailingOnly = TRUE)
pos <- a[!startsWith(a, "--")]; opts <- a[startsWith(a, "--")]
opt <- function(k, d = NULL) { h <- opts[startsWith(opts, paste0("--", k, "="))]; if (length(h)) sub("^[^=]*=", "", h[1]) else d }
fixtures_in  <- opt("fixtures", NULL)
fixtures_out <- opt("write-fixtures", NULL)
preset <- opt("preset", "s14"); parg <- paste0("--preset=", preset)
new_baseline <- is.null(fixtures_in) && length(pos) >= 1 && identical(pos[1], "none")
if (new_baseline) {
  if (preset != "d72" || is.null(fixtures_out)) stop("ref \"none\" is only for writing the d72 baseline fixtures (--preset=d72 --write-fixtures).", call. = FALSE)
  ref_R <- NULL; years <- if (length(pos) >= 2) pos[2] else "2027,2028"
} else if (!is.null(fixtures_in)) {
  ref_R <- NULL
  years <- if (length(pos) >= 1) pos[1] else "2027,2028"
} else {
  ref_R <- normalizePath(pos[1])
  years <- if (length(pos) >= 2) pos[2] else "2027,2028"
}
root <- normalizePath("."); refs <- normalizePath(opt("references", file.path(root, "references")))
if (!file.exists(file.path(refs, "code_releases/github/premium-growth-model"))) stop("references dir lacks code_releases/github/premium-growth-model: ", refs, call. = FALSE)
keep <- opt("keep", file.path(tempdir(), "projid")); dir.create(keep, recursive = TRUE, showWarnings = FALSE); keep <- normalizePath(keep)
v <- grep("^HISIM_", names(Sys.getenv()), value = TRUE); if (length(v)) Sys.unsetenv(v)   # no switch leaks into either run

mk_root <- function(name, R_dir, script_text) {
  r <- file.path(keep, name); unlink(r, recursive = TRUE); dir.create(file.path(r, "choice_model/output"), recursive = TRUE)
  for (e in setdiff(list.files(root, all.files = FALSE), c("choice_model", "references"))) file.symlink(file.path(root, e), file.path(r, e))
  file.symlink(refs, file.path(r, "references"))
  for (e in setdiff(list.files(file.path(root, "choice_model")), c("R", "output", "run_projection.R"))) file.symlink(file.path(root, "choice_model", e), file.path(r, "choice_model", e))
  if (is.null(R_dir)) file.symlink(file.path(root, "choice_model/R"), file.path(r, "choice_model/R")) else system2("cp", c("-R", shQuote(R_dir), file.path(r, "choice_model/R")))
  writeLines(script_text, file.path(r, "choice_model/run_projection.R")); r }
new_script <- readLines(file.path(root, "choice_model/run_projection.R"))
r_new <- mk_root("new_root", NULL, new_script)
if (is.null(fixtures_in) && !new_baseline) {
  ref_script_file <- opt("ref-script", file.path(dirname(ref_R), "run_projection.R"))
  if (file.exists(ref_script_file)) {
    ref_script <- readLines(ref_script_file)
    ref_label  <- basename(dirname(ref_R))
  } else {
    ref_commit <- opt("ref-commit", "a6a3986")
    ref_script <- system2("git", c("show", paste0(ref_commit, ":choice_model/run_projection.R")), stdout = TRUE)
    if (!length(ref_script)) stop(sprintf("No run_projection.R found at %s and `git show %s` failed.", ref_script_file, ref_commit), call. = FALSE)
    ref_label  <- ref_commit
  }
  ref_is_cli <- any(grepl("--fast=", ref_script, fixed = TRUE))
  r_ref <- mk_root("ref_root", ref_R, ref_script)
}

run <- function(rt, tag, args, env = character(0)) {
  t0 <- Sys.time(); log <- file.path(keep, paste0(tag, ".log"))
  owd <- setwd(rt); on.exit(setwd(owd))   # run_projection.R takes the project root from the working directory
  st <- system2("Rscript", c("choice_model/run_projection.R", args, tag), stdout = log, stderr = log,
                env = c("OMP_NUM_THREADS=1", "VECLIB_MAXIMUM_THREADS=1", env), wait = TRUE)
  cat(sprintf("%s: exit %s, %.1f min (log %s)\n", tag, st, as.numeric(difftime(Sys.time(), t0, units = "mins")), log))
  if (st != 0) stop("run failed: ", tag, call. = FALSE)
  fread(file.path(rt, "choice_model/output", sprintf("projection_aligned_%s.csv", tag)))
}
ren <- c(ptc_outlay_nominal_b = "ptc_ownmkt_only_outlay_nominal_b", ptc_outlay_2026inc_b = "ptc_ownmkt_only_outlay_2026inc_b", d_ptc_nominal_b = "d_ptc_ownmkt_only_nominal_b")
compare <- function(old, new, label, allow_new_extra = character(0)) {
  old <- copy(old); new <- copy(new)
  old[measure %in% names(ren), measure := ren[measure]]
  m <- merge(old, new, by = c("year", "mode", "scenario", "measure"), all = TRUE, suffixes = c("_old", "_new"))
  only_old <- m[is.na(value_new)]; only_new <- m[is.na(value_old)]
  only_new_bad <- only_new[!measure %in% allow_new_extra]
  both <- m[!is.na(value_old) & !is.na(value_new)]
  diff <- both[value_old != value_new]
  cat(sprintf("%s: %d rows in both, %d differ (max |diff| %s), %d only in REF, %d only in NEW (%d unexpected)\n", label, nrow(both), nrow(diff),
              if (nrow(both)) format(max(abs(both$value_old - both$value_new)), digits = 3) else "NA", nrow(only_old), nrow(only_new), nrow(only_new_bad)))
  if (nrow(diff)) print(head(diff[order(-abs(value_old - value_new))], 10))
  if (nrow(only_old)) print(head(only_old, 5)); if (nrow(only_new_bad)) print(head(only_new_bad, 5))
  cat("  measures compared:", paste(sort(unique(both$measure)), collapse = ", "), "\n")
  nrow(diff) == 0 && nrow(only_old) == 0 && nrow(only_new_bad) == 0
}
scen <- "baseline,perm_hh,perm_offers"
new1 <- run(r_new, "p1id_new", c("aligned", years, scen, "--fast=0", parg))   # full rebuild: bit identity with the reference (fast vs full is tests/test_homogeneity.R)
y1 <- strsplit(years, ",")[[1]][1]
new3 <- run(r_new, "p1id_new_sw", c("aligned", y1, "baseline", "--parts=pop,income", "--set=esi_share_g=0.005,emp_reweight=TRUE", "--fast=0", parg))
if (new_baseline) {
  dir.create(fixtures_out, recursive = TRUE, showWarnings = FALSE)
  fwrite(new1, file.path(fixtures_out, "proj_2027_2028_baseline.csv")); fwrite(new3, file.path(fixtures_out, "proj_2027_switches.csv"))
  cat(sprintf("Wrote NEW baseline projection fixtures (preset %s, no reference comparison) to: %s\n", preset, fixtures_out))
  quit(save = "no", status = 0L)
}
if (!is.null(fixtures_in)) {
  fx1_path <- file.path(fixtures_in, "proj_2027_2028_baseline.csv")
  fx3_path <- file.path(fixtures_in, "proj_2027_switches.csv")
  if (!file.exists(fx1_path) || !file.exists(fx3_path)) stop("Missing projection golden fixtures in: ", fixtures_in, call. = FALSE)
  ref1 <- fread(fx1_path); ref3 <- fread(fx3_path)
  ok1 <- compare(ref1, new1, sprintf("1. FIXTURE (%s) vs NEW", basename(fx1_path)))
  ok2 <- TRUE
  ok3 <- compare(ref3, new3, sprintf("2. switches FIXTURE (%s) vs NEW", basename(fx3_path)))
} else if (ref_is_cli) {
  ref1 <- run(r_ref, "p1id_ref_full", c("aligned", years, scen, "--fast=0", parg))
  ref3 <- run(r_ref, "p1id_ref_sw", c("aligned", y1, "baseline", "--parts=pop,income", "--set=esi_share_g=0.005,emp_reweight=TRUE", "--fast=0", parg))
  ok1 <- compare(ref1, new1, sprintf("1. REF (%s) vs NEW", ref_label))
  ok2 <- TRUE
  ok3 <- compare(ref3, new3, sprintf("2. switches (%s vs NEW: parts, esi_share_g, emp_reweight)", ref_label))
} else {
  ref1 <- run(r_ref, "p1id_ref_full", c("aligned", years, scen), "HISIM_PROJ_PTC_FULL=1")
  ref2 <- run(r_ref, "p1id_ref_plain", c("aligned", years, scen))
  ref3 <- run(r_ref, "p1id_ref_sw", c("aligned", y1, "baseline"), c("HISIM_PROJ_PTC_FULL=1", "HISIM_PROJ_PARTS=pop,income", "HISIM_ESI_SHARE_G=0.005", "HISIM_EMP_REWEIGHT=1"))
  ptc_new <- c(grep("^ptc_full|^d_ptc_full", unique(new1$measure), value = TRUE))
  fastrows <- c("fast_singles", "fast_families", "dual_esi_mcd_modeled", "level_MCD_any_source", "d_medicaid_any_source")   # rows only the new run_projection.R writes: path flags and the any_source / dual reporting rows (all old rows must still be identical)
  ok1 <- compare(ref1, new1, "1. REF (PTC_FULL=1) vs NEW", allow_new_extra = fastrows)
  ok2 <- compare(ref2, new1, "2. REF (old default path) vs NEW, ptc_full_* rows allowed extra", allow_new_extra = c(ptc_new, fastrows))
  ok3 <- compare(ref3, new3, "3. switches (parts, esi_share_g, emp_reweight)", allow_new_extra = fastrows)
}
all_ok <- ok1 && ok2 && ok3
if (!is.null(fixtures_out)) {
  if (!all_ok) stop("Refusing to write projection golden fixtures: live comparison was DIFFERENT.", call. = FALSE)
  dir.create(fixtures_out, recursive = TRUE, showWarnings = FALSE)
  fwrite(new1, file.path(fixtures_out, "proj_2027_2028_baseline.csv"))
  fwrite(new3, file.path(fixtures_out, "proj_2027_switches.csv"))
  cat(sprintf("Wrote projection golden fixtures to: %s\n", fixtures_out))
}
cat(if (all_ok) "PROJECTION IDENTICAL\n" else "PROJECTION DIFFERENT\n")
quit(save = "no", status = if (all_ok) 0L else 1L)
