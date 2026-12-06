# check_mbk_stageb_identity.R (DRAFT, parse-checked only, never run): score_policy level, the reviewer's check_off_identity_s3 approach.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/check_mbk_stageb_identity.R write|compare /path/ref.txt   (write BEFORE the patch, compare AFTER)
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/check_mbk_stageb_identity.R on_mask                        (AFTER the patch: ON with every k variant unavailable = OFF)
# Scenario: the as-written MediKids modifier at current law 2026, premium loop "solve" (the default), no offers. Hashes: coverage, ledger, ptc, premiums, diagnostics (without timing), held_constant.
# Two full scorings in on_mask mode (premium loop each): minutes; NOT a gate test.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
a <- commandArgs(TRUE); mode <- a[1]; ref <- a[2]; stopifnot(mode %in% c("write", "compare", "on_mask"), mode == "on_mask" || !is.na(ref))
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4_v5a[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
p <- readRDS(bf); prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(p, prm, cl, p_file = bf)
h <- function(x) { f <- tempfile(); saveRDS(x, f, compress = FALSE, version = 2); unname(tools::md5sum(f)) }
pick <- function(r) { d <- r$diagnostics; d$timing_s <- NULL; d$forced$note <- NULL;   # forced$note ("M-variant availability") exists only when mBk is ON by design
   list(coverage = r$coverage, ledger = r$ledger, ptc = r$ptc, premiums = r$premiums, diagnostics = d, held_constant = r$held_constant) }
spec <- list(sched_scen = cl, elig_modifier = p5_medikids(credit = "enrolled_only"))
r_off <- score_policy(bc, spec); o_off <- pick(r_off)
if (mode %in% c("write", "compare")) {
  out <- vapply(o_off, h, ""); if (mode == "write") { writeLines(paste(names(out), out), ref); cat("written", ref, "\n") } else {
    old <- readLines(ref); new <- paste(names(out), out); bad <- setdiff(new, old)
    if (length(bad)) stop("score_policy OFF identity FAILED: ", paste(bad, collapse = "; "), call. = FALSE); cat("score_policy OFF identity OK (", length(out), "hashes equal)\n") }
} else {
  r_on <- score_policy(bc, c(spec, list(mk_family_alt = TRUE, mk_test_mask_k = TRUE))); o_on <- pick(r_on)
  stopifnot(isTRUE(r_on$mbk$on), isTRUE(r_on$mbk$mask_used), is.null(r_off$mbk))
  same <- vapply(names(o_off), function(n) identical(o_off[[n]], o_on[[n]]), NA)
  cat("mask identity (ON with every k variant unavailable vs OFF), by output:\n"); print(same)
  if (!all(same)) stop("mask identity FAILED for: ", paste(names(same)[!same], collapse = ", "), call. = FALSE); cat("mask identity OK\n")
}
