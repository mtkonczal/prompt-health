# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# p5_medikids_stage2_posthoc.R   POST HOC (not pre-registered). No model code is changed; the batch is not rerun.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_stage2_posthoc.R
# Re-executes ONLY base B_H (sg_par ON, cell_type, oop 1) and the R26_ON / R19_ON runs of arms H, MN, MD with the batch's own run specification
# (credit enrolled_only, premium_loop solve, mcd_oop_1925 = 0, par_iter_tol 0.02; the batch did not need a second pass in these arms), to extract objects the rds does not keep:
#   (1) the BASE per-person masses of the newly eligible 19-25, (2) their base FPL, (3) the family probabilities of the parent HIUs (base and R19 scenario).
# Check: the per-person scenario masses recomputed here must equal the batch rds masses (determinism).
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
DATE <- format(Sys.Date()); OUT <- "choice_model/output"; stem <- file.path(OUT, sprintf("p5_medikids_stage2_posthoc_%s", DATE))
RDS <- file.path(OUT, "p5_medikids_stage2_batch_2026-11-30.rds"); AGES <- 19:25
bat <- readRDS(RDS)
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params("s14")); SCHED <- sch$current_law_2026
mod26 <- p5_medikids(age_lt = 26L, stage2 = TRUE, credit = "enrolled_only"); mod19 <- p5_medikids(age_lt = 19L, credit = "enrolled_only")
bc <- calibrate_baseline(p, cm_params("s14", sg_par = TRUE, sg_par_cells = "cell_type", sg_par_oop = 1), SCHED, plans)
cat("base B_H done\n")
fband <- function(x) data.table::fcase(is.na(x), "NA", x <= 138, "0-138", x <= 200, "138-200", x <= 400, "200-400", default = "400+")   # 'fpl' = pe_aca_magi_fpl_pct (Stage 1 table 5e primary measure); edges as p2_band (<=138)
bands <- c("0-138", "138-200", "200-400", "400+", "NA", "ALL")
run <- function(mod, nmr) {
  o <- score_policy(bc, list(label = "posthoc", sched_scen = SCHED, elig_modifier = mod, premium_loop = "solve", new_mcd_rule = nmr, par_iter_tol = 0.02, mcd_oop_1925 = 0), include = c("state", "eval"))
  if (isTRUE(o$stage2$iteration$adopted)) stop("second pass adopted: the batch's pair rule would differ from this single run", call. = FALSE)
  list(S = o$state$S, F = o$state$F, e = o$eval, ss = o$state)
}
# base per-person masses and FPL (same pid space as the batch: singles rows summed by pid, family members)
sb <- bc$S$d; fb <- bc$F$fam$mem; hb <- bc$F$fam$hiu
fpl_pid <- rbind(data.table(pid = sb$pid, fpl = sb$fpl), data.table(pid = fb$pid, fpl = hb$fpl[match(fb$hiu_id, hb$hiu_id)]))
base_mass <- p5_mass_by_pid(bc$S, bc$F, bc$base_eval)
bandsum <- function(dt, cols) rbindlist(lapply(bands, function(b) { x <- if (b == "ALL") dt else dt[band == b]; as.data.table(c(list(band = b, n_persons = nrow(x)), lapply(x[, ..cols], sum))) }))
res <- list(); lines <- list()
for (arm in list(list(name = "H", nmr = "base_cell"), list(name = "MN", nmr = "neutral"), list(name = "MD", nmr = "donor_cell"))) {
  A <- arm$name; r26 <- run(mod26, arm$nmr); r19 <- run(mod19, arm$nmr)
  m26 <- p5_mass_by_pid(r26$S, r26$F, r26$e); m19 <- p5_mass_by_pid(r19$S, r19$F, r19$e)
  # determinism check against the batch rds
  b26 <- bat$RES[[A]]$R26$mass; b19 <- bat$RES[[A]]$R19$mass
  dev <- max(abs(m26[match(b26$pid, pid), MCD] - b26$MCD), abs(m19[match(b19$pid, pid), MCD] - b19$MCD), abs(m26[match(b26$pid, pid), UN] - b26$UN), na.rm = TRUE)
  if (!is.finite(dev) || dev > 1e-9) stop(sprintf("arm %s: recomputed masses differ from the batch rds (max abs dev %.3g M)", A, dev), call. = FALSE)
  ne <- bat$RES[[A]]$R26$ne_pids                                   # newly eligible 19-25 (R26 flag, singles and family members), as in the batch
  # ---- (1) and (2): newly eligible 19-25 -------------------------------------------------------------------------------------------------
  X <- data.table(pid = ne); X[, band := fband(fpl_pid$fpl[match(pid, fpl_pid$pid)])]
  g <- function(m, nm) m[match(X$pid, pid), nm, with = FALSE][[1]]
  X[, `:=`(w = g(base_mass, "w"), UN0 = g(base_mass, "UN"), MCD0 = g(base_mass, "MCD"), UN26 = g(m26, "UN"), MCD26 = g(m26, "MCD"), UN19 = g(m19, "UN"), MCD19 = g(m19, "MCD"))]
  if (anyNA(X)) stop("NA in newly eligible masses", call. = FALSE)
  X[, `:=`(dMCD = MCD26 - MCD19, dUN = UN26 - UN19)]
  # take-up among the uninsured (base state UN). Persons' base state is a probability (UN0/w); marginals identify no joint, so three versions:
  #  A (headline, as defined): sum_i dMCD_i * (UN0_i / w_i) / sum_i UN0_i                       (dMCD weighted by the person's base UN share)
  #  B (upper bound on the flow UN -> MCD):  sum_i min(dMCD_i, UN0_i) / sum UN0                  (nobody gains MCD from UN beyond their base UN mass)
  #  C (lower bound): sum_i max(0, dMCD_i - (w_i - UN0_i)) / sum UN0                              (the gain not coverable from the person's non-UN base mass)
  #  D (aggregate ratio, no restriction): sum dMCD / sum UN0 ; E: fall in UN, -sum dUN / sum UN0
  X[, `:=`(shareUN = UN0 / w, ub = pmin(pmax(dMCD, 0), UN0), lb = pmax(0, dMCD - (w - UN0)))]
  tk <- X[, .(persons_m = sum(w), base_UN_m = sum(UN0), base_MCD_m = sum(MCD0), dMCD_m = sum(dMCD), dUN_m = sum(dUN), A_dMCD_x_UNshare_m = sum(dMCD * shareUN), B_upper_m = sum(ub), C_lower_m = sum(lb)), by = band]
  tk <- rbind(tk, X[, .(band = "ALL", persons_m = sum(w), base_UN_m = sum(UN0), base_MCD_m = sum(MCD0), dMCD_m = sum(dMCD), dUN_m = sum(dUN), A_dMCD_x_UNshare_m = sum(dMCD * shareUN), B_upper_m = sum(ub), C_lower_m = sum(lb))])
  tk[, `:=`(takeup_A = A_dMCD_x_UNshare_m / base_UN_m, takeup_B_upper = B_upper_m / base_UN_m, takeup_C_lower = C_lower_m / base_UN_m, takeup_D_dMCD_over_UN = dMCD_m / base_UN_m, UN_fall_share_E = -dUN_m / base_UN_m, dMCD_over_dUN = dMCD_m / -dUN_m)]
  tk <- tk[match(bands[bands %in% tk$band], band)]
  tk[, arm := A]; res[[paste0(A, "_takeup_band")]] <- tk
  # versus the BASE (not R19): R26 minus base, for the same persons
  tkb <- X[, .(persons_m = sum(w), base_UN_m = sum(UN0), dMCD_vs_base_m = sum(MCD26 - MCD0), dUN_vs_base_m = sum(UN26 - UN0)), by = band]
  tkb <- rbind(tkb, X[, .(band = "ALL", persons_m = sum(w), base_UN_m = sum(UN0), dMCD_vs_base_m = sum(MCD26 - MCD0), dUN_vs_base_m = sum(UN26 - UN0))]); tkb[, arm := A]; res[[paste0(A, "_vs_base_band")]] <- tkb
  # ---- (3) spillover: parent HIUs of the base on-plan 19-25 rows; fall in P_parent R19_ON (scenario) vs base, by destination ----------------------
  onp <- sb[sb$par_row == "on_plan" & sb$A_AGE %in% AGES, ]
  hid <- unique(onp$parent_hiu_id); H0 <- bc$F$fam$hiu; hi <- match(hid, H0$hiu_id)
  if (anyNA(hi)) stop("a parent HIU of an on-plan 19-25 row is not in the family table", call. = FALSE)
  H1 <- r19$F$fam$hiu; if (!identical(H1$hiu_id, H0$hiu_id)) stop("family HIU table differs between base and scenario", call. = FALSE)
  P0 <- bc$base_eval$fP[hi, , drop = FALSE]; P1 <- r19$e$fP[hi, , drop = FALSE]
  if (!is.null(r19$e$fk)) stop("mBk scenario in a posthoc run", call. = FALSE)
  grp <- list(PARENT_ALT = par_alts_fam, SELF_ONLY_ESI = c("S1", "S2", "S12", "SPO1", "SPO2", "SPO12"), UN = "UN", PUB_MEDICAID = "PUB", NONGROUP = c("mB", "mS", "mG", "oB", "oS", "oG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G"))
  if (!setequal(unlist(grp), fm_alts)) stop("destination groups do not partition the family alternatives", call. = FALSE)
  gs <- function(P) sapply(grp, function(a) rowSums(P[, a, drop = FALSE]))
  G0 <- gs(P0); G1 <- gs(P1); D <- G1 - G0
  wun <- H0$head_wgt[hi]; wch <- tapply(onp$wgt, match(onp$parent_hiu_id, hid), sum)[as.character(seq_along(hid))]; wch[is.na(wch)] <- 0
  # P_parent headline fall also from the state's own scenario table (par_parent_prob at phi = 1), beside the evaluation e (solved premium factor)
  pps <- r19$ss$par$pp_scen$P[match(hid, r19$ss$par$pp_scen$hiu_id)]; ppb <- bc$par$pp_base$P[match(hid, bc$par$pp_base$hiu_id)]
  sp <- function(w, lab) { t <- c(base_P_parent = sum(w * G0[, "PARENT_ALT"]) / sum(w), scen_P_parent_e = sum(w * G1[, "PARENT_ALT"]) / sum(w), fall_e = -sum(w * D[, "PARENT_ALT"]) / sum(w), fall_state_pp = sum(w * (ppb - pps)) / sum(w),
                              sapply(c("SELF_ONLY_ESI", "UN", "PUB_MEDICAID", "NONGROUP"), function(k) sum(w * D[, k]) / sum(w)), check_sum_dest_plus_fall = sum(w * rowSums(D)) / sum(w), weight_total_m = sum(w) / 1e6)
                  names(t)[5:8] <- paste0("d_", c("SELF_ONLY_ESI", "UN", "PUB_MEDICAID", "NONGROUP")); data.table(arm = A, weighting = lab, stat = names(t), value = unname(t)) }
  res[[paste0(A, "_spill")]] <- rbind(sp(wun, "parent HIU (family-unit weight head_wgt)"), sp(wch, "weighted by the on-plan 19-25 rows' weight attached to the parent"))
  # shares of the lost mass by destination (of the fall)
  res[[paste0(A, "_spill_n")]] <- data.table(arm = A, n_parent_hius = length(hid), n_onplan_rows = nrow(onp), onplan_weight_m = sum(onp$wgt) / 1e6, dev_max_vs_batch_M = dev)
  cat("arm", A, "done\n")
  rm(r26, r19); invisible(gc())
}
out <- list(takeup = rbindlist(res[grep("_takeup_band$", names(res))]), vs_base = rbindlist(res[grep("_vs_base_band$", names(res))]), spill = rbindlist(res[grep("_spill$", names(res))]), spill_n = rbindlist(res[grep("_spill_n$", names(res))]))
for (k in names(out)) fwrite(out[[k]], paste0(stem, "_", k, ".csv")); saveRDS(out, paste0(stem, ".rds")); cat("posthoc complete\n")
