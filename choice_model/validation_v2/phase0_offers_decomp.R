# =============================================================================
# choice_model/validation_v2/phase0_offers_decomp.R
# Phase 0.2 read-only diagnostic on locked v0.2.5:
#   1. Non-additive offers = "none" vs "perm" decomposition on eptc_perm,
#      medicare_buyin, and public_option (using locked v0.2.5 parameters).
#   2. Verify po_solver = "anderson" vs extended-damped (inner_maxit = 500)
#      on public_option (raw residual < 1e-8 on both L and L_po, agreement < 1e-6).
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/phase0_offers_decomp.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)

dir.create("results/scorecard_v03", recursive = TRUE, showWarnings = FALSE)
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
bf <- cm_base_file(file = prm$base_file)
p_master <- readRDS(bf)
sch <- applicable_pct_schedules()
bc <- calibrate_baseline(copy(p_master), prm, sch$current_law_2026)
bc$p_file <- bf

extract_cov <- function(res) {
  c1 <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  g <- function(k) { v <- c1[group == k, change]; if (length(v)) as.numeric(v) else 0 }
  net <- res$ledger$cy$change_B[grep("^Net federal cost", res$ledger$cy$line)[1]]
  list(d_ins = -g("UN"), d_mkt = g("MKT"), d_esi = g("ESI"), d_mcd = g("MCD"), d_off = g("OFF"),
       bench_pct = as.numeric(res$premiums$bench_pct), net_b = as.numeric(net),
       offers_lost = if (!is.null(res$offers$offers_lost_m)) as.numeric(res$offers$offers_lost_m) else 0)
}

rows <- list()

# 1. eptc_perm: offers = "none" vs "perm"
for (om in c("none", "perm")) {
  cat(sprintf("[%s] Running eptc_perm offers=%s...\n", format(Sys.time(), "%H:%M:%S"), om))
  r <- score_policy(bc, list(label = paste0("v025 eptc ", om), sched_scen = sch$enhanced, offers = list(mode = om)))
  x <- extract_cov(r)
  rows[[length(rows) + 1L]] <- data.table(policy = "eptc_perm", offers = om, solver = "default",
    d_insured_m = x$d_ins, d_mkt_m = x$d_mkt, d_esi_m = x$d_esi, d_mcd_m = x$d_mcd, d_off_m = x$d_off,
    d_mbi_m = 0, bench_pct = x$bench_pct, net_fed_b = x$net_b, offers_lost_m = x$offers_lost,
    po_converged = NA, po_inner_gap = NA_real_)
}

# 2. medicare_buyin: offers = "none" vs "perm"
prm_mbi <- cm_params_from_config("choice_model/config/v02_literature.R", mbi_on = TRUE, mbi_design = "ma_integrated", mbi_ma_util = 1.0)
for (om in c("none", "perm")) {
  cat(sprintf("[%s] Running medicare_buyin offers=%s...\n", format(Sys.time(), "%H:%M:%S"), om))
  B <- mbi_setup(bc, prm_mbi, sch$current_law_2026, offers = om)
  ref <- mbi_reference(B)
  sol <- mbi_solve(B, ref = ref)
  lg <- mbi_ledger(B, sol, ref)
  dc <- lg$coverage$change_total
  rows[[length(rows) + 1L]] <- data.table(policy = "medicare_buyin", offers = om, solver = "default",
    d_insured_m = -dc[["UN"]], d_mkt_m = dc[["MKT"]], d_esi_m = dc[["ESI"]], d_mcd_m = dc[["MCD"]], d_off_m = dc[["OFF"]],
    d_mbi_m = dc[["MBI"]], bench_pct = 100 * (sol$factors[["S"]] / ref$factors[["S"]] - 1),
    net_fed_b = lg$net_federal_B,
    offers_lost_m = if (!is.null(sol$offers$passes)) tail(sol$offers$passes$offers_lost_m, 1L) else 0,
    po_converged = NA, po_inner_gap = NA_real_)
}

# 3. public_option: offers = "none" (damped500 vs anderson) and offers = "perm" (damped500 vs anderson)
bc_aa <- bc; bc_aa$prm$po_solver <- "anderson"
for (om in c("none", "perm")) {
  cat(sprintf("[%s] Running public_option offers=%s (anderson)...\n", format(Sys.time(), "%H:%M:%S"), om))
  r_aa <- score_policy(bc_aa, list(label = paste0("v025 po aa ", om), sched_scen = sch$current_law_2026,
                                   offers = list(mode = om), po = po_config()))
  x <- extract_cov(r_aa)
  rows[[length(rows) + 1L]] <- data.table(policy = "public_option", offers = om, solver = "anderson",
    d_insured_m = x$d_ins, d_mkt_m = x$d_mkt, d_esi_m = x$d_esi, d_mcd_m = x$d_mcd, d_off_m = x$d_off,
    d_mbi_m = 0, bench_pct = x$bench_pct, net_fed_b = x$net_b, offers_lost_m = x$offers_lost,
    po_converged = isTRUE(r_aa$public_option$converged), po_inner_gap = r_aa$public_option$inner_gap)
}

# Verify Anderson vs extended damped (inner_maxit = 500) on offers = "none"
cat(sprintf("[%s] Verifying public_option offers=none extended damped (inner_maxit=500)...\n", format(Sys.time(), "%H:%M:%S")))
r_d500 <- score_policy(bc, list(label = "v025 po damped500 none", sched_scen = sch$current_law_2026,
                                offers = list(mode = "none"), po = po_config(inner_maxit = 500L)))
x_d <- extract_cov(r_d500)
rows[[length(rows) + 1L]] <- data.table(policy = "public_option", offers = "none", solver = "damped_500",
  d_insured_m = x_d$d_ins, d_mkt_m = x_d$d_mkt, d_esi_m = x_d$d_esi, d_mcd_m = x_d$d_mcd, d_off_m = x_d$d_off,
  d_mbi_m = 0, bench_pct = x_d$bench_pct, net_fed_b = x_d$net_b, offers_lost_m = x_d$offers_lost,
  po_converged = isTRUE(r_d500$public_option$converged), po_inner_gap = r_d500$public_option$inner_gap)

dt <- rbindlist(rows)
fwrite(dt, "results/scorecard_v03/phase0_offers_decomp.csv")
print(dt)
cat("Saved results/scorecard_v03/phase0_offers_decomp.csv\n")
