# check_off_identity_s2.R: OFF bit-identity of the singles pass across the Route S patch. Run BEFORE the patch with "write", AFTER with "compare" (same machine, threads pinned).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/check_off_identity_s2.R write|compare /path/ref_s2_off.txt
# Hashes the serialized (uncompressed) singles setup (d, cal, A0, V0 recomputed) and a base eval_both at phi = 1 with default params, so any numeric change in the OFF path shows.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
a <- commandArgs(TRUE); mode <- a[1]; ref <- a[2]; stopifnot(mode %in% c("write", "compare"), !is.na(ref))
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); prm <- cm_params(); plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans); F <- setup_families(p, prm, sch$current_law_2026, plans)
e <- eval_both(S, F, prm, sch$current_law_2026, 1)
h <- function(x) { f <- tempfile(); saveRDS(x, f, compress = FALSE, version = 2); unname(tools::md5sum(f)) }
out <- c(singles_d = h(as.data.frame(S$d)), singles_cal = h(S$cal[c("delta", "tau", "cells", "targets")]), singles_A0 = h(unclass(S$A0)[, ]), singles_V0 = h(cm_base_utility(S$d, prm, S$prem0, S$mom)),
         eval_sP = h(e$sP), eval_fP = h(e$fP), eval_R = h(e$R), fam_shift = h(F$cal$shift))
if (mode == "write") { writeLines(paste(names(out), out), ref); cat("written", ref, "\n") } else {
  old <- readLines(ref); new <- paste(names(out), out); bad <- setdiff(new, old)
  if (length(bad)) stop("OFF identity FAILED: ", paste(bad, collapse = "; "), call. = FALSE); cat("OFF identity OK (", length(out), "hashes equal)\n") }
