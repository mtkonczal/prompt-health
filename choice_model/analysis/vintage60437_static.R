# =============================================================================
# vintage60437_static.R
# CBO 60437 vintage test, static 2026 (PROMPT v0.1.10, preset d72). Analysis only: no model code change.
# Pre-registered: docs/research/decisions/vintage60437_decisions.md and
# docs/research/preregistrations/vintage60437_expectations.md (commit before running, D28).
#
# Question: given approximations to the inputs CBO had in June 2024 (current-law applicable-percentage
# schedule, benchmark premium level with claims scaled alongside) and with beta/kappa refit to 60437's
# own coverage totals at those inputs, does PROMPT reproduce 60437's held-out entrant composition and cost?
#
# Inputs swapped (the "2024 inputs"):
#   - current-law schedule and ESI affordability threshold = statutory 2014 values x CBO's 2026 index,
#     linear between 60437 Table 1's 2025 (0.9102) and 2034 (9.11 / 9.5) factors: f = 0.915616.
#   - prem_scale = 0.89 (central; band 0.85 and 0.92), spend_scale = prem_scale / 1.1253 (claims scale with
#     premiums, so the R0 target stays meaningful).
# Not swapped (disclosed): 2026 CPS microdata and v4 marketplace calibration (16.6M under 65, CBO Feb 2026
# level), enhanced schedule (statutory, same in both vintages), plan designs, PolicyEngine 2026 tax rules.
#
# Arms: G0 guard (d72 at 2026 inputs reproduces the committed reconciliation); S0 schedule swap only;
# A0 d72 parameters at 2024 inputs (no refit); A1 PRIMARY refit (theta -> R0 1.035, beta -> insured +3.40M,
# kappa -> employer -3.50M) at 2024 inputs; A1b A1 parameters at prem 0.85 and 0.92 (knob band, no refit);
# A2 SECONDARY refit with insured target +3.78M (nine-year reading, D40).
# Coverage convention: ESI-priority primary source, total, all units, band ALL (as the d72 fit).
#
# Run from the repository root (single R process, about 1.5 to 2.5 hours):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/vintage60437_static.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/analysis/aca_ptc_accounting.R")
source("choice_model/analysis/aca_ptc_comparison.R")
el <- function() proc.time()[["elapsed"]] - t00
out_dir <- file.path(root, "results/vintage60437"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
say <- function(...) { s <- paste0(sprintf("[%6.0fs] ", el()), sprintf(...)); cat(s, "\n", sep = ""); cat(s, "\n", sep = "", file = file.path(out_dir, "run_log.txt"), append = TRUE) }
STOP <- function(msg) { writeLines(c(format(Sys.time()), msg), file.path(out_dir, "STOP.txt")); say("STOP: %s", msg); quit(save = "no", status = 1) }
guard <- function(expr) withCallingHandlers(expr, warning = function(w) {
  if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) STOP(paste("warning:", conditionMessage(w)))
  invokeRestart("muffleWarning") })
CAP_S <- 240 * 60
cap <- function() if (el() > CAP_S) STOP("240-minute wall-time cap reached")

# ---- schedules ----
scheds <- applicable_pct_schedules()
F_2026 <- 9.96 / 9.5                                   # index implied by the actual 2026 schedule (Rev. Proc. 2025-25)
F_CBO <- 0.9102 + (9.11 / 9.5 - 0.9102) / 9            # CBO June 2024 path, linear 2025 -> 2034, value for 2026
aca14 <- list(below_pct = 2.0, pct = c(3.0, 4.0, 6.3, 8.05, 9.5, 9.5))   # statutory 2014 schedule (26 USC 36B(b)(3)(A)(i))
sched_cbo <- scheds$current_law_2026
sched_cbo$below_pct <- aca14$below_pct * F_CBO
sched_cbo$pct <- aca14$pct * F_CBO
AFFORD_CBO <- 9.5 * F_CBO
stopifnot(abs(F_CBO - 0.915616) < 1e-5, abs(9.5 * F_CBO - 8.698) < 1e-3)
data.table::fwrite(data.table(fpl = c(0, sched_cbo$fpl), cbo_2024_vintage = c(sched_cbo$below_pct, sched_cbo$pct),
                              actual_2026 = c(scheds$current_law_2026$below_pct, scheds$current_law_2026$pct)), file.path(out_dir, "schedules.csv"))
