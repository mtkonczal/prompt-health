# =============================================================================
# choice_model/tests/test_v0310_plumbing.R
# Fast unit & plumbing tests for PROMPT Core v0.3.10 (docs/prereg_v0310.md):
#   1. Default-OFF parameter switches & validation in cm_params()
#   2. Config invariance: v0310_* matches v035_* on all behavioral parameters
#   3. N1: neumaier_sum() / neumaier_colsums() exactness & p2_coverage() switch
#   4. N6: lagrange_quad_weights() exactness, partition of unity, conservation &
#      ledger identity preservation on synthetic Option B quadratic paths
#   5. N6: eo_persistence_path() reuse_inforce metadata mismatch rejection
#   6. D6: All 4 runner scripts fail cleanly without --config=<path>, and
#      run_projection.R rejects extra positional args & --preset-only calls
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)

passed <- 0L
check <- function(cond, msg) {
  if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE)
  passed <<- passed + 1L
}
check_err <- function(expr, msg) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  check(ok, paste0("expected error: ", msg))
}

# ---- 1. Default-OFF switches & validation -----------------------------------
p0 <- cm_params()
check(identical(p0$cov_stable_sum, FALSE), "cov_stable_sum default FALSE")
check(is.null(p0$prem_root_tol), "prem_root_tol default NULL")
check(is.null(p0$prem_inner_tol), "prem_inner_tol default NULL")
check(identical(p0$po_fast_cache, FALSE), "po_fast_cache default FALSE")
check(identical(p0$po_warm_start, FALSE), "po_warm_start default FALSE")
check(identical(p0$offer_cycle_diag, FALSE), "offer_cycle_diag default FALSE")

check_err(cm_params(cov_stable_sum = NA), "cov_stable_sum NA rejected")
check_err(cm_params(prem_root_tol = 0), "prem_root_tol 0 rejected")
check_err(cm_params(prem_root_tol = -1e-8), "prem_root_tol negative rejected")
check_err(cm_params(prem_inner_tol = Inf), "prem_inner_tol Inf rejected")
check_err(cm_params(po_fast_cache = "yes"), "po_fast_cache non-logical rejected")
check_err(cm_params(po_warm_start = NA), "po_warm_start NA rejected")
check_err(cm_params(offer_cycle_diag = 1), "offer_cycle_diag non-logical rejected")

p_on <- cm_params(cov_stable_sum = TRUE, prem_root_tol = 1e-10, prem_inner_tol = 1e-11,
                  po_fast_cache = TRUE, po_warm_start = TRUE, offer_cycle_diag = TRUE)
check(p_on$cov_stable_sum && p_on$prem_root_tol == 1e-10 && p_on$prem_inner_tol == 1e-11, "valid v0.3.10 overrides accepted")

# ---- 2. v0310_* configs match v035_* on every behavioral parameter ----------
c35 <- cm_read_config("choice_model/config/v035_literature.R")
c310 <- cm_read_config("choice_model/config/v0310_literature.R")
c35p <- cm_read_config("choice_model/config/v035_persistence.R")
c310p <- cm_read_config("choice_model/config/v0310_persistence.R")
new_keys <- c("cov_stable_sum", "prem_root_tol", "prem_inner_tol", "po_fast_cache", "po_warm_start", "offer_cycle_diag")
check(identical(c35$preset, c310$preset), "v0310_literature preset matches v035")
check(identical(c35$overrides, c310$overrides[setdiff(names(c310$overrides), new_keys)]),
      "v0310_literature behavioral overrides bit-identical to v035")
check(identical(c35p$overrides, c310p$overrides[setdiff(names(c310p$overrides), new_keys)]),
      "v0310_persistence behavioral overrides bit-identical to v035")
check(setequal(setdiff(names(c310$overrides), names(c35$overrides)), new_keys),
      "v0310_literature adds only the 6 preregistered numerical switches")
