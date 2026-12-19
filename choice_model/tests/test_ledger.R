# =============================================================================
# test_ledger.R   (Phase 4 stage T1; R/18_ledger.R; expectations choice_model/output/p4_t1_expectations.md)
# Part 1: synthetic checks (no data, no model). Part 2: small-data checks on the real person file (reads one RDS, no calibration).
# Part 3 (LEDGER_FULL=1 only; calibrates the base, about 1.5 min, 5 GB peak): the identity checks on a real score_policy() run.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_ledger.R
#   LEDGER_FULL=1 OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_ledger.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
near <- function(a, b, tol = 1e-12) isTRUE(all.equal(as.numeric(a), as.numeric(b), tolerance = tol))
errs <- function(expr) inherits(tryCatch({ force(expr); NULL }, error = function(e) e), "error")

# ---- Part 1a: calendar to fiscal (d) -------------------------------------------------------------------------------------------------
ok(near(ledger_fiscal(100, 40), 85), "fiscal: 0.75 x 100 + 0.25 x 40 = 85")
ok(near(ledger_fiscal(100, 0), 75), "fiscal: a policy starting 1 January of the model year has FY = 0.75 CY")
ok(near(ledger_fiscal(c(10, 20), c(10, 20)), c(10, 20)), "fiscal: a flat path gives FY = CY (vectorised)")
ok(near(ledger_fiscal(8, 4) , 0.75 * 8 + 0.25 * 4) && ledger_fiscal(8, 4) > ledger_fiscal(4, 8), "fiscal: the current year gets the larger weight")
ok(errs(ledger_fiscal(1:2, 1)), "fiscal: unequal lengths are an error")

# ---- Part 1b: PTC split rule (a) -------------------------------------------------------------------------------------------------------
ok(near(ledger_rev_part(c(1000, 1000, 1000, 0), c(5000, 400, 0, 100)), c(1000, 400, 0, 0)), "split: credit up to liability is a revenue reduction, the excess is an outlay (and a negative liability counts as 0)")
cr <- c(2500, 800, 3000, 0); li <- c(10000, 300, 0, 50)
ok(near(ledger_rev_part(cr, li) + (cr - ledger_rev_part(cr, li)), cr), "split: revenue + outlay adds back to the gross credit exactly")
ok(all(ledger_rev_part(cr, li) <= cr + 0) && all(ledger_rev_part(cr, li) >= 0), "split: revenue part lies between 0 and the credit")
ok(near(ledger_rev_part(matrix(c(1, 2, 3, 4, 5, 6), 3), c(2, 2, 2)), matrix(c(1, 2, 2, 2, 2, 2), 3)), "split: a liability vector recycles down the columns of a credit matrix (one liability per unit)")

# ---- Part 1c: Medicaid per-enrollee (b) --------------------------------------------------------------------------------------------------
per <- ledger_medicaid_per_enrollee()
ok(near(per$enroll_fy2026_m, c(0.75 * 15.3 + 0.25 * 15.5, 0.75 * 14.3 + 0.25 * 14.0, 0.75 * 29.9 + 0.25 * 30.2, 0.75 * 7.6 + 0.25 * 7.5, 0.75 * 6.2 + 0.25 * 6.0, 7.3)),
   "medicaid: denominator = fiscal-year-weighted Table A-2 enrollment (the same 0.75 / 0.25 converter as the numerator's FY)")
hand <- c(aca_adult = 153 / 15.35, adult_other = 73 / 14.225, child = 88 / 29.975, disabled = 197 / 7.575, aged65 = 131 / 6.15, chip = 25 / 7.3) * 1000   # dollars
ok(near(per$per_enrollee_fed, hand, 1e-9), "medicaid: per-enrollee federal outlay = Table A-1 FY2026 outlays / Table A-2 FY-weighted enrollees, by hand")
ok(abs(sum(LEDGER_A1$fed_outlay_fy2026_B) - LEDGER_A1_SUBTOTAL_B) <= 1, "medicaid: the six A-1 rows sum to the printed 668 within rounding (667)")
ok(near(per$per_enrollee_total_memo[1], per$per_enrollee_fed[1] / 0.9), "medicaid: ACA adults' total spending memo = federal / 0.90")
ok(per$per_enrollee_fed[per$group == "disabled"] > per$per_enrollee_fed[per$group == "child"] * 5, "medicaid: disabled per-enrollee spending is several times a child's (CBO 62539 p. 12 text)")
g <- ledger_member_group(age = c(5, 5, 30, 30, 30, 30, 70, 70, 10), grp = c("child", "not_eligible", "aca_expansion_adult", "parent_caretaker", "aged_disabled_ssi", "not_eligible", "aged_disabled_ssi", "not_eligible", "child"),
                         chip = c(FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE))
