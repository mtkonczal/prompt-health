# test_projection_seams.R: projection years pass the right prices, incomes and rules from one step to the next. Made-up inputs; test_projection_seams_2030.R does the same on real people.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_projection_seams.R
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
source("choice_model/tests/helpers.R")
fails <- 0L
ok <- function(cond, msg) { good <- isTRUE(tryCatch(cond, error = function(e) { cat("     error:", conditionMessage(e), "\n"); FALSE }))
  cat(if (good) "ok  " else "FAIL", msg, "\n"); if (!good) fails <<- fails + 1L }
near <- function(a, b, tol = 1e-12) isTRUE(all.equal(as.numeric(a), as.numeric(b), tolerance = tol))

# ---- 1. The year-t poverty guideline leaves proj_inputs() on the prm every later caller uses ----
p <- data.table(A_AGE = c(30L, 50L), A_SEX = 1:2, wgt = 1e6, pe_slcsp_tu = 6000, pe_aca_magi_fpl_pct = c(200, 300))
p[, paste0("hs_spend_", 1:16) := 1000]
pop <- list(ratio = CJ(year = 2030L, g = 0:17, A_SEX = 1:2)[, ratio := 1])
ix <- data.table(year = 2030L, I = 1.16, H = 1.20, r = 1.04, k = 1.05, a = 1.06)
prm <- simple_params(); sch <- applicable_pct_schedules()
ok(near(proj_inputs(p, prm, sch, ix, pop)$prm$pov_scale, 1 / 1.05), "proj_inputs() returns prm with pov_scale = 1 / k_t")
prm_ni <- prm; prm_ni$proj_parts <- c("pop", "price")
ok(near(proj_inputs(p, prm_ni, sch, ix, pop)$prm$pov_scale, 1), "with the income part off, pov_scale stays at 1")

# ---- 2. eo_scenario() returns the offer states its solution used ----
local({
  saved <- mget(c("eo_wtp", "eo_offer_response", "eo_drop_vectors", "solve_premiums"), envir = globalenv())
  on.exit(for (n in names(saved)) assign(n, saved[[n]], envir = globalenv()))
  h <- data.table(src = "s", row = 1L, wgt = 1, d = 0, dW = 0, wtp_w = 1, P_eff = 0)
  assign("eo_wtp", function(...) list(s = 0, f1 = 0, f2 = 0), envir = globalenv())
  assign("eo_offer_response", function(...) list(holders = h, gainers = data.table(src = "s", row = 1L, wgt = 1, g = 0, P_eff = 0)), envir = globalenv())
  assign("eo_drop_vectors", function(...) "dv", envir = globalenv())
  assign("solve_premiums", function(...) list(phi = 1), envir = globalenv())
  prm$offer_outer_tol <- NULL; prm$synthetic_firms_file <- NULL; prm$offer_gain_dw <- "holders"
  gain <- list(S = "Sg", F = "Fg", V0 = "V0_gain", nh = data.table(src = "s", row = 1L, cell = "all"))
  run <- function(g) eo_scenario("S", "F", prm, NULL, NULL, 1, 0, V0 = "V0_kept", h = h, passes = 1, gain = g)
  ok(identical(run(gain)$V0, "V0_gain"), "two-way offers: returned V0 is the gain universe's, matching $dv")
  ok(identical(run(NULL)$V0, "V0_kept"), "one-way offers: returned V0 is the state's own")
})

# ---- 3. Path ledger in nominal dollars: wages and the OASDI cap grow with incomes ----
row <- data.frame(A_AGE = 35L, pe_medicaid_group = "not_eligible", pe_chip_eligible = FALSE,
                  pe_fed_payroll_mtr_wages = 0.24, pe_wages = 180000, wgt = 1e6)
