# =============================================================================
# test_joint_solver.R   (v0.3.15 stage 2: R/10 joint_solve(), offer_cv_tol, buy-in value derivative; synthetic, fast)
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_joint_solver.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }

# ---- 1. joint_solve() ----
G <- function(x) c(0.9 + 0.1 * tanh(x[1]) - 0.3 * x[2], 0.2 + 0.05 * x[1]^2 - 0.4 * x[2], 1 + 0.7 * sin(x[3]) * x[1])
r <- function(x) list(r = x - G(x), at = x)
j <- joint_solve(r, c(1, 0.2, 1), tol = 1e-10)
ok(!is.null(j) && max(abs(j$x - G(j$x))) <= 1e-10, "finds the fixed point of a 3-price system")
ok(identical(j$state$at, j$x), "returns the state evaluated at the solution")
w <- joint_solve(r, j$x + 1e-4, B = j$B, tol = 1e-10)
ok(w$evals < j$evals && max(abs(w$x - j$x)) < 1e-9, "a warm start reaches the same point in fewer evaluations")
ok(max(abs(joint_solve(function(x) list(r = x - (2 - 1.8 * x)), 1, tol = 1e-10)$x - 2 / 2.8)) < 1e-9, "converges where plain iteration would diverge")
ok(is.null(joint_solve(function(x) list(r = if (x < 0.5) -0.1 else 0.1), 0.4, tol = 1e-8)), "a jump across zero returns NULL, for the nested solver to handle")
jj <- joint_solve(function(x) { z <- r(x); z$r <- z$r + 2e-5 * (x[1] > j$x[1] + 1e-5); z }, c(1, 0.2, 1), tol = 1e-9)
ok(!is.null(jj) && max(abs(jj$x - j$x)) < 1e-7, "a small jump beside the solution does not derail it")
js <- suppressMessages(joint_solve(function(x) list(r = (x - 0.7) + 4e-6 * sign(x - 0.7 + 1e-12), at = x), 1, tol = 1e-8))
ok(js$stalled && js$resid > 1e-8 && js$resid <= 1e-5 && !j$stalled, "a jump of 4e-6 at the solution is accepted at the best point and marked stalled")
ok(identical(js$state$at, js$x) && identical(max(abs(js$state$r)), js$resid), "a stalled solve returns the best point's own state, not the last trial's")
ok(is.null(joint_solve(function(x) NULL, 1)), "an invalid starting state returns NULL")

# ---- 2. Switches ----
p0 <- cm_params()
ok(identical(p0$prem_solver, "nested") && is.null(p0$offer_cv_tol), "both switches are off by default")
ok(inherits(try(cm_params(prem_solver = "newton"), silent = TRUE), "try-error"), "an unknown solver name is refused")
a <- cm_params_from_config("choice_model/config/v0310_literature.R"); b <- cm_params_from_config("choice_model/config/v0315_fast.R")
diff <- names(a)[!vapply(names(a), function(n) identical(a[[n]], b[[n]]), NA)]
ok(setequal(diff, c("prem_solver", "offer_cv_tol", "offer_outer_tol")), "v0315_fast.R differs from the v0.3.10 lock only in the three numerical settings")

# ---- 2b. The three premium solvers, joint against nested, on small stand-in markets ----
mock <- function(fn, ...) { e <- list2env(list(...), parent = globalenv()); environment(fn) <- e; fn }
pn <- cm_params(prem_root_tol = 1e-10, prem_inner_tol = 1e-11, po_solver = "anderson"); pj <- cm_params(prem_root_tol = 1e-10, prem_inner_tol = 1e-11, po_solver = "anderson", prem_solver = "joint")
jmp <- 0
sc <- function(S, F, e, cache = NULL) { b <- e$f[["B"]]; s <- e$f[["S"]]
  list(Rstd = 0.55 + 0.4 * b - 0.05 * s + jmp * (b > 0.985), L = 0.1 + 0.08 * s, L_po = 0.15 + 0.1 * e$lq + 0.05 * s) }