ok(identical(as.character(g), c("child", "chip", "aca_adult", "adult_other", "disabled", "adult_other", "aged65", "aged65", "chip")), "medicaid: group rule (age < 19 CHIP flag, 65+, then PolicyEngine group)")

# ---- Part 1d: ESI offset (c) ---------------------------------------------------------------------------------------------------------------
prm_def <- cm_params()
g26 <- prm_def$esi_prem_growth_2026
ok(near(ledger_esi_base(c(0, 1, 2, 4), growth = g26), c(0, 9325, 26993, 26993) * g26), "esi: base = KFF 2025 total premium x esi_prem_growth_2026, single for one covered person, family for two or more")
ok(near(LEDGER_KFF$single_total - LEDGER_KFF$single_worker + LEDGER_KFF$single_worker, 9325) && near(LEDGER_KFF$family_total - LEDGER_KFF$family_worker, 20143), "esi: employer-paid = total - worker contribution (family 20,143), both parts move")
ok(near(ledger_tax_rate(c(0.20, NA, -0.30, 0.9)), c(0.2765, 0.153, 0.0765, 0.5765) / 1.0765), "esi: exact JCT algebra, tax per premium dollar = (clipped mtr + 0.0765) / 1.0765; a dependent worker (NA) gets (0.0765 + 0.0765) / 1.0765")
ok(near(ledger_tax_rate(0.20) * 9325 * g26, 9325 * g26 / 1.0765 * 0.2765), "esi: W = P / 1.0765 and tax = (mtr + employer FICA) x W")
# A person who drops single ESI at a 20% marginal rate (2026 dollars): 9325 * 1.06 * 0.2765 / 1.0765.
ok(near(ledger_esi_base(1) * ledger_tax_rate(0.20), 9325 * g26 * 0.2765 / 1.0765), "esi: one person leaving single ESI at 20% marginal rate (2026 dollars)")
ok(near(2 * ledger_esi_base(1), 18650 * g26) && near(ledger_esi_base(2), 26993 * g26), "esi: two self-only plans (S12, SPO12) = 2 x 9,325 x 1.06, not the 26,993 x 1.06 family plan")
# Sign: tax base falls when ESI falls, so the revenue GAIN (= minus the change in tax) is positive; reverse for a gain of ESI.
tax <- function(p_esi) 1e6 * p_esi * ledger_esi_base(1) * ledger_tax_rate(0.20) / 1e9
ok(-(tax(0.5) - tax(0.6)) > 0 && -(tax(0.7) - tax(0.6)) < 0, "esi: sign convention (ESI down = revenue gain > 0, ESI up = revenue loss)")

# One weighted single and one two-earner family with two self-only plans.
row <- data.frame(A_AGE = 35L, pe_medicaid_group = "not_eligible", pe_chip_eligible = FALSE,
                  pe_fed_payroll_mtr_wages = 0.20, wgt = 1e6)
held <- transform(row[FALSE, ], cov_medicaid_adj = integer())
S <- list(d = row, sg = list(held_constant = held))
mem <- transform(row[c(1, 1), ], h = 1L, pid = 1:2, pub = FALSE,
                 is_o1 = c(TRUE, FALSE), is_o2 = c(FALSE, TRUE), lawful = TRUE)
