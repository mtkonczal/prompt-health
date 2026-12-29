# =============================================================================
# 09_medicaid_adjust.R
# Adjust base-year coverage for the CPS's Medicaid undercount.
#
# THE PROBLEM
# The CPS reports far less Medicaid/CHIP than administrative records show; CBO
# calibrates to administrative totals. In the 2026 ASEC, under-65 Medicaid/CHIP
# is 51.5 million against CBO's 74.4 million for 2026. For children, whose
# population matches CBO's almost exactly, the shortfall is 12.6 million while
# the CPS shows 7.3 million too many children with employer, direct-purchase,
# or other coverage, and CBO implies 4.7 million more children with two
# sources. So the fix has to both relabel some misreported coverage as
# Medicaid and add Medicaid alongside existing coverage. Adding Medicaid only
# to the uninsured would destroy the uninsured count, which already matches.
#
# THE METHOD (ours; CBO does not publish its adjustment)
# Within each age group (0-18, 19-64), take people who are Medicaid- or
# CHIP-eligible (PolicyEngine) and do not report Medicaid. Split them by what
# they report: uninsured, direct purchase (nongroup), other (military/VA), or
# employer coverage. Choose one imputation rate per stratum, r_s in [0, 1], so
# that after imputing:
#   * Medicaid/CHIP equals CBO's target (weighted heavily), and
#   * uninsured, nongroup, other, and employer coverage are as close as
#     possible to CBO's targets.
# Imputed Medicaid REPLACES the reported source for the uninsured, nongroup,
# and other strata (treated as misreports) and is ADDED to employer coverage
# (dual coverage, common for children). People are then drawn within each
# stratum at that rate with a fixed seed, so the file is deterministic.
#
# TARGETS
# Children: CBO's 2026 levels (populations match). Adults 19-64: the CPS is
# missing about 9.4 million adults that CBO's Social Security area population
# includes (institutions, territories, armed forces overseas), so adult targets
# are CBO's coverage RATES times the CPS adult population. This assumes the
# missing population has the same coverage mix as the rest, which it likely
# does not (Puerto Rico, for example, has high Medicaid enrollment), so adult
# targets are approximate.
#
# Reported coverage is kept unchanged (cov_*). Adjusted coverage is written to
# cov_*_adj plus medicaid_imputed and medicaid_impute_stratum.
# =============================================================================

medicaid_targets <- function(targets_file, cps_pop, ed = 62539, yr = 2026) {
  t <- data.table::as.data.table(readr::read_csv(targets_file, show_col_types = FALSE))
  t <- t[edition_pub == ed & year == yr &
           preferred == TRUE & age_group %in% c("age_0_18", "age_19_64") & unit == "millions of people"]
  t <- t[, .(age_group, category, cbo = value)]
  t[category == "medicare_under65", category := "medicare"]
  pop <- t[category == "population_total", .(age_group, cbo_pop = cbo)]
  t <- merge(t, pop, by = "age_group")
  t <- merge(t, cps_pop, by = "age_group")
  # Children: CBO levels (populations match). Adults: CBO levels for every
  # category except Medicaid/CHIP. Reported adult coverage already matches CBO's
  # LEVELS for employer coverage (123.2 vs 123.8M), nongroup (18.1 vs 18.4M),
  # and uninsured (23.5 vs 23.8M) even though the CPS has 9.4M fewer adults, so
  # the missing population (institutions, territories, armed forces overseas)
  # must be mostly Medicaid and other coverage. For adult Medicaid/CHIP we use
  # CBO's RATE times the CPS adult population, which attributes about 1.7M of
  # CBO's adult Medicaid to that missing population. The split is an
  # assumption; CBO does not publish one.
  t[, target := data.table::fifelse(age_group == "age_19_64" & category == "medicaid_chip",
                                    cbo / cbo_pop * cps_pop_m, cbo)]
  t[]
}

