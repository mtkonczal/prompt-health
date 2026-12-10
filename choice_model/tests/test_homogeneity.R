# Unit test for 1-homogeneous projection scaling (R/13b_projection_fast.R).
# Run from the project root (full data, ~2.5 min: 90 s 2026 setup + two builds):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_homogeneity.R
# Env: HOMOG_YEARS (default "2027"), e.g. "2027,2028"; HISIM_REF_ROOT (checkout that holds
# references/code_releases/... when the worktree lacks it; read only).
#
# Checks that proj_build(fast = TRUE) reproduces proj_build(fast = FALSE):
#   - every singles and family moment (e, v) and every family claims vector;
#   - eval_both() outputs (choice probabilities, R, enrollment) at base and aligned settings;
#   - the guards: each broken precondition must switch the fast path off.
# Tolerances. e, claims, probabilities, R: max abs diff < 1e-10. Variances v: |dv| / max(e^2 + v, 1) < 1e-10
# (relative to the second moment; floor 1 dollar^2). v = E[O^2] - e^2 with e^2 up to ~1e9 dollars^2,
# so one double rounding is ~1e-7 absolute in BOTH paths; an absolute 1e-10 on v cannot be met by any
# reordering of the arithmetic (audit note). The clamp order is as in the full path: pmax(m2 - e^2, 0) * R/(R-1).
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
mabs <- function(a, b) max(abs(a - b))
mrel <- function(a, b) max(abs(a - b) / pmax(abs(b), 1))
tol <- 1e-10
years <- as.integer(strsplit(Sys.getenv("HOMOG_YEARS", "2027"), ",")[[1]])
root <- normalizePath("."); ref_root <- if (file.exists(file.path(root, "references/code_releases/github/premium-growth-model/prepped_data/mad/b251028i/macro_forecast.csv"))) root else Sys.getenv("HISIM_REF_ROOT", root)

prm <- cm_params(); sch <- applicable_pct_schedules()
p26 <- readRDS(cm_base_file(root))
plans26 <- build_plan_designs(p26, prm)
S26 <- setup_singles(p26, prm, sch$current_law_2026, plans26)
F26 <- setup_families(p26, prm, sch$current_law_2026, plans26)
S26$cal0 <- S26$cal; F26$cal0 <- F26$cal
ix <- proj_indices(ref_root); pop <- proj_pop_ratios(ref_root)

