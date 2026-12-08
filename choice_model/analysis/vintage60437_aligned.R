# =============================================================================
# vintage60437_aligned.R
# CBO 60437 vintage test, alignment arm (PROMPT v0.1.10, preset d72; uses the default-OFF switch base_align_mkt_u65).
# Pre-registered: docs/research/preregistrations/vintage60437_addendum_2026-12-07_alignment.md (commit before running, D28).
# Same inputs, targets, refit procedure and scoring as vintage60437_static.R (arm A1), plus: the base-year under-65
# marketplace level is raised by CBO's own vintage difference, so the base matches CBO's June 2024 baseline in changes:
#   DELTA = 0.982 x [mean 2027-34 marketplace, CBO June 2024 (60039 extract) - mean 2027-34, CBO February 2026 (62539)]
#   target = L0 + DELTA, where L0 is the unaligned base level under the same counting (modeled + held constant).
# Arms: L0 (unaligned, d72 at 2024 inputs; guard: R0 must equal A0's 1.009408); A3_0 (aligned, d72 parameters, no refit);
# A3 (aligned, refit theta -> R0 1.035, beta -> insured +3.40M, kappa -> employer -3.50M).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/vintage60437_aligned.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/analysis/aca_ptc_accounting.R")
source("choice_model/analysis/aca_ptc_comparison.R")
el <- function() proc.time()[["elapsed"]] - t00
out_dir <- file.path(root, "results/vintage60437/aligned"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
say <- function(...) { s <- paste0(sprintf("[%6.0fs] ", el()), sprintf(...)); cat(s, "\n", sep = ""); cat(s, "\n", sep = "", file = file.path(out_dir, "run_log.txt"), append = TRUE) }
STOP <- function(msg) { writeLines(c(format(Sys.time()), msg), file.path(out_dir, "STOP.txt")); say("STOP: %s", msg); quit(save = "no", status = 1) }
guard <- function(expr) withCallingHandlers(expr, warning = function(w) {
  if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) STOP(paste("warning:", conditionMessage(w)))
  invokeRestart("muffleWarning") })
CAP_S <- 180 * 60
cap <- function() if (el() > CAP_S) STOP("180-minute wall-time cap reached")

# ---- CBO vintage difference in the baseline marketplace ----
j24 <- data.table::fread("references/baselines/2024-06_cbo_60039/cbo_2024-06_marketplace_coverage_and_ptc_outlays.csv")
m24 <- as.numeric(unlist(j24[series == "Subtotal, purchased through marketplaces", as.character(2027:2034), with = FALSE]))
tg <- data.table::fread("targets/coverage_targets_long.csv")[edition_pub == 62539 & preferred == TRUE & age_group == "all_ages" & category == "marketplace_total" & year %in% 2027:2034]
stopifnot(length(m24) == 8, nrow(tg) == 8)
DELTA <- 0.982 * (mean(m24) - mean(tg$value))
say("CBO marketplace 2027-34 mean: June 2024 %.3fM, Feb 2026 %.3fM; under-65 DELTA = %+.3fM", mean(m24), mean(tg$value), DELTA)

