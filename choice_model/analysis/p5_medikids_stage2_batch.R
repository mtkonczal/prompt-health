# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# p5_medikids_stage2_batch.R   (MediKids Stage 2 batch RUNNER; implements choice_model/output/p5_medikids_stage2_prereg.md sections 2-7 EXACTLY)   DRAFT, never run
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_stage2_batch.R
# Needs: main after the mBk stage B merge (score_policy supports mk_family_alt; ledger_fmap100 has chip_reading), R/23_age_coverage.R.
# NOTHING IS PRINTED to the console except progress lines and abort lines; every result goes to datestamped files (rds, csv) in choice_model/output, and the model's own
# output goes to the batch log. Nobody reads outcomes before the batch completes. MBK_LAMBDA_REL = 0.2 (set by the lead; the runner aborts if it is changed).
# Runs per arm (section 2): R26_ON, R19_ON (sg_par ON, mBk OFF, own base); R19_OFF and R19_OFF_mBk (Stage 1 base, sg_par OFF) cached per new_mcd_rule. credit = "enrolled_only" in EVERY run.
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
MBK_LAMBDA_REL <- 0.2          # lambda_rel for the mBk correction runs in EVERY arm: the Stage 1 pre-registered headline (the Stage 2 pre-registration does not bracket lambda); lambda = lambda_rel x the min mu over all nests with positive alpha (min of p5_mk_mu_min over the six composite columns), lead 2026-11-30
DATE <- format(Sys.Date()); OUT <- "choice_model/output"; stem <- file.path(OUT, sprintf("p5_medikids_stage2_batch_%s", DATE))
LOG <- paste0(stem, ".log"); ABORTF <- paste0(stem, "_ABORT.txt")
progress <- function(...) cat(format(Sys.time(), "%H:%M:%S"), ..., "\n")
abort <- function(msg) { writeLines(msg, ABORTF); cat("ABORT:", msg, "\n"); stop("batch aborted", call. = FALSE) }
quiet <- function(expr) { zz <- file(LOG, open = "at"); sink(zz); sink(zz, type = "message"); on.exit({ sink(type = "message"); sink(); close(zz) }); force(expr) }
timer <- function() { t0 <- proc.time()[["elapsed"]]; function() (proc.time()[["elapsed"]] - t0) / 60 }

# ---- 0. preconditions ---------------------------------------------------------------------------------------------------------------------------
if (!(is.numeric(MBK_LAMBDA_REL) && length(MBK_LAMBDA_REL) == 1 && is.finite(MBK_LAMBDA_REL) && MBK_LAMBDA_REL == 0.2)) abort("MBK_LAMBDA_REL must be 0.2 (the Stage 1 pre-registered headline, used in every Stage 2 arm).")
miss <- c("p5_age_coverage", "p5_mass_by_pid", "ledger_fmap100", "par_flows", "par_iterate_once", "p5_medikids", "p5_mk_mu_min")
miss <- miss[!vapply(miss, exists, NA)]; if (length(miss)) abort(paste("missing functions (stage B / R23 not merged?):", paste(miss, collapse = ", ")))
if (!"chip_reading" %in% names(formals(ledger_fmap100))) abort("ledger_fmap100 has no chip_reading argument: stage B is not merged.")
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params("s14"))
SCHED <- sch$current_law_2026

# ---- 1. modifiers, expected counts, credit rule (section 7 aborts) ----------------------------------------------------------------------------------
mod26 <- p5_medikids(age_lt = 26L, stage2 = TRUE, credit = "enrolled_only"); mod19 <- p5_medikids(age_lt = 19L, credit = "enrolled_only")
cnt <- function(mod) { d <- p3_switch_describe(mod, p); c(rows = d$affected_rows, m = d$affected_persons_m) }
c26 <- cnt(mod26); c19 <- cnt(mod19)
if (c26[["rows"]] != 23287 || abs(c26[["m"]] - 58.92) > 0.005) abort(sprintf("newly eligible R26: %d rows, %.3fM (expected 23287 rows, 58.92M)", c26[["rows"]], c26[["m"]]))
if (c19[["rows"]] != 16827 || abs(c19[["m"]] - 38.19) > 0.005) abort(sprintf("newly eligible R19: %d rows, %.3fM (expected 16827 rows, 38.19M)", c19[["rows"]], c19[["m"]]))
for (md in list(mod26, mod19)) if (!any(md(data.table::copy(p))$ptc_mk_keep %in% TRUE)) abort("ptc_mk_keep is all FALSE: credit is not enrolled_only.")
progress("counts and credit rule checked")

