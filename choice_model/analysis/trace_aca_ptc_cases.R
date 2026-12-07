# =============================================================================
# trace_aca_ptc_cases.R
# Hand-priced enhanced-PTC cases for the D34 credit-term trace
# (docs/research/decisions/aca_ptc_trace_decisions.md, "Independent checks").
#
# Sources NO model code. The age curve, applicable-percentage schedules, poverty
# guidelines, child cap and firewall are re-typed here from the statute and rules:
#   - IRC 36B(b)(2), (b)(3)(A)(iii) as amended by ARPA s. 9661 (0/2/4/6/8.5%, no cap above 400%)
#   - Treas. Reg. 1.36B-3: one full contribution per coverage family; credit = min(benchmark - contribution, premium)
#   - 45 CFR 147.102(c): federal default age curve (PY2018+), only the three oldest covered children under 21 rated
#   - 2025 HHS poverty guidelines (used for PY2026): 15,650 + 5,500 per person (48 states/DC)
#   - Firewall after T.D. 9968 (2023): worker barred if self-only contribution affordable;
#     family members barred if family contribution affordable (9.96% for 2026, Rev. Proc. 2025-25)
#
# Part A: stylized cases with stated inputs and arithmetic. The age-21 base premium
#   B21 = 6,000 is an ILLUSTRATIVE input, not a model or market estimate.
# Part B: if the trace has run, recompute the real case units it extracted
#   (results/aca_ptc_reconciliation/trace/case_*.csv) from their raw inputs and compare
#   with the model's B, RC and credit.
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/trace_aca_ptc_cases.R [--trace-dir=...]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
hit <- grep("^--trace-dir=", args, value = TRUE)
trace_dir <- if (length(hit)) sub("^--trace-dir=", "", hit[1]) else "results/aca_ptc_reconciliation/trace"

# ---- Re-typed rules ------------------------------------------------------------
age_factor <- function(age) {
  curve <- c(0.765, 0.833, 0.859, 0.885, 0.913, 0.941, 0.970,                       # 0-14, 15, ..., 20
             1.000, 1.000, 1.000, 1.000, 1.004, 1.024, 1.048, 1.087, 1.119,          # 21-29
             1.135, 1.159, 1.183, 1.198, 1.214, 1.222, 1.230, 1.238, 1.246, 1.262,   # 30-39
             1.278, 1.302, 1.325, 1.357, 1.397, 1.444, 1.500, 1.563, 1.635, 1.706,   # 40-49
             1.786, 1.865, 1.952, 2.040, 2.135, 2.230, 2.333, 2.437, 2.548, 2.603,   # 50-59
             2.714, 2.810, 2.873, 2.952, 3.000)                                      # 60-64
  a <- pmin(pmax(floor(age), 14), 64)
  curve[a - 13]
}
enhanced_pct <- function(fpl) {
  # ARPA: 0% to 150%; 0-2% 150-200; 2-4% 200-250; 4-6% 250-300; 6-8.5% 300-400; 8.5% at and above 400.
  k <- c(0, 150, 200, 250, 300, 400); v <- c(0, 0, 2, 4, 6, 8.5)
  ifelse(fpl >= 400, 8.5, approx(k, v, xout = pmax(fpl, 0), rule = 2)$y)
}
poverty <- function(n, state = 0) ifelse(state == 2, 19550 + 6880 * (n - 1), ifelse(state == 15, 17990 + 6330 * (n - 1), 15650 + 5500 * (n - 1)))
# Rated members: covered (enrolled and credit-eligible) members; only the three oldest children under 21 are rated.
rated_sum <- function(ages) {
  kids <- sort(ages[ages < 21], decreasing = TRUE)
  sum(age_factor(ages[ages >= 21])) + sum(age_factor(head(kids, 3)))
}
credit <- function(bench, rc, premium) min(max(bench - rc, 0), premium)

# ---- Part A: stylized cases ------------------------------------------------------
B21 <- 6000      # illustrative age-21 silver benchmark, annual dollars
BRONZE <- 0.80   # illustrative bronze-to-silver price ratio
cases <- list()
add <- function(case, rule, bench, rc, premium, statutory, model_rule, note) {
  cases[[length(cases) + 1L]] <<- data.table(case, rule, benchmark = bench, contribution = rc, premium,
                                             statutory_credit = statutory, model_rule_credit = model_rule, note)
}
# 1. Couple 60 and 62, no offers, 450% FPL, silver.
inc <- 4.5 * poverty(2); b <- B21 * (age_factor(60) + age_factor(62)); rc <- enhanced_pct(450) / 100 * inc
add("couple_60_62_450pct", "family = sum of age-rated members; one contribution", b, rc, b, credit(b, rc, b), credit(b, rc, b),
    sprintf("MAGI %.0f; factors 2.714 + 2.873", inc))