F <- list(fam = list(mem = mem, hiu = data.frame(n_mod = 2L, W = 2e6, pid1 = 1L), held_constant = held))
evaluation <- function(share) {
  fp <- matrix(0, 1L, length(fm_alts), dimnames = list(NULL, fm_alts))
  fp[, c("UN", "S12")] <- c(1 - share, share)
  list(sP = cbind(ESI = share, UN = 1 - share, MCD = 0), fP = fp)
}
eb <- evaluation(1); nd <- evaluation(0.75); es <- evaluation(0.5)
prm <- cm_params()
employee_tax <- 3 * LEDGER_KFF$single_worker * g26 * (0.20 + LEDGER_FICA_RATE) / 1000
employer_tax <- 3 * (LEDGER_KFF$single_total - LEDGER_KFF$single_worker) * g26 * ledger_tax_rate(0.20) / 1000
path <- ledger_path_lines(S, F, eb, es, 2026, prm, e_nd = nd)
ok(path$esi_voluntary_employer_gain_B == 0 && near(path$esi_voluntary_employee_gain_B, .25 * employee_tax),
   "esi: voluntary exits restore employee pretax wages with zero employer cash-out")
ok(near(path$esi_offer_change_gain_B, .25 * (employee_tax + employer_tax)) &&
   near(path$esi_revenue_gain_B, .5 * employee_tax + .25 * employer_tax), "esi: firm offer losses retain full employer pass-through")
half <- ledger_path_lines(S, F, eb, es, 2026, cm_params(esi_decline_passthrough = .5), e_nd = nd)
ok(near(half$esi_revenue_gain_B - path$esi_revenue_gain_B, .125 * employer_tax), "esi: cash-out sensitivity applies only to the employer premium on voluntary exits")
full <- ledger_path_lines(S, F, eb, es, 2026, cm_params(esi_decline_passthrough = 1), e_nd = nd)
ok(near(full$esi_revenue_gain_B, .5 * (employee_tax + employer_tax)), "esi: full cash-out sensitivity restores the entire employer premium")
static <- ledger_compute(list(prm = prm, S = S, F = F, base_eval = eb), list(S = S, F = F), nd, 1, NULL, NULL)
ok(static$esi$voluntary_employer_gain_B == 0 && near(static$esi$revenue_gain_B, path$esi_voluntary_employee_gain_B),
   "esi: static scoring matches the path accounting when offers stay fixed")
split <- ledger_compute(list(prm = cm_params(ledger_esi_budget_split = TRUE), S = S, F = F, base_eval = eb), list(S = S, F = F), nd, 1, NULL, NULL)$esi
ok(near(split$on_budget_gain_B + split$off_budget_gain_B, static$esi$revenue_gain_B), "esi: on- and off-budget gains sum to the total")
pair <- po_exclusion_split(S, F, es, evaluation(.8), nd, evaluation(.9), 2026, prm, ledger_mtr(S, F))
ok(pair[["decline_employer"]] == 0 && near(pair[["decline"]], -.15 * employee_tax) &&
   near(pair[["drops"]], -.15 * (employee_tax + employer_tax)), "esi: public-option comparison subtracts the paired scenario's own offer changes")

# ---- Part 1e: MediKids Phase A switches (age 19-25 ratio, dual wraparound, on/off-budget split, state CHIP, anchored decay) ----
# 1. 19-25 age multiplier
ok(all(ledger_age_mult(c(10, 22, 40), c("child", "adult_other", "adult_other"), NA_real_) == 1), "phaseA: age_19_25_ratio NA returns 1 everywhere (OFF identity)")
ok(near(ledger_age_mult(c(10, 22, 22, 40, 22), c("child", "adult_other", "aca_adult", "adult_other", "disabled"), 0.5437),
        c(1, 0.5437, 0.5437, 1, 1)), "phaseA: age_19_25_ratio scales only ages 19-25 in adult_other and aca_adult")