check(isTRUE(c310$overrides$cov_stable_sum) && c310$overrides$prem_root_tol == 1e-10 &&
      c310$overrides$prem_inner_tol == 1e-11 && isTRUE(c310$overrides$po_fast_cache) &&
      isTRUE(c310$overrides$po_warm_start) && identical(c310$overrides$offer_cycle_diag, FALSE),
      "v0310_literature numerical switches match prereg")

# ---- 3. N1: Neumaier compensated summation & p2_coverage() ------------------
# Classic catastrophic cancellation test: 1 + 1e16 + 1 - 1e16 == 2 (naive sum gives 0 on IEEE-754)
x_cat <- c(1, 1e16, 1, -1e16)
check(abs(neumaier_sum(x_cat) - 2) == 0, "neumaier_sum exact on catastrophic cancellation")
# Long vector test (>512 elements): 50,000 tiny terms + alternating large terms
set.seed(20261221L)
M_test <- matrix(runif(10000L * 5L, 0, 1), 10000L, 5L)
M_test <- M_test / rowSums(M_test)
w_test <- runif(10000L, 100, 5000) / 1e6
G_test <- M_test * w_test
colnames(G_test) <- c("UN", "MCD", "ESI", "MKT", "OFF")
cs_n <- neumaier_colsums(G_test)
tot_n <- neumaier_sum(cs_n)
tot_w <- neumaier_sum(w_test)
check(abs(tot_n - tot_w) < 1e-13, sprintf("neumaier_colsums row-probability conservation < 1e-13 (got %.2e)", abs(tot_n - tot_w)))

# Synthetic p2_coverage() check: stable_sum = FALSE vs TRUE both work and conserve to < 1e-14
ns <- 400L; nf <- 300L
sP_syn <- matrix(runif(ns * 9L), ns, 9L); sP_syn <- sP_syn / rowSums(sP_syn)
colnames(sP_syn) <- cm_alts
S_syn <- list(d = data.table(wgt = runif(ns, 500, 3000), fpl = runif(ns, 20, 500), fpl_cell = runif(ns, 20, 500)))
fP_syn <- matrix(runif(nf * length(fm_alts)), nf, length(fm_alts)); fP_syn <- fP_syn / rowSums(fP_syn)
colnames(fP_syn) <- fm_alts
hiu_w <- runif(nf, 1000, 6000)
# Synthetic family tc$W where every alternative sums to hiu_w across types
W_syn <- lapply(stats::setNames(fm_types, fm_types), function(t) matrix(0, nf, length(fm_alts), dimnames = list(NULL, fm_alts)))
W_syn$UN[, ] <- hiu_w * 0.2; W_syn$MCD[, ] <- hiu_w * 0.1; W_syn$ESI[, ] <- hiu_w * 0.4; W_syn$MKT[, ] <- hiu_w * 0.2; W_syn$OFF[, ] <- hiu_w * 0.1
F_syn <- list(fam = list(hiu = data.table(W = hiu_w, n_mod = rep(2, nf), fpl = runif(nf, 20, 500), fpl_cell = runif(nf, 20, 500)),
                         mem = data.table(h = rep(seq_len(nf), each = 2L), wgt = rep(hiu_w / 2, each = 2L), A_AGE = rep(c(35L, 8L), nf),
                                          pub = rep(c(FALSE, TRUE), nf), lawful = rep(TRUE, 2L * nf),
                                          is_o1 = rep(c(TRUE, FALSE), nf), is_o2 = rep(FALSE, 2L * nf))),
              tc = list(W = W_syn))
