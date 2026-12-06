# check_off_identity_s3.R (reviewer item 6): OFF bit-identity of score_policy OUTPUT across the scenario-step patch. Run BEFORE the patch with "write", AFTER with "compare".
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/check_off_identity_s3.R write|compare /path/ref_s3_off.txt
# Scenarios, all with premium_loop = "fixed" (base factors, so the loop is not part of the comparison): (1) zero policy (base schedule, no modifier); (2) the enhanced credit schedule
# (an existing scenario, no modifier); (3) Switch B with the enhanced schedule (an eligibility-changing existing modifier). Hashes: coverage, ledger (cy, fy, net), ptc, diagnostics R.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
a <- commandArgs(TRUE); mode <- a[1]; ref <- a[2]; stopifnot(mode %in% c("write", "compare"), !is.na(ref))
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); prm <- cm_params(); plans <- build_plan_designs(p, prm)
bc <- calibrate_baseline(p, prm, sch$current_law_2026, plans)
h <- function(x) { f <- tempfile(); saveRDS(x, f, compress = FALSE, version = 2); unname(tools::md5sum(f)) }
sc <- list(zero = list(label = "zero", sched_scen = sch$current_law_2026, premium_loop = "fixed"),
           enhanced = list(label = "enhanced", sched_scen = sch$enhanced, premium_loop = "fixed"),
           switchB = list(label = "switchB", sched_scen = sch$enhanced, premium_loop = "fixed", elig_modifier = p3_switch_b()))
out <- c(base_ptc = h(bc$base_ptc_full), base_eval = h(bc$base_eval$sP))
for (nm in names(sc)) { o <- score_policy(bc, sc[[nm]]); out <- c(out, stats::setNames(c(h(o$coverage), h(o$ledger$cy), h(o$ledger$net_change_B), h(o$ptc), h(o$diagnostics$R)), paste0(nm, c("_coverage", "_cy", "_net", "_ptc", "_R")))) }
if (mode == "write") { writeLines(paste(names(out), out), ref); cat("written", ref, "\n") } else {
  old <- readLines(ref); new <- paste(names(out), out); bad <- setdiff(new, old)
  if (length(bad)) stop("OFF identity (score_policy) FAILED: ", paste(bad, collapse = "; "), call. = FALSE); cat("OFF identity (score_policy) OK (", length(out), "hashes equal)\n") }
