# =============================================================================
# 40_policies.R: the one-year policies the model can score, one definition each.
#   bc <- policy_base(); run_policy(bc, "credits_permanent")$row
# 2026 population, 2026 dollars. To add a policy, add an entry to policy_list().
# Employer response ("employers"):
#   fixed      offers don't change
#   full       the full long-run response, all in the first year
#   temporary  the weaker response to a policy employers know will end (offer_temp_mult)
#   year1 to year10  the gradual response after that many years: a share r^n of the old offer remains (settings: gradual_employer_rate).
#              The policy is still in force in that year. For the years after a temporary policy ends, use eo_persistence_path().
# =============================================================================

# Calibrate the 2026 baseline once. Named arguments override settings (R/00_params.R).
policy_base <- function(...) {
  prm <- cm_params(...)
  if (prm$employer_response != "full") stop("policy_base() takes employer_response = \"full\". For gradual employers, score a policy with employers = \"year1\" to \"year10\".", call. = FALSE)
  f <- cm_base_file(normalizePath("."), prm$base_file)
  if (!file.exists(f)) stop("Population file not found: ", prm$base_file, call. = FALSE)
  # Policies that change eligibility read the file again, so the 200 MB table needn't stay in memory. The section 71301 bar edits the table, so it does.
  keep <- !is.na(prm$ptc_bar_71301_from) && prm$ptc_bar_71301_from <= 2026L
  bc <- calibrate_baseline(readRDS(f), prm, applicable_pct_schedules()$current_law_2026, p_file = if (keep) NULL else f)
  bc$p_file <- f
  bc
}

# status: "citable", "under review" or "draft". spec: a function of the credit schedules returning the score_policy() fields that differ from current law.
# run: a function(bc, employers) for the policies that don't go through score_policy().
policy_list <- function() list(
  credits_permanent = list(label = "Permanent enhanced credits", status = "citable", employers = "full",
    spec = function(sch) list(sched_scen = sch$enhanced)),
  credits_temporary = list(label = "Temporary enhanced credits", status = "citable", employers = "temporary", lasts = 3L,
    spec = function(sch) list(sched_scen = sch$enhanced)),
  # The options correct who the work rules reach, and are off (R/17_switches.R says what each does). snap and frailty need the raw survey file.
  work_requirements = list(label = "Medicaid work requirements and six-month reviews", status = "under review", employers = "full",
    spec = function(sch, school = "none", household_income = "none", snap = FALSE, indian_health = FALSE, frailty = FALSE, caregivers = "none", child_rule = "tax_unit", paperwork = "ratio", paperwork_rate = NULL, credit_bar = "all")
      list(elig_modifier = p3_pl119_compose(WR = p3_switch_b(school = school, household_income = household_income, snap = snap, indian_health = indian_health, frailty = frailty, caregivers = caregivers,
                                                             child_rule = child_rule, paperwork = paperwork, paperwork_rate = paperwork_rate, credit_bar = credit_bar), RD = p3_switch_redeterm()), force_full = TRUE)),
  # 125% of Medicare for hospitals and 110% for physicians, on and off the exchange. rho: share of the public plan's price advantage that
  # private insurers match. lambda: how readily buyers switch between the two. Neither has a source; run rho = 0 beside it.
  public_option = list(label = "Generic public option", status = "draft", employers = "year10",
    spec = function(sch, rho = 0.25, lambda = 0.25) list(po = po_config(rates = "rates_125_110", rho = rho, lambda = lambda, off_exchange = TRUE))),
  # S. 3599: Medicare rates, sold only on the exchange.
  choice_act = list(label = "Affordable CHOICE Act", status = "draft", employers = "year10",
    spec = function(sch, rho = 0.25, lambda = 0.25) list(po = po_config(rates = "rates_100_100", rho = rho, lambda = lambda, off_exchange = FALSE))),
  mandate = list(label = "Individual mandate, 2018 penalty in 2026 dollars", status = "draft", employers = "full",
    base = function(bc) {   # adds the penalty inputs to the same settings; the baseline is unchanged
      prm <- bc$prm; prm$mandate <- mandate_rules(bronze_cap = mandate_bronze_cap(bc))
      b <- calibrate_baseline(p2_person_file(bc), prm, applicable_pct_schedules()$current_law_2026); b$p_file <- bc$p_file; b
    },
    spec = function(sch, share = 1) list(sched_scen = c(sch$current_law_2026, list(mandate = share)))),
  medicare_buyin = list(label = "Medicare buy-in, ages 50 to 64 (S. 5700)", status = "draft", employers = "full",
    run = function(bc, employers, ...) policy_buyin(bc, employers, ...), options = policy_buyin),
  medikids = list(label = "MediKids, under 26 (S. 5037), middle case", status = "draft", employers = "fixed",
    run = function(bc, employers, ...) policy_medikids(bc, employers, ...), options = policy_medikids)
)