# 2. Split-worker family of 4 at 220% FPL: worker 45 (self-only 1,530 affordable), spouse 43, kids 10 and 8.
inc <- 2.2 * poverty(4); cut <- 0.0996 * inc
stopifnot(1530 <= cut, 7260 > cut)                       # worker barred, family not
b <- B21 * rated_sum(c(43, 10, 8)); rc <- enhanced_pct(220) / 100 * inc
add("split_worker_220pct_SM1", "worker on ESI; credit on spouse + kids; full contribution", b, rc, b, credit(b, rc, b), credit(b, rc, b),
    sprintf("MAGI %.0f; firewall cut %.0f; worker barred", inc, cut))
add("split_worker_220pct_mB_all_on_marketplace", "worker on marketplace pays full price; credit capped at eligible members' premium",
    b, rc, b, credit(b, rc, b), credit(b, rc, b), "same credit as SM1; must be counted once")
# 3. Parents 40 and 38 with four children 20, 17, 12, 5 at 300% FPL: the 5-year-old is not rated.
inc <- 3.0 * poverty(6); b <- B21 * rated_sum(c(40, 38, 20, 17, 12, 5)); rc <- enhanced_pct(300) / 100 * inc
add("four_kids_under21_300pct", "three oldest children under 21 rated", b, rc, b, credit(b, rc, b), credit(b, rc, b),
    sprintf("rated sum %.3f (5-year-old excluded)", rated_sum(c(40, 38, 20, 17, 12, 5))))
# 4. Dependent aged 23 enrolling alone; parents 50 and 48 and sibling 16 on ESI; tax unit of 4 at 500% FPL.
inc <- 5.0 * poverty(4); b <- B21 * age_factor(23); rc_full <- enhanced_pct(500) / 100 * inc
share <- age_factor(23) / (age_factor(23) + age_factor(50) + age_factor(48) + age_factor(16))
add("dependent_23_alone_500pct", "statute: full tax-family contribution vs. the dependent's benchmark", b, rc_full, b,
    credit(b, rc_full, b), credit(b, rc_full * share, b),
    sprintf("model rule charges bench_share %.4f of the contribution", share))
# 5. HIU spanning tax units: head 45 (own tax unit of 1, MAGI 40,000) and a 17-year-old claimed by a grandparent (tax unit of 2, MAGI 90,000).
inc_a <- 40000; fpl_a <- 100 * inc_a / poverty(1); inc_b <- 90000; fpl_b <- 100 * inc_b / poverty(2)
b_a <- B21 * age_factor(45); b_b <- B21 * age_factor(17)
stat <- credit(b_a, enhanced_pct(fpl_a) / 100 * inc_a, b_a) + credit(b_b, enhanced_pct(fpl_b) / 100 * inc_b, b_b)
mod <- credit(b_a + b_b, enhanced_pct(fpl_a) / 100 * inc_a, b_a + b_b)
add("hiu_spanning_two_tax_units", "statute: one credit per tax family; model rule: head's income for the whole HIU",
    b_a + b_b, enhanced_pct(fpl_a) / 100 * inc_a, b_a + b_b, stat, mod,
    sprintf("head %.1f%% FPL, grandparent unit %.1f%% FPL", fpl_a, fpl_b))