# v is computed as E[O^2] - e^2, so its rounding noise scales with the SECOND MOMENT m2 = e^2 + v, not with v:
# a household whose OOP barely varies has v ~ 0 but e^2 ~ 1e8-1e9, giving ~1e-7 absolute noise in either path.
# The relative error of v is therefore measured against max(m2, 1).
vrel <- function(a, b) max(abs(a$v - b$v) / pmax(b$e^2 + b$v, 1))
cmp_mom <- function(a, b, what) {
  for (nm in names(b)) {
    ok(mabs(a[[nm]]$e, b[[nm]]$e) < tol && vrel(a[[nm]], b[[nm]]) < tol,
       sprintf("%s %s: e abs %.1e, v rel-to-m2 %.1e (v abs %.1e)", what, nm, mabs(a[[nm]]$e, b[[nm]]$e), vrel(a[[nm]], b[[nm]]), mabs(a[[nm]]$v, b[[nm]]$v)))
  }
}
for (yr in years) {
  cat("== year", yr, "\n")
  inp <- proj_inputs(p26, prm, sch, ix[year == yr], pop)
  full <- proj_build(inp, S26, F26, fast = FALSE)
  fast <- proj_build(inp, S26, F26, fast = TRUE)
  ok(all(fast$fast), "fast path was actually used for singles and families")
  ok(identical(names(fast$S$mom$plan), names(full$S$mom$plan)) && identical(names(fast$F$mom), names(full$F$mom)), "moment objects have the same names")
  cmp_mom(c(fast$S$mom$plan, fast$S$mom["un"], fast$S$mom["mcd"]), c(full$S$mom$plan, full$S$mom["un"], full$S$mom["mcd"]), "singles")
  cmp_mom(fast$F$mom, full$F$mom, "family")
  # Claims are O(1e5-1e6) dollars per HIU, so one double rounding is ~1e-10 absolute: tested relative (< 1e-12, floor 1), abs reported.
  ok(all(vapply(names(full$F$ca), function(n) mrel(fast$F$ca[[n]], full$F$ca[[n]]) < 1e-11, logical(1))),   # noise scales with spending (~1e5), not claim size; observed max 9e-13
     sprintf("family claims (%d vectors): max abs %.1e, max rel %.1e", length(full$F$ca),
             max(vapply(names(full$F$ca), function(n) mabs(fast$F$ca[[n]], full$F$ca[[n]]), numeric(1))),
             max(vapply(names(full$F$ca), function(n) mrel(fast$F$ca[[n]], full$F$ca[[n]]), numeric(1)))))
  ok(mrel(fast$F$fam$Sp, full$F$fam$Sp) < tol, sprintf("family draws: attached Sp = r x 2026 draws (max rel %.1e)", mrel(fast$F$fam$Sp, full$F$fam$Sp)))
  # Every other element of fam (and of F / S outside the moments) must be identical between the paths: the
  # fast path builds fam with 2 draws, and the draws feed nothing but Sp. Compared column by column.
  fa <- fast$F$fam; fu <- full$F$fam
  ok(identical(names(fa), names(fu)), "fam: same elements")
  for (nm in setdiff(names(fu), "Sp")) {
    if (data.table::is.data.table(fu[[nm]])) {
      ok(identical(names(fa[[nm]]), names(fu[[nm]])) && all(vapply(names(fu[[nm]]), function(cn) identical(fa[[nm]][[cn]], fu[[nm]][[cn]]), logical(1))),
         sprintf("fam$%s: all %d columns identical (%d rows)", nm, ncol(fu[[nm]]), nrow(fu[[nm]])))
    } else ok(identical(fa[[nm]], fu[[nm]]), sprintf("fam$%s identical", nm))
  }
  # identical() can differ on data.table internals (self-reference pointers); all.equal(tolerance = 0) compares values exactly.
  exact <- function(a, b) isTRUE(all.equal(a, b, tolerance = 0, check.attributes = FALSE))
  ok(exact(fast$F$tc, full$F$tc), "F$tc exactly equal")
  ok(exact(fast$plans, full$plans), "plans exactly equal")
  ok(exact(fast$S$d, full$S$d) && identical(fast$S$sg$P, full$S$sg$P) && identical(fast$S$sg$S, full$S$sg$S), "singles d, P, S exactly equal")
  # eval_both at base (factor 1, current law) and under two alignment settings (year constants on MCD / MKT shifters)
  cl <- inp$sched$current_law; prm_t <- inp$prm
  for (cst in list(c(MCD = 0, MKT = 0, ESI = 0, OFF = 0), c(MCD = 400, MKT = -250, ESI = 0, OFF = 0))) {
    lab <- paste(names(cst), cst, collapse = " ")
    A <- proj_align(fast$S, fast$F, cst); B <- proj_align(full$S, full$F, cst)
    ea <- eval_both(A$S, A$F, prm_t, cl, 1); eb <- eval_both(B$S, B$F, prm_t, cl, 1)
    ok(mabs(ea$sP, eb$sP) < tol && mabs(ea$fP, eb$fP) < tol,
       sprintf("eval_both [%s]: choice probs abs singles %.1e, families %.1e", lab, mabs(ea$sP, eb$sP), mabs(ea$fP, eb$fP)))
    ok(abs(ea$R - eb$R) < tol && abs(ea$claims - eb$claims) / abs(eb$claims) < tol, sprintf("eval_both [%s]: R %.6f, abs diff %.1e", lab, eb$R, abs(ea$R - eb$R)))
    ok(mabs(proj_modeled(ea), proj_modeled(eb)) < 1e-6, sprintf("eval_both [%s]: modeled enrollment abs %.1e (persons)", lab, mabs(proj_modeled(ea), proj_modeled(eb))))
  }
  rm(full, fast); invisible(gc())
}