# ---- inputs (identical to vintage60437_static.R) ----
scheds <- applicable_pct_schedules()
F_CBO <- 0.9102 + (9.11 / 9.5 - 0.9102) / 9
sched_cbo <- scheds$current_law_2026
sched_cbo$below_pct <- 2.0 * F_CBO; sched_cbo$pct <- c(3.0, 4.0, 6.3, 8.05, 9.5, 9.5) * F_CBO
AFFORD_CBO <- 9.5 * F_CBO
stopifnot(abs(F_CBO - 0.915616) < 1e-5)
p_v4 <- readRDS(cm_base_file(root))
D72 <- cm_params("d72")
P0 <- c(beta = D72$beta, theta = D72$un_debt_theta, kappa = D72$offer_kappa)
BOX <- list(beta = c(5e-4, 3e-3), theta = c(0.005, 0.06), kappa = c(5e-5, 8e-4))
in_box <- function(nm, v) { if (!is.finite(v) || v < BOX[[nm]][1] || v > BOX[[nm]][2]) STOP(sprintf("%s = %.6g outside its box [%g, %g]", nm, v, BOX[[nm]][1], BOX[[nm]][2])); v }
TARGET <- NA_real_
calib <- function(beta, theta, kappa, align = TRUE) {
  cap(); in_box("beta", beta); in_box("theta", theta); in_box("kappa", kappa)
  prm <- cm_params("d72", beta = beta, un_debt_theta = theta, offer_kappa = kappa, affordability_pct = AFFORD_CBO,
                   prem_scale = 0.89, spend_scale = 0.89 / 1.1253, base_align_mkt_u65 = if (align) TARGET else NA_real_)
  tryCatch(guard(calibrate_baseline(data.table::copy(p_v4), prm, sched_cbo)), error = function(e) STOP(paste("calibration error:", conditionMessage(e))))
}
mkt_level <- function(bc) proj_modeled(bc$base_eval)[["MKT"]] + proj_held(bc$S, bc$F)[["MKT"]]
# Base levels under 65 by group (modeled + held constant), with singles' and families' modeled MKT separately (source decomposition).
base_levels <- function(bc) {
  e <- bc$base_eval; h <- proj_held(bc$S, bc$F)
  g <- c("ESI", "MCD", "MKT", "OFF", "UN")
  lv <- proj_modeled(e)[g] + h[g]
  c(lv, MKT_singles = sum(e$s_enr[group == "MKT", predicted]), MKT_families = sum(e$f_enr[group == "MKT", predicted]))
}
decomp <- list()
add_decomp <- function(label, bc_un, bc_al) {
  a <- base_levels(bc_un); b <- base_levels(bc_al)
  d <- data.table::data.table(label = label, item = names(a), unaligned = unname(a), aligned = unname(b), change = unname(b - a))
  decomp[[length(decomp) + 1L]] <<- d
  data.table::fwrite(data.table::rbindlist(decomp), file.path(out_dir, "base_decomposition.csv"))
  dm <- d[item == "MKT", change]; doff <- -d[item == "OFF", change]
  say("%s base decomposition (M): MKT %+.3f (singles %+.3f, families %+.3f); from OFF %.3f, UN %.3f, ESI %.3f, MCD %.3f; OFF share of MKT gain %.2f",
      label, dm, d[item == "MKT_singles", change], d[item == "MKT_families", change], doff, -d[item == "UN", change], -d[item == "ESI", change], -d[item == "MCD", change], doff / dm)
}