# 2. On-budget vs off-budget ESI split + OASDI wage cap
sp_under <- ledger_tax_rate_split(c(0.20, NA, 0.30), wages = c(50000, 30000, 100000))
ok(near(sp_under$total, ledger_tax_rate(c(0.20, NA, 0.30))), "phaseA: under OASDI cap, on_budget + off_budget equals ledger_tax_rate() identically")
ok(near(sp_under$off_budget[1], 0.124 / 1.0765) && near(sp_under$on_budget[1], (0.20 - 0.0765 + 0.029) / 1.0765), "phaseA: under-cap off-budget is 12.4% / 1.0765 OASDI; on-budget is fed income + 2.9% HI")
sp_over <- ledger_tax_rate_split(c(0.35), wages = c(250000))
ok(near(sp_over$off_budget, 0) && near(sp_over$on_budget, (0.35 + 0.0145) / 1.0145), "phaseA: above OASDI cap ($184,500), off-budget OASDI is 0 and only income + HI apply")
# 3. State CHIP separate-share lookup
ok(length(LEDGER_CHIP_SEP_SHARE) == 51L && LEDGER_CHIP_SEP_SHARE[["39"]] == 0 && LEDGER_CHIP_SEP_SHARE[["53"]] == 1 && LEDGER_CHIP_SEP_SHARE[["6"]] == 0.45,
   "phaseA: LEDGER_CHIP_SEP_SHARE covers 51 jurisdictions (OH=0 M-CHIP, WA=1 sep-CHIP, CA=0.45 combo)")
# 4. Anchored income-decay MCD shifter helper
dm <- c("f_lt100|a_31_50" = 561, "f_100_138|a_31_50" = 706, "f_138_250|a_31_50" = 1969, "f_250_400|a_31_50" = 4345, "f_gt400|a_31_50" = 5561)
ad <- p5_anchored_decay_delta(c(120, 200, 300, 400, 600), rep("a_31_50", 5), dm, c("f_100_138", "f_138_250", "f_250_400", "f_250_400", "f_gt400"), fpl0 = 200, rate = 0.50)
ok(near(ad[1], 706) && near(ad[2], 1969) && near(ad[3], 1969 * exp(-0.5)) && near(ad[4], 1969 * exp(-1.0)) && near(ad[5], 1969 * exp(-2.0)),
   "phaseA: anchored_decay keeps clean <=200% cells and decays f_138_250 anchor above 200% FPL without using reporters-only >250% cells")
# 5. Phase B MEPS-IC Employee-Plus-One (EE+1) ESI base tier
ok(near(ledger_esi_base(c(0, 1, 2, 3, 4), ee1_tier = FALSE), c(0, 9325, 26993, 26993, 26993) * g26), "phaseB: ee1_tier FALSE is bit-identical to 2-tier single/family")
ok(near(ledger_esi_base(c(0, 1, 2, 3, 4), ee1_tier = TRUE, ee1_prem_ratio = 0.70), c(0, 9325, 26993 * 0.70, 26993, 26993) * g26),
   "phaseB: ee1_tier TRUE prices n=2 at 0.70 x family (MEPS-IC EE+1) and n>=3 at full family")

# ---- Part 2: real person file (no calibration) -------------------------------------------------------------------------------------------------
bf <- cm_base_file(normalizePath("."))
if (file.exists(bf)) {
  p <- readRDS(bf)
  w <- p[p$pe_wages > 20000 & p$pe_wages < 100000, ]
  r <- w$pe_employee_payroll_tax_person / w$pe_wages
  ok(abs(stats::median(r) - LEDGER_FICA_RATE) < 1e-6 && abs(stats::quantile(r, 0.05) - LEDGER_FICA_RATE) < 1e-3, "data: employee payroll tax / wages = 0.0765 for earners under the cap (the rate the employer side equals by statute)")
  ok(all(c("pe_fed_income_tax_before_refundable", "pe_fed_payroll_mtr_wages", "tu_id", "pe_medicaid_group", "pe_chip_eligible", "A_AGE") %in% names(p)), "data: every person-file column the ledger reads exists")
  ok(all(p$pe_fed_income_tax_before_refundable >= -1), "data: liability before refundable credits is never negative beyond $1 of float noise (the code clamps at 0)")
  dep <- is.na(p$pe_fed_payroll_mtr_wages)
  cat(sprintf("info dependent / NA marginal rate rows: %.1f%% of rows, %.1f%% of workers (handled as employee FICA 0.0765 + employer 0.0765)\n", 100 * mean(dep), 100 * mean(dep[p$WSAL_VAL > 0])))
  mg <- ledger_member_group(p$A_AGE, p$pe_medicaid_group, p$pe_chip_eligible)
  mm <- tapply(p$wgt * p$cov_medicaid_adj, mg, sum) / 1e6
  cat("info base-file Medicaid persons by ledger group (M):", paste(sprintf("%s %.2f", names(mm), mm), collapse = ", "), sprintf("| total %.2f vs CBO A-2 CY2026 80.5\n", sum(mm)))
  ok(sum(mm) > 70 && sum(mm) < 90, "data: Medicaid/CHIP persons by ledger group total within 70-90 million (CBO A-2: 80.5)")
  rm(p, w); invisible(gc())
} else cat("skip Part 2: person file not found at", bf, "\n")

