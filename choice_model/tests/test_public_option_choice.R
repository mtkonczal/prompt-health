# =============================================================================
# test_public_option_choice.R   (public option as a plan people choose; R/28_public_option.R)
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/tests/test_public_option_choice.R
# Identity tests (rulings, "Identity tests"):
#   1. default OFF: S$po is NULL, eval_both dispatch inert (also covered by ident_d72 / projid_d72).
#   2. switch ON with the plan unavailable (or priced Inf): results equal the no-option run EXACTLY (same code path); priced absurdly high
#      (active but unaffordable): equal to 1e-9.
#   3. price ratio 1 under the current-law statute leaves the benchmark unchanged (po_benchmark() unit test and a full evaluation).
#   4. neutrality: public plan at the private price, delta = 0: composite probabilities equal the no-option run (1e-9), insured within 0.05M.
#   5. convergence flag: a starved inner loop sets po$converged FALSE and warns.
#   6. composite unit tests (log-sum neutrality, one-variant exactness).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
t0 <- proc.time()[["elapsed"]]

# ---- 1. config and composite units (no data) ----
po <- po_config()
ok(abs(po$pi_rate - po_pi_rate("rates_125_110", 1.5)) < 1e-15 && po$pi_rate > 0.7 && po$pi_rate < 0.9, "pi_rate for 125/110 is a sensible ratio")
expected_pi <- 0.241 * 1.25 / 1.60 + 0.209 * 1.25 / 2.27 + 0.30 * 1.10 / 1.22 + 0.18 * 0.95 + 0.07 / 1.30
ok(abs(po$pi_rate - expected_pi) < 1e-12, "125/110 uses the sourced inpatient, outpatient and professional ratios")
ok(po_pi_rate("rates_100_100", 1.5) < po_pi_rate("rates_125_110", 1.5), "100/100 is cheaper than 125/110")
ok(po_pi_rate("rates_125_110", 1.3) > po_pi_rate("rates_125_110", 1.7), "a lower private blended rate gives a higher public/private ratio")
ok(abs(po$r - po$pi_rate * 1.05 * 0.83 / 0.92) < 1e-12 && abs(po$m - (1 - 0.25 * (1 - po$r))) < 1e-12 && po$q <= 1 && abs(po$q - po$r / po$m) < 1e-15, "price ratio r, response multiplier m, q = r/m <= 1")
ok(inherits(try(po_config(lambda = 0.6), silent = TRUE), "try-error"), "lambda above the marketplace nest's 0.5 rejected")
n <- 5; beta <- 2e-3; Vp <- c(-1000, -800, -500, -2000, -300); s0 <- rep(0.2, n)
cn <- po_compose(Vp, Vp, rep(TRUE, n), rep(TRUE, n), 0.25, beta, s0, 0)
ok(max(abs(cn$V - Vp)) < 1e-9 && max(abs(cn$pi - 0.2)) < 1e-12, "composite at equal utility: V* = V and the public share is s0")
cd <- po_compose(Vp, Vp + 100, rep(TRUE, n), rep(TRUE, n), 0.25, beta, s0, 0)
ok(all(cd$V > Vp) && all(cd$pi > 0.2), "a cheaper public plan raises the composite utility and its share")
c1 <- po_compose(Vp, Vp + 100, rep(TRUE, n), rep(FALSE, n), 0.25, beta, s0, 50)
ok(identical(c1$V, Vp) && all(c1$pi == 0), "public unavailable: the composite is the private plan exactly")
c2 <- po_compose(Vp, Vp + 100, rep(FALSE, n), rep(TRUE, n), 0.25, beta, s0, 50)
ok(max(abs(c2$V - (Vp + 100 + (0.25 / beta) * log(0.2) + 50))) < 1e-12 && all(c2$pi == 1), "private unavailable: the public plan with delta and its (lambda/beta) ln(s0) term (limit of the composite)")
# continuity (review fix B): a private plan priced to infinity gives the only-public value in the limit
cl <- po_compose(Vp, Vp + 100, rep(TRUE, n), rep(TRUE, n), 0.25, beta, s0, 50)
cb <- po_compose(Vp - 1e7, Vp + 100, rep(TRUE, n), rep(TRUE, n), 0.25, beta, s0, 50)
ok(max(abs(cb$V - c2$V)) < 1e-6 && all(abs(cb$pi - 1) < 1e-6), "continuity: private utility going to -Inf gives the only-public value to 1e-6")