rows <- list(); ent_rows <- list(); cbo_rows <- list()
flush <- function() {
  data.table::fwrite(data.table::rbindlist(rows, fill = TRUE), file.path(out_dir, "fit_log.csv"))
  if (length(ent_rows)) data.table::fwrite(data.table::rbindlist(ent_rows, fill = TRUE), file.path(out_dir, "entrants_by_band.csv"))
  if (length(cbo_rows)) data.table::fwrite(data.table::rbindlist(cbo_rows, fill = TRUE), file.path(out_dir, "cbo_comparison.csv"))
}
score <- function(bc, arm, step, full = FALSE) {
  cap()
  res <- tryCatch(guard(score_policy(bc, list(label = paste(arm, step), sched_scen = scheds$enhanced, offers = list(mode = "perm")),
                                     include = if (full) c("state", "eval") else character(0))), error = function(e) STOP(paste("score error:", conditionMessage(e))))
  x <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  cp <- stats::setNames(x$change, x$group)
  al <- bc$align
  r <- data.table::data.table(arm = arm, step = step, beta = bc$prm$beta, theta = bc$prm$un_debt_theta, kappa = bc$prm$offer_kappa, R0 = bc$R0,
    base_mkt_u65 = mkt_level(bc), align_c = if (is.null(al)) NA_real_ else al$c,
    insured = -cp[["UN"]], employer = cp[["ESI"]], dMKT = cp[["MKT"]], dMCD = cp[["MCD"]], dOFF = cp[["OFF"]],
    offers_lost = res$offers$offers_lost_m, dphi_pct = res$premiums$bench_pct,
    gross_dPTC_B = res$ptc$full$change_B, net_federal_B = res$ledger$net_change_B, t = el())
  if (full) {
    acc <- aca_ptc_accounting(bc, res, scheds$enhanced)
    ent <- data.table::as.data.table(acc$entrants_cbo)
    ent_rows[[length(ent_rows) + 1L]] <<- cbind(data.table::data.table(arm = arm, step = step), ent)
    cbo <- data.table::as.data.table(aca_ptc_cbo_comparison(ent[, .(band = fpl_band, entrants_M = positive_mkt_gain_m, entrant_ptc_B = proportional_ptc_B)],
                                                            res$ptc$full$change_B))
    cbo_rows[[length(cbo_rows) + 1L]] <<- cbind(data.table::data.table(arm = arm, step = step), cbo)
    lt <- ent[fpl_band == "lt400"]; ge <- ent[fpl_band != "lt400"]
    r[, `:=`(lt400_entrants = lt$positive_mkt_gain_m, lt400_credit_B = lt$proportional_ptc_B,
             ge400_entrants = sum(ge$positive_mkt_gain_m), ge400_credit_B = sum(ge$proportional_ptc_B))]
    r[, `:=`(ge400_share = ge400_entrants / (ge400_entrants + lt400_entrants),
             lt400_credit_per = 1000 * lt400_credit_B / lt400_entrants, ge400_credit_per = 1000 * ge400_credit_B / ge400_entrants)]
  }
  rows[[length(rows) + 1L]] <<- r; flush(); rm(res); invisible(gc()); r
}
secant <- function(f, x0, x1, tol, budget, label, f0 = NULL, step_cap = Inf) {
  if (is.null(f0)) f0 <- f(x0)
  n <- 1L
  if (abs(f0) <= tol) return(list(x = x0, r = f0, n = n))
  wrong <- 0L
  repeat {
    if (n >= budget) STOP(sprintf("%s: budget %d exhausted (last x %.6g, residual %.4g)", label, budget, x1, f0))
    f1 <- f(x1); n <- n + 1L
    if (abs(f1) <= tol) return(list(x = x1, r = f1, n = n))
    wrong <- if (abs(f1) > abs(f0)) wrong + 1L else 0L
    if (wrong >= 2L) STOP(sprintf("%s: two successive secant steps of the wrong sign", label))
    if (f1 == f0) STOP(sprintf("%s: flat response", label))
    x2 <- x1 - f1 * (x1 - x0) / (f1 - f0); x2 <- x1 + max(min(x2 - x1, step_cap), -step_cap)
    x0 <- x1; f0 <- f1; x1 <- x2
  }
}
TOL <- c(R0 = 2e-4, insured = 0.02, employer = 0.01)
refit <- function(arm, ins_target, start) {
  say("%s: refit at 2024 inputs with aligned base (target %.3fM), insured %.2f, employer -3.50, R0 1.035", arm, TARGET, ins_target)
  cur <- start; last <- NULL
  fit_theta <- function(beta) {
    bcs <- new.env()
    f <- function(th) { bc <- calib(beta, th, cur[["kappa"]]); assign(sprintf("%.12g", th), bc, envir = bcs); bc$R0 - 1.035 }
    r0 <- f(cur[["theta"]])
    s <- secant(f, cur[["theta"]], cur[["theta"]] - r0 / 1.69, TOL[["R0"]], 6L, sprintf("%s theta | beta %.4g", arm, beta), f0 = r0)
    list(theta = s$x, bc = get(sprintf("%.12g", s$x), envir = bcs))
  }
  fit_kappa <- function(bc) {
    f <- function(lk) { b2 <- bc; b2$prm$offer_kappa <- in_box("kappa", exp(lk)); last <<- score(b2, arm, "search"); last$employer + 3.50 }
    e0 <- f(log(cur[["kappa"]]))
    s <- secant(f, log(cur[["kappa"]]), log(cur[["kappa"]]) - e0 / -2.43, TOL[["employer"]], 8L, sprintf("%s kappa", arm), f0 = e0)
    if (!isTRUE(all.equal(last$kappa, exp(s$x)))) STOP("internal: last scored kappa is not the solution")
    exp(s$x)
  }
  eval_beta <- function(lb) {
    beta <- in_box("beta", exp(lb)); a <- fit_theta(beta); cur[["theta"]] <<- a$theta; cur[["beta"]] <<- beta
    cur[["kappa"]] <<- fit_kappa(a$bc)
    say("  beta %.6g theta %.6f kappa %.6g: R0 %.5f insured %.4f employer %.4f", beta, cur[["theta"]], cur[["kappa"]], last$R0, last$insured, last$employer)
    last$insured - ins_target
  }
  lb0 <- log(cur[["beta"]]); rb0 <- eval_beta(lb0)
  step <- max(min(-rb0 / 2.0, log(1.25)), -log(1.25))
  sb <- secant(eval_beta, lb0, lb0 + step, TOL[["insured"]], 7L, paste(arm, "outer beta"), f0 = rb0, step_cap = log(1.25))
  if (!isTRUE(all.equal(log(cur[["beta"]]), sb$x))) STOP("internal: last outer point is not the solution")
  bcF <- calib(cur[["beta"]], cur[["theta"]], cur[["kappa"]])
  cf <- score(bcF, arm, "final", full = TRUE)
  ok <- abs(cf$R0 - 1.035) <= TOL[["R0"]] && abs(cf$insured - ins_target) <= TOL[["insured"]] && abs(cf$employer + 3.50) <= TOL[["employer"]]
  if (!ok) STOP(sprintf("%s confirmation outside tolerance: R0 %.5f insured %.4f employer %.4f", arm, cf$R0, cf$insured, cf$employer))
  say("%s FINAL beta %.6g theta %.6f kappa %.6g | base MKT %.3f | lt400 entrants %.3f, ge400 %.3f (share %.3f), ge400 credit/entrant $%.0f, net federal $%.2fB",
      arm, cur[["beta"]], cur[["theta"]], cur[["kappa"]], cf$base_mkt_u65, cf$lt400_entrants, cf$ge400_entrants, cf$ge400_share, cf$ge400_credit_per, cf$net_federal_B)
  cur
}

