# =============================================================================
# p4_t2d_switch_a.R   (NewPath Phase 4, T2d): the Switch A SOFT RE-TEST. NOT blind (D45 ran the blind test), NOT a re-grade, NOT a refit.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t2d_switch_a.R
# Same Switch A as the Phase 3 protocol (p3_switch_a(): 41 jurisdictions, current-law 2026 schedule as base and scenario, shifter rule base_cell,
# Session 14 parameters, person file as in D45) and the same statistic (s_UN = dUN / L, esi_priority, unit_set all, band ALL; D31a bands: PASS 0.38-0.56,
# PARTIAL 0.32-0.38 or 0.56-0.62, FAIL beyond; the grade is printed as information only). One base calibration; arms:
#   A_none             offers none (the D45 headline: must reproduce s_UN 0.634)
#   A_oneway           offers perm (kappa = offer_kappa), one-way clamp
#   A_twoway_scale0    offers perm, two-way machinery with offer_gain_scale = 0 (must equal A_oneway)
#   A_twoway           offers perm, two-way offers (gain WTP change = the holders' weighted mean)
#   A_twoway_nh        gain WTP change = the non-offering workers' OWN WTP change (offer_gain_dw = own_nonholders)
#   A_twoway_all       gain WTP change = holders and non-holders pooled (offer_gain_dw = all)
#   A_oneway_fa, A_twoway_fa   the same with T2c offer_mix = firm_avg
# Writes choice_model/output/p4_t2d_switch_a_<date>.csv (long statistics by arm).
# =============================================================================
Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/analysis/p3_blind_run.R")
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
root <- normalizePath("."); bf <- cm_base_file(root); cl <- applicable_pct_schedules()$current_law_2026
prm <- p3_params("s14")
say("calibrating the base (Session 14 parameters)..."); t0 <- Sys.time()
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf)
say("calibrated in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
modifier <- p3_switch_a()
bc_fa <- bc; bc_fa$prm$offer_mix <- "firm_avg"; bc_fa$holders <- eo_holders(readRDS(bf), bc$S, bc$F, bc_fa$prm)
arms <- list(
  A_none = list(b = bc, offers = list(mode = "none"), tw = FALSE, scale = 1),
  A_oneway = list(b = bc, offers = list(mode = "perm"), tw = FALSE, scale = 1),
  A_twoway_scale0 = list(b = bc, offers = list(mode = "perm"), tw = TRUE, scale = 0),
  A_twoway = list(b = bc, offers = list(mode = "perm"), tw = TRUE, scale = 1),
  A_twoway_nh = list(b = bc, offers = list(mode = "perm"), tw = TRUE, scale = 1, dw = "own_nonholders"),
  A_twoway_all = list(b = bc, offers = list(mode = "perm"), tw = TRUE, scale = 1, dw = "all"),
  A_oneway_fa = list(b = bc_fa, offers = list(mode = "perm"), tw = FALSE, scale = 1),
  A_twoway_fa = list(b = bc_fa, offers = list(mode = "perm"), tw = TRUE, scale = 1))
res <- list(); sumry <- list()
for (nm in names(arms)) {
  a <- arms[[nm]]; bx <- a$b; bx$prm$offer_two_way <- a$tw; bx$prm$offer_gain_scale <- a$scale; bx$prm$offer_gain_dw <- if (is.null(a$dw)) "holders" else a$dw
  t1 <- Sys.time(); warns <- character(0)
  out <- withCallingHandlers(score_policy(bx, list(label = nm, sched_scen = cl, elig_modifier = modifier, shifter_rule = "base_cell", alpha_rule = "base",
                                                    offers = a$offers, premium_loop = "solve")),
                             warning = function(w) { warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning") })
  cons <- p3_conservation(out$coverage); st <- p3_stats_table(out$coverage, 0, nm)
  g <- function(stat, unit_set = "all", convention = "esi_priority", band = "ALL") p3_stat(st, stat, unit_set, convention, band)
  pas <- if (!is.null(out$offers)) out$offers$passes[.N] else NULL
  gained <- if (!is.null(pas) && "gained_m" %in% names(pas)) pas$gained_m else 0
  lost <- if (!is.null(pas)) pas$offers_lost_m else 0
  say("%-16s s_UN %.4f (%s) | L %.3f dUN %+.3f dMKT %+.3f dESI %+.3f dOFF %+.3f | any-source s_UN %.4f | offers lost %.3fM gained %.3fM | conservation %.1e | %.1f min%s",
      nm, g("s_UN"), grade_A(g("s_UN")), g("L"), g("dUN"), g("dMKT"), g("dESI"), g("dOFF"), g("s_UN", convention = "any_source"), lost, gained, max(abs(cons$residual)),
      as.numeric(difftime(Sys.time(), t1, units = "mins")), if (length(warns)) paste0(" | warnings: ", paste(unique(warns), collapse = "; ")) else "")
  st[, arm := nm]; res[[nm]] <- st
  sumry[[nm]] <- data.table(arm = nm, s_UN = g("s_UN"), L = g("L"), dUN = g("dUN"), dMKT = g("dMKT"), dESI = g("dESI"), dOFF = g("dOFF"), s_MKT = g("s_MKT"), s_ESI = g("s_ESI"),
                            s_UN_any = g("s_UN", convention = "any_source"), offers_lost_m = lost, gained_m = gained, premium_pct = out$premiums$bench_pct)
  rm(out); invisible(gc())
}
# identity check at the score_policy level (reviewer C2): two-way with scale 0 must equal one-way (universe over a scenario state)
sm0 <- rbindlist(sumry)
d1 <- sm0[arm == "A_oneway"]; d0 <- sm0[arm == "A_twoway_scale0"]
idn <- max(abs(unlist(d1[, .(s_UN, L, dUN, dMKT, dESI, dOFF, premium_pct)]) - unlist(d0[, .(s_UN, L, dUN, dMKT, dESI, dOFF, premium_pct)])))
say("IDENTITY (score_policy, Switch A): max |one-way - two-way(scale 0)| over s_UN, L, dUN, dMKT, dESI, dOFF, premium = %.2e (limit 1e-9) -> %s", idn, if (idn < 1e-9) "IDENTICAL" else "DIFFERENT")
st <- rbindlist(res); fwrite(st, file.path(root, sprintf("choice_model/output/p4_t2d_switch_a_%s.csv", format(Sys.Date(), "%Y-%m-%d"))))
sm <- rbindlist(sumry); fwrite(sm, file.path(root, sprintf("choice_model/output/p4_t2d_switch_a_summary_%s.csv", format(Sys.Date(), "%Y-%m-%d")))); print(sm)
bands <- rbindlist(lapply(names(arms), function(nm) { x <- res[[nm]][stat == "s_UN" & unit_set == "all" & convention == "esi_priority" & band %in% c(P3_BANDS, "pooled_50_200")]; x[, .(arm = nm, band, s_UN = value)] }))
print(dcast(bands, arm ~ band, value.var = "s_UN"))