held <- transform(row[FALSE, ], cov_medicaid_adj = integer())
S <- list(d = row, sg = list(held_constant = held))
mem <- transform(row[c(1, 1), ], h = 1L, pid = 1:2, pub = FALSE, is_o1 = c(TRUE, FALSE), is_o2 = c(FALSE, TRUE), lawful = TRUE)
F <- list(fam = list(mem = mem, hiu = data.frame(n_mod = 2L, n_hc_on_plan = 0, W = 2e6, pid1 = 1L, pid2 = 2L), held_constant = held))
ev <- function(x) { fp <- matrix(0, 1L, length(fm_alts), dimnames = list(NULL, fm_alts)); fp[, c("UN", "S12")] <- c(1 - x, x)
  list(sP = cbind(ESI = x, UN = 1 - x, MCD = 0), fP = fp) }
pl <- simple_params(ledger_esi_budget_split = TRUE, ledger_oasdi_cap_prorate = TRUE)
line <- function(...) ledger_path_lines(S, F, ev(1), ev(0.5), 2030, pl, e_nd = ev(0.75), ...)
I <- 1.16
got <- tryCatch(line(income_index = I), error = function(e) { cat("     error:", conditionMessage(e), "\n"); NULL })
# By hand: price the year's premium in 2026 income dollars against 2026 wages and the 2026 cap, then multiply by I.
g <- pl$esi_prem_growth_2026 * ledger_esi_index(2030) / I
tx <- lapply(list(ev(1), ev(0.75), ev(0.5)), function(e) ledger_esi_tax_state(S, F, e, pl, g, ledger_mtr(S, F), budget_split = TRUE))
hand <- I * ledger_esi_change(tx[[1]], tx[[2]], tx[[3]], pl$esi_decline_passthrough)$gain[["total"]]
ok(near(got$esi_revenue_gain_B, hand), "ledger_path_lines(income_index = I) = I x the revenue gain at 2026 wages and cap")
ok(got$esi_revenue_gain_B > line()$esi_revenue_gain_B, "holding wages and the cap at 2026 dollars understated the revenue gain near the cap")
ok(near(line(income_index = I, esi_index = ledger_esi_index(2030))$esi_revenue_gain_B, got$esi_revenue_gain_B), "esi_index = JCT's index is the default")
ok(line(income_index = I, esi_index = 1.1)$esi_revenue_gain_B < line(income_index = I, esi_index = 1.2)$esi_revenue_gain_B && near(line(esi_index = 1.1)$esi_index, 1.1), "a slower employer premium path gives a smaller revenue gain, and is reported")
ok(near(got$esi_on_budget_gain_B + got$esi_off_budget_gain_B, got$esi_revenue_gain_B), "on- plus off-budget parts add to the total")
ok(near(got$medicaid_change_B, line()$medicaid_change_B), "the Medicaid line is already nominal and does not move with income_index")
ok(near(po_exclusion_split(S, F, ev(0.5), ev(0.75), ev(0.5), ev(0.75), 2030, pl, ledger_mtr(S, F), income_index = I)[["total"]],
        -I * ledger_esi_change(tx[[2]], tx[[3]], tx[[3]], pl$esi_decline_passthrough)$gain[["total"]]),
   "po_exclusion_split() uses the same nominal convention")

# When only the second spouse has an offer (pid1 = that spouse), the default rate and the wages must both be theirs.
F2 <- F; F2$fam$mem$pe_fed_payroll_mtr_wages <- c(0.12, 0.35); F2$fam$mem$pe_wages <- c(20000, 90000)
F2$fam$hiu$pid1 <- 2L; F2$fam$hiu$pid2 <- NA_integer_
F2$fam$mem$is_o1 <- c(FALSE, TRUE); F2$fam$mem$is_o2 <- FALSE
ev1 <- function(x) { e <- ev(0); e$sP[, "ESI"] <- 0; e$fP[, "S12"] <- 0; e$fP[, c("UN", "S1")] <- c(1 - x, x); e }
gain2 <- function(mt = ledger_mtr(S, F2)) ledger_path_lines(S, F2, ev1(1), ev1(0), 2026, pl, mt, e_nd = ev1(1))$esi_revenue_gain_B
one <- F2; one$fam$mem$pe_fed_payroll_mtr_wages <- 0.35; one$fam$mem$pe_wages <- 90000
ok(near(ledger_path_lines(S, F2, ev1(1), ev1(0), 2026, pl, e_nd = ev1(1))$esi_revenue_gain_B,
        ledger_path_lines(S, one, ev1(1), ev1(0), 2026, pl, e_nd = ev1(1))$esi_revenue_gain_B), "a sole second-spouse offer is taxed at that spouse's own rate and wages")
