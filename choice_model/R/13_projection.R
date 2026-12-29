# =============================================================================
# 13_projection.R
# Projection years 2027-2036.
# Method and assumptions: docs/methods.md. In short:
#
# The base year (2026) is calibrated once. Each projection year t re-weights
# and re-prices the same people, keeps every shifter, and re-solves the
# nongroup premium loop against the 2026 loading. Nothing is recalibrated.
#
# UNITS. The model runs in 2026 income-equivalent dollars: every dollar
# amount of year t is divided by I_t, CBO's nominal per-capita disposable
# income relative to 2026. So incomes stay at their 2026 values, and
#   - health spending, premiums, deductibles, out-of-pocket maximums and
#     workers' employer contributions are multiplied by r_t = H_t / I_t
#     (H_t: CBO's premium growth model, age/sex-adjusted premium per enrollee;
#     demographic change comes from the reweighting instead);
#   - poverty guidelines are multiplied by Plag_t / I_t (PCE prices, two-year
#     lag: coverage year t uses the guidelines of t-1, which index the CPI of
#     t-2), so every FPL ratio is multiplied by k_t = I_t / Plag_t;
#   - current-law applicable percentages and the affordability threshold are
#     multiplied by a_t = r_{t-1} / r_2025 (statutory indexing: premium growth
#     over income growth through the prior year); the enhanced (ARPA)
#     schedule is fixed in statute and is not indexed.
# beta, the shifters and the offer kappa are held fixed in these units. That
# is the same as growing every dollar nominally with beta / I_t and shifters
# times I_t, and it is what CBO's 2021 log utility does by construction
# (homogeneous of degree zero in dollars).
# =============================================================================

proj_years <- 2026:2036

# ---- Growth indices ---------------------------------------------------------------------------
# From choice_model/data/projection_economy.csv, all relative to 2026:
#   I: nominal disposable income per person (CBO's macro forecast, vintage b251028i, from CBO's premium growth model)
#   P: PCE price index (same source)
#   H: premium per enrollee, adjusted for age and sex (that model's Winter 2026 baseline, rerun in pgm_r/)
proj_indices <- function(root = normalizePath(".")) {
  x <- data.table::fread(file.path(root, "choice_model/data/projection_economy.csv"))
  data.table::setorder(x, year)
  x[, `:=`(ipc = income_b / population_m, pce = pce_price, prem = premium_per_enrollee)]
  b <- x[year == 2026]
  x[, `:=`(I = ipc / b$ipc, P = pce / b$pce, H = prem / b$prem)]
  x[, r := H / I]
  x[, Plag2 := data.table::shift(pce, 2) / x[year == 2024, pce]]
  x[, k := I / Plag2]
  x[, a := data.table::shift(r, 1) / x[year == 2025, r]]
  x <- x[year %in% proj_years]
  stopifnot(nrow(x) == length(proj_years), !anyNA(x[, .(I, H, r, k, a)]),
            isTRUE(all.equal(unlist(x[year == 2026, .(I, H, r, k, a)]), c(I = 1, H = 1, r = 1, k = 1, a = 1))))
  x[]
}

# ---- Population by 5-year age group and sex, year t / 2026 ----------------------------------------
# From choice_model/data/projection_population.csv: Social Security area population, CBO's January 2026 demographic projections (57059).
proj_pop_ratios <- function(root = normalizePath(".")) {
  ss <- data.table::fread(file.path(root, "choice_model/data/projection_population.csv"))
  tg <- ss[year %in% proj_years, .(pop = sum(people)), by = .(year, g = pmin(age %/% 5L, 17L), A_SEX = ifelse(sex == "male", 1L, 2L))]
  tg[tg[year == 2026], on = c("g", "A_SEX"), ratio := pop / i.pop]
  u65 <- ss[year %in% proj_years & age < 65, .(ss_pop_u65_m = sum(people) / 1e6), by = year]
  list(ratio = tg[, .(year, g, A_SEX, ratio)], u65 = u65)
}