# ---- Guards: a broken precondition must switch the fast path off -------------------------------
inp <- proj_inputs(p26, prm, sch, ix[year == years[1]], pop)
brk <- function(f) { i <- inp; i$prm <- f(i$prm); length(proj_hom_static_ok(i)) > 0 }
ok(length(proj_hom_static_ok(inp)) == 0, "guards: all preconditions hold for the default year-t inputs")
ok(brk(function(q) { q$un_cap <- c(c0 = 5000, c1 = 0); q }), "guard: finite uninsured cap")
ok(brk(function(q) { q$un_wealth <- TRUE; q }), "guard: un_wealth")
ok(brk(function(q) { q$generosity <- TRUE; q }), "guard: generosity")
ok(brk(function(q) { q$utility_form <- "2021"; q }), "guard: utility form changes between years")
log_inp <- inp
log_inp$prm$utility_form <- log_inp$prm26$utility_form <- "2021"
ok(length(proj_hom_static_ok(log_inp)) == 0, "guard: log utility can reuse exact moments when the remaining conditions hold")
ok(brk(function(q) { q$tier_ded <- q$tier_ded * 1.01; q }), "guard: deductibles not r x 2026")
ok(brk(function(q) { q$tier_c1 <- q$tier_c1 + 0.01; q }), "guard: coinsurance changed")
ok(brk(function(q) { q$mcd_oop_share <- 0.03; q }), "guard: Medicaid share changed")
ok(brk(function(q) { q$family_seed <- 1L; q }), "guard: draw seed changed")
ok(length(proj_hom_data_ok(inp, S26 = S26, sg = list(P = S26$sg$P + 1e-6, S = S26$sg$S * inp$ix$r, d = S26$d))) > 0, "guard: changed hs_prob (singles)")
fam_bad <- F26$fam; fam_bad$mem <- data.table::copy(F26$fam$mem); fam_bad$mem[1, pub := !pub]
ok(length(proj_hom_data_ok(inp, F26 = F26, fam = fam_bad)) > 0, "guard: changed family cover pattern")
# Fail-closed guards (reviewer hardening): fields and columns nobody planned for must switch the fast path off.
ok(brk(function(q) { q$medicare_buyin_design <- list(D = 500, M = 3000); q }), "guard (fail closed): unknown new prm field differing from 2026")
ok(brk(function(q) { q$esi_plan$c1 <- q$esi_plan$c1 + 0.05; q }), "guard (fail closed): ESI coinsurance (nested field)")
ok(!brk(function(q) { q$esi_ee_contrib_single <- q$esi_ee_contrib_single * 1.2; q$affordability_pct <- 11; q$year <- 2035L; q$pov_scale <- 0.9; q }),
   "guard: whitelisted fields (ESI contribution, affordability pct, year, pov_scale) may move")
r_t <- inp$ix$r; pl <- proj_plan_table(inp$prm)
ok(length(proj_hom_plans_ok(pl, inp$prm26, r_t)) == 0, "plans guard: year-t plan table passes")
ok(length(proj_hom_plans_ok(data.table::copy(pl)[, av_our_pop := 0.7], inp$prm26, r_t)) == 0, "plans guard: av_our_pop (reported only) may differ")
ok(length(proj_hom_plans_ok(data.table::copy(pl)[, public_option_D := 1], inp$prm26, r_t)) > 0, "plans guard (fail closed): unknown extra plan column")
ok(length(proj_hom_plans_ok(data.table::copy(pl)[, gen_m := 1], inp$prm26, r_t)) > 0, "plans guard: generosity column")
ok(length(proj_hom_plans_ok(data.table::copy(pl)[, c1 := c1 * r_t], inp$prm26, r_t)) > 0, "plans guard: coinsurance rate scaled by r is rejected")
ok(length(proj_hom_plans_ok(data.table::copy(pl)[, M := M * 1.001], inp$prm26, r_t)) > 0, "plans guard: OOP max not r x 2026")
ok(length(proj_hom_plans_ok(pl[.N:1], inp$prm26, r_t)) > 0, "plans guard: plan order changed")
cat("ALL HOMOGENEITY TESTS PASSED\n")