# dual_draw (D37b, base file v5; see base_file/v5_dual_decisions.md):
#   "person" (default, v4 behavior): each imputed ESI person is independently a
#            dual (keeps ESI) or a misreport (ESI replaced).
#   "hiu":   the dual-versus-replace draw is shared within a health insurance
#            unit, so siblings get the same status. The RNG stream is unchanged.
adjust_medicaid <- function(p, root, seed = 20260506L, medicaid_weight = 100, verbose = TRUE,
                            dual_draw = c("person", "hiu")) {
  dual_draw <- match.arg(dual_draw)
  stopifnot(all(c("pe_medicaid_eligible", "pe_chip_eligible", "cov_medicaid", "cov_esi",
                  "cov_nongroup", "cov_other", "uninsured", "wgt") %in% names(p)))
  p[, age_group := data.table::fcase(A_AGE <= 18, "age_0_18", A_AGE <= 64, "age_19_64", default = NA_character_)]

  # Eligibility as HISIM2 would use it: PolicyEngine's rule-based eligibility,
  # OR the person reports Medicaid/CHIP. About 17 million under-65 Medicaid
  # reporters fail the rules on ANNUAL 2025 income (12.7M adults, 4.2M
  # children), mostly above 138% FPL; Medicaid eligibility is monthly, so annual
  # income overstates income in enrolled months. Treating reporters as eligible
  # is common practice in coverage microsimulation (and keeps them able to
  # choose Medicaid in the model). Both columns are kept.
  p[, medicaid_chip_elig_rules := pe_medicaid_eligible | pe_chip_eligible]
  p[, medicaid_chip_elig_hisim := medicaid_chip_elig_rules | cov_medicaid == 1]
  cps_pop <- p[!is.na(age_group), .(cps_pop_m = sum(wgt) / 1e6), by = age_group]
  tg <- medicaid_targets(file.path(root, "targets/coverage_targets_long.csv"), cps_pop)

  # Stratum for eligible non-reporters; priority order handles people with
  # several sources (employer coverage first, since Medicaid is added there).
  p[, medicaid_impute_stratum := NA_character_]
  p[!is.na(age_group) & (pe_medicaid_eligible | pe_chip_eligible) & cov_medicaid == 0,
    medicaid_impute_stratum := data.table::fcase(
      cov_esi == 1, "esi",
      cov_nongroup == 1, "nongroup",
      cov_other == 1, "other",
      uninsured == 1, "uninsured",
      default = "medicare_only")]

  cats <- c("medicaid_chip", "uninsured", "nongroup_and_bhp", "other", "employment_based")
  strata <- c("uninsured", "nongroup", "other", "esi")
  solutions <- list()

  for (g in c("age_0_18", "age_19_64")) {
    pg <- p[age_group == g]
    cur <- c(medicaid_chip = sum(pg$wgt * pg$cov_medicaid), uninsured = sum(pg$wgt * pg$uninsured),
             nongroup_and_bhp = sum(pg$wgt * pg$cov_nongroup), other = sum(pg$wgt * pg$cov_other),
             employment_based = sum(pg$wgt * pg$cov_esi)) / 1e6
    tgt <- setNames(tg[age_group == g][match(cats, category), target], cats)
    pool <- sapply(strata, function(s) pg[medicaid_impute_stratum == s, sum(wgt)] / 1e6)

    # Effect on each category (millions) of rates r[1:4] by stratum, plus
    # r[5] = q, the share of imputed employer-coverage people whose reported
    # employer coverage is treated as a misreport and replaced (the rest keep
    # it: dual coverage). Without q, children's employer coverage stays 3.5M
    # above CBO and the uninsured get drawn down to fill the Medicaid gap.
    effect <- function(r) {
      out <- cur
      out["medicaid_chip"]    <- out["medicaid_chip"] + sum(r[1:4] * pool)
      out["uninsured"]        <- out["uninsured"] - r[1] * pool["uninsured"]
      out["nongroup_and_bhp"] <- out["nongroup_and_bhp"] - r[2] * pool["nongroup"]
      out["other"]            <- out["other"] - r[3] * pool["other"]
      out["employment_based"] <- out["employment_based"] - r[4] * r[5] * pool["esi"]
      out
    }
    w <- c(medicaid_chip = medicaid_weight, uninsured = 1, nongroup_and_bhp = 1, other = 1, employment_based = 1)
    loss <- function(r) sum(w * (effect(r) - tgt)^2)
    fit <- stats::optim(rep(0.3, 5), loss, method = "L-BFGS-B", lower = 0, upper = 1)
    r <- setNames(fit$par[1:4], strata)
    solutions[[g]] <- list(rates = r, esi_replace_share = fit$par[5], pool = pool, before = cur,
                           after = effect(fit$par), target = tgt)
  }

  # Draw imputed enrollees within each stratum at the chosen rate.
  old_seed <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  old_kind <- RNGkind()
  on.exit({ suppressWarnings(do.call(RNGkind, as.list(old_kind)))
            if (is.null(old_seed)) { if (exists(".Random.seed", envir = globalenv())) rm(".Random.seed", envir = globalenv()) }
            else assign(".Random.seed", old_seed, envir = globalenv()) }, add = TRUE)
  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)
  data.table::setorder(p, pid)
  p[, `:=`(u_draw = stats::runif(.N), u_replace = stats::runif(.N))]
  if (dual_draw == "hiu") {
    stopifnot("hiu_id" %in% names(p))
    # First person (by pid, the sort order above) supplies the HIU's draw.
    p[, u_replace := u_replace[1L], by = hiu_id]
  }
  p[, `:=`(medicaid_imputed = FALSE, esi_replaced = FALSE)]
  for (g in names(solutions)) {
    for (s in strata) {
      p[age_group == g & medicaid_impute_stratum == s & u_draw < solutions[[g]]$rates[[s]], medicaid_imputed := TRUE]
    }
    p[age_group == g & medicaid_imputed & medicaid_impute_stratum == "esi" &
        u_replace < solutions[[g]]$esi_replace_share, esi_replaced := TRUE]
  }
  p[, c("u_draw", "u_replace") := NULL]

  # Adjusted coverage flags.
  p[, `:=`(cov_medicaid_adj = as.integer(cov_medicaid == 1 | medicaid_imputed),
           cov_esi_adj = as.integer(cov_esi == 1 & !esi_replaced),
           cov_nongroup_adj = as.integer(cov_nongroup == 1 & !(medicaid_imputed & medicaid_impute_stratum == "nongroup")),
           cov_marketplace_adj = as.integer(cov_marketplace == 1 & !(medicaid_imputed & medicaid_impute_stratum == "nongroup")),
           cov_offmarket_adj = as.integer(cov_offmarket == 1 & !(medicaid_imputed & medicaid_impute_stratum == "nongroup")),
           cov_other_adj = as.integer(cov_other == 1 & !(medicaid_imputed & medicaid_impute_stratum == "other")),
           cov_medicare_adj = cov_medicare,
           uninsured_adj = as.integer(uninsured == 1 & !medicaid_imputed))]
  data.table::setorder(p, PH_SEQ, A_LINENO)

  summary_tab <- data.table::rbindlist(lapply(names(solutions), function(g) {
    s <- solutions[[g]]
    data.table::data.table(age_group = g, category = names(s$before), cps_reported = round(s$before, 2),
                           target = round(s$target, 2), expected_after = round(s$after, 2))
  }))
  realized <- p[!is.na(age_group), .(medicaid_chip = sum(wgt * cov_medicaid_adj), uninsured = sum(wgt * uninsured_adj),
                                     nongroup_and_bhp = sum(wgt * cov_nongroup_adj), other = sum(wgt * cov_other_adj),
                                     employment_based = sum(wgt * cov_esi_adj)), by = age_group]
  realized <- data.table::melt(realized, id.vars = "age_group", variable.name = "category", value.name = "realized")
  realized[, `:=`(category = as.character(category), realized = round(realized / 1e6, 2))]
  summary_tab <- merge(summary_tab, realized, by = c("age_group", "category"), all.x = TRUE)
  rates_tab <- data.table::rbindlist(lapply(names(solutions), function(g)
    data.table::data.table(age_group = g, stratum = strata, eligible_nonreporters_m = round(solutions[[g]]$pool, 2),
                           imputation_rate = round(solutions[[g]]$rates, 3),
                           esi_replace_share = data.table::fifelse(strata == "esi", round(solutions[[g]]$esi_replace_share, 3), NA_real_))))
  if (verbose) { print(rates_tab); print(summary_tab) }
  p[, age_group := NULL]   # working column, not part of the file
  list(p = p[], summary = summary_tab, rates = rates_tab, seed = seed)
}