# ---- Year-t inputs: person file, parameters, schedules ------------------------------------------
# proj_parts (decomposition of the drift; default "pop,price,income"):
#   pop    - reweighting; price - r_t and a_t (health dollars and indexing);
#   income - k_t (real income growth against the poverty guidelines).
# A part left out keeps its 2026 value (factor 1).
proj_inputs <- function(p26, prm26, sched26, ix, pop) {
  parts <- prm26$proj_parts   # was proj_parts
  stopifnot(all(parts %in% c("pop", "price", "income")))
  ix <- data.table::copy(ix)
  if (!"price" %in% parts) ix[, `:=`(r = 1, a = 1)]
  if (!"income" %in% parts) ix[, k := 1]
  if (!"pop" %in% parts) pop$ratio <- pop$ratio[, .(year, g, A_SEX, ratio = 1)]
  yr <- ix$year
  p <- data.table::copy(p26)
  # P.L. 119-21 sec. 71301 (default OFF): the imputed bar (column ptc_bar_71301, set on p26 by run_projection.R) applies from its first year.
  if (!is.na(prm26$ptc_bar_71301_from) && yr >= prm26$ptc_bar_71301_from) {
    if (!"ptc_bar_71301" %in% names(p)) stop("proj_inputs: ptc_bar_71301_from is set but p26 has no ptc_bar_71301 column (see run_projection.R).", call. = FALSE)
    cm_apply_ptc_bar_71301(p, p$ptc_bar_71301)
  }
  rt <- pop$ratio[year == yr]
  p[, g_ := pmin(A_AGE %/% 5L, 17L)]
  p[rt, on = c(g_ = "g", "A_SEX"), w_ratio_ := i.ratio]
  if (anyNA(p$w_ratio_)) stop("Population ratio missing for some age-sex cells.", call. = FALSE)
  p[, wgt := wgt * w_ratio_]
  p[, c("g_", "w_ratio_") := NULL]
  hs <- paste0("hs_spend_", 1:16)
  p[, (hs) := lapply(.SD, function(z) z * ix$r), .SDcols = hs]
  p[, pe_slcsp_tu := pe_slcsp_tu * ix$r]
  # Rating-area benchmark dollars scale with the same factor as pe_slcsp_tu, so a scenario that rebuilds singles and families from
  # this table (build_scenario_state) sees the year-t benchmark proj_build() uses. ra_ratio_* are ratios and stay put.
  for (nm in intersect(c("ra_bench21", "ra_s_min"), names(p))) data.table::set(p, j = nm, value = p[[nm]] * ix$r)
  p[, pe_aca_magi_fpl_pct := pe_aca_magi_fpl_pct * ix$k]
  if ("fpl_proj_mkt" %in% names(p)) p[, fpl_proj_mkt := fpl_proj_mkt * ix$k]
  # P.L. 119-21 sec. 71302 REPEAL: the base already has sec. 71302 in force (the reference), so a reversal run
  # sets pl119_71302_repeal_from and the year-t person file gets p3_pl119_71302() (R/29). Applied AFTER the FPL indexing, so the target (credit
  # income below 100% FPL) and the fpl_proj_mkt it sets are year-t values; after the sec. 71301 bar, which still overrides (ptc_barred).
  # The modifier refuses family_glitch "2" (design flag 7: rep_ok would block the family route); L and A use "0".
  if (!is.na(prm26$pl119_71302_repeal_from) && yr >= prm26$pl119_71302_repeal_from) p <- p3_pl119_71302(prm26)(p)
  prm <- prm26
  prm$year <- as.integer(yr)
  prm$pov_scale <- 1 / ix$k   # set here, not in proj_build(): eo_setup(), eo_gain_universe() and the wage pass-through read it from this prm too
  prm$tier_ded <- prm26$tier_ded * ix$r
  prm$tier_moop <- prm26$tier_moop * ix$r
  prm$esi_plan$D <- prm26$esi_plan$D * ix$r
  prm$esi_plan$M <- prm26$esi_plan$M * ix$r
  prm$esi_ee_contrib_single <- prm26$esi_ee_contrib_single * ix$r   # the worker share of premiums stays at its 2026 value
  prm$esi_ee_contrib_family <- prm26$esi_ee_contrib_family * ix$r
  if (isTRUE(prm26$esi_passthrough) || !cm_esi_is_flat(prm26)) {
    prm$esi_prem_growth_2026 <- prm26$esi_prem_growth_2026 * ix$r
    if (!is.null(prm26$esi_contrib_growth_2026))
      prm$esi_contrib_growth_2026 <- prm26$esi_contrib_growth_2026 * ix$r
  }
  prm$affordability_pct <- prm26$affordability_pct * ix$a
  cl <- sched26$current_law_2026
  cl$pct <- cl$pct * ix$a; cl$below_pct <- cl$below_pct * ix$a
  sched <- list(current_law = cl, enhanced = sched26$enhanced)
  list(year = yr, ix = ix, p = p, prm = prm, sched = sched)
}

