# =============================================================================
# Pinned to pre-D72 preset (D72, 2026-12-06): every cm_params() call here already names "s14" (the frozen pre-D72 preset); no change needed.
# fit_d72_member.R   (D72 joint refit under per-member family tier constants; pre-registration
# docs/research/preregistrations/d72_member_joint_refit_prereg.md, commit 27adb67). Analysis only: no model code change.
# Base v4, cm_params("s14", fam_tau_scale = "member", beta, un_debt_theta, offer_kappa, offer_kappa_temp); current-law 2026
# base, enhanced schedule; offers "perm" (permanent kappa) and "temp" (temporary kappa), as D17/D19.
# Targets (prereg section 1): R0 = 1.035 (+/- 2e-4) by theta; insured = -dUN (ESI priority, total, all units, band ALL;
# permanent offers on) = +3.40M (+/- 0.02M) by beta; employer = dESI (same convention, permanent) = -3.50M (+/- 0.01M) by
# offer_kappa; temporary employer = -2.10M (+/- 0.01M) by offer_kappa_temp. Held out: S.3385 insured +4.0M (temp), 60437
# marketplace +6.9M, Medicaid +0.5M, outside -0.5M, benchmark premium -7.6% (61734), dPTC.
# Procedure (prereg section 2):
#   0. reproduction (1e-6): "hiu" at D19 values = Step 2c S E1; "member" at D19 values = Step 2c member E1.
#   1. nested secant: inner A theta | beta -> R0 (budget 6 calibrations); inner B log kappa | beta, theta -> employer (budget 8
#      scores); outer log beta -> insured (steps capped at 10 percent, budget 5 outer points); then log kappa_temp -> temp employer (8).
#   2. confirmation: fresh calibration at the final four values; all four targets within tolerance.
#   3. identification: forward-difference Jacobian of (R0, insured, employer) w.r.t. (theta, log beta, log kappa) at the final point,
#      condition number; R0 sensitivity to beta; if insured moves < 0.3M per 10 percent beta, the beta interval keeping insured within
#      0.05M (partial, theta and kappa fixed; and total, theta and kappa re-solved to hold R0 and employer, from the Jacobian).
# Stop rules: non-convergence or a convergence / NaN / bracket warning; a parameter outside its box; two successive secant steps of the
# wrong sign; budget exhausted (best point and gap reported); 90-minute wall-time cap. Every stop writes the log and STOP.txt.
# kappa searches reuse the calibrated base (kappa enters only the scenario: score_policy reads base_cal$prm$offer_kappa / _temp).
# Outputs: results/d72_refit_2026-12/{fit_log.csv, repro.csv, confirmation.csv, jacobian.csv, identification.csv, summary.csv, STOP.txt}
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/fit_d72_member.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
el <- function() proc.time()[["elapsed"]] - t00
out_dir <- file.path(root, "results/d72_refit_2026-12"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
say <- function(...) { s <- paste0(sprintf("[%6.0fs] ", el()), sprintf(...)); cat(s, "\n", sep = ""); cat(s, "\n", sep = "", file = file.path(out_dir, "run_log.txt"), append = TRUE) }
for (e in parse(file.path(root, "choice_model/analysis/run_step2b_oep_trim_decomp.R")))
  if (is.call(e) && identical(e[[1]], as.name("<-")) && as.character(e[[2]]) %in% c("fpl400_decomp", "cov_all_esi")) eval(e, globalenv())

scheds <- applicable_pct_schedules(); sched_cl <- scheds$current_law_2026; sched_enh <- scheds$enhanced
p_v4 <- readRDS(cm_base_file(root))
TGT <- c(R0 = 1.035, insured = 3.40, employer = -3.50, employer_temp = -2.10)
TOL <- c(R0 = 2e-4, insured = 0.02, employer = 0.01, employer_temp = 0.01)
BOX <- list(beta = c(7e-4, 1.4e-3), theta = c(0.005, 0.06), kappa = c(5e-5, 5e-4), kappa_temp = c(2e-5, 3e-4))
D19 <- c(beta = 1.05e-3, theta = 0.030, kappa = 2.45e-4, kappa_temp = 9.75e-5)
CAP_S <- 90 * 60
log_rows <- list()
flush_log <- function() data.table::fwrite(data.table::rbindlist(log_rows, fill = TRUE), file.path(out_dir, "fit_log.csv"))
STOP <- function(msg) {
  flush_log(); writeLines(c(format(Sys.time()), msg), file.path(out_dir, "STOP.txt")); say("STOP: %s", msg)
  quit(save = "no", status = 1)
}
guard <- function(expr) withCallingHandlers(expr, warning = function(w) {
  if (grepl("converge|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) STOP(paste("warning:", conditionMessage(w)))
  invokeRestart("muffleWarning") })
in_box <- function(nm, v) { if (!is.finite(v) || v < BOX[[nm]][1] || v > BOX[[nm]][2]) STOP(sprintf("%s = %.6g outside its box [%g, %g]", nm, v, BOX[[nm]][1], BOX[[nm]][2])); v }
cap <- function() if (el() > CAP_S) STOP("90-minute wall-time cap reached")

# ---- evaluation primitives ----
calib <- function(beta, theta, scale = "member", kappa = D19[["kappa"]], kappa_temp = D19[["kappa_temp"]]) {
  cap(); in_box("beta", beta); in_box("theta", theta)
  prm <- cm_params("s14", fam_tau_scale = scale, beta = beta, un_debt_theta = theta, offer_kappa = kappa, offer_kappa_temp = kappa_temp)
  t1 <- el(); bc <- tryCatch(guard(calibrate_baseline(data.table::copy(p_v4), prm, sched_cl)), error = function(e) STOP(paste("calibration error:", conditionMessage(e))))
  log_rows[[length(log_rows) + 1L]] <<- data.table::data.table(step = "calib", scale = scale, beta = beta, theta = theta, R0 = bc$R0, seconds = el() - t1)
  flush_log(); bc
}
score <- function(bc, mode, kappa, step, full = FALSE) {
  cap(); in_box(if (mode == "perm") "kappa" else "kappa_temp", kappa)
  b2 <- bc; if (mode == "perm") b2$prm$offer_kappa <- kappa else b2$prm$offer_kappa_temp <- kappa
  t1 <- el()
  res <- tryCatch(guard(score_policy(b2, list(label = paste("d72", step), sched_scen = sched_enh, offers = list(mode = mode)), include = if (full) c("state", "eval") else character(0))),
                  error = function(e) STOP(paste("score error:", conditionMessage(e))))
  cp <- cov_all_esi(res)
  r <- data.table::data.table(step = step, mode = mode, scale = fm_tau_scale_of(bc$F$cal), beta = bc$prm$beta, theta = bc$prm$un_debt_theta, kappa = kappa, R0 = bc$R0,
    insured = -cp[["UN"]], employer = cp[["ESI"]], dMKT = cp[["MKT"]], dMCD = cp[["MCD"]], dOFF = cp[["OFF"]], offers_lost = res$offers$offers_lost_m,
    dphi_pct = res$premiums$bench_pct, net_federal_B = res$ledger$net_change_B, seconds = el() - t1)
  if (full) {
    dec <- fpl400_decomp(bc, res, sched_enh); r[, `:=`(dPTC_B = dec$dPTC_B, dMKT_ge400 = dec$dMKT_ge400_m)]
    ca <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "ALL"]
    r[, dMCD_any_source := if ("MCD" %in% ca$group) ca[group == "MCD", change][1] else NA_real_]
  }
  log_rows[[length(log_rows) + 1L]] <<- r; flush_log(); rm(res); invisible(gc()); r
}

# ---- 1-D secant with stop rules (x on the search scale; f(x) returns the residual) ----
secant <- function(f, x0, x1, tol, budget, label) {
  f0 <- f(x0); n <- 1L; best <- list(x = x0, r = f0)
  if (abs(f0) <= tol) return(list(x = x0, r = f0, n = n))
  wrong <- 0L; xs <- c(x0); rs <- c(f0)
  repeat {
    if (n >= budget) STOP(sprintf("%s: budget %d exhausted; best x %.6g with residual %.4g", label, budget, best$x, best$r))
    f1 <- f(x1); n <- n + 1L
    if (abs(f1) < abs(best$r)) best <- list(x = x1, r = f1)
    if (abs(f1) <= tol) return(list(x = x1, r = f1, n = n))
    wrong <- if (abs(f1) > abs(f0)) wrong + 1L else 0L          # a step that moved the residual away from zero
    if (wrong >= 2L) STOP(sprintf("%s: two successive secant steps of the wrong sign (x %.6g -> %.6g, residual %.4g -> %.4g)", label, x0, x1, f0, f1))
    if (f1 == f0) STOP(sprintf("%s: flat response (residual %.4g at two points)", label, f1))
    x2 <- x1 - f1 * (x1 - x0) / (f1 - f0); x0 <- x1; f0 <- f1; x1 <- x2
  }
}

# inner A: theta | beta -> R0 (returns the calibrated base at the solution; prior slope dR0/dtheta about 2, D19)
cache <- new.env()
fit_theta <- function(beta, theta0) {
  f <- function(th) { bc <- calib(beta, th); assign(sprintf("%.10g", th), bc, envir = cache); bc$R0 - TGT[["R0"]] }
  r0 <- f(theta0); if (abs(r0) <= TOL[["R0"]]) return(list(theta = theta0, bc = get(sprintf("%.10g", theta0), envir = cache), n = 1L))
  th1 <- theta0 - r0 / 2.0
  s <- secant(function(th) if (identical(th, theta0)) r0 else f(th), theta0, th1, TOL[["R0"]], 6L, sprintf("theta | beta %.4g", beta))
  bc <- get(sprintf("%.10g", s$x), envir = cache); rm(list = ls(cache), envir = cache)
  say("  theta | beta %.5g: theta %.6f, R0 %.5f (%d calibrations)", beta, s$x, bc$R0, s$n)
  list(theta = s$x, bc = bc, n = s$n)
}
# inner B / temp: log kappa -> employer (prior: employer about a + b kappa with a about -1.0, D17 table)
fit_kappa <- function(bc, k0, mode, target, label) {
  last <- NULL
  f <- function(lk) { r <- score(bc, mode, exp(lk), label); last <<- r; r$employer - target }
  e0 <- f(log(k0)); if (abs(e0) <= TOL[[if (mode == "perm") "employer" else "employer_temp"]]) return(list(kappa = k0, row = last, n = 1L))
  k1 <- k0 * (target + 1.0) / (e0 + target + 1.0)                 # e0 is the residual; employer(k0) = e0 + target
  r_k0 <- e0
  s <- secant(function(lk) if (identical(lk, log(k0))) r_k0 else f(lk), log(k0), log(k1), TOL[[if (mode == "perm") "employer" else "employer_temp"]], 8L, label)
  row <- last                                                      # secant returns at the last point it evaluated
  if (!isTRUE(all.equal(row$kappa, exp(s$x)))) STOP(sprintf("%s: internal, last scored kappa is not the solution", label))
  say("  %s: kappa %.5g, employer %.4f, insured %.4f, offers lost %.3f (%d scores)", label, exp(s$x), row$employer, row$insured, row$offers_lost, s$n)
  list(kappa = exp(s$x), row = row, n = s$n)
}

# ---- 0. reproduction ----
say("0. reproduction vs Step 2c E1 (1e-6)")
s2c <- data.table::fread(file.path(root, "results/step2c_family_tau_2026-12/step2c_scorecard.csv"))[run == "E1"]
rep_rows <- list()
for (sp in c("S", "member")) {
  bc <- calib(D19[["beta"]], D19[["theta"]], scale = if (sp == "S") "hiu" else "member")
  r <- score(bc, "perm", D19[["kappa"]], paste0("repro_", sp), full = TRUE)
  ref <- s2c[spec == sp]
  cmp <- c(R0 = abs(r$R0 - ref$R0), dUN = abs(-r$insured - ref$dUN_perm_m), dESI = abs(r$employer - ref$dESI_perm_m), dMKT = abs(r$dMKT - ref$dMKT_perm_m),
           dMCD = abs(r$dMCD - ref$dMCD_perm_m), dOFF = abs(r$dOFF - ref$dOFF_perm_m), offers = abs(r$offers_lost - ref$offers_lost_perm_m),
           dphi = abs(r$dphi_pct - ref$dphi_perm_pct), dPTC = abs(r$dPTC_B - ref$dPTC_B), net = abs(r$net_federal_B - ref$net_federal_B))
  rep_rows[[sp]] <- data.table::data.table(spec = sp, stat = names(cmp), abs_diff = unname(cmp))
  say("  %s: max |diff| %.3g (%s); R0 %.5f insured %.4f employer %.4f offers lost %.4f", sp, max(cmp), names(cmp)[which.max(cmp)], r$R0, r$insured, r$employer, r$offers_lost)
  data.table::fwrite(data.table::rbindlist(rep_rows), file.path(out_dir, "repro.csv"))
  if (!(max(cmp) <= 1e-6)) STOP(sprintf("reproduction failed for %s (max |diff| %.3g, %s)", sp, max(cmp), names(cmp)[which.max(cmp)]))
  rm(bc); invisible(gc())
}

# ---- 1. nested search ----
say("1. nested secant search")
outer <- list()
theta_cur <- D19[["theta"]]; kappa_cur <- D19[["kappa"]] * 3.5 / 4.70
eval_beta <- function(lb) {
  beta <- exp(lb); say(" outer: beta %.6g", beta)
  a <- fit_theta(beta, theta_cur); theta_cur <<- a$theta
  b <- fit_kappa(a$bc, kappa_cur, "perm", TGT[["employer"]], sprintf("kappa | beta %.4g", beta)); kappa_cur <<- b$kappa
  outer[[length(outer) + 1L]] <<- list(beta = beta, theta = a$theta, kappa = b$kappa, row = b$row, bc = a$bc)
  if (length(outer) > 1L) outer[[length(outer) - 1L]]$bc <<- NULL          # keep only the latest base in memory
  b$row$insured - TGT[["insured"]]
}
lb0 <- log(D19[["beta"]])
r_b0 <- eval_beta(lb0)
if (abs(r_b0) <= TOL[["insured"]]) { sol_b <- lb0 } else {
  step <- max(min(r_b0 * -1 / 1.5, log(1.10)), -log(1.10))      # prior: insured about 1.5M per unit log beta (D17 grid); capped at 10 percent
  lb1 <- lb0 + step
  capped_secant <- function(f, x0, x1, tol, budget, label) {   # secant with the outer step capped at 10 percent in beta
    f0 <- r_b0; n <- 1L; wrong <- 0L
    repeat {
      if (n >= budget) STOP(sprintf("%s: budget %d exhausted; last beta %.6g residual %.4g", label, budget, exp(x0), f0))
      f1 <- f(x1); n <- n + 1L
      if (abs(f1) <= tol) return(list(x = x1, r = f1, n = n))
      wrong <- if (abs(f1) > abs(f0)) wrong + 1L else 0L
      if (wrong >= 2L) STOP(sprintf("%s: two successive secant steps of the wrong sign", label))
      if (f1 == f0) STOP(sprintf("%s: flat response", label))
      x2 <- x1 - f1 * (x1 - x0) / (f1 - f0); x2 <- x1 + max(min(x2 - x1, log(1.10)), -log(1.10))
      x0 <- x1; f0 <- f1; x1 <- x2
    }
  }
  sb <- capped_secant(eval_beta, lb0, lb1, TOL[["insured"]], 5L, "outer beta")
  sol_b <- sb$x
}
fin <- outer[[length(outer)]]
if (!isTRUE(all.equal(log(fin$beta), sol_b))) STOP("internal: the last outer point is not the solution")
say(" perm solution: beta %.6g theta %.6f kappa %.6g; R0 %.5f insured %.4f employer %.4f", fin$beta, fin$theta, fin$kappa, fin$bc$R0, fin$row$insured, fin$row$employer)
tk <- fit_kappa(fin$bc, D19[["kappa_temp"]] * fin$kappa / D19[["kappa"]], "temp", TGT[["employer_temp"]], "kappa_temp")
FINAL <- c(beta = fin$beta, theta = fin$theta, kappa = fin$kappa, kappa_temp = tk$kappa)
rm(outer); invisible(gc())

# ---- 2. confirmation: fresh calibration, all four targets ----
say("2. confirmation at beta %.6g theta %.6f kappa %.6g kappa_temp %.6g", FINAL[["beta"]], FINAL[["theta"]], FINAL[["kappa"]], FINAL[["kappa_temp"]])
bcF <- calib(FINAL[["beta"]], FINAL[["theta"]], kappa = FINAL[["kappa"]], kappa_temp = FINAL[["kappa_temp"]])
if (!identical(bcF$prm$offer_kappa, FINAL[["kappa"]]) || !identical(bcF$prm$offer_kappa_temp, FINAL[["kappa_temp"]])) STOP("internal: confirmation prm")
cP <- score(bcF, "perm", FINAL[["kappa"]], "confirm_perm", full = TRUE)
cT <- score(bcF, "temp", FINAL[["kappa_temp"]], "confirm_temp", full = TRUE)
conf <- data.table::data.table(target = names(TGT), value = c(bcF$R0, cP$insured, cP$employer, cT$employer), target_value = unname(TGT), tol = unname(TOL))
conf[, `:=`(gap = value - target_value, pass = abs(value - target_value) <= tol)]
data.table::fwrite(conf, file.path(out_dir, "confirmation.csv"))
data.table::fwrite(rbind(cP, cT, fill = TRUE), file.path(out_dir, "confirmation_scorecard.csv"))
say(" confirmation: %s", paste(sprintf("%s %.5f (%s)", conf$target, conf$value, ifelse(conf$pass, "ok", "MISS")), collapse = "; "))
if (!all(conf$pass)) STOP("confirmation: a target is outside its tolerance")

# ---- 3. identification: forward-difference Jacobian at the final point ----
say("3. Jacobian (forward differences: theta + 0.001, log beta + 0.05, log kappa + 0.05)")
base_v <- c(R0 = bcF$R0, insured = cP$insured, employer = cP$employer)
h <- c(theta = 0.001, logbeta = 0.05, logkappa = 0.05)
bth <- calib(FINAL[["beta"]], FINAL[["theta"]] + h[["theta"]]); sth <- score(bth, "perm", FINAL[["kappa"]], "jac_theta"); rm(bth); invisible(gc())
bbe <- calib(FINAL[["beta"]] * exp(h[["logbeta"]]), FINAL[["theta"]]); sbe <- score(bbe, "perm", FINAL[["kappa"]], "jac_beta"); rm(bbe); invisible(gc())
ska <- score(bcF, "perm", FINAL[["kappa"]] * exp(h[["logkappa"]]), "jac_kappa")
v_of <- function(s) c(R0 = s$R0, insured = s$insured, employer = s$employer)
J <- cbind(theta = (v_of(sth) - base_v) / h[["theta"]], logbeta = (v_of(sbe) - base_v) / h[["logbeta"]], logkappa = (v_of(ska) - base_v) / h[["logkappa"]])
Js <- J / TOL[c("R0", "insured", "employer")]                       # rows scaled by the target tolerances
jac <- data.table::data.table(output = rownames(J), d_dtheta = J[, "theta"], d_dlogbeta = J[, "logbeta"], d_dlogkappa = J[, "logkappa"])
data.table::fwrite(jac, file.path(out_dir, "jacobian.csv"))
cond_raw <- kappa(J, exact = TRUE); cond_scaled <- kappa(Js, exact = TRUE)
ins_per10 <- J["insured", "logbeta"] * log(1.10)
# total derivative of insured w.r.t. log beta with theta and log kappa re-solved to hold R0 and employer
A <- J[c("R0", "employer"), c("theta", "logkappa")]; bvec <- J[c("R0", "employer"), "logbeta"]
dz <- -solve(A, bvec); ins_total <- J["insured", "logbeta"] + sum(J["insured", c("theta", "logkappa")] * dz)
weak <- abs(ins_per10) < 0.3
iv_partial <- FINAL[["beta"]] * exp(c(-1, 1) * 0.05 / abs(J["insured", "logbeta"]))
iv_total <- FINAL[["beta"]] * exp(c(-1, 1) * 0.05 / abs(ins_total))
idn <- data.table::data.table(item = c("cond_raw", "cond_scaled_by_tolerance", "dR0_per_10pct_beta", "dinsured_per_10pct_beta_partial", "dinsured_per_10pct_beta_total",
                                       "dtheta_dlogbeta_to_hold_R0_employer", "dlogkappa_dlogbeta_to_hold_R0_employer", "beta_weakly_identified",
                                       "beta_lo_partial", "beta_hi_partial", "beta_lo_total", "beta_hi_total"),
  value = c(cond_raw, cond_scaled, J["R0", "logbeta"] * log(1.10), ins_per10, ins_total * log(1.10), dz[["theta"]], dz[["logkappa"]], as.numeric(weak),
            iv_partial[1], iv_partial[2], iv_total[1], iv_total[2]))
data.table::fwrite(idn, file.path(out_dir, "identification.csv"))
say(" Jacobian:\n%s", paste(capture.output(print(round(J, 5))), collapse = "\n"))
say(" condition number %.3g (raw), %.3g (scaled by tolerances); dR0 per 10%% beta %.5f; insured per 10%% beta %.4fM partial, %.4fM total (%s)",
    cond_raw, cond_scaled, J["R0", "logbeta"] * log(1.10), ins_per10, ins_total * log(1.10), if (weak) "WEAK: interval reported" else "identified")
if (weak) say(" beta interval keeping insured within 0.05M: partial [%.4g, %.4g], total [%.4g, %.4g]", iv_partial[1], iv_partial[2], iv_total[1], iv_total[2])

summ <- data.table::data.table(param = names(FINAL), d19 = unname(D19[names(FINAL)]), d72 = unname(FINAL),
  prereg_lo = c(0.95e-3, 0.022, 1.6e-4, 6.0e-5), prereg_hi = c(1.08e-3, 0.028, 1.9e-4, 8.0e-5))
summ[, in_prereg_range := d72 >= prereg_lo & d72 <= prereg_hi]
data.table::fwrite(summ, file.path(out_dir, "summary.csv"))
print(summ); print(conf); print(rbind(cP, cT, fill = TRUE))
say("DONE fit_d72_member (%.1f min)", el() / 60)