# ---- 2. bases (each calibration in its own tryCatch: non-convergence is reported, never tuned) ----------------------------------------------------------
base_cfg <- list(B_H = list(sg = TRUE, cells = "cell_type", oop = 1), B_M05 = list(sg = TRUE, cells = "cell_type", oop = 0.5), B_M15 = list(sg = TRUE, cells = "cell_type", oop = 1.5),
                 B_POOL = list(sg = TRUE, cells = "cell", oop = 1), B_OFF = list(sg = FALSE))
BASES <- list(); HELD <- list()
for (nm in names(base_cfg)) {
  cfg <- base_cfg[[nm]]; prm <- if (cfg$sg) cm_params("s14", sg_par = TRUE, sg_par_cells = cfg$cells, sg_par_oop = cfg$oop) else cm_params("s14"); tm <- timer()
  BASES[[nm]] <- tryCatch(quiet(calibrate_baseline(p, prm, SCHED, plans)), error = function(e) abort(sprintf("base %s failed or did not converge (reported, never tuned): %s", nm, conditionMessage(e))))
  b <- BASES[[nm]]; HELD[[nm]] <- c(persons_m = (sum(b$S$sg$held_constant$wgt) + sum(b$F$fam$held_constant$wgt)) / 1e6, singles_m = sum(b$S$sg$held_constant$wgt) / 1e6, families_m = sum(b$F$fam$held_constant$wgt) / 1e6)
  progress("base", nm, sprintf("done (%.1f min)", tm()))
}
write.csv(data.frame(base = names(HELD), do.call(rbind, HELD)), paste0(stem, "_held_expected.csv"), row.names = FALSE)   # expected held counts per base, from the base objects, before any scenario
progress("held-constant counts per base written")
MU_MIN <- min(p5_mk_mu_min(BASES$B_OFF$prm, BASES$B_OFF$F$alpha)); LAMBDA <- MBK_LAMBDA_REL * MU_MIN
if (abs(LAMBDA - 0.1) > 1e-12) abort(sprintf("computed mk_lambda = %.12f is not 0.1 (the Stage 1 headline mk_lambda = 0.2 x mu 0.5; mu_min = %.12f)", LAMBDA, MU_MIN))
CONFIG <- c(lambda_rel = MBK_LAMBDA_REL, mu_min = MU_MIN, lambda = LAMBDA)