ok(gain2(list(s = 0.24, h = 0.12, h2 = NA)) < gain2(), "pairing it with the first spouse's rate gives a different answer")

# ---- 4. Nominal lines outside the ledger: BHP, sec. 1332, public option ----
ok(near(proj_state_program_nominal(c(bhp = 2, section1332 = 3), list(I = 1.16, H = 1.20)), c(2.32, 3.60)),
   "BHP grows with income (already price-scaled); 1332 awards grow with premiums")
po <- list(backstop_B = 2, startup_B = 5)
ok(near(proj_po_net_outlay(po, 2028L, 2028L, 1.1), 7.7), "public option: backstop plus start-up outlay in the first year")
ok(near(proj_po_net_outlay(po, 2029L, 2028L, 1.1), 2.2), "public option: no start-up outlay after the first year")

# ---- 5. run_projection.R passes these conventions through (reads the script's calls; does not run it) ----
calls <- function(x, fn) if (is.call(x)) c(if (identical(x[[1]], as.name(fn))) list(x), unlist(lapply(as.list(x), calls, fn), recursive = FALSE)) else NULL
src <- parse("choice_model/run_projection.R"); find <- function(fn) unlist(lapply(as.list(src), calls, fn), recursive = FALSE)
for (fn in c("ledger_path_lines", "po_exclusion_split")) {
  x <- find(fn)
  ok(length(x) > 0 && all(vapply(x, function(k) identical(k$income_index, quote(ixy$I)), NA)), paste0("run_projection.R: every ", fn, "() call passes income_index"))
}
ok(all(vapply(find("ledger_path_lines"), function(k) { k <- match.call(ledger_path_lines, k); is.null(k$mt) && !is.null(k$esi_index) }, NA)), "run_projection.R: marginal rates come from the evaluated population; the employer premium path is passed")
ok(length(find("proj_po_net_outlay")) == 1L && length(find("proj_state_program_nominal")) == 1L, "run_projection.R: public option and BHP / 1332 lines use the helpers, once each")

# ---- 6. Mistakes on the command line stop the run ----
refuse <- function(...) { o <- suppressWarnings(system2("Rscript", c("choice_model/run_projection.R", "drift", ...), stdout = TRUE, stderr = TRUE)); if (is.null(attr(o, "status"))) "" else paste(o, collapse = " ") }
ok(grepl("Unknown year", refuse("2037", "baseline", "t")), "run_projection.R refuses a year outside 2026-2036")
ok(grepl("Unknown scenario", refuse("2027", "perm_ofers", "t")), "run_projection.R refuses an unknown scenario name")
ok(grepl("Unknown option", refuse("2027", "baseline", "t", "--config=x")), "run_projection.R refuses an unknown option")
ok(grepl("unexpected extra positional", refuse("2027", "baseline", "t", "x")), "run_projection.R refuses an extra argument")
ok(grepl("needs consecutive years", refuse("2027,2029", "perm_offers", "t", "--employers=gradual")), "gradual employers need consecutive years")
# A bad option with --overwrite must leave the earlier run's files alone.
keep_tag <- paste0("test_keep_", Sys.getpid()); keep <- file.path("choice_model/output", paste0("projection_drift_", keep_tag, c(".csv", ".progress")))
dir.create("choice_model/output", showWarnings = FALSE, recursive = TRUE); for (f in keep) writeLines("earlier run", f)
for (bad in list(c("po", "--po=rho=2"), c("po", "--po=rates=typo"), c("po", "--po_start=soon"), c("po", "--po_start=2028.9"), c("po", "--set=silver_load=FALSE"), c("baseline", "--align=MCDD")))
  ok(nzchar(refuse("2028", bad[1], keep_tag, bad[2], "--overwrite")) && all(file.exists(keep)) && all(vapply(keep, readLines, "") == "earlier run"),
     paste("run_projection.R", bad[2], "stops before the earlier run is replaced"))