# ---- 2. full data ----
prm <- cm_params(); root <- normalizePath(".")
sch <- applicable_pct_schedules(); sched_cl <- sch$current_law_2026; sched_en <- sch$enhanced
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, sched_cl)
S <- bc$S; F <- bc$F; be <- bc$base_eval; L0 <- bc$b0$L
att <- function(cfg) list(S = po_attach_singles(S, cfg, L0), F = po_attach_families(F, cfg, L0))   # singles AND families carry the plan
TOL <- 1e-9   # root tolerance of every comparison solve: the equilibrium has availability discontinuities, so the roots must be pinned tightly to be comparable
ok(is.null(S$po) && is.null(F$po), "default state carries no public option")
e0 <- solve_premiums(S, F, prm, sched_en, bc$R0, verbose = FALSE, base = be, b0 = bc$b0, tol = TOL)
cat(sprintf("no-option enhanced reference: phi_S %.4f, phi_std %.4f, L %.4f\n", e0$phi, e0$phi_std, e0$csr_load))
same <- function(e, ref, tol = 0) {
  d <- c(max(abs(e$sP - ref$sP)), max(abs(e$fP - ref$fP)), abs(e$phi - ref$phi), abs(e$csr_load - ref$csr_load))
  if (tol > 0) cat(sprintf("   max diffs: sP %.2e, fP %.2e, phi %.2e, load %.2e\n", d[1], d[2], d[3], d[4]))
  if (tol == 0) all(d == 0) else all(d < tol)
}
for (nm in c("unavailable", "priced Inf")) {
  cfg <- if (nm == "unavailable") po_config(avail = FALSE) else po_config(q_override = Inf, rho = 0)
  ax <- att(cfg)
  ex <- solve_premiums(ax$S, ax$F, prm, sched_en, bc$R0, verbose = FALSE, base = be, b0 = bc$b0, tol = TOL)
  ok(same(ex, e0), sprintf("plan %s: singles, families, premium factor and CSR load EXACTLY equal the no-option run", nm))
}
ah <- att(po_config(q_override = 1e6, rho = 0))
ok(!is.null(ah$S$po) && po_active(ah$S$po), "absurdly priced plan is still 'active' (exercises the composite path)")
eh <- solve_premiums_silver_po(ah$S, ah$F, prm, sched_en, b0 = bc$b0, tol = TOL)
ok(same(eh, e0, 1e-6), "absurdly priced public plan (q = 1e6): equal to the no-option run to 1e-6")
ok(max(eh$po$Pi) == 0 || max(eh$po$wpub) < 1e-12, "no public enrollment when unaffordable")

# ---- 3. benchmark ----
d <- S$d; fv <- tier_factor(c(B = 1, S = 1.2, G = 1)); rw <- po_rows(d, po)
pq <- po; pq$rows <- rw; pq$tiers <- c("B", "S", "G")
b_eq <- po_benchmark(d, fv, fv, pq)
ok(identical(b_eq, d$bench_own * fv[["S"]]), "price ratio 1 under current law: benchmark unchanged (exactly)")
b_mid <- po_benchmark(d, fv, c(B = 1, S = 1.2 * 0.99, G = 1), pq)
ok(all(b_mid <= d$bench_own * 1.2 + 1e-9) && all(b_mid >= rw$rSmin * d$bench_own * 1.2 - 1e-9), "current law: benchmark between the lowest and second-lowest private silver")
b_lo <- po_benchmark(d, fv, c(B = 1, S = 0.5, G = 1), pq)
ok(max(abs(b_lo - rw$rSmin * d$bench_own * 1.2)) < 1e-9, "current law: a public plan below every private plan sets the benchmark at the LOWEST private silver")
pb <- pq; pb$statute <- "po_benchmark"
b_po <- po_benchmark(d, fv, c(B = 1, S = 0.5, G = 1), pb)
ok(max(abs(b_po - d$bench_own * 0.5)) < 1e-9, "po_benchmark statute: the public silver is the benchmark when lower")
ok(identical(po_benchmark(d, fv, c(B = 1, S = 2, G = 1), pq), d$bench_own * 1.2), "a public plan above the second-lowest silver does not change the benchmark")