stylized <- rbindlist(cases)
stylized[, model_minus_statutory := model_rule_credit - statutory_credit]
dir.create(trace_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(stylized, file.path(trace_dir, "cases_stylized.csv"))
print(stylized[, .(case, benchmark, contribution, statutory_credit, model_rule_credit, model_minus_statutory)])

# ---- Part B: real units extracted by the trace -------------------------------------
cu_path <- file.path(trace_dir, "case_units.csv")
if (!file.exists(cu_path)) {
  cat("No case_units.csv yet; Part B skipped.\n")
  quit(save = "no", status = 0)
}
cu <- fread(cu_path); ct <- fread(file.path(trace_dir, "case_terms.csv")); cm <- fread(file.path(trace_dir, "case_members.csv"))
ctu <- fread(file.path(trace_dir, "case_taxunit.csv"))
out <- list()
for (i in seq_len(nrow(cu))) {
  x <- cu[i]
  ap <- enhanced_pct(x$fpl_proj); rc_full <- ap / 100 * max(x$magi_proj, 0)
  if (x$type == "family") {
    m <- cm[case == x$case]
    cut <- x$affordability_pct / 100 * max(x$magi_proj, 0)
    for (g in c("own", "SM1")) {
      covered <- m$on_plan & (g == "own" | !m$is_o1)
      # Independent eligibility: reporters keep the credit; else firewall per member.
      worker_barred <- m$is_o1 & (x$esi_ee_single <= cut)
      elig <- covered & (x$ptc_reporter | (x$fpl_proj >= 100 & !x$affordable_family & !worker_barred))
      if (!any(elig)) next
      bench <- x$base21 * x$fv_S_reform * rated_sum(m$A_AGE[elig])
      for (t in c("S", "B")) {
        prem <- bench * if (t == "B") x$fv_B_reform / x$fv_S_reform * x$ratio_B else 1
        mt <- ct[case == x$case & group == g & tier == t]
        out[[length(out) + 1L]] <- data.table(case = x$case, group = g, tier = t, B_indep = bench, RC_indep = rc_full,
          credit_indep = credit(bench, rc_full, prem), B_model = mt$B1[1], RC_model = mt$RC1[1], credit_model = mt$C1[1])
      }
    }
    if (x$case == "hiu_spans_tax_units") {
      # Statute: each tax family nets its own contribution against its own eligible enrolled members (child cap
      # applied within each tax family). The head's tax unit uses the HIU's projected income, as the model does;
      # other tax units use their annual MAGI.
      per_tu <- m[on_plan == TRUE & ptc_elig_m == TRUE, .(rated = rated_sum(A_AGE), magi = tu_magi_annual[1], fpl = tu_fpl_annual[1]), by = tu_id]
      per_tu[tu_id == x$tu_id, `:=`(magi = x$magi_proj, fpl = x$fpl_proj)]
      per_tu[, bench := x$base21 * x$fv_S_reform * rated]
      per_tu[, cred := mapply(function(b, mg, f) credit(b, enhanced_pct(f) / 100 * max(mg, 0), b), bench, magi, fpl)]
      out[[length(out) + 1L]] <- data.table(case = x$case, group = "own_by_tax_family", tier = "S", B_indep = sum(per_tu$bench),
        RC_indep = NA_real_, credit_indep = sum(per_tu$cred), B_model = ct[case == x$case & group == "own" & tier == "S", B1][1],
        RC_model = ct[case == x$case & group == "own" & tier == "S", RC1][1], credit_model = ct[case == x$case & group == "own" & tier == "S", C1][1])
      out[[length(out) + 1L]] <- data.table(case = x$case, group = "own_by_tax_family_detail", tier = "S",
        B_indep = NA_real_, RC_indep = NA_real_, credit_indep = NA_real_, B_model = NA_real_, RC_model = NA_real_, credit_model = NA_real_,
        note = per_tu[, paste(sprintf("tu %s: rated %.3f, fpl %.1f, B %.2f, credit %.2f", tu_id, rated, fpl, bench, cred), collapse = "; ")])
    }
  } else {
    bench <- x$bench_own * x$fv_S_reform
    tu <- ctu[tu_id == x$tu_id & A_AGE <= 64]
    share_indep <- age_factor(x$head_age) / sum(age_factor(tu$A_AGE))
    for (t in c("S", "B")) {
      prem <- bench * if (t == "B") x$fv_B_reform / x$fv_S_reform * x$ratio_B else 1
      mt <- ct[case == x$case & tier == t]
      out[[length(out) + 1L]] <- data.table(case = x$case, group = "own_full_contribution", tier = t, B_indep = bench, RC_indep = rc_full,
        credit_indep = credit(bench, rc_full, prem), B_model = mt$B1[1], RC_model = mt$RC1[1], credit_model = mt$C1[1])
      out[[length(out) + 1L]] <- data.table(case = x$case, group = "own_model_share_rule", tier = t, B_indep = bench, RC_indep = rc_full * share_indep,
        credit_indep = credit(bench, rc_full * share_indep, prem), B_model = mt$B1[1], RC_model = mt$RC1[1], credit_model = mt$C1[1])
    }
  }
}
real <- rbindlist(out, fill = TRUE)
real[, `:=`(dB = B_model - B_indep, dRC = RC_model - RC_indep, dcredit = credit_model - credit_indep)]
fwrite(real, file.path(trace_dir, "cases_real_units.csv"))
print(real)