ev <- function(S, F, prm, sched, f) { lq <- attr(f, "L_po"); list(f = f, lq = if (is.null(lq)) 0 else lq, po = list()) }
silver <- mock(solve_premiums_silver, silver_components = sc)
slv <- function(p, w = NULL) silver(list(po = NULL), list(), p, NULL, base = NULL, lower = 0.6, upper = 1.15, verbose = FALSE, eval_fun = ev, b0 = list(L = 0.2, Rstd = 1), po_warm = w)
a1 <- slv(pn); a2 <- slv(pj); a3 <- slv(pj, a2$joint)
ok(abs(a1$phi_std - a2$phi_std) < 1e-6 && abs(a1$csr_load - a2$csr_load) < 1e-6 && abs(a1$phi - a2$phi) < 1e-6 && !a2$prem_discontinuous, "silver loading: joint and nested solvers agree")
ok(all(names(a1) %in% names(a2)) && abs(a2$prem_resid) <= 1e-7 && a3$iterations <= 2L, "silver loading: every nested result field is present, and a warm start is immediate")
at <- a1$phi_std; ev_j <- ev; sc_j <- function(S, F, e, cache = NULL) { x <- sc(S, F, e); x$Rstd <- x$Rstd + ifelse(e$f[["B"]] < at, 3e-6, -3e-6); x }
silver_j <- mock(solve_premiums_silver, silver_components = sc_j)
a4 <- suppressMessages(silver_j(list(po = NULL), list(), pj, NULL, base = NULL, lower = 0.6, upper = 1.15, verbose = FALSE, eval_fun = ev, b0 = list(L = 0.2, Rstd = 1)))
ok(a4$prem_discontinuous && a4$prem_jump_width > 1e-7, "silver loading: a solution beside a jump is flagged prem_discontinuous")
sc_b <- function(S, F, e, cache = NULL) { x <- sc(S, F, e); x$Rstd <- x$Rstd + ifelse(e$f[["B"]] < at, 1e-4, -1e-4); x }
silver_b <- mock(solve_premiums_silver, silver_components = sc_b)
a5 <- suppressWarnings(suppressMessages(silver_b(list(po = NULL), list(), pj, NULL, base = NULL, lower = 0.6, upper = 1.15, verbose = FALSE, eval_fun = ev, b0 = list(L = 0.2, Rstd = 1))))
ok(is.null(a5$joint) && a5$prem_discontinuous, "silver loading: a larger jump falls back to the nested solver")
po_s <- mock(solve_premiums_silver_po, silver_components_po = sc)
posl <- function(p, w = NULL) po_s(list(po = list(L0 = 0.2, damp = 0.7, inner_maxit = 60L, inner_tol = 1e-8)), list(), p, NULL, b0 = list(L = 0.2, Rstd = 1), eval_fun = ev, po_warm = w)
b1 <- posl(pn); b2 <- posl(pj)
ok(max(abs(c(b1$phi_std - b2$phi_std, b1$csr_load - b2$csr_load, b1$po$L_po - b2$po$L_po))) < 1e-6 && b2$po$converged, "public option: joint and nested solvers agree on all three prices")
pw <- pj; pw$po_warm_start <- TRUE
b3 <- posl(pw, list(phi_std = b1$phi_std, L = b1$csr_load, L_po = b1$po$L_po))
ok(b3$iterations <= 2L && b2$iterations > 2L, "public option: the joint solver starts from a nested solution when that is all it has")
ok(joint_domain_ok(1, c(0.2, 0.2)) && !joint_domain_ok(0.05, 0.2) && !joint_domain_ok(1, c(0.2, -0.95)) && !joint_domain_ok(NaN, 0), "prices near or below zero are outside the joint solver's range")
bad <- suppressWarnings(suppressMessages(slv(pj, list(x = c(-0.2, 0.2)))))
ok(is.null(bad$joint) && abs(bad$phi_std - a1$phi_std) < 1e-6, "silver loading: a negative starting price falls back to the nested solver")
# buy-in pool: average cost rises with the premium (adverse selection)
pool <- function(ac, p, warm = NULL) { f <- mock(mbi_solve_pool, mbi_eval = function(B, fac, P, active, dv) { x <- sc(NULL, NULL, list(f = fac, lq = 0))
    list(Rstd = x$Rstd, L = x$L, ac = ac(P), pool = c(persons = 1e6), P_mbi = P) })
  for (n in c("mbi_solve_aca", "mbi_solve_pool_joint")) { g <- get(n); environment(g) <- environment(f); assign(n, g, envir = environment(f)) }
  suppressWarnings(suppressMessages(f(list(base_cal = list(prm = p, b0 = list(L = 0.2, Rstd = 1)), prm = list(mbi_pool = "standalone"), P_pop = 10000), NULL, 1, joint = warm))) }