# ---- 3. zero-policy tiers in the SAME batch (section 7): A and B (premium loop fixed, force_full) on every sg_par ON base; C (solve, solver scale + 2x OFF) on B_H ----
carry <- function(ss) with(ss$par, { d <- ss$S$d; (base_class != "none" & d$par_row %in% c("avail", "on_plan_keep")) | (base_class == "none" & d$par_row %in% c("unavail", "none")) })
zero_AB <- function(bc, nm) {
  z <- quiet(score_policy(bc, list(label = paste("zero", nm), sched_scen = SCHED, premium_loop = "fixed", force_full = TRUE), include = c("state", "eval")))
  ss <- z$state; k <- carry(ss); d <- ss$S$d; cv <- z$coverage
  ok <- !z$diagnostics$fast_path && max(abs(ss$par$pp_scen$P - ss$par$pp_base$P)) == 0 && identical(ss$par$idx[k], seq_len(nrow(bc$S$d))) && identical(d$wgt[k], bc$S$d$wgt) && all(d$wgt[!k] == 0) &&
    identical(z$eval$sP[k, ], bc$base_eval$sP) && max(max((abs(cv$change) / pmax(abs(cv$base), 1e-9))[cv$base > 1e-6]), 0) <= 1e-12 &&
    abs(z$stage2$par_line_m[["scen"]] - z$stage2$par_line_m[["base"]]) <= 1e-12 * max(z$stage2$par_line_m[["base"]], 1) && abs(z$ledger$net_change_B) <= 1e-12 * 100   # the committed tier B rule (relative 1e-12)
  if (!ok) abort(paste("zero-policy tier A/B failed on base", nm)); invisible(TRUE)
}
for (nm in c("B_H", "B_M05", "B_M15", "B_POOL")) { zero_AB(BASES[[nm]], nm); progress("zero-policy tiers A/B passed:", nm) }
{ zs <- quiet(score_policy(BASES$B_H, list(label = "zero solve", sched_scen = SCHED, premium_loop = "solve", force_full = TRUE)))
  # OFF comparator: the existing model's zero policy (no modifier) takes the FAST PATH (the base state is returned, the premium loop is solved): its deviation is the solver tolerance alone, not a state rebuild
  zo <- quiet(score_policy(BASES$B_OFF, list(label = "zero OFF solve", sched_scen = SCHED, premium_loop = "solve")))
  dev_phi <- function(x) max(abs(1 - unlist(x$premiums$factors_scen) / unlist(x$premiums$factors_base)))
  dv <- c(dev_phi(zs), dev_phi(zo)); dc <- c(max(abs(zs$coverage$change)), max(abs(zo$coverage$change))); dn <- c(abs(zs$ledger$net_change_B), abs(zo$ledger$net_change_B))
  dpl <- abs(zs$stage2$par_line_m[["scen"]] - zs$stage2$par_line_m[["base"]])
  if (!(dv[1] <= 1e-6 && dc[1] <= 1e-5 && dpl <= 1e-5 && dn[1] <= 1e-3 && dv[1] <= 2 * dv[2] && dc[1] <= 2 * dc[2] && dn[1] <= 2 * dn[2])) abort("zero-policy tier C (solve, restated at solver scale, addendum 4) failed on B_H")
  progress("zero-policy tier C passed") }

# ---- 3b. pre-batch smoke (premium loop fixed): R19_OFF_mBk under new_mcd_rule neutral and donor_cell has never been run (the code accepts it; no test covers it). Any error aborts.
#      NO outcome is kept anywhere: the result objects are discarded unread (only the fact that the call returned). ----
for (nm in c("neutral", "donor_cell")) {
  invisible(tryCatch(quiet(score_policy(BASES$B_OFF, list(label = paste("smoke mBk", nm), sched_scen = SCHED, elig_modifier = mod19, premium_loop = "fixed", new_mcd_rule = nm, mk_family_alt = TRUE, mk_lambda = LAMBDA))),
                     error = function(e) abort(sprintf("smoke: mBk with new_mcd_rule %s failed: %s", nm, conditionMessage(e)))))
  invisible(gc()); progress("smoke passed: R19_OFF_mBk x new_mcd_rule", nm)
}