# ---- Year-t model objects with the 2026 calibration ------------------------------------------------
# Rebuilds the singles and families data from the year-t person file and
# attaches the 2026 shifters (per person / HIU; same rows, same order). The
# benchmark is the 2026 benchmark times r_t (person_benchmark()'s weighted
# state median would otherwise move with the reweighting).
proj_build <- function(inp, S26, F26) {
  stopifnot(isTRUE(all.equal(inp$prm$pov_scale, 1 / inp$ix$k)))   # proj_inputs() sets it; read through prm by build_singles()
  prm <- inp$prm; r <- inp$ix$r
  plans <- build_plan_designs(inp$p, prm)
  sg <- build_singles(inp$p, prm); d <- sg$d
  if (!identical(d$pid, S26$d$pid)) stop("Singles rows differ from 2026.", call. = FALSE)
  d[, obs := S26$d$obs]
  cm_keep_beta(d, S26$d)
  d[, bench_own := S26$d$bench_own * r]
  d[, bench_share := S26$d$bench_share]
  S <- list(sg = sg, d = d, mom = cm_oop_moments(d, sg$P, sg$S, plans, prm), cal = S26$cal, cal0 = S26$cal, A0 = S26$A0)
  fam <- build_families(inp$p, prm)
  if (!identical(fam$mem$pid, F26$fam$mem$pid)) stop("Family members differ from 2026.", call. = FALSE)
  fam$hiu[, base21 := F26$fam$hiu$base21 * r]
  stopifnot(identical(fam$hiu$hiu_id, F26$fam$hiu$hiu_id))
  cm_keep_beta(fam$hiu, F26$fam$hiu)
  F <- list(fam = fam, mom = fm_all_moments(fam, plans, prm), tc = fm_type_counts(fam, dual = !is.null(F26$cal$dual), split_mcd = isTRUE(prm$regularize_shifters)),
            oa = F26$oa, alpha = F26$alpha, probs = F26$probs, cal = F26$cal, cal0 = F26$cal, A0 = F26$A0, ca = fm_claims_all(fam, plans, prm))
  if (!is.null(F26$pubdom_m)) F$pubdom_m <- F26$pubdom_m      # present only when the public-coverage dominance rule is on (base members; pid order checked above)
  list(S = S, F = F, plans = plans)
}

# ---- Public option with the offer response in a projection year (run_projection.R po_offers, po_enh_offers) -------------------------
# the same offer inputs as score_policy() (R/16_scenario.R). kappa: eo_kappa(prm, "perm") (size-specific with these settings; was the
# scalar prm$offer_kappa, design shared blocker 3). gain (offer_two_way): the full-offer universe of the plan's state (Sp, Fp carry $po), with
# gain$base = the gainers' base-world universe without the plan (p2_gain_base(), same world: a projection year has no eligibility change).
# p: the year-t person file the state was built from; plans: proj_build()'s plan table.
proj_po_offer_inputs <- function(Sp, Fp, p, prm, plans) {
  gain <- NULL
  if (isTRUE(prm$offer_two_way)) {
    gain <- eo_gain_universe(Sp, Fp, p, prm, plans)
    gain$base <- p2_gain_base(gain, list(prm = prm), same_world = TRUE, po = TRUE)
  }
  list(kappa = eo_kappa(prm, "perm"), gain = gain)
}