c1 <- pool(function(P) 6000 + 0.5 * P, pn); c2 <- pool(function(P) 6000 + 0.5 * P, pj)
ok(abs(c1$outer$P - c2$outer$P) <= 1 && abs(c2$ac - c2$P_mbi) < 0.01 && !is.null(c2$joint) && length(c2$joint$x) == 3L, "buy-in pool: joint and nested premiums agree within the nested $0.50 tolerance")
pt <- pj; pt$prem_joint_stall_tol <- 1e-4                 # up to $1 on the $10,000 premium scale
gap <- function(d) pool(function(P) 6000 + 0.5 * P + ifelse(P < 12000, d, -d), pt, c2$joint)
g3 <- gap(0.3); g8 <- gap(0.8)
ok(length(g3$joint$x) == 3L && g3$outer$discontinuous && !g3$aca_discontinuous && !c2$outer$discontinuous, "buy-in pool: a $0.30 jump at the solution is accepted and flagged")
ok(length(g8$joint$x) == 2L && g8$outer$discontinuous, "buy-in pool: a $0.80 miss is refused and goes to the bracketing search")
far <- function(P) ifelse(P < 60000, P + 2000, 62000)     # no premium below $62,000 covers costs
d1 <- pool(far, pn); d2 <- pool(far, pj)
ok(isTRUE(d1$outer$unraveled) && isTRUE(d2$outer$unraveled) && !d2$outer$converged, "buy-in pool: an unraveling pool is reported as unraveled by both solvers")

# ---- 3. Offer values: cent accuracy, and the buy-in composite's derivative ----
set.seed(20261222); n <- 200L; nd <- 20L; k <- length(fm_alts)
C <- matrix(runif(n * k, 0, 6000), n, k, dimnames = list(NULL, fm_alts))
costs <- setNames(lapply(fm_alts, function(a) matrix(rexp(n * nd, 1 / 3000), n, nd)), fm_alts)
prm <- cm_params_from_config("choice_model/config/v0310_literature.R")
al <- matrix(c(0.05, 0.05, 0.6, 0.2, 0.1), k, 5, byrow = TRUE, dimnames = list(fm_alts, c("ESI", "MKT", "OFF", "PUB", "UN")))
st <- function(A, C) list(C = C, costs = costs, weights = rep(1 / nd, nd), income = inc, scale = rep(1, n), beta = rep(35, n),
                          shift = matrix(0, n, k, dimnames = list(NULL, fm_alts)), A = A, alpha = al, mu = prm$mu_family)
inc <- runif(n, 25000, 150000); A <- matrix(TRUE, n, k, dimnames = list(NULL, fm_alts)); A0 <- A; A0[, grep("EF1|S12|SM1", fm_alts)] <- FALSE
x8 <- eo_log_cv(st(A, C), st(A0, C), 1:n, prm$log_cons_floor); x2 <- eo_log_cv(st(A, C), st(A0, C), 1:n, prm$log_cons_floor, tol = 0.01)
ok(max(abs(x8 - x2)) <= 0.02, "offer values at offer_cv_tol = 0.01 are within two cents of the tight solution")
cmpst <- function(A) { s <- st(A, C); kk <- 1:100; av <- matrix(TRUE, 100, k, dimnames = list(NULL, fm_alts))
  av[, seq(2, k, 3)] <- FALSE                              # some alternatives have no buy-in variant
  s$cmp <- list(kk = kk, A0 = A, avB = av, C = C[kk, ] * 0.8, O = lapply(costs, function(o) o[kk, ] * 0.7), sh = s$shift[kk, ] + 0.1, lam = 0.4, rows = kk)
  s$A[kk, ] <- A[kk, ] | av; s }
wi <- cmpst(A); wo <- cmpst(A0); h <- 0.5; fl <- prm$log_cons_floor
for (z in list(wi, wo)) {      # wo: alternatives open only through the buy-in variant
  v <- mbi_log_value_f(z, 1:n, 100, fl, derivative = TRUE)
  num <- -(mbi_log_value_f(z, 1:n, 100 + h, fl) - mbi_log_value_f(z, 1:n, 100 - h, fl)) / (2 * h)
  ok(identical(v$L, mbi_log_value_f(z, 1:n, 100, fl)) && max(abs(v$marginal / num - 1)) < 1e-4, "buy-in composite: analytic derivative matches a finite difference")
}
hook <- function(s) { s$value <- function(st, rows, charge, floor, derivative) { v <- mbi_log_value_f(st, rows, charge, floor, derivative); if (derivative) v else list(L = v) }; s }
ok(max(abs(mbi_log_cv_f(wi, wo, 1:n, fl) - eo_log_cv(hook(wi), hook(wo), 1:n, fl, tol = 0.01))) <= 0.02, "buy-in composite: Newton and bisection give the same offer value")
cat("test_joint_solver: all passed\n")