# A failure the checks can't foresee keeps the earlier run as *.previous, even after a second failed try.
prev <- paste0(keep, ".previous")
for (try in 1:2) { bad <- refuse("2028", "baseline", keep_tag, "--set=base_file=missing.rds", "--overwrite")
  ok(grepl("already exists", refuse("2028", "baseline", keep_tag)), "run_projection.R: a kept earlier run also needs --overwrite"); writeLines("partial", keep[1])
  ok(nzchar(bad) && all(file.exists(prev)) && all(vapply(prev, readLines, "") == "earlier run"), paste("run_projection.R keeps the earlier run after failure", try)) }
invisible(file.remove(Filter(file.exists, c(keep, prev))))

# ---- 7. Separate 2026 worker-contribution growth (esi_contrib_growth_2026) & projection scaling ----
prm_cg0 <- simple_params(esi_contrib_mode = "size_mean", esi_prem_growth_2026 = 1.050)
prm_cg1 <- simple_params(esi_contrib_mode = "size_mean",
                                 esi_prem_growth_2026 = 1.050,
                                 esi_contrib_growth_2026 = c(single = 1672 / 1440, family = 7471 / 6850))
ct0 <- cm_esi_contrib(prm_cg0, c(NA_integer_), c(0.5))
ct1 <- cm_esi_contrib(prm_cg1, c(NA_integer_), c(0.5))
ok(abs(ct1$s_tot - 9325 * 1.050) < 1e-6 && abs(ct1$f_tot - 26993 * 1.050) < 1e-6 &&
   abs(ct1$s_ee - 1672) < 1e-6 && abs(ct1$f_ee - 7471) < 1e-6 &&
   abs(ct0$s_ee - 1440 * 1.050) < 1e-6 && abs(ct0$f_ee - 6850 * 1.050) < 1e-6,
   "esi_contrib_growth_2026 scales single/family worker contributions to $1,672/$7,471 while keeping total growth at 1.050")

# Projection year scaling check: worker contributions scale by ix$r in proj_inputs()
p_mini <- data.table(pid = 1:2, A_AGE = c(30L, 45L), A_SEX = c(1L, 2L), wgt = c(100, 100),
                     pe_aca_magi_fpl_pct = c(300, 400), pe_slcsp_tu = c(6000, 7000), fpl_proj_mkt = c(300, 400))
for (k in 1:16) p_mini[, (paste0("hs_spend_", k)) := 100 * k]
ix_syn <- data.table(year = 2027L, r = 1.065, k = 1.02, a = 1.01)
pop_syn <- list(ratio = CJ(year = 2027L, g = 0:17, A_SEX = 1:2)[, ratio := 1])
inp_syn <- proj_inputs(p_mini, prm_cg1, applicable_pct_schedules(), ix_syn, pop_syn)
ct_proj <- cm_esi_contrib(inp_syn$prm, c(NA_integer_), c(0.5))
ok(abs(ct_proj$s_ee - 1672 * 1.065) < 1e-6 && abs(ct_proj$f_ee - 7471 * 1.065) < 1e-6 &&
   abs(ct_proj$s_tot - 9325 * 1.050 * 1.065) < 1e-6,
   "proj_inputs() scales esi_contrib_growth_2026 by ix$r so projected worker contributions = 2026 value x r")

if (fails) stop(fails, " check(s) failed", call. = FALSE)
cat("test_projection_seams: all passed\n")