# ---- Nominal federal lines outside ledger_path_lines() --------------------------------------------------
# x: change in ledger_bhp_1332() (named bhp, section1332). The BHP proxy is already priced at year-t benchmarks in 2026 income dollars,
# so it takes I_t. The 1332 lines are 2026 award dollars, which follow premiums, so they take H_t = I_t * r_t.
proj_state_program_nominal <- function(x, ix) c(bhp = x[["bhp"]] * ix$I, section1332 = x[["section1332"]] * ix$H)

# Public option outlays in net federal cost: the backstop every year, the start-up outlay once, in the first year.
proj_po_net_outlay <- function(pl, yr, po_start, I) (pl$backstop_B + if (yr == po_start) pl$startup_B else 0) * I

# ---- Alignment constants (year-specific, by coverage group) ----------------------------------------
# c: named vector (MCD, MKT, ESI, OFF), in the utility units of the shifters,
# added to every shifter of that coverage group: singles' cell deltas and
# families' member-level shifters (N members of the type under the alternative).
proj_align <- function(S, F, c) {
  S$cal <- S$cal0; F$cal <- F$cal0
  for (g in names(c)) {
    if (c[[g]] == 0) next
    keys <- if (g == "MCD" && !is.null(S$cal$delta$MCD_elig)) c("MCD_elig", "MCD_rep") else g
    for (k in keys) {
      S$cal$delta[[k]] <- S$cal0$delta[[k]] + c[[g]]
      F$cal$delta[[k]] <- F$cal0$delta[[k]] + c[[g]]
    }
    members <- F$tc$N[[g]]
    if (length(keys) > 1L) {
      members <- F$tc$N$MCD_elig * (!is.na(F$cal0$cells$MCD_elig)) +
        F$tc$N$MCD_rep * (!is.na(F$cal0$cells$MCD_rep))
    }
    if (identical(F$cal$dual$dtype, "mcd")) {
      if (g == "ESI") members <- members - F$tc$ND
      if (g == "MCD") members <- members + F$tc$ND
    }
    F$cal$shift <- F$cal$shift + c[[g]] * members
  }
  list(S = S, F = F)
}

# ---- Totals: modeled (predicted) plus held-constant people under 65 ---------------------------------
proj_held <- function(S, F) {
  cols <- c("wgt", "cov_esi_adj", "cov_medicaid_adj", "cov_marketplace_adj", "cov_offmarket_adj", "cov_medicare_adj", "cov_other_adj")
  h <- rbind(S$sg$held_constant[A_AGE <= 64, cols, with = FALSE], F$fam$held_constant[A_AGE <= 64, cols, with = FALSE])
  M <- function(x) sum(h$wgt * x) / 1e6
  un <- with(h, cov_esi_adj != 1 & cov_medicaid_adj != 1 & cov_marketplace_adj != 1 & cov_offmarket_adj != 1 &
               cov_medicare_adj != 1 & cov_other_adj != 1)
  c(ESI = M(h$cov_esi_adj == 1), MCD = M(h$cov_medicaid_adj == 1), MKT = M(h$cov_marketplace_adj == 1),
    OFF = M(h$cov_offmarket_adj == 1), UN = M(un), POP = sum(h$wgt) / 1e6)
}
proj_modeled <- function(e) {
  g <- c("ESI", "MCD", "MKT", "OFF", "UN")
  sapply(g, function(k) sum(e$s_enr[group == k, predicted]) + sum(e$f_enr[group == k, predicted]))
}