# ---- 4. one run ---------------------------------------------------------------------------------------------------------------------------------------
cov_cache <- list(); cov_all_cache <- list(); AGES <- 19:25
run_one <- function(bn, mod, label, new_mcd = "base_cell", mcd_oop = NA_real_, par_iter_tol = 0.02, mbk = FALSE, p_rule = NULL) {
  bc <- BASES[[bn]]; if (!is.null(p_rule)) bc$prm <- utils::modifyList(bc$prm, list(sg_par_p = p_rule))   # sg_par_p is read only by the scenario step
  on <- cm_par_on(bc$S$d); sp <- list(label = label, sched_scen = SCHED, elig_modifier = mod, premium_loop = "solve", new_mcd_rule = new_mcd, par_iter_tol = par_iter_tol)
  if (on) sp$mcd_oop_1925 <- mcd_oop
  if (mbk) { sp$mk_family_alt <- TRUE; sp$mk_lambda <- LAMBDA }
  tm <- timer()
  o <- tryCatch(quiet(score_policy(bc, sp, include = c("state", "eval"))), error = function(e) abort(sprintf("run %s failed: %s", label, conditionMessage(e))))   # EVERY error aborts (no special cases)
  ss <- o$state; S <- ss$S; F <- ss$F; e <- o$eval
  if (isTRUE(o$diagnostics$fast_path)) abort(paste("fast path triggered in run", label))
  if (!(any(S$d$ptc_mk_keep %in% TRUE) || any(F$fam$mem$ptc_mk_keep %in% TRUE))) abort(paste("ptc_mk_keep is all FALSE in run", label))
  cvt <- o$coverage[scope == "total" & convention == "esi_priority" & fpl_def == "fpl" & band == "ALL"]
  if (abs(sum(S$d$wgt) - sum(bc$S$d$wgt)) / 1e6 > 1e-6 || abs(sum(cvt$scen) - sum(cvt$base)) > 1e-6) abort(paste("conservation (persons or sub-row weights) failed in run", label))
  held_run <- (sum(ss$S$sg$held_constant$wgt) + sum(ss$F$fam$held_constant$wgt)) / 1e6      # from the scenario STATE (score_policy returns the base object, which would make this vacuous)
  if (abs(held_run - HELD[[bn]][["persons_m"]]) > 1e-9 || abs(sum(ss$S$sg$held_constant$wgt) / 1e6 - HELD[[bn]][["singles_m"]]) > 1e-9) abort(paste("held-constant count of the scenario state differs from the base's in run", label))
  if (is.null(cov_cache[[bn]])) { cov_cache[[bn]] <<- p5_age_coverage(bc$S, bc$F, bc$base_eval, AGES); cov_all_cache[[bn]] <<- p5_age_coverage(bc$S, bc$F, bc$base_eval, 0:120) }
  fm <- o$ledger$fmap100; mem <- F$fam$mem; flag <- "mk_fmap100_hisim"
  ne_s <- S$d$pid[(S$d[[flag]] %in% TRUE) & S$d$A_AGE %in% AGES]; ne_f <- mem$pid[(mem[[flag]] %in% TRUE) & mem$A_AGE %in% AGES]
  b0 <- bc$S$d; elig_s <- unique(b0$pid[(b0$elig_mcd %in% TRUE) & b0$A_AGE %in% AGES]); bm <- bc$F$fam$mem; elig_f <- bm$pid[(bm$pub %in% TRUE) & bm$A_AGE %in% AGES]
  mass <- p5_mass_by_pid(S, F, e)
  res <- list(label = label, base = bn, minutes = tm(), on = on, mbk = mbk, new_mcd = new_mcd, mcd_oop = mcd_oop, cov = p5_age_coverage(S, F, e, AGES), cov_base = cov_cache[[bn]], cov_all = p5_age_coverage(S, F, e, 0:120), cov_all_base = cov_all_cache[[bn]],
              held_newly = ss$held_newly_eligible, held_run_m = held_run,
              family_19_25_keep_2pct_m = if (is.null(mem$mk_oop_1925)) NA_real_ else sum(mem$wgt[(mem$mk_oop_1925 %in% TRUE) & mem$A_AGE %in% AGES]) / 1e6,
              mass = mass, ne_pids = unique(c(ne_s, ne_f)), elig_pids = setdiff(unique(c(elig_s, elig_f)), c(ne_s, ne_f)),
              phi = unlist(o$premiums$factors_scen), phi_base = unlist(o$premiums$factors_base), iteration = o$stage2$iteration, flows = o$stage2$flows, par_line = o$stage2$par_line_m,
              omission = bc$par[c("tally_m", "on_plan_total_m", "omission_other_alt_m")],
              ledger = list(net = o$ledger$net_change_B, ptc = if (is.null(o$ledger$ptc)) NA_real_ else o$ledger$ptc$change$total_B, mcd_regular = o$ledger$medicaid$change_B,
                            mcd_total = sum(o$ledger$medicaid$by_group$change_m * o$ledger$medicaid$per_enrollee$per_enrollee_total_memo) / 1e3, esi_revenue = o$ledger$esi$revenue_gain_B,
                            fmap = if (is.null(fm)) NULL else fm[c("adj_total_B", "adj_0_18_B", "adj_19_25_B", "adj_26p_B", "flagged_age_range", "newly_eligible_19_25_mcd_by_group_m", "per_enrollee_cost")],
                            fmap_new = if (is.null(fm)) NA_real_ else fm$headline$new_B, fmap_reclass = if (is.null(fm)) NA_real_ else fm$headline$reclass_B,
                            fmap_sens = if (is.null(fm)) NULL else lapply(fm$sens, function(x) if (is.null(x)) NA_real_ else x$total_B)))
  rm(o, ss, S, F, e, mem); invisible(gc()); res
}
run_pair <- function(bn, arm) {                                     # the ON pair with the iterate-once rule PER PAIR (section 7)
  a <- arm; r26 <- run_one(bn, mod26, paste(a$name, "R26_ON"), a$nmr, a$mcd, p_rule = a$p); r19 <- run_one(bn, mod19, paste(a$name, "R19_ON"), a$nmr, a$mcd, p_rule = a$p)
  ad26 <- isTRUE(r26$iteration$adopted); ad19 <- isTRUE(r19$iteration$adopted); orig <- list(R26 = r26$iteration, R19 = r19$iteration)
  if (xor(ad26, ad19)) { if (!ad26) r26 <- run_one(bn, mod26, paste(a$name, "R26_ON pass2"), a$nmr, a$mcd, par_iter_tol = -1, p_rule = a$p) else r19 <- run_one(bn, mod19, paste(a$name, "R19_ON pass2"), a$nmr, a$mcd, par_iter_tol = -1, p_rule = a$p) }
  list(R26 = r26, R19 = r19, iteration_original = orig, pair_forced = xor(ad26, ad19))
}