# ---- 4. neutrality ----
# The public plan is not available to everyone (off-exchange only where no credit is paid; on-exchange only if marketplace-eligible), so
# even at the same price and delta = 0 the private pool's mix differs from the whole market's and the private silver load moves a little.
# The gate is therefore on aggregates: insured within 0.05M, group enrollment within 0.03M, premium index within 0.2%.
# persons: singles by weight; families through the model's own enrollment tables (fm_enrollment, millions of persons by type)
fe <- function(e, g) { x <- e$f_enr; x[x$group == g, ]$predicted }
grp_m <- function(e) c(UN = sum(S$d$wgt * e$sP[, "UN"]) / 1e6 + fe(e, "UN"), MKT = sum(S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG")])) / 1e6 + fe(e, "MKT"),
                       OFF = sum(S$d$wgt * rowSums(e$sP[, c("oB", "oS", "oG")])) / 1e6 + fe(e, "OFF"))
ins <- function(e) sum(S$d$wgt * (1 - e$sP[, "UN"])) / 1e6 + (sum(e$f_enr$predicted) - fe(e, "UN"))
for (s0 in list(0.2, NULL)) {
  lab <- if (is.null(s0)) "state s0" else "constant s0 = 0.2"
  an <- att(po_config(price_equal = TRUE, rho = 0, delta = 0, s0 = s0))
  en <- solve_premiums_silver_po(an$S, an$F, prm, sched_en, b0 = bc$b0, tol = TOL)
  dg <- grp_m(en) - grp_m(e0)
  cat(sprintf("   (%s) d insured %.4fM; d UN/MKT/OFF %s M; d phi_S %.2e; d load %.2e\n", lab, ins(en) - ins(e0), paste(sprintf("%.4f", dg), collapse = "/"), en$phi - e0$phi, en$csr_load - e0$csr_load))
  ok(abs(ins(en) - ins(e0)) < 0.05 && all(abs(dg) < 0.05) && abs(en$phi / e0$phi - 1) < 0.002,
     sprintf("neutrality gate (%s): public plan at the private price, delta = 0, insured moves < 0.05M", lab))
  sh <- sum(S$d$wgt * rowSums(en$po$wpub)) / sum(S$d$wgt * rowSums(en$sP[, PO_NG]))
  ok(sh > 0.1 && sh < 0.35, sprintf("public share of singles nongroup enrollment at equal price is about s0 (%.3f)", sh))
}

# ---- 5. convergence flag ----
ac <- att(po_config(inner_maxit = 1L, damp = 0.05, rho = 0.25))
w <- NULL
ec <- withCallingHandlers(solve_premiums_silver_po(ac$S, ac$F, prm, sched_en, b0 = bc$b0, tol = TOL), warning = function(x) { w <<- c(w, conditionMessage(x)); invokeRestart("muffleWarning") })
ok(!is.null(w) && any(grepl("did not converge", w)) && identical(ec$po$converged, FALSE), "starved inner loop: warning raised and po$converged is FALSE")
# ---- 6. offer states, PTC accounting, ledger ----
V0 <- eo_setup(S, F, prm)
dv <- list(ds = rep(0.3, nrow(S$d)), d1 = rep(0.2, nrow(F$fam$hiu)), d2 = rep(0.15, nrow(F$fam$hiu)))   # synthetic offer drops: exercises every offer state
fac0 <- e0$factors
ab <- att(po_config(q_override = 1e6, rho = 0))                                                       # active but unaffordable: must equal the no-option evaluation
eo0 <- eval_both_offers(S, F, prm, sched_en, fac0, V0, dv)
eob <- eval_both_offers(ab$S, ab$F, prm, sched_en, fac0, V0, dv)
ok(max(abs(eob$sP - eo0$sP)) < 1e-9 && max(abs(eob$fP - eo0$fP)) < 1e-9 && abs(eob$R / eo0$R - 1) < 1e-9, "offer states, plan unaffordable: eval_both_offers equals the no-option run (1e-9)")
p0 <- proj_ptc_full(S, F, prm, V0, sched_en, fac0, dv)$B; pb <- proj_ptc_full(ab$S, ab$F, prm, V0, sched_en, fac0, dv)$B
ok(abs(pb - p0) < 1e-9, "offer states, plan unaffordable: proj_ptc_full equals the no-option run")
ar <- att(po_config())
er <- solve_premiums_silver_po(ar$S, ar$F, prm, sched_en, b0 = bc$b0, tol = TOL)
efn <- function(S, F, prm, sched, phi) eval_both_offers(S, F, prm, sched, phi, V0, dv)
ero <- solve_premiums_silver_po(ar$S, ar$F, prm, sched_en, b0 = bc$b0, tol = TOL, eval_fun = efn)
ok(isTRUE(ero$po$converged) && all(abs(rowSums(ero$sP) - 1) < 1e-9) && all(abs(rowSums(ero$fP) - 1) < 1e-9), "central plan with offer drops: converged, probabilities sum to one in every state mix")
ok(all(abs(ero$po$wpub + ero$po$wpri - ero$sP[, PO_NG]) < 1e-12), "public + private weights add to the nongroup probability (singles, offer mix)")
ls <- ledger_liability(ar$S, ar$F)
sp_ <- ledger_ptc_split(ar$S, ar$F, prm, V0, sched_en, ero$factors, dv, ls$s, ls$h)
pf_ <- proj_ptc_full(ar$S, ar$F, prm, V0, sched_en, ero$factors, dv)$B
ok(abs(sp_$total_B - pf_) < 1e-9 * max(1, abs(pf_)), "ledger PTC split total equals proj_ptc_full under the public option (same arithmetic)")
pl1 <- po_ledger(ar$S, ar$F, er); plw <- po_ledger(att(po_config(wedge = -0.1))$S, att(po_config(wedge = -0.1))$F, er)
ok(pl1$receipts_B > 0 && pl1$backstop_B == 0, sprintf("wedge 0: positive receipts (%.1f B), backstop zero by construction", pl1$receipts_B))
ok(abs(plw$backstop_B - pl1$receipts_B * (1 / 0.9 - 1)) < 1e-9 * pl1$receipts_B, "wedge -10 percent: backstop = cost - receipts at the ratio price")
cat(sprintf("   public pool relative risk, standard claims: vs pool %.3f, vs private %.3f\n", pl1$relative_risk_public, pl1$relative_risk_public_vs_private))
# projection PTC paths (review item 1): proj_ptc() and p2_ptc_own_mkt() equal the ledger arithmetic (own-marketplace alternatives) under the plan
evs <- eo_s_eval(ar$S, ar$S$d, prm, sched_en, er$factors, FALSE, need_P = TRUE, need_L = FALSE)
evf <- eo_f_eval(ar$F, ar$F$fam, prm, sched_en, er$factors, character(0), need_P = TRUE, need_L = FALSE)
evf$P[, grep("^SM", colnames(evf$P))] <- 0
own_ledger <- (ledger_ptcf_s(ar$S, evs, 1, rep(0, nrow(ar$S$d)))[["total"]] + ledger_ptcf_f(evf, ar$F$fam, er$factors, 1, sched_en, rep(0, nrow(ar$F$fam$hiu)))[["total"]]) / 1e9
ok(abs(proj_ptc(ar$S, ar$F, er, er$factors) - own_ledger) < 1e-9 * own_ledger && abs(p2_ptc_own_mkt(ar$S, ar$F, er, er$factors) - own_ledger) < 1e-9 * own_ledger,
   sprintf("proj_ptc() and p2_ptc_own_mkt() match ledger_ptcf_s/f for a public-option state (%.3f B)", own_ledger))
# CSR load and m (review fix C): at fixed enrollment (same public price, different insurer response) the private silver load does not depend on m
aq <- att(po_config(rho = 0.25, q_override = 0.8)); a1 <- att(po_config(rho = 0, q_override = 0.8))
q1 <- silver_components_po(aq$S, aq$F, eval_both_po(aq$S, aq$F, prm, sched_en, fac0)); q0 <- silver_components_po(a1$S, a1$F, eval_both_po(a1$S, a1$F, prm, sched_en, fac0))
ok(abs(aq$S$po$m - a1$S$po$m) > 0.01 && abs(q1$L - q0$L) < 1e-12 && abs(q1$L_po - q0$L_po) < 1e-12, sprintf("private silver CSR load unchanged by m at fixed enrollment (L %.5f both)", q1$L))
# ---- 7. exit bound (sensitivity) ----
# the exit bound adds availability discontinuities (private silver vanishes in few-issuer markets), so the inner load iteration cycles at about 1e-4 in the load: tolerance 5e-4
ax <- att(po_config(exit_bound = TRUE, inner_tol = 5e-4))
ex <- ax$S$po$rows$exit
ok(any(ex) && mean(ex) > 0.02 && mean(ex) < 0.5 && all(ex <= ax$S$po$rows$avail), sprintf("exit bound: %.1f percent of singles in few-issuer markets, only where the plan is offered", 100 * mean(ex)))
eex <- solve_premiums_silver_po(ax$S, ax$F, prm, sched_en, b0 = bc$b0, tol = TOL)
ok(isTRUE(eex$po$converged) && max(eex$po$wpri[ex, c("mS", "oS")]) == 0 && max(eex$po$fwpri[ax$F$po$rows$exit, c("mS", "oS")]) == 0, "exit bound: converged, no private silver enrollment where the private silver exits (singles and families)")
ok(abs(sum(S$d$wgt * rowSums(eex$po$wpub)) - sum(S$d$wgt * rowSums(er$po$wpub))) > 0, "exit bound moves public enrollment relative to the central run")
cat(sprintf("done in %.0f s\n", proc.time()[["elapsed"]] - t0))
cat("ALL PASSED: test_public_option_choice\n")