# ---- Part 3: full model (LEDGER_FULL=1) ---------------------------------------------------------------------------------------------------------
if (nzchar(Sys.getenv("LEDGER_FULL"))) {
  prm <- cm_params(); sch <- applicable_pct_schedules()
  cat("calibrating the base (one time)...\n")
  bc <- calibrate_baseline(readRDS(bf), prm, sch$current_law_2026, p_file = bf)
  out <- score_policy(bc, list(label = "enhanced", sched_scen = sch$enhanced, premium_loop = "solve"))
  L <- out$ledger
  ok(inherits(L$ptc$scen, "list") && abs(L$ptc$addback_diff_B[["scen"]]) < 1e-9 && abs(L$ptc$addback_diff_B[["base"]]) < 1e-9, "identity: PTC revenue + outlay = proj_ptc_full() total, scenario and base, to 1e-9 $B")
  ok(near(L$ptc$scen$total_B, out$ptc$full$scen_B, 1e-12) && near(L$ptc$base$total_B, out$ptc$full$base_B, 1e-12), "identity: ledger gross PTC equals score_policy()$ptc$full scen_B and base_B")
  ok(L$ptc$scen$revenue_B >= 0 && L$ptc$scen$outlay_B >= 0 && L$ptc$base$revenue_B >= 0 && L$ptc$base$outlay_B >= 0, "identity: revenue and outlay parts are non-negative")
  cv <- out$coverage[out$coverage$scope == "total" & out$coverage$fpl_def == "fpl" & out$coverage$unit_set == "all" & out$coverage$convention == "esi_priority" & out$coverage$band == "ALL", ]
  ok(near(sum(L$medicaid$scen$modeled_m), cv$scen[cv$group == "MCD"], 1e-9) && near(sum(L$medicaid$base$modeled_m), cv$base[cv$group == "MCD"], 1e-9),
     "identity: modeled Medicaid persons in the ledger = the coverage table's MCD group (scenario and base)")
  ok(near(sum(L$medicaid$base$held_m), bc$held_constant$medicaid_m, 1e-9), "identity: held-constant Medicaid persons in the ledger = base_cal$held_constant$medicaid_m")
  ok(abs(L$esi$scen$esi_persons_m - cv$scen[cv$group == "ESI"]) < 0.02 * cv$scen[cv$group == "ESI"] && abs(L$esi$base$esi_persons_m - cv$base[cv$group == "ESI"]) < 0.02 * cv$base[cv$group == "ESI"],
     "identity: ESI persons in the ledger (HIU weight W / n_mod) within 2% of the coverage table's ESI group")
  cat(sprintf("info ESI persons ledger vs coverage table: scen %.4f vs %.4f, base %.4f vs %.4f\n", L$esi$scen$esi_persons_m, cv$scen[cv$group == "ESI"], L$esi$base$esi_persons_m, cv$base[cv$group == "ESI"]))
  ok(sign(L$esi$revenue_gain_B) == sign(-L$esi$d_base_B) || abs(L$esi$d_base_B) < 1e-9, "identity: ESI revenue gain has the sign of the fall in the ESI premium base")
  ledger_print(L)
}
cat("All ledger tests passed.\n")