# ---- L0: unaligned (guard against A0 of vintage60437_static.R) ----
bc <- calib(P0[["beta"]], P0[["theta"]], P0[["kappa"]], align = FALSE)
if (abs(bc$R0 - 1.009408) > 1e-5) STOP(sprintf("L0 guard: R0 %.6f differs from A0's 1.009408", bc$R0))
L0 <- mkt_level(bc); TARGET <- L0 + DELTA
say("L0 guard passed (R0 %.6f). Unaligned base MKT under 65 %.3fM; aligned target %.3fM", bc$R0, L0, TARGET)
bc_un <- bc; rm(bc); invisible(gc())

# ---- A3_0: aligned, d72 parameters, no refit ----
bc <- calib(P0[["beta"]], P0[["theta"]], P0[["kappa"]])
add_decomp("A3_0 (d72 parameters)", bc_un, bc); rm(bc_un)
a30 <- score(bc, "A3_0", "aligned_d72", full = TRUE); rm(bc); invisible(gc())
say("A3_0: c %.2f base MKT %.3f R0 %.5f insured %.4f employer %.4f lt400 %.3f ge400 %.3f (share %.3f) ge400 credit $%.0f",
    a30$align_c, a30$base_mkt_u65, a30$R0, a30$insured, a30$employer, a30$lt400_entrants, a30$ge400_entrants, a30$ge400_share, a30$ge400_credit_per)

# ---- A3: aligned refit (start at A1's solution) ----
A1 <- data.table::fread("results/vintage60437/params.csv")[arm == "A1"]
start <- stats::setNames(A1$value, A1$param)[c("beta", "theta", "kappa")]
A3 <- refit("A3", 3.40, start)
# Source decomposition at A3's final parameters: unaligned vs aligned base (registered rule: OFF share of the MKT gain > 0.5
# means a one-constant alignment does not represent CBO's 2024 base, and the dissent is reported as untestable this way).
bu <- calib(A3[["beta"]], A3[["theta"]], A3[["kappa"]], align = FALSE); ba <- calib(A3[["beta"]], A3[["theta"]], A3[["kappa"]])
say("A3 final parameters: unaligned base MKT %.3fM (L0 at d72 parameters %.3fM)", mkt_level(bu), L0)
add_decomp("A3 (final parameters)", bu, ba); rm(bu, ba); invisible(gc())
data.table::fwrite(data.table::data.table(arm = "A3", param = names(A3), value = unname(A3), d72 = unname(P0[names(A3)]),
                                          target_mkt_u65 = TARGET, L0 = L0, delta = DELTA), file.path(out_dir, "params.csv"))
say("ALLDONE (%.1f min)", el() / 60)
