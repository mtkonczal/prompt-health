# =============================================================================
# p4_t1_gate_compare.R   (Phase 4 T1 gates; light, no model)
#   Rscript choice_model/analysis/p4_t1_gate_compare.R <ref.rds> <new.rds>
# 1. Bit-identity of every existing score_policy() field, main vs this branch, for enh, A, B: identical() and all.equal(tolerance = 0).
#    Fields: spec, coverage, held_constant, premiums, offers, ptc, diagnostics (timing removed by the runner script). $ledger is new and excluded.
# 2. D45 reproduction: Switch A and B headline statistics (p3_stats_table() of the blind-run script, sourced read-only) against the D45 CSVs
#    choice_model/output/p3_blind_A_20261129_002653.csv and p3_blind_B_20261129_002655.csv.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
source("choice_model/analysis/p3_blind_run.R")
args <- commandArgs(trailingOnly = TRUE)
ref <- readRDS(args[1]); new <- readRDS(args[2])
cat("ref:", ref$meta$rdir, ref$meta$git, "\nnew:", new$meta$rdir, new$meta$git, "\n")
flds <- c("spec", "coverage", "held_constant", "premiums", "offers", "ptc", "diagnostics")
allok <- TRUE
for (r in c("enh", "A", "B")) for (f in flds) {
  a <- ref[[r]][[f]]; b <- new[[r]][[f]]
  id <- identical(a, b); ae <- isTRUE(all.equal(a, b, tolerance = 0))
  cat(sprintf("  %-4s %-14s identical %-5s all.equal(tol 0) %-5s\n", r, f, id, ae)); allok <- allok && id && ae
}
cat("BIT-IDENTITY of all existing fields:", if (allok) "PASS" else "FAIL", "\n")
d45 <- c(A = "choice_model/output/p3_blind_A_20261129_002653.csv", B = "choice_model/output/p3_blind_B_20261129_002655.csv")
for (r in c("A", "B")) {
  st <- p3_stats_table(new[[r]]$coverage, held_dual_m = NA_real_, run = r)
  ref45 <- data.table::fread(d45[[r]]); ref45 <- ref45[!is.na(value) & ref45$stat %in% st$stat & stat != "s_UN_any"]
  m <- merge(st[, .(stat, unit_set, convention, band, new = value)], ref45[, .(stat, unit_set, convention, band, d45 = value)], by = c("stat", "unit_set", "convention", "band"))
  m <- m[is.finite(new) | is.finite(d45)]
  mx <- max(abs(m$new - m$d45), na.rm = TRUE)
  cat(sprintf("D45 %s: %d statistics compared, max |new - D45| = %.3e, NA mismatches %d -> %s\n", r, nrow(m), mx, sum(is.na(m$new) != is.na(m$d45)), if (mx < 1e-9) "REPRODUCED" else "DIFFERS"))
  cat(sprintf("   headline: L %.10f (D45 %.10f), s_UN %.10f (D45 %.10f)\n", m[stat == "L" & unit_set == "all" & convention == "esi_priority" & band == "ALL", new], m[stat == "L" & unit_set == "all" & convention == "esi_priority" & band == "ALL", d45],
              m[stat == "s_UN" & unit_set == "all" & convention == "esi_priority" & band == "ALL", new], m[stat == "s_UN" & unit_set == "all" & convention == "esi_priority" & band == "ALL", d45]))
}
