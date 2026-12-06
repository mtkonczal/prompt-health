# =============================================================================
# p4_t1_gate_run.R   (Phase 4 T1 gates). One process, one base calibration, three score_policy() runs:
#   enh : current law 2026 -> enhanced credit schedule (premium loop solved, no offers)   [the enhanced-credit scenario]
#   A   : Switch A headline (p3_switch_a(), base_cell, solve)                              [D45 headline spec]
#   B   : Switch B headline (p3_switch_b(procedural_ratio = 1), base_cell, solve)          [D45 headline spec]
# Saves every existing score_policy() field (coverage, premiums, offers, ptc, diagnostics without timing) and, when present, $ledger.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t1_gate_run.R <R_dir> <out.rds>
# <R_dir> = choice_model/R (this code) or an extracted copy of main's choice_model/R (git archive 5a659be choice_model/R). Run from the repo root.
# Compare with p4_t1_gate_compare.R. Never edits p3_blind_run.R; nothing here changes model code.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
rdir <- args[1]; outf <- args[2]
if (length(grep("^HISIM_", names(Sys.getenv())))) stop("HISIM_* environment variables are set; unset them first.")
for (f in sort(list.files(rdir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
cat("R dir:", rdir, "| files:", paste(basename(list.files(rdir, pattern = "^[0-9].*[.]R$")), collapse = " "), "\n")
bf <- cm_base_file(normalizePath("."))
prm <- cm_params(preset = "s14"); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026
t0 <- proc.time()[["elapsed"]]
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf)
cat(sprintf("calibrated in %.1f s\n", proc.time()[["elapsed"]] - t0))
slim <- function(o) { d <- o$diagnostics; d$timing_s <- NULL
  list(spec = o$spec, coverage = o$coverage, held_constant = o$held_constant, premiums = o$premiums, offers = o$offers, ptc = o$ptc, diagnostics = d, ledger = o$ledger) }
runs <- list(
  enh = list(label = "enh", sched_scen = sch$enhanced, premium_loop = "solve"),
  A   = list(label = "A", sched_scen = cl, elig_modifier = p3_switch_a(), shifter_rule = "base_cell", alpha_rule = "base", offers = list(mode = "none"), premium_loop = "solve"),
  B   = list(label = "B", sched_scen = cl, elig_modifier = p3_switch_b(procedural_ratio = 1), shifter_rule = "base_cell", alpha_rule = "base", offers = list(mode = "none"), premium_loop = "solve"))
res <- list()
for (nm in names(runs)) {
  t1 <- proc.time()[["elapsed"]]
  o <- score_policy(bc, runs[[nm]])
  cat(sprintf("run %s: %.1f s\n", nm, proc.time()[["elapsed"]] - t1))
  res[[nm]] <- slim(o); rm(o); invisible(gc())
}
res$meta <- list(rdir = rdir, git = suppressWarnings(system2("git", c("rev-parse", "HEAD"), stdout = TRUE)), time = format(Sys.time()), seed_note = "no seed set here; the model draws with its own fixed seeds")
saveRDS(res, outf); cat("wrote", outf, "\n")