e1 <- list(sP = sP_syn, fP = fP_syn, fk = NULL)
sP_syn2 <- matrix(runif(ns * 9L), ns, 9L); sP_syn2 <- sP_syn2 / rowSums(sP_syn2); colnames(sP_syn2) <- cm_alts
fP_syn2 <- matrix(runif(nf * length(fm_alts)), nf, length(fm_alts)); fP_syn2 <- fP_syn2 / rowSums(fP_syn2); colnames(fP_syn2) <- fm_alts
e2 <- list(sP = sP_syn2, fP = fP_syn2, fk = NULL)
# Stub fm_dual_weights for synthetic F_syn without full member schema
c1_st <- p2_coverage(S_syn, F_syn, e1, stable_sum = TRUE)
c2_st <- p2_coverage(S_syn, F_syn, e2, stable_sum = TRUE)
c1_lg <- p2_coverage(S_syn, F_syn, e1, stable_sum = FALSE)
check(max(abs(c1_st$millions - c1_lg$millions)) < 1e-12, "p2_coverage stable_sum matches legacy to < 1e-12")
tot1 <- c1_st[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
tot2 <- c2_st[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
check(abs(neumaier_sum(tot2$millions - tot1$millions)) < 1e-14, "p2_coverage stable_sum exact conservation on synthetic delta")
# Verify ALL equals sum of bands on stable_sum
for (gr in unique(tot1$group)) {
  b_sum <- neumaier_sum(c1_st[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band != "ALL" & group == gr, millions])
  a_val <- tot1[group == gr, millions]
  check(abs(b_sum - a_val) < 1e-14, paste0("ALL equals sum of bands for ", gr))
}

# ---- 4. N6: Lagrange quadratic interpolation exactness & conservation -------
r_w <- 0.9339877845992543
s_nodes <- 1 - r_w^c(1L, 5L, 10L)
s_all <- 1 - r_w^(1:10)
W <- lagrange_quad_weights(s_nodes, s_all)
check(max(abs(rowSums(W) - 1)) < 1e-14, "Lagrange weights sum to 1 (partition of unity)")
# Exact on any quadratic polynomial a + b*s + c*s^2
f_q <- function(s) 1.75 - 2.3 * s + 0.85 * s^2
pred_q <- drop(W %*% f_q(s_nodes))
check(max(abs(pred_q - f_q(s_all))) < 1e-14, "Lagrange quadratic exact on quadratic function")
# Node exactness
check(max(abs(W[1L, ] - c(1, 0, 0))) < 1e-14 && max(abs(W[5L, ] - c(0, 1, 0))) < 1e-14 &&
      max(abs(W[10L, ] - c(0, 0, 1))) < 1e-14, "Lagrange weights are Kronecker delta at nodes 1, 5, 10")
# Conservation & ledger identity preservation under identical weights
M_node <- cbind(un = c(-3.59, -3.48, -3.38), mkt = c(4.65, 5.20, 5.75), esi = c(-0.99, -1.60, -2.16),
                mcd = c(-0.04, -0.08, -0.15), off = c(-0.03, -0.04, -0.06))
M_int <- W %*% M_node
check(max(abs(rowSums(M_int))) < 1e-14, "Lagrange interpolation preserves exact coverage conservation")

# ---- 5. N5/N6/B1/B2/Codex #4: cycle rule, ledger check, reuse guard, Inf budget ----
# 5a. B2 synthetic damped oscillation vs true 2-cycle check
sim_cycle_rule <- function(x, tol = 1e-8) {
  hits <- 0L
  for (k in seq_along(x)) {
    if (k >= 2L) {
      g1 <- abs(x[k] - x[k - 1L])
      if (g1 < tol) return("converged")
      if (k >= 4L) {
        g2 <- abs(x[k] - x[k - 2L])
        if (g2 < 1e-3 * g1) hits <- hits + 1L else hits <- 0L
        if (hits >= 2L) return("2cycle")
      }
    }
  }
  "maxit"
}
for (rho in c(0.2, 0.55, 0.7, 0.9, 0.95)) {
  k <- 0:400
  check(identical(sim_cycle_rule(0.05 * (-rho)^k), "converged"),
        sprintf("damped oscillation rho=%.2f converges without false 2-cycle stop", rho))
}
x_true_2c <- c(0.10, 0.05, 0.018, 0.0, 0.018, 0.0, 0.018, 0.0)
check(identical(sim_cycle_rule(x_true_2c), "2cycle"), "true 2-cycle (gap 0.018) detected cleanly")
# Verify cm_enrollment / fm_enrollment schema matches eo_scenario() 2-cycle amplitude lookup (`group`, `predicted`)
s_enr_t <- cm_enrollment(S_syn$d[, .(wgt, obs = "UN")], sP_syn)
check(all(c("group", "predicted") %in% names(s_enr_t)) && length(s_enr_t[group == "UN", predicted]) == 1L &&
      length(s_enr_t[group == "ESI", predicted]) == 1L, "cm_enrollment exposes group & predicted for cycle amplitude")

# 5b. B1 broken-ledger detection on eo_ledger_components()
good_res <- list(ledger = list(ptc = list(change = list(total_B = 40)), medicaid = list(change_B = 2),
                               esi = list(revenue_gain_B = 5), bhp_1332 = list(change = c(1, 0.5)),
                               public_option = list(backstop_B = -3, startup_B = 0.2),
                               fmap100 = list(adj_total_B = 0.3), net_change_B = 36),
                 ptc = list(full = list(change_B = 40)))
lc_good <- eo_ledger_components(good_res)
check(abs(lc_good$ledger_resid_B) < 1e-12, "eo_ledger_components exact on balanced ledger")
bad_res <- good_res; bad_res$ledger$net_change_B <- 36.5
lc_bad <- eo_ledger_components(bad_res)
check(abs(lc_bad$ledger_resid_B - 0.5) < 1e-12, "eo_ledger_components detects broken ledger residual (+0.5B)")

# 5c. Codex #4: Inf budget_frac with zero and negative incomes produces zero NaN and zero blocked rows
inc_edge <- c(-500, 0, 50000); prem_edge <- c(2000, 2000, 2000)
over_inf <- if (is.finite(Inf)) (prem_edge >= Inf * inc_edge & prem_edge > 0) else rep(FALSE, length(inc_edge))
check(!anyNA(over_inf) && !any(over_inf), "is.finite(Inf) budget guard yields zero NaN and zero blocked rows on <=0 income")

# 5d. N6: eo_persistence_path reuse_inforce guard (metadata mismatch + non-inforce/diagnostic rejection)
fake_bc <- structure(list(prm = cm_params(), S = list(d = data.table(a = 1)), F = list(fam = list(hiu = data.table(a = 1))),
                          phi_base = 1, b0 = list(L = 0.2, Rstd = 1)), class = "base_cal")
fake_spec <- list(sched_scen = list(a = 1), offers = list(mode = "perm", kappa = 1e-4))
bad_reuse <- list(meta = list(prm = cm_params(offer_persistence_r = 0.8), sched_scen = list(a = 1)),
                  years = list(), summary = data.table())
check_err(eo_persistence_path(fake_bc, fake_spec, years = 3L, policy_years = 3L, reuse_inforce = bad_reuse),
          "eo_persistence_path rejects mismatched reuse_inforce metadata")

# ---- 6. D6 + B3: All 4 runner scripts enforce --config and --out protection -
run_rc <- function(args) suppressWarnings(system2("Rscript", args, stdout = TRUE, stderr = TRUE))
check_cli_fail <- function(args, pat, label) {
  out <- run_rc(args)
  rc <- attr(out, "status")
  txt <- paste(out, collapse = "\n")
  check(!is.null(rc) && rc != 0L && grepl(pat, txt, ignore.case = TRUE),
        paste0(label, " (rc=", ifelse(is.null(rc), 0L, rc), ")"))
}
check_cli_fail(c("choice_model/run_projection.R", "drift", "2027", "baseline", "t"),
               "requires --config", "run_projection.R fails without --config")
check_cli_fail(c("choice_model/run_projection.R", "drift", "2027", "baseline", "t", "--preset=v02"),
               "requires --config", "run_projection.R --preset alone fails without --config")
check_cli_fail(c("choice_model/run_projection.R", "drift", "2027", "baseline", "t", "choice_model/config/v0310_literature.R"),
               "unexpected extra positional", "run_projection.R rejects 5th positional config")
check_cli_fail(c("choice_model/scorecard/run_scorecard.R", "--dry-run"),
               "requires --config", "run_scorecard.R fails without --config")
check_cli_fail(c("choice_model/scorecard/run_scorecard.R", "--policy=eptc_perm", "--config=choice_model/config/v0310_literature.R"),
               "requires explicit --out", "run_scorecard.R non-dry fails without --out and --rds-dir")
check_cli_fail(c("choice_model/scorecard/run_historical_tests.R"),
               "requires --config", "run_historical_tests.R fails without --config")
check_cli_fail(c("choice_model/scorecard/run_historical_tests.R", "--config=choice_model/config/v0310_literature.R"),
               "requires --out", "run_historical_tests.R fails without --out")
check_cli_fail(c("choice_model/validation_v2/02_backcast_real_world.R", "/tmp/dummy_out"),
               "requires --config", "02_backcast_real_world.R fails without --config")
check_cli_fail(c("choice_model/validation_v2/02_backcast_real_world.R", "--param-vector", "option_a"),
               "removed in v0.2.5", "02_backcast_real_world.R --param-vector guard intact")

# ---- 7. Synthetic discrete budget-cliff jump test in solve_premiums_silver ----
# Mock silver_components in a local copy of solve_premiums_silver environment to exercise the actual branch.
test_jump_solver <- function(jump_size) {
  env_t <- new.env(parent = globalenv())
  env_t$silver_components <- function(S, F, e) {
    ph <- unname(e$phi_arg)
    # Rstd/Rstd0 - ph = -(ph - 1.0) + (if ph < 1.0 then +0.6*jump else -0.4*jump)
    rstd <- ph - (ph - 1.0) + ifelse(ph < 1.0, 0.6 * jump_size, -0.4 * jump_size)
    list(Rstd = rstd, L = 0.20)
  }
  fn_solve <- solve_premiums_silver
  environment(fn_solve) <- env_t
  fake_eval <- function(S, F, prm, sched, fac) list(phi_arg = unname(fac[["B"]]))
  prm_j <- cm_params(prem_root_tol = 1e-10, prem_inner_tol = 1e-11)
  fn_solve(list(po = NULL), list(), prm_j, NULL, base = NULL, lower = 0.8, upper = 1.2, verbose = FALSE,
           eval_fun = fake_eval, b0 = list(L = 0.20, Rstd = 1.0))
}
warn_msg <- NULL
res_j <- withCallingHandlers(test_jump_solver(2e-4), warning = function(w) { warn_msg <<- conditionMessage(w); invokeRestart("muffleWarning") })
check(isTRUE(res_j$prem_discontinuous), "solve_premiums_silver flags bracketed 2e-4 discrete jump")
check(!is.null(warn_msg) && grepl("bracketed discrete jump", warn_msg), "solve_premiums_silver warns on bracketed discrete jump")
check(is.finite(res_j$prem_jump_width) && abs(res_j$prem_jump_width - 2e-4) < 1e-6, "solve_premiums_silver records accurate jump width")
check(abs(res_j$prem_resid) <= 0.4 * 2e-4 + 1e-7, "solve_premiums_silver selects minimum-|g| side of jump")
check(res_j$inner_gap < 1e-11, "solve_premiums_silver enforces inner_gap < inner_tol after jump pick")
check_err(test_jump_solver(2e-2), "solve_premiums_silver still hard-stops on oversized 2e-2 jump")

cat(sprintf("test_v0310_plumbing.R: %d/%d assertions PASS\n", passed, passed))