policy_offer_mode <- function(employers) {
  if (!employers %in% c("fixed", "full", "temporary", paste0("year", 1:10)))
    stop("employers must be fixed, full, temporary, or year1 to year10; got \"", employers, "\".", call. = FALSE)
  c(fixed = "none", full = "perm", temporary = "temp")[employers] |> (\(m) if (is.na(m)) "perm" else unname(m))()
}

# The settings for one employer response. The yearly rate and the temporary multiplier of 1 always change together.
policy_employers <- function(prm, employers) {
  if (!startsWith(employers, "year")) return(prm)
  prm$employer_response <- "gradual"
  prm$offer_persistence_r <- prm$gradual_employer_rate^as.integer(sub("year", "", employers)); prm$offer_temp_mult[] <- 1
  prm
}

# Score one policy. ... goes to the policy's own options (rho, lambda, share, design, case). Returns row (one line), and res (everything).
run_policy <- function(bc, id, employers = NULL, ...) {
  P <- policy_list()
  if (!id %in% names(P)) stop("Unknown policy \"", id, "\". Known: ", paste(names(P), collapse = ", "), ".", call. = FALSE)
  pol <- P[[id]]; if (is.null(employers)) employers <- pol$employers
  mode <- policy_offer_mode(employers)
  if (!is.null(pol$lasts) && startsWith(employers, "year") && as.integer(sub("year", "", employers)) > pol$lasts)
    stop(pol$label, " end after ", pol$lasts, " years, so ", employers, " isn't in force.", call. = FALSE)
  if (!is.null(pol$base)) bc <- pol$base(bc)
  bc$prm <- policy_employers(bc$prm, employers)
  if (!is.null(pol$run)) {
    out <- pol$run(bc, employers, ...)
  } else {
    sch <- applicable_pct_schedules(); spec <- list(label = pol$label, sched_scen = sch$current_law_2026, offers = list(mode = mode))
    own <- pol$spec(sch, ...); spec[names(own)] <- own
    res <- score_policy(bc, spec, include = c("state", "eval"))
    out <- list(row = policy_row(res), res = res)
    if (!is.null(spec$po)) out$row$on_public_plan_m <- policy_public_m(res$eval, res$state$S, res$state$F)
  }
  out$row <- cbind(data.table::data.table(policy = id, label = pol$label, status = pol$status, employers = employers), out$row)
  out
}