say("CBO-vintage 2026 schedule (f = %.6f): below 133%% %.3f; %s; affordability %.3f", F_CBO, sched_cbo$below_pct, paste(sprintf("%.3f", sched_cbo$pct), collapse = ", "), AFFORD_CBO)

p_v4 <- readRDS(cm_base_file(root))
D72 <- cm_params("d72")
P0 <- c(beta = D72$beta, theta = D72$un_debt_theta, kappa = D72$offer_kappa)
BOX <- list(beta = c(5e-4, 3e-3), theta = c(0.005, 0.06), kappa = c(5e-5, 8e-4))
in_box <- function(nm, v) { if (!is.finite(v) || v < BOX[[nm]][1] || v > BOX[[nm]][2]) STOP(sprintf("%s = %.6g outside its box [%g, %g]", nm, v, BOX[[nm]][1], BOX[[nm]][2])); v }

# inputs: "2026" (d72 as is), "sched" (CBO schedule only), "2024" (schedule + premium/claims at scale s)
mk_prm <- function(inputs, beta, theta, kappa, s = 0.89) {
  ov <- list(beta = beta, un_debt_theta = theta, offer_kappa = kappa)
  if (inputs %in% c("sched", "2024")) ov$affordability_pct <- AFFORD_CBO
  if (inputs == "2024") { ov$prem_scale <- s; ov$spend_scale <- s / 1.1253 }
  do.call(cm_params, c(list("d72"), ov))
}
sched_of <- function(inputs) if (inputs == "2026") scheds$current_law_2026 else sched_cbo

rows <- list(); ent_rows <- list(); cbo_rows <- list()
flush <- function() {
  data.table::fwrite(data.table::rbindlist(rows, fill = TRUE), file.path(out_dir, "fit_log.csv"))
  if (length(ent_rows)) data.table::fwrite(data.table::rbindlist(ent_rows, fill = TRUE), file.path(out_dir, "entrants_by_band.csv"))
  if (length(cbo_rows)) data.table::fwrite(data.table::rbindlist(cbo_rows, fill = TRUE), file.path(out_dir, "cbo_comparison.csv"))
}
calib <- function(inputs, beta, theta, kappa, s = 0.89) {
  cap(); in_box("beta", beta); in_box("theta", theta); in_box("kappa", kappa)
  prm <- mk_prm(inputs, beta, theta, kappa, s)
  tryCatch(guard(calibrate_baseline(data.table::copy(p_v4), prm, sched_of(inputs))), error = function(e) STOP(paste("calibration error:", conditionMessage(e))))
}
score <- function(bc, arm, step, full = FALSE) {
  cap()
  res <- tryCatch(guard(score_policy(bc, list(label = paste(arm, step), sched_scen = scheds$enhanced, offers = list(mode = "perm")),
                                     include = if (full) c("state", "eval") else character(0))), error = function(e) STOP(paste("score error:", conditionMessage(e))))
  x <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  cp <- stats::setNames(x$change, x$group)
  r <- data.table::data.table(arm = arm, step = step, prem_scale = bc$prm$prem_scale, spend_scale = bc$prm$spend_scale, afford = bc$prm$affordability_pct,
    beta = bc$prm$beta, theta = bc$prm$un_debt_theta, kappa = bc$prm$offer_kappa, R0 = bc$R0,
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
    # fully subsidized share of enhanced-case marketplace enrollees (60437: about 30%) is not in score_policy output; not computed here.
  }
  rows[[length(rows) + 1L]] <<- r; flush(); rm(res); invisible(gc()); r
}