# Premium tax credit outlays (billions, annual, 2026 income units): marketplace
# choices' min(credit, gross premium), singles and families' own marketplace
# alternatives (SMk alternatives and,
# with offers, the dropped-offer states' larger credits are left out).
proj_ptc <- function(S, F, e, fac) {
  if (!is.null(e$po)) return(po_ptc_own(S, F, e))   # public option: public enrollees' credit is capped at the public gross premium (R/28)
  mk <- c(B = "mB", S = "mS", G = "mG")
  s <- sum(S$d$wgt * rowSums(sapply(names(mk), function(t) e$sP[, mk[[t]]] * pmin(e$sp$ptc, e$sp$gross[, t]))))
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  fv <- tier_factor(fac)
  g_elig <- sweep(e$fp$gross1_elig[, c("mB", "mS", "mG")], 2, unlist(fv[c("B", "S", "G")]), "*")
  f <- sum(fw * rowSums(sapply(1:3, function(j) e$fP[, mk[[j]]] * pmin(e$fp$ptc, g_elig[, j]))))
  (s + f) / 1e9
}

# ---- Baseline premium loop of year t (current law), anchored to the 2026 loading ---------------------
# Silver-only loading: b0 = silver_components() of the 2026 base evaluation.
# In 2026 itself the baseline is the observed premiums (factor 1), exactly.
proj_baseline <- function(yr, S, F, prm, sched_cl, R0, b0) {
  if (yr == 2026L) {
    e <- eval_both(S, F, prm, sched_cl, 1)
    e$factors <- c(B = 1, S = 1, G = 1); e$phi <- 1; return(e)
  }
  e <- solve_premiums(S, F, prm, sched_cl, R0, verbose = FALSE, b0 = b0)
  if (is.null(e$factors)) e$factors <- c(B = e$phi, S = e$phi, G = e$phi)
  e
}

# ---- CBO's February 2026 baseline, under 65, by year (edition 62539) ---------------------------------
# CBO publishes the annual table for all ages only (Table A-2) and under-65
# figures for 2026 and 2036 (Figure 7). Under-65 = all ages minus 65+:
#  - Medicaid/CHIP 65+ is published every year (medicaid_age65plus);
#  - employment-based, nongroup + BHP, uninsured and other 65+ are linearly
#    interpolated between Figure 7's 2026 and 2036 values (ASSUMPTION);
#  - marketplace under 65 = 0.982 x all ages (CMS's under-65 share of 2026
#    plan selections, as in base file v4); outside marketplace + BHP is the
#    under-65 nongroup + BHP total minus that.
# Model "OFF" is outside-marketplace nongroup including BHP (base file v4).
proj_cbo_baseline <- function(tfile) {
  d <- data.table::fread(tfile)[edition_pub == 62539 & preferred == TRUE]
  aa <- d[age_group == "all_ages" & !is.na(year) & year %in% proj_years]
  A <- function(cat) aa[category == cat][order(year), value]
  f65 <- d[age_group == "age_65_plus"]
  interp <- function(cat) { v <- f65[category == cat]; stats::approx(c(2026, 2036), c(v[period == "2026", value], v[period == "2036", value]), xout = proj_years)$y }
  mkt <- 0.982 * A("marketplace_total")
  ng <- A("nongroup_total") + A("basic_health_program") - interp("nongroup_and_bhp")
  data.table::data.table(year = proj_years,
                         ESI = A("employment_based") - interp("employment_based"),
                         MCD = A("medicaid_chip") - A("medicaid_age65plus"),
                         MKT = mkt, OFF = ng - mkt,
                         UN = A("uninsured") - interp("uninsured"),
                         POP = A("population_total") - interp("population_total"))
}

# Run choice_model/run_projection.R in its own R process, permanent enhanced credits against current law. Returns the exit status;
# results are in choice_model/output/projection_aligned_<tag>.csv.
projection_command <- function(years, employers = c("full", "gradual"), tag) {
  system2("Rscript", c("choice_model/run_projection.R", "aligned", years, "baseline,perm_offers", tag, paste0("--employers=", match.arg(employers))), stdout = FALSE)
}
