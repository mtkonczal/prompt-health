# =============================================================================
# p4_t3a_switches.R   (NewPath Phase 4, T3a): SOFT RE-TEST of Switch A and Switch B with projected income for displaced enrollees at 50-100% FPL.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t3a_switches.R
# NOT blind, NOT a re-grade, NOT a refit. Same Switch A (p3_switch_a()) and Switch B (p3_switch_b(procedural_ratio = 1)) as the Phase 3 protocol, current-law
# 2026 schedule, offers none, shifter rule base_cell, Session 14 parameters, ONE base calibration. Arms per switch: displaced_income none / cps_runrate /
# donor_map (band 50-100% FPL, seed 20261129). Statistic as D45 / D31a (s_UN = dUN / L, esi_priority, unit_set all, band ALL). The "none" arms must
# reproduce D45 (A 0.6344; B 0.880). Writes choice_model/output/p4_t3a_switches_<date>.csv (long) and ..._summary_<date>.csv.
# =============================================================================
Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/analysis/p3_blind_run.R")
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
root <- normalizePath("."); bf <- cm_base_file(root); cl <- applicable_pct_schedules()$current_law_2026
prm <- p3_params("s14")
# imputation counts (person file only, no model)
p0 <- readRDS(bf); base_h <- p0$medicaid_chip_elig_hisim %in% TRUE
for (sw in c("A", "B")) {
  mod <- if (sw == "A") p3_switch_a() else p3_switch_b(procedural_ratio = 1)
  for (rule in c("cps_runrate", "donor_map")) {
    t3 <- attr(cm_displaced_income(mod(data.table::copy(p0)), base_h, rule, prm), "t3a")
    if (rule == "donor_map" && sw == "A") say("donor pool (non-expansion, employed, annual FPL in band, fpl_proj_mkt not NA): %d rows; weighted share of donor values at or above 100%% FPL %.3f; Kish effective n %.1f; band persons skipped because their tax unit/HIU has a real projected income: %d", t3$n_donor_rows, t3$donor_share_ge100, t3$donor_kish_n, t3$n_skipped_real_income)
    say("Switch %s %-11s: displaced in the 50-100 band %d rows (%.2fM); imputed %d rows (%.2fM, %.0f%% of the band persons); of those at or above 100%% FPL %.2fM; mean imputed FPL %.1f",
        sw, rule, t3$n_displaced_band, t3$w_displaced_band_m, t3$n_imputed, t3$w_imputed_m, 100 * t3$w_imputed_m / t3$w_displaced_band_m, t3$w_imputed_ge100_m, t3$mean_fpl_imputed)
  }
}
rm(p0); invisible(gc())
say("calibrating the base (Session 14 parameters)..."); t0 <- Sys.time()
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf)
say("calibrated in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
# base-calibration shifters of the cells the displaced keep under shifter_rule base_cell (reviewer C3): MKT and OFF deltas, below-100 vs 100-138 cells
dl <- function(cal, g) { d <- cal$delta[[g]]; data.table(group = g, cell = names(d), delta = unname(d))[grepl("f_lt100|f_100_138", cell)] }
say("base MKT/OFF shifter deltas (dollars of utility) for the f_lt100 and f_100_138 cells, singles then families:"); print(rbind(cbind(model = "singles", rbindlist(lapply(c("MKT", "OFF"), function(g) dl(bc$S$cal, g)))),
                                                                                                     cbind(model = "families", rbindlist(lapply(c("MKT", "OFF"), function(g) dl(bc$F$cal, g))))))
arms <- rbind(expand.grid(sw = c("A", "B"), rule = c("none", "cps_runrate", "donor_map"), shifter = "base_cell", stringsAsFactors = FALSE),
              expand.grid(sw = "A", rule = c("none", "cps_runrate", "donor_map"), shifter = "donor_cell", stringsAsFactors = FALSE))
res <- list(); sumry <- list()
for (i in seq_len(nrow(arms))) {
  sw <- arms$sw[i]; rule <- arms$rule[i]; shf <- arms$shifter[i]; nm <- paste0(sw, if (shf == "donor_cell") "_dc" else "", "_", rule)
  mod <- if (sw == "A") p3_switch_a() else p3_switch_b(procedural_ratio = 1)
  t1 <- Sys.time(); warns <- character(0)
  out <- withCallingHandlers(score_policy(bc, list(label = nm, sched_scen = cl, elig_modifier = mod, shifter_rule = shf, alpha_rule = "base",
                                                    offers = list(mode = "none"), premium_loop = "solve", displaced_income = rule, displaced_band = c(50, 100), displaced_seed = 20261129L)),
                             warning = function(w) { warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning") })
  cons <- p3_conservation(out$coverage); st <- p3_stats_table(out$coverage, 0, nm)
  g <- function(stat, unit_set = "all", convention = "esi_priority", band = "ALL") p3_stat(st, stat, unit_set, convention, band)
  say("%-18s s_UN %.4f | L %.3f dUN %+.3f dMKT %+.3f dESI %+.3f dOFF %+.3f | s_MKT %.4f s_ESI %.4f | PTC full change %+.2fB own-mkt %+.2fB | bench %+.2f%% | cons %.1e | %.1f min%s",
      nm, g("s_UN"), g("L"), g("dUN"), g("dMKT"), g("dESI"), g("dOFF"), g("s_MKT"), g("s_ESI"), out$ptc$full$change_B, out$ptc$own_mkt_only$change_B, out$premiums$bench_pct,
      max(abs(cons$residual)), as.numeric(difftime(Sys.time(), t1, units = "mins")), if (length(warns)) paste0(" | warnings: ", paste(unique(warns), collapse = "; ")) else "")
  st[, arm := nm]; res[[nm]] <- st
  led <- out$ledger
  sumry[[nm]] <- data.table(arm = nm, switch = sw, rule = rule, shifter = shf, s_UN = g("s_UN"), L = g("L"), dUN = g("dUN"), dMKT = g("dMKT"), dESI = g("dESI"), dOFF = g("dOFF"), s_MKT = g("s_MKT"), s_ESI = g("s_ESI"),
                            s_UN_any = g("s_UN", convention = "any_source"), ptc_full_change_B = out$ptc$full$change_B, ptc_own_change_B = out$ptc$own_mkt_only$change_B, bench_pct = out$premiums$bench_pct,
                            s_UN_50_100 = g("s_UN", band = "50-100"), s_UN_0_50 = g("s_UN", band = "0-50"), s_UN_100_138 = g("s_UN", band = "100-138"), s_UN_138_200 = g("s_UN", band = "138-200"), s_UN_200p = g("s_UN", band = "200+"),
                            L_50_100 = g("L", band = "50-100"), dUN_50_100 = g("dUN", band = "50-100"), dMKT_50_100 = g("dMKT", band = "50-100"), dESI_50_100 = g("dESI", band = "50-100"))
  rm(out); invisible(gc())
}
stamp <- format(Sys.Date(), "%Y-%m-%d")
fwrite(rbindlist(res), file.path(root, sprintf("choice_model/output/p4_t3a_switches_%s.csv", stamp)))
sm <- rbindlist(sumry); fwrite(sm, file.path(root, sprintf("choice_model/output/p4_t3a_switches_summary_%s.csv", stamp))); print(sm[, .(arm, s_UN, L, dUN, dMKT, dESI, dOFF, s_MKT, s_ESI, ptc_full_change_B, bench_pct)])
print(sm[, .(arm, s_UN_0_50, s_UN_50_100, s_UN_100_138, s_UN_138_200, s_UN_200p, L_50_100, dUN_50_100, dMKT_50_100, dESI_50_100)])
for (cmp in list(c("A", "base_cell"), c("B", "base_cell"), c("A", "donor_cell"))) { sw <- cmp[1]; sh <- cmp[2]; a <- sm[switch == sw & rule == "none" & shifter == sh]; for (r in c("cps_runrate", "donor_map")) { b <- sm[switch == sw & rule == r & shifter == sh]
  say("Switch %s (%s) %s vs none: s_UN %+.4f, dUN %+.4f M, dMKT %+.4f M, dESI %+.4f M, PTC outlay change %+.3f B", sw, sh, r, b$s_UN - a$s_UN, b$dUN - a$dUN, b$dMKT - a$dMKT, b$dESI - a$dESI, b$ptc_full_change_B - a$ptc_full_change_B) } }