# ---- 5. arms (section 3) and runs -------------------------------------------------------------------------------------------------------------------------
arms <- list(list(name = "H", base = "B_H", nmr = "base_cell", mcd = 0), list(name = "M05", base = "B_M05", nmr = "base_cell", mcd = 0), list(name = "M15", base = "B_M15", nmr = "base_cell", mcd = 0),
             list(name = "C02", base = "B_H", nmr = "base_cell", mcd = 0.02), list(name = "PB", base = "B_H", nmr = "base_cell", mcd = 0, p = "base"),
             list(name = "MN", base = "B_H", nmr = "neutral", mcd = 0), list(name = "MD", base = "B_H", nmr = "donor_cell", mcd = 0), list(name = "POOL", base = "B_POOL", nmr = "base_cell", mcd = 0))
RES <- list(); OFF <- list()
for (nmr in unique(vapply(arms, function(a) a$nmr, ""))) {                       # Stage 1 base runs, cached per new_mcd_rule (identical for every arm that shares it)
  OFF[[nmr]] <- list(R19_OFF = run_one("B_OFF", mod19, paste("R19_OFF", nmr), nmr), R19_OFF_mBk = run_one("B_OFF", mod19, paste("R19_OFF_mBk", nmr), nmr, mbk = TRUE))
  progress("Stage 1 base runs done:", nmr)
}
for (a in arms) { RES[[a$name]] <- run_pair(a$base, a); progress("arm", a$name, "pair done") }
PART <- run_one("B_OFF", mod26, "PART R26 (sg_par FALSE)"); progress("PART done")

# ---- 6. statistics (section 4) -> long tables --------------------------------------------------------------------------------------------------------------
G <- c("UN", "MCD", "ESI", "PAR", "MKT", "OFF", "ESI_PLUS_PAR")
covvec <- function(cv) { x <- cv[scope == "total" & convention == "esi_priority", stats::setNames(millions, group)][G]; c(x, MCD_any_source = cv[scope == "total" & convention == "any_source" & group == "MCD", millions],
                                                                                     DUAL = cv[scope == "total" & convention == "any_source" & group == "DUAL_ESI_MCD", millions]) }