# ---- secant with stop rules (x on the search scale; f(x) returns the residual) ----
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
  say("%s: refit at 2024 inputs, insured target %.2f, employer -3.50, R0 1.035", arm, ins_target)
  cur <- start; last <- NULL
  fit_theta <- function(beta) {
    bcs <- new.env()
    f <- function(th) { bc <- calib("2024", beta, th, cur[["kappa"]]); assign(sprintf("%.12g", th), bc, envir = bcs); bc$R0 - 1.035 }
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
  step <- max(min(-rb0 / 2.0, log(1.25)), -log(1.25))                # prior: insured about 2.0M per unit log beta (d72 Jacobian)
  sb <- secant(eval_beta, lb0, lb0 + step, TOL[["insured"]], 7L, paste(arm, "outer beta"), f0 = rb0, step_cap = log(1.25))
  if (!isTRUE(all.equal(log(cur[["beta"]]), sb$x))) STOP("internal: last outer point is not the solution")
  # confirmation: fresh calibration at the final values, full accounting
  bcF <- calib("2024", cur[["beta"]], cur[["theta"]], cur[["kappa"]])
  cf <- score(bcF, arm, "final", full = TRUE)
  ok <- abs(cf$R0 - 1.035) <= TOL[["R0"]] && abs(cf$insured - ins_target) <= TOL[["insured"]] && abs(cf$employer + 3.50) <= TOL[["employer"]]
  if (!ok) STOP(sprintf("%s confirmation outside tolerance: R0 %.5f insured %.4f employer %.4f", arm, cf$R0, cf$insured, cf$employer))
  say("%s FINAL beta %.6g theta %.6f kappa %.6g | lt400 entrants %.3f, ge400 %.3f (share %.3f), ge400 credit/entrant $%.0f, net federal $%.2fB",
      arm, cur[["beta"]], cur[["theta"]], cur[["kappa"]], cf$lt400_entrants, cf$ge400_entrants, cf$ge400_share, cf$ge400_credit_per, cf$net_federal_B)
  rm(bcF); invisible(gc()); cur
}

# ---- G0: guard (d72 at 2026 inputs reproduces the committed reconciliation) ----
say("G0 guard")
bc <- calib("2026", P0[["beta"]], P0[["theta"]], P0[["kappa"]])
g0 <- score(bc, "G0", "d72_2026_inputs", full = TRUE); rm(bc); invisible(gc())
want <- c(4.15351220231563, 29.0507924588348, 48.5505051706)
got <- c(g0$lt400_entrants, g0$lt400_credit_B, g0$gross_dPTC_B)
if (any(abs(got - want) > 1e-6)) STOP(sprintf("G0 guard failed: got %s", paste(signif(got, 12), collapse = ", ")))
say("G0 passed: insured %.4f employer %.4f ge400 entrants %.3f", g0$insured, g0$employer, g0$ge400_entrants)

# ---- S0: schedule swap only; A0: d72 parameters at 2024 inputs ----
bc <- calib("sched", P0[["beta"]], P0[["theta"]], P0[["kappa"]]); s0 <- score(bc, "S0", "sched_only", full = TRUE); rm(bc); invisible(gc())
say("S0: R0 %.5f insured %.4f employer %.4f lt400 %.3f ge400 %.3f", s0$R0, s0$insured, s0$employer, s0$lt400_entrants, s0$ge400_entrants)
bc <- calib("2024", P0[["beta"]], P0[["theta"]], P0[["kappa"]]); a0 <- score(bc, "A0", "d72_2024_inputs", full = TRUE); rm(bc); invisible(gc())
say("A0: R0 %.5f insured %.4f employer %.4f lt400 %.3f ge400 %.3f", a0$R0, a0$insured, a0$employer, a0$lt400_entrants, a0$ge400_entrants)

# ---- A1 primary refit; A1b knob band ----
A1 <- refit("A1", 3.40, P0)
for (s in c(0.85, 0.92)) {
  bc <- calib("2024", A1[["beta"]], A1[["theta"]], A1[["kappa"]], s = s)
  b <- score(bc, "A1b", sprintf("scale_%.2f", s), full = TRUE); rm(bc); invisible(gc())
  say("A1b scale %.2f: R0 %.5f insured %.4f employer %.4f ge400 share %.3f net federal $%.2fB", s, b$R0, b$insured, b$employer, b$ge400_share, b$net_federal_B)
}
data.table::fwrite(data.table::data.table(arm = "A1", param = names(A1), value = unname(A1), d72 = unname(P0[names(A1)])), file.path(out_dir, "params.csv"))

# ---- A2 secondary refit (insured +3.78M) ----
A2 <- refit("A2", 3.78, A1)
data.table::fwrite(data.table::data.table(arm = c(rep("A1", 3), rep("A2", 3)), param = rep(names(A1), 2), value = c(unname(A1), unname(A2)),
                                          d72 = rep(unname(P0[names(A1)]), 2)), file.path(out_dir, "params.csv"))
say("ALLDONE (%.1f min)", el() / 60)