# One line per run: changes in millions of people and billions of 2026 dollars. Someone with both employer coverage and Medicaid counts as employer.
policy_row <- function(res) {
  cv <- policy_coverage(res$coverage)[band == "ALL"]
  g <- function(k) { v <- cv[group == k, change]; if (length(v)) v else 0 }
  cy <- res$ledger$cy; line <- function(re) { i <- grep(re, cy$line); if (length(i)) as.numeric(cy$change_B[i[1]]) else 0 }
  data.table::data.table(insured_m = -g("UN"), employer_m = g("ESI"), medicaid_m = g("MCD"), marketplace_m = g("MKT"), other_nongroup_m = g("OFF"), on_public_plan_m = 0,
    benchmark_pct = as.numeric(res$premiums$bench_pct), credits_b = line("^PTC gross"), medicaid_b = as.numeric(res$ledger$medicaid$change_B),
    net_federal_b = line("^Net federal cost"), coverage_sum_check = sum(cv$change),
    offers_lost_m = if (is.null(res$offers$offers_lost_m)) 0 else res$offers$offers_lost_m,
    converged = (is.null(res$offers$outer_converged) || isTRUE(res$offers$outer_converged)) && (is.null(res$eval$po$converged) || isTRUE(res$eval$po$converged)))
}
policy_coverage <- function(cv) cv[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority"]

# People on a public option, in millions.
policy_public_m <- function(e, S, F) {
  if (is.null(e$po)) return(0)
  mem <- F$fam$mem; hu <- F$fam$hiu
  n <- sapply(colnames(e$po$fwpub), function(a) { ty <- fm_member_type(a, fm_member_cover(mem, a)); c(rowsum(as.numeric(ty %in% c("MKT", "OFF")) * mem$wgt, mem$h, reorder = TRUE)) / (hu$W / hu$n_mod) })
  (sum(S$d$wgt * e$po$wpub) + sum(hu$W / hu$n_mod * e$po$fwpub * n)) / 1e6
}

# The 2018 penalty was capped at the national average bronze premium.
mandate_bronze_cap <- function(bc) {
  bronze <- function(x) { r <- tier_ratio(x$GESTFIPS, bc$prm, x); x$bench_own * (if (is.matrix(r)) r[, "B"] else r[["B"]]) }
  d <- bc$S$d; m <- bc$F$fam$mem; weighted.mean(c(bronze(d), bronze(m)), c(d$wgt, m$wgt))
}

# ---- Medicare buy-in ----------------------------------------------------------------------------
# Traditional Medicare benefits in their own risk pool, not open to anyone eligible for Medicaid. People 50 to 54 use the spending mix of
# people 55 to 64. Left out: the bill's cost-sharing help for low incomes, so too few low-income people join.
# design: "ffs_bare" (traditional Medicare) or "ffs_medigap" (with supplemental coverage).
policy_buyin <- function(bc, employers, design = "ffs_bare") {
  if (!employers %in% c("fixed", "full")) stop("The buy-in runs with employers fixed or full only.", call. = FALSE)
  prm <- bc$prm; prm$mbi_on <- TRUE; prm$mbi_min_age <- 50L; prm$mbi_design <- design; prm$mbi_bar_medicaid <- TRUE
  B <- mbi_setup(bc, prm, applicable_pct_schedules()$current_law_2026, root = ".", offers = policy_offer_mode(employers))
  ref <- mbi_reference(B); sol <- mbi_solve(B, ref = ref); led <- mbi_ledger(B, sol, ref)
  dc <- led$coverage$change_total; g <- function(k) if (k %in% names(dc)) as.numeric(dc[[k]]) else 0
  row <- data.table::data.table(insured_m = -g("UN"), employer_m = g("ESI"), medicaid_m = g("MCD"), marketplace_m = g("MKT"), other_nongroup_m = g("OFF"), on_public_plan_m = g("MBI"),
    benchmark_pct = 100 * (sol$factors[["S"]] / ref$factors[["S"]] - 1), credits_b = as.numeric(led$ptc$change_B), medicaid_b = as.numeric(led$medicaid_change_B),
    net_federal_b = as.numeric(led$net_federal_B), coverage_sum_check = sum(dc),
    offers_lost_m = if (is.null(sol$offers$passes)) 0 else as.numeric(tail(sol$offers$passes$offers_lost_m, 1)), 
    converged = isTRUE(sol$outer$converged) && !isTRUE(sol$outer$unraveled) && (is.null(sol$offers$outer_converged) || isTRUE(sol$offers$outer_converged)) && !isTRUE(sol$offers$diagnostic_only))
  list(row = row, res = list(solution = sol, ledger = led, premium = as.numeric(led$mbi$premium), eligible_m = B$eligible_m))
}

# ---- MediKids -----------------------------------------------------------------------------------
# Counts people and applies published sign-up rates; no family choice model. Offers and Marketplace premiums are held fixed. The baseline is
# used only to value the credits and tax breaks of young people who leave private coverage. Left out: more sign-up among people already eligible, and the
# reading that gives separate CHIP programs the 100% federal share.
# rate: share of uninsured eligible people who join. per100: enrollment per 100 eligible people. crowd: share of new enrollees who leave private coverage.
#   low   Gresenz et al. 2012 (PMC3513615), children at 200-400% of poverty: 4.2 of every 100 enroll, crowd-out 46%
#   main  Urban HIPSM 2020, 60 to 70% of the uninsured eligible; crowd-out 50% (Lo Sasso and Buchmueller, as cited by Gresenz)
#   high  HIPSM, newly eligible under the ACA, 73%; crowd-out 60% (Gruber and Simon 2008, as cited by Gresenz)
MEDIKIDS_CASES <- list(low = c(per100 = 4.2, crowd = 0.46), main = c(rate = 0.65, crowd = 0.50), high = c(rate = 0.73, crowd = 0.60))
# What the Treasury gets back per person who leaves private coverage, by age band. Everyone the policy covers in a household leaves together.
#   credit: the household's Marketplace credit before less after, plan by plan, capped at the plan's price. The household's required contribution
#           doesn't fall when a child leaves, so the first members to go take most of the credit with them.
#   tax:    income and payroll tax on the worker's premium when the plan moves to a cheaper tier (family, two people, single, none). The employer's
#           saving isn't passed on as pay, because the plan is still offered: the same rule as the ledger's (esi_decline_passthrough).
medikids_offsets <- function(bc, max_age, band) {
  prm <- bc$prm; e <- bc$base_eval; d <- bc$S$d; mem <- bc$F$fam$mem; hu <- bc$F$fam$hiu; fac <- bc$factors_base; fv <- tier_factor(fac); wf <- hu$W / hu$n_mod
  mk <- c("mB", "mS", "mG"); sm <- c(outer(c("B", "S", "G"), 1:2, function(t, k) paste0("SM", k, t))); young <- mem$A_AGE <= max_age & !mem$pub
  credit <- function(fam) { fp <- fm_premiums(fam, prm, bc$sched_base, factor = fac)
    sapply(c(mk, sm), function(a) { t <- substr(a, nchar(a), nchar(a)); own <- if (startsWith(a, "SM")) fp$C[, paste0("S", substr(a, 3, 3))] else 0; pmax(fp$gross1[, a] * fv[[t]] - (fp$C[, a] - own), 0) }) }
  # The same families once the young have left the Marketplace plan. Children who stay are ranked again for the three-child price cap.
  m2 <- data.table::copy(mem); m2[young, on_plan := FALSE]; m2[A_AGE < 21 & on_plan, rate_w := ac * (data.table::frank(-A_AGE, ties.method = "first") <= 3), by = h]
  h2 <- data.table::copy(hu); h2[, rate_on := c(rowsum(m2$rate_w * m2$on_plan, m2$h, reorder = TRUE))]; fm_ptc_eligibility(h2, m2, prm)
  lost <- credit(bc$F$fam) - credit(list(hiu = h2)); agg <- function(x) c(rowsum(as.numeric(x), mem$h, reorder = TRUE))
  one <- list(data.table::data.table(age = d$A_AGE, ok = !d$elig_mcd, w = d$wgt * rowSums(e$sP[, mk]), v = rowSums(e$sP[, mk] * pmin(e$sp$ptc, e$sp$gross[, c("B", "S", "G")])) / pmax(rowSums(e$sP[, mk]), 1e-300)))
  for (a in c(mk, sm)) {
    go <- young & mem$on_plan & !(if (a %in% sm) mem[[paste0("is_o", substr(a, 3, 3))]] else FALSE); r <- mem$rate_w * mem$ptc_elig_m * go; R <- agg(r)[mem$h]
    one[[length(one) + 1L]] <- data.table::data.table(age = mem$A_AGE, ok = go, w = mem$wgt * e$fP[mem$h, a], v = ifelse(R > 0, lost[mem$h, a] * r / R, 0))
  }
  mean_by <- function(l) { x <- data.table::rbindlist(l)[ok & age <= max_age & w > 0, .(v = sum(w * v) / sum(w)), by = .(band = band(age))]; stats::setNames(x$v, x$band) }
  # Employer plans.
  g <- prm$esi_prem_growth_2026; gw <- if (is.null(prm$esi_contrib_growth_2026)) c(single = g, family = g) else prm$esi_contrib_growth_2026; couple <- isTRUE(prm$ledger_ee1_tier) || isTRUE(prm$esi_ee1_tier)
  single <- LEDGER_KFF$single_worker * gw[["single"]]; family <- LEDGER_KFF$family_worker * gw[["family"]]
  worker <- function(n) ifelse(n <= 0, 0, ifelse(n == 1, single, ifelse(couple & n == 2, family * prm$esi_ee1_contrib_ratio, family)))
  total <- function(n) ledger_esi_base(n, growth = g, ee1_tier = couple, ee1_prem_ratio = prm$esi_ee1_prem_ratio); er <- function(n) pmax(total(n) - worker(n), 0)
  mt <- ledger_mtr(bc$S, bc$F); wa <- ledger_wages(bc$S, bc$F); pass <- prm$esi_decline_passthrough
  tax <- function(n1, n2, mtr, wages) { x <- ledger_esi_tax_prorated(er(n1), worker(n1), mtr, wages); y <- ledger_esi_tax_prorated(er(n2), worker(n2), mtr, wages); x$ee_tot - y$ee_tot + pass * (x$er_tot - y$er_tot) }
  esi <- list(data.table::data.table(age = d$A_AGE, ok = !d$elig_mcd, w = d$wgt * e$sP[, "ESI"], v = tax(1, 0, mt$s, wa$s)))
  for (a in setdiff(fm_alts, c("UN", "PUB", mk, "oB", "oS", "oG"))) {
    on <- fm_member_type(a, fm_member_cover(mem, a)) == "ESI"; go <- on & young; n <- agg(on); y <- agg(go); two <- grepl("2", a) && !grepl("12", a)
    hh <- !two & cm_held_holder(hu); held <- hu$n_hc_on_plan * (!startsWith(a, "S") | hh)   # people held constant on this plan; a holder held constant stays on it
    v <- if (a %in% c("S12", "SPO12")) ifelse(mem$is_o2, tax(1, 0, mt$h2, wa$h2)[mem$h], tax(1, 0, mt$h, wa$h)[mem$h])   # each worker holds a single plan, taxed at their own rate
         else (tax(n + held, n - y + held * (n > y | hh), if (two) mt$h2 else mt$h, if (two) wa$h2 else wa$h) / pmax(y, 1))[mem$h]
    esi[[length(esi) + 1L]] <- data.table::data.table(age = mem$A_AGE, ok = go, w = mem$wgt * e$fP[mem$h, a], v = ifelse(go, v, 0))
  }
  list(credit = mean_by(one), tax = mean_by(esi))
}
policy_medikids <- function(bc, employers, case = "main", max_age = 25) {
  if (employers != "fixed") stop("MediKids runs with employers fixed only.", call. = FALSE)
  if (!is.numeric(max_age) || length(max_age) != 1L || is.na(max_age) || max_age < 0 || max_age > 25) stop("max_age must be between 0 and 25.", call. = FALSE)
  if (!case %in% names(MEDIKIDS_CASES)) stop("case must be low, main or high.", call. = FALSE)
  a <- MEDIKIDS_CASES[[case]]; p <- data.table::as.data.table(p2_person_file(bc)); young <- function(x) data.table::fifelse(x < 19, "0-18", "19-25")
  back <- medikids_offsets(bc, max_age, young)
  k <- p[A_AGE <= max_age & !(medicaid_chip_elig_hisim %in% TRUE)]
  k[, src := data.table::fcase(cov_esi_adj == 1, "employer", cov_medicaid_adj == 1 | cov_medicare_adj == 1 | cov_other_adj == 1, "other",
                               cov_marketplace_adj == 1, "marketplace", cov_offmarket_adj == 1, "other_nongroup", default = "uninsured")]
  n <- k[, .(m = sum(wgt) / 1e6), by = .(age = young(A_AGE), src)]
  per <- ledger_medicaid_per_enrollee(); tot <- stats::setNames(per$per_enrollee_total_memo, per$group)   # federal and state cost; the bill's federal share is 100%
  cost <- c(`0-18` = tot[["child"]], `19-25` = tot[["adult_other"]] * LEDGER_AGE_19_25_RATIO_MEPS)       # young adults cost about 54% of the average adult (MEPS)
  un <- n[src == "uninsured", .(m = sum(m)), by = age]; all_m <- n[, .(m = sum(m)), by = age]
  join <- if (case == "low") a[["per100"]] / 100 * all_m$m[match(un$age, all_m$age)] * (1 - a[["crowd"]]) else a[["rate"]] * un$m
  names(join) <- un$age; leave <- join * a[["crowd"]] / (1 - a[["crowd"]])
  pv <- n[src %in% c("employer", "marketplace", "other_nongroup")]; pv[, leave := leave[age]]; pv[, out := leave * m / sum(m), by = age]
  stopifnot(all(pv$out <= pv$m + 1e-9), all(join <= un$m + 1e-9))
  o <- function(s) -pv[src == s, sum(out)]; enr <- join + leave
  outlay <- sum(enr * cost[names(enr)]) / 1e3; credits <- -pv[src == "marketplace", sum(out * back$credit[age])] / 1e3
  tax <- -pv[src == "employer", sum(out * back$tax[age])] / 1e3; net <- outlay + credits + tax
  row <- data.table::data.table(insured_m = sum(join), employer_m = o("employer"), medicaid_m = sum(enr), marketplace_m = o("marketplace"), other_nongroup_m = o("other_nongroup"),
    on_public_plan_m = 0, benchmark_pct = NA_real_, credits_b = credits, medicaid_b = outlay, net_federal_b = net,
    coverage_sum_check = sum(enr) + o("employer") + o("marketplace") + o("other_nongroup") - sum(join), offers_lost_m = 0, converged = TRUE)
  cy <- data.frame(line = c("PTC gross", "Medicaid/CHIP federal", "ESI exclusion offset (labeled; revenue gain shown negative)", "Net federal cost"), change_B = c(credits, outlay, tax, net))
  list(row = row, res = list(by_age = enr, cost_per_enrollee = cost, per_leaver = back, ledger = list(cy = cy)))
}