delta <- function(r) covvec(r$cov) - covvec(r$cov_base)
delta_all <- function(r) covvec(r$cov_all) - covvec(r$cov_all_base)      # ALL modeled persons (ages 0:120)
rows <- list(); add <- function(arm, block, stat, v) rows[[length(rows) + 1L]] <<- data.table::data.table(arm = arm, block = block, statistic = stat, value = as.numeric(v))
addvec <- function(arm, block, v) for (k in names(v)) add(arm, block, k, v[[k]])
setstats <- function(m26, m19, pids) {                              # R26 - R19 over a set of persons: masses, take-up, crowd-out
  a <- m26[pid %in% pids]; b <- m19[match(a$pid, m19$pid)]; d <- c(UN = sum(a$UN - b$UN), MCD = sum(a$MCD - b$MCD), ESI = sum(a$ESI - b$ESI), PAR = sum(a$PAR - b$PAR), MKT = sum(a$MKT - b$MKT), OFF = sum(a$OFF - b$OFF))
  c(d, persons_m = sum(a$w), takeup_increment = d[["MCD"]] / sum(a$w), CO_priv = -(d[["ESI"]] + d[["PAR"]] + d[["MKT"]] + d[["OFF"]]) / d[["MCD"]], CO_priv_PAR_part = -d[["PAR"]] / d[["MCD"]], CO_priv_ownESI_part = -d[["ESI"]] / d[["MCD"]]) }
ledvec <- function(r) c(net_B = r$ledger$net, ptc_B = r$ledger$ptc, medicaid_regular_B = r$ledger$mcd_regular, medicaid_total_fed_state_B = r$ledger$mcd_total, esi_revenue_gain_B = r$ledger$esi_revenue,
                        fmap_adj_total_B = r$ledger$fmap$adj_total_B, fmap_adj_0_18_B = r$ledger$fmap$adj_0_18_B, fmap_adj_19_25_B = r$ledger$fmap$adj_19_25_B, fmap_new_B = r$ledger$fmap_new, fmap_reclass_B = r$ledger$fmap_reclass)
