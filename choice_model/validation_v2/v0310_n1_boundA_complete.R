#!/usr/bin/env Rscript
# =============================================================================
# choice_model/validation_v2/v0310_n1_boundA_complete.R
# Completes vistnes_strict_boundA Years 1-10 for N1 conservation closure (31/31
# required distinct rows) under v0.3.5 numerical tolerances (pure summation
# isolation: stable_sum TRUE vs FALSE on identical base & scenario states),
# recording exclusive conservation, any-source minus dual conservation, and
# independent federal ledger residual.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)

sch <- applicable_pct_schedules()
prm_35p <- cm_params_from_config("choice_model/config/v035_persistence.R")
prm_35p$cov_stable_sum <- TRUE
prm_35p$offer_persistence_r <- c(lt25 = 0.799, s25_99 = 0, s100_999 = 0, s1000p = 0)
prm_35p$offer_outer_tol <- 1e-4

bf <- cm_base_file(".", prm_35p$base_file)
bc <- calibrate_baseline(readRDS(bf), prm_35p, sch$current_law_2026)
bc$p_file <- bf

P_prev <- NULL; P0_ov <- NULL
rows_a <- vector("list", 10L)
for (t in 1:10) {
  cat(sprintf("[N1-boundA] Running Year %d/10 (v0.3.5 tol isolation)...\n", t)); flush.console()
  sp_t <- list(label = paste0("vistnes_strict_boundA_eptc_perm_y", t),
               sched_scen = sch$enhanced,
               offers = list(mode = "perm", P_prev = P_prev, P0_override = P0_ov))
  r_t <- score_policy(bc, sp_t, include = c("state", "eval"))
  P_prev <- r_t$offers$P_state
  if (is.null(P0_ov)) P0_ov <- r_t$offers$P0_state

  ss <- r_t$state; e <- r_t$eval
  c_st_s <- p2_coverage(ss$S, ss$F, e, ss$chg_s, ss$chg_h, stable_sum = TRUE)
  c_st_b <- p2_coverage(bc$S, bc$F, bc$base_eval, ss$chg_s, ss$chg_h, stable_sum = TRUE)
  c_lg_s <- p2_coverage(ss$S, ss$F, e, ss$chg_s, ss$chg_h, stable_sum = FALSE)
  c_lg_b <- p2_coverage(bc$S, bc$F, bc$base_eval, ss$chg_s, ss$chg_h, stable_sum = FALSE)

  get_cons <- function(cs, cb, conv, use_n) {
    m <- merge(cb[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == conv & band == "ALL", .(group, base = millions)],
               cs[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == conv & band == "ALL", .(group, scen = millions)], by = "group")
    d <- m$scen - m$base; names(d) <- m$group
    if (conv == "any_source") {
      v <- c(d[["UN"]], d[["MCD"]], d[["ESI"]], d[["MKT"]], d[["OFF"]], -d[["DUAL_ESI_MCD"]])
      if (use_n) neumaier_sum(v) else sum(v)
    } else {
      if (use_n) neumaier_sum(unname(d)) else sum(unname(d))
    }
  }
  lc <- eo_ledger_components(r_t)
  cons_lg <- get_cons(c_lg_s, c_lg_b, "esi_priority", FALSE)
  cons_st <- get_cons(c_st_s, c_st_b, "esi_priority", TRUE)
  cons_any_st <- get_cons(c_st_s, c_st_b, "any_source", TRUE)
  rows_a[[t]] <- data.table(
    arm = "vistnes_strict_boundA", policy_id = "eptc_perm", year = t,
    cons_legacy_m = cons_lg, cons_neumaier_m = cons_st,
    cons_any_neumaier_m = cons_any_st, ledger_resid_B = lc$ledger_resid_B,
    max_row_prob_err_s = max(abs(rowSums(e$sP) - 1)),
    max_row_prob_err_f = max(abs(rowSums(e$fP) - 1)),
    pass_1e12 = abs(cons_st) < 1e-12 && abs(cons_any_st) < 1e-12 && abs(lc$ledger_resid_B) < 1e-9,
    note = sprintf("v035_tol_isolation tol=1e-04 outer_conv=%s diag=FALSE", isTRUE(r_t$offers$outer_converged))
  )
}
dt_a <- rbindlist(rows_a)
fwrite(dt_a, "results/validation_v2/v0310/n1_boundA_v035tol_isolation_v0310.csv")

# Merge into n1_conservation_closure_v0310.csv (replacing partial 7-yr boundA with full 10-yr boundA -> 31/31 distinct rows)
prev <- fread("results/validation_v2/v0310/n1_conservation_closure_v0310.csv")
keep_other <- prev[arm != "vistnes_strict_boundA"]
if (!"cons_any_neumaier_m" %in% names(keep_other)) keep_other[, `:=`(cons_any_neumaier_m = NA_real_, ledger_resid_B = NA_real_)]
full_n1 <- rbindlist(list(keep_other[arm == "primary_rw"], dt_a, keep_other[arm == "vistnes_strict_boundB"]), fill = TRUE)
# Assert all 31 expected distinct keys present
stopifnot(
  nrow(full_n1) == 31L,
  nrow(unique(full_n1[, .(arm, policy_id, year)])) == 31L,
  sum(full_n1$arm == "primary_rw") == 1L,
  identical(sort(full_n1[arm == "vistnes_strict_boundA", year]), 1:10),
  identical(sort(full_n1[arm == "vistnes_strict_boundB" & policy_id == "eptc_perm", year]), 1:10),
  identical(sort(full_n1[arm == "vistnes_strict_boundB" & policy_id == "eptc_temp", year]), 1:10)
)
fwrite(full_n1, "results/validation_v2/v0310/n1_conservation_closure_v0310.csv")
cat(sprintf("[N1-boundA] COMPLETE 31/31 distinct rows PASS=%d/31 (boundA max legacy=%.2e, max neumaier=%.2e, max any=%.2e, max led=%.2e)\n",
            sum(full_n1$pass_1e12), max(abs(dt_a$cons_legacy_m)), max(abs(dt_a$cons_neumaier_m)),
            max(abs(dt_a$cons_any_neumaier_m)), max(abs(dt_a$ledger_resid_B))))