flowvec <- function(r) if (is.null(r$flows)) NULL else c(r$flows$from_on_plan_m, on_plan_m = r$flows$on_plan_m, par_inflow = r$flows$par_inflow_from_not_on_plan_m)
for (a in arms) {
  A <- a$name; R <- RES[[A]]; r26 <- R$R26; r19 <- R$R19; o19 <- OFF[[a$nmr]]$R19_OFF; ob <- OFF[[a$nmr]]$R19_OFF_mBk
  addvec(A, "levels_R26", covvec(r26$cov)); addvec(A, "levels_R19", covvec(r19$cov)); addvec(A, "base_levels", covvec(r26$cov_base)); addvec(A, "delta_R26", delta(r26)); addvec(A, "delta_R19", delta(r19))
  addvec(A, "increment_19_25", delta(r26) - delta(r19))
  # spillover: the universes DIFFER (R19_OFF holds the 6.05M on-plan nondependents as ESI, unmoved; R19_ON models them): ESI_PLUS_PAR is the comparable ESI line; person counts of both beside
  addvec(A, "spillover_19_25_R19ON_minus_R19OFF__universes_differ", delta(r19) - delta(o19)); addvec(A, "spillover_ALL_AGES_R19ON_minus_R19OFF__universes_differ", delta_all(r19) - delta_all(o19))
  for (rn in c("R19_ON", "R19_OFF")) { r <- if (rn == "R19_ON") r19 else o19; pm <- attr(r$cov, "persons_m"); pa <- attr(r$cov_all, "persons_m")
    add(A, paste0("persons_modeled_19_25_", rn), "singles_m", pm[["singles"]]); add(A, paste0("persons_modeled_19_25_", rn), "families_m", pm[["families"]]); add(A, paste0("persons_modeled_ALL_AGES_", rn), "total_m", pa[["total"]]) }
  mb_all <- delta_all(ob) - delta_all(o19); mb19 <- delta(ob) - delta(o19)
  addvec(A, "mbk_correction_ALL_AGES", mb_all); addvec(A, "mbk_correction_19_25_beside", mb19)
  addvec(A, "full_bill_ALL_AGES_R26_plus_mbk", delta_all(r26) + mb_all); addvec(A, "full_bill_19_25_beside", delta(r26) + mb19)
  addvec(A, "newly_eligible_19_25", setstats(r26$mass, r19$mass, r26$ne_pids)); addvec(A, "already_eligible_19_25_own_line", setstats(r26$mass, r19$mass, r26$elig_pids))
  addvec(A, "flows_R26", flowvec(r26)); addvec(A, "flows_R19", flowvec(r19)); if (!is.null(flowvec(r26))) addvec(A, "flows_increment", flowvec(r26) - flowvec(r19))
  addvec(A, "ledger_R26", ledvec(r26)); addvec(A, "ledger_R19", ledvec(r19)); addvec(A, "ledger_increment", ledvec(r26) - ledvec(r19)); addvec(A, "ledger_R19ON_minus_R19OFF", ledvec(r19) - ledvec(o19))
  addvec(A, "ledger_mbk_correction", ledvec(ob) - ledvec(o19)); addvec(A, "ledger_full_bill", ledvec(r26) + (ledvec(ob) - ledvec(o19)))
  if (A == "H") { for (nm in names(r26$ledger$fmap_sens)) add(A, "fmap_sensitivity_R26", nm, r26$ledger$fmap_sens[[nm]]); for (nm in names(r19$ledger$fmap_sens)) add(A, "fmap_sensitivity_R19", nm, r19$ledger$fmap_sens[[nm]])
                  addvec(A, "newly_eligible_19_25_mcd_by_ledger_group_R26", r26$ledger$fmap$newly_eligible_19_25_mcd_by_group_m) }
  addvec(A, "phi_R26", r26$phi); addvec(A, "phi_R19", r19$phi); addvec(A, "phi_diff_R26_minus_R19", r26$phi - r19$phi)
  add(A, "iteration", "pair_forced_pass2", R$pair_forced); for (k in c("R26", "R19")) { it <- R$iteration_original[[k]]; if (!is.null(it)) for (n in c("par_to_mcd_pass1_m", "par_to_mcd_pass2_m", "rel_move", "adopted")) add(A, paste0("iteration_original_", k), n, it[[n]]) }
  om <- r26$omission; add(A, "omission", "held_parent_non_family_alt_m", om$omission_other_alt_m); add(A, "omission", "held_parent_outside_choice_set_m", om$tally_m[["held_parent_outside_choice_set"]])
  add(A, "omission", "family_members_19_25_keeping_2pct_cost_sharing_m_(mk_oop_1925_TRUE)", r26$family_19_25_keep_2pct_m)
  for (rn in c("R26", "R19")) { r <- if (rn == "R26") r26 else r19; if (!is.null(r$held_newly)) { add(A, paste0("held_newly_eligible_", rn), "total_m", r$held_newly$total_m)
    hn <- r$held_newly$by_age_coverage_m; if (!is.null(hn)) for (ag in rownames(hn)) for (cv in colnames(hn)) add(A, paste0("held_newly_eligible_", rn), paste(ag, cv), hn[ag, cv]) } }
}
# PART (diagnostic only, labeled): R26 with sg_par FALSE minus R19_OFF
o19 <- OFF[["base_cell"]]$R19_OFF; addvec("PART", "increment_19_25_EXCLUDES_8.05M_on_a_parents_plan", delta(PART) - delta(o19)); addvec("PART", "ledger_increment", ledvec(PART) - ledvec(o19))
for (k in names(CONFIG)) add("ALL", "config", k, CONFIG[[k]])
res_long <- data.table::rbindlist(rows)
fwrite(res_long, paste0(stem, "_stats.csv"))
runs <- data.table::rbindlist(lapply(c(unlist(RES, recursive = FALSE), unlist(lapply(OFF, function(x) x), recursive = FALSE), list(PART = PART)), function(r) if (is.list(r) && !is.null(r$label)) data.table::data.table(label = r$label, base = if (is.null(r$base)) NA_character_ else r$base, minutes = if (is.null(r$minutes)) NA_real_ else r$minutes, error = if (is.null(r$error)) NA_character_ else r$error)), fill = TRUE)
fwrite(runs, paste0(stem, "_runs.csv"))
saveRDS(list(date = DATE, git = tryCatch(system("git rev-parse HEAD", intern = TRUE), error = function(e) NA), lambda_rel = MBK_LAMBDA_REL, lambda = LAMBDA, mu_min = MU_MIN, arms = arms, RES = RES, OFF = OFF, PART = PART, HELD = HELD, stats = res_long), paste0(stem, ".rds"))
progress("batch complete; files written:", basename(paste0(stem, c("_stats.csv", "_runs.csv", ".rds", "_held_expected.csv", ".log"))))
