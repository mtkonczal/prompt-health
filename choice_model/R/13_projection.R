# =============================================================================
# 13_projection.R
# Projection years 2027-2036 (session 12, step 5 of PROGRESS_PLAN.md s. 7).
# Design and every flagged assumption: choice_model/README.md, "Projection
# years 2027-2036". In short:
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
# (homogeneous of degree zero in dollars). Holding the 2019 form's dollar
# shifters fixed in NOMINAL dollars instead would make coverage decay as
# nominal premiums grow, an artifact of the money unit.
# =============================================================================

proj_years <- 2026:2036

# ---- Growth indices ---------------------------------------------------------------------------
# I: nominal disposable income per capita (CBO macro forecast b251028i, the
#    vintage behind the PGM's Winter 2026 baseline: inc / pop).
# P: PCE price index (same file). H: PGM age/sex-adjusted premium per enrollee
#    (pgm_r/output/baseline_2026/headline_premium_growth.csv, prem_demo_b2026).
# All relative to 2026.
# h_growth_col (vintage tests, 2026-12-08; default NULL = the b2026 premium level, unchanged): build H instead from a
# growth column of the same file (e.g. "growth_b2025_pct", CBO's January 2025 baseline), cumulated from 2023. That
# column ends in 2035, so the index then covers 2026-2035 only.
proj_indices <- function(root = normalizePath("."), vintage = "b251028i", h_growth_col = NULL) {
  mf <- file.path(root, "references/code_releases/github/premium-growth-model/prepped_data/mad", vintage, "macro_forecast.csv")
  m <- data.table::fread(mf)   # read only; never run R inside the clone
  data.table::setnames(m, sub(paste0("_cy_", vintage), "", names(m)))
  h <- data.table::fread(file.path(root, "pgm_r/output/baseline_2026/headline_premium_growth.csv"))
  yrs <- proj_years
  if (!is.null(h_growth_col)) {
    stopifnot(h_growth_col %in% names(h))
    h <- h[!is.na(get(h_growth_col))]; data.table::setorder(h, year)
    h[, level_b2026_dollars := cumprod(c(1, 1 + get(h_growth_col)[-1] / 100))]
    yrs <- intersect(proj_years, h$year)
  }
  x <- merge(m[year >= 2023 & year <= max(yrs), .(year, ipc = inc / pop, pce = pc)],
             h[, .(year, prem = level_b2026_dollars)], by = "year")
  data.table::setorder(x, year)
  b <- x[year == 2026]
  x[, `:=`(I = ipc / b$ipc, P = pce / b$pce, H = prem / b$prem)]
  x[, r := H / I]
  x[, Plag2 := data.table::shift(pce, 2) / x[year == 2024, pce]]
  x[, k := I / Plag2]
  x[, a := data.table::shift(r, 1) / x[year == 2025, r]]
  x <- x[year %in% yrs]
  stopifnot(nrow(x) == length(yrs), !anyNA(x[, .(I, H, r, k, a)]),
            isTRUE(all.equal(unlist(x[year == 2026, .(I, H, r, k, a)]), c(I = 1, H = 1, r = 1, k = 1, a = 1))))
  x[]
}

# ---- Population: SS area population by 5-year age x sex, year t / 2026 ------------------------------
proj_pop_ratios <- function(root = normalizePath(".")) {
  proj <- Sys.glob(file.path(root, "data/raw/cbo_demographic_projections_2026-01_*/unzipped/57059-2026-01-Demographic-Projections"))[1]
  ss <- data.table::fread(file.path(proj, "CSV Files/ssArea_pop_byYearAgeMaritalSex.csv"))
  ss[, a := as.integer(sub("[^0-9].*$", "", age))]
  tg <- ss[year %in% proj_years, .(pop = sum(number_of_people)), by = .(year, g = pmin(a %/% 5L, 17L), A_SEX = ifelse(sex == "male", 1L, 2L))]
  tg[tg[year == 2026], on = c("g", "A_SEX"), ratio := pop / i.pop]
  u65 <- ss[year %in% proj_years & a < 65, .(ss_pop_u65_m = sum(number_of_people) / 1e6), by = year]
  list(ratio = tg[, .(year, g, A_SEX, ratio)], u65 = u65)
}

# ---- CBO employment path (HISIM_EMP_REWEIGHT): civilian employment, 16+, household survey, Census basis, relative to 2026
# CBO February 2026 economic projections (51135), sheet "2. Calendar Year", row "Employment, civilian ... (household survey)".
proj_emp_growth <- function(root = normalizePath(".")) {
  x <- suppressMessages(readxl::read_excel(file.path(root, "references/baselines/2026-02_51135_economic_projections_data.xlsx"),
                                           sheet = "2. Calendar Year", col_names = FALSE))
  hdr <- which(x[[2]] == "Units")[1]; yrs <- as.integer(unlist(x[hdr, -(1:2)]))
  r <- which(grepl("^Employment, civilian", x[[1]]))[1]
  stopifnot(grepl("Census", x[[1]][r + 1]), x[[2]][r + 1] == "Millions")
  v <- as.numeric(unlist(x[r + 1, -(1:2)]))
  d <- data.table::data.table(year = yrs, emp = v)[year %in% proj_years]
  d[, emp_rel := emp / d[year == 2026, emp]][]
}

# ---- Year-t inputs: person file, parameters, schedules ------------------------------------------
# HISIM_PROJ_PARTS (decomposition of the drift; default "pop,price,income"):
#   pop    - reweighting; price - r_t and a_t (health dollars and indexing);
#   income - k_t (real income growth against the poverty guidelines).
# A part left out keeps its 2026 value (factor 1).
proj_inputs <- function(p26, prm26, sched26, ix, pop) {
  if (isTRUE(prm26$sg_par)) stop("Projection years: sg_par must be FALSE (Stage 2 Route S is a base-year switch, not projected yet).", call. = FALSE)
  parts <- prm26$proj_parts   # NewPath Phase 1: was HISIM_PROJ_PARTS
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
  # HISIM_EMP_REWEIGHT=1 (session 15 t5; default OFF): after the age-sex reweighting, scale employed people (age 16-64, wages > 0)
  # so that employment grows with CBO's household-survey employment (Feb 2026, Census basis) since 2026, and scale the other
  # people 16-64 so the 16-64 total is unchanged (under-65 population stays at the CBO age-sex path). Flags empirical meaning: employment status is proxied by positive wages.
  if (isTRUE(prm26$emp_reweight) && "pop" %in% parts) {
    eg <- proj_emp_growth()[year == yr, emp_rel]
    emp <- p$A_AGE >= 16 & p$A_AGE <= 64 & p$pe_wages > 0; adult <- p$A_AGE >= 16 & p$A_AGE <= 64
    We26 <- sum(p26$wgt[p26$A_AGE >= 16 & p26$A_AGE <= 64 & p26$pe_wages > 0]); Wet <- sum(p$wgt[emp])
    fe <- eg * We26 / Wet
    fo <- (sum(p$wgt[adult]) - fe * Wet) / (sum(p$wgt[adult]) - Wet)
    p[, wgt := ifelse(emp, wgt * fe, ifelse(adult, wgt * fo, wgt))]
    attr(p, "emp_factors") <- c(fe = fe, fo = fo)
  }
  hs <- paste0("hs_spend_", 1:16)
  p[, (hs) := lapply(.SD, function(z) z * ix$r), .SDcols = hs]
  p[, pe_slcsp_tu := pe_slcsp_tu * ix$r]
  # Rating-area benchmark dollars scale with the same factor as pe_slcsp_tu, so a scenario that rebuilds singles and families from
  # this table (build_scenario_state) sees the year-t benchmark proj_build() uses. ra_ratio_* are ratios and stay put (Addendum 1).
  for (nm in intersect(c("ra_bench21", "ra_s_min"), names(p))) data.table::set(p, j = nm, value = p[[nm]] * ix$r)
  p[, pe_aca_magi_fpl_pct := pe_aca_magi_fpl_pct * ix$k]
  if ("fpl_proj_mkt" %in% names(p)) p[, fpl_proj_mkt := fpl_proj_mkt * ix$k]
  # P.L. 119-21 sec. 71302 REPEAL (Step 6 Wave 2; default OFF): the base already has sec. 71302 in force (the reference), so a reversal run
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
  # HISIM_ESI_SHARE_G (session 15 t5; default 0 = OFF = share held at 2026): workers' share of the premium falls g a year
  # (relative), contributions grow at H times (1-g)^(t-2026). KFF EHBS 2025: family contributions +37% vs premiums +53% over
  # 10 years (-1.1%/yr); 5-year single -1.3%/yr, family -0.5%/yr. Changes empirical meaning when on.
  sh_g <- prm26$esi_share_g
  sh_f <- (1 - sh_g)^(as.integer(yr) - 2026L)
  prm$esi_ee_contrib_single <- prm26$esi_ee_contrib_single * ix$r * sh_f   # worker share of premiums held at 2026 unless HISIM_ESI_SHARE_G
  prm$esi_ee_contrib_family <- prm26$esi_ee_contrib_family * ix$r * sh_f
  if (isTRUE(prm26$esi_passthrough) || !cm_esi_is_flat(prm26)) {
    prm$esi_prem_growth_2026 <- prm26$esi_prem_growth_2026 * ix$r
    if (!is.null(prm26$esi_contrib_growth_2026))
      prm$esi_contrib_growth_2026 <- prm26$esi_contrib_growth_2026 * ix$r
  }
  if (sh_f != 1 && !cm_esi_is_flat(prm26)) prm$esi_ee_share_factor <- sh_f
  prm$affordability_pct <- prm26$affordability_pct * ix$a
  cl <- sched26$current_law_2026
  cl$pct <- cl$pct * ix$a; cl$below_pct <- cl$below_pct * ix$a
  sched <- list(current_law = cl, enhanced = sched26$enhanced)
  list(year = yr, ix = ix, p = p, prm = prm, sched = sched, prm26 = prm26)   # prm26: for the homogeneity guards (R/13b_projection_fast.R)
}

# ---- Year-t model objects with the 2026 calibration ------------------------------------------------
# Rebuilds the singles and families data from the year-t person file and
# attaches the 2026 shifters (per person / HIU; same rows, same order). The
# benchmark is the 2026 benchmark times r_t (person_benchmark()'s weighted
# state median would otherwise move with the reweighting).
# fast = TRUE (default): reuse the 2026 moments and claims scaled by r_t, with the
# uninsured piece recomputed exactly (R/13b_projection_fast.R, audit in
# choice_model/output/p1_homog_audit.md). Each precondition is checked in code;
# on failure a warning names it and that part is rebuilt in full. fast = FALSE is
# the original full rebuild. hom: optional precomputed proj_hom_prepare() result.
proj_build <- function(inp, S26, F26, fast = TRUE, hom = NULL) {
  stopifnot(isTRUE(all.equal(inp$prm$pov_scale, 1 / inp$ix$k)))   # proj_inputs() sets it; read through prm by build_singles()
  prm <- inp$prm; r <- inp$ix$r
  fast_s <- fast_f <- FALSE
  why <- character(0)   # every reason a fast part was turned off; returned as $fast_note so a run log can show it
  off <- function(msg) { why <<- c(why, msg); warning("proj_build: ", msg, call. = FALSE) }
  if (isTRUE(fast)) {
    bad <- proj_hom_static_ok(inp)
    if (length(bad)) {
      off(paste0("fast path off (", paste(bad, collapse = "; "), "); full rebuild."))
    } else {
      hom <- proj_hom_get(inp, S26, F26, hom)
      fast_s <- fast_f <- !is.null(hom)
      if (is.null(hom)) off("fast path off (2026 decomposition failed its self-check); full rebuild.")
    }
  }
  plans <- build_plan_designs(inp$p, prm)
  if (fast_s) {   # fail-closed: the whole year-t plan table must be 2026's, with only the dollar columns scaled by r_t
    bad <- proj_hom_plans_ok(plans, inp$prm26, r)
    if (length(bad)) { off(paste0("fast path off (plans: ", paste(bad, collapse = "; "), "); full rebuild.")); fast_s <- fast_f <- FALSE }
  }
  sg <- build_singles(inp$p, prm); d <- sg$d
  if (!identical(d$pid, S26$d$pid)) stop("Singles rows differ from 2026.", call. = FALSE)
  d[, obs := S26$d$obs]
  d[, bench_own := S26$d$bench_own * r]
  d[, bench_share := S26$d$bench_share]
  if (fast_s) {
    bad <- c(proj_hom_data_ok(inp, S26 = S26, sg = sg), if (!is.null(S26$mom$gen_claims)) "2026 singles carry generosity claims")
    if (length(bad)) { off(paste0("singles fast path off (", paste(bad, collapse = "; "), ")")); fast_s <- FALSE }
  }
  smom <- if (fast_s) proj_hom_singles_mom(S26, sg, plans, prm, r) else cm_oop_moments(d, sg$P, sg$S, plans, prm)
  S <- list(sg = sg, d = d, mom = smom, cal = S26$cal, cal0 = S26$cal, A0 = S26$A0)
  # Fast families: 2 draws build the same HIU table without the 73,005 x 100 redraw; r x the 2026 draws are attached below.
  prm_b <- prm; if (fast_f) prm_b$family_draws <- 2L
  fam <- build_families(inp$p, prm_b)
  if (!identical(fam$mem$pid, F26$fam$mem$pid)) stop("Family members differ from 2026.", call. = FALSE)
  if (fast_f) {
    bad <- proj_hom_data_ok(inp, F26 = F26, fam = fam)
    if (length(bad)) { off(paste0("family fast path off (", paste(bad, collapse = "; "), ")")); fast_f <- FALSE; fam <- build_families(inp$p, prm) }
  }
  fam$hiu[, base21 := F26$fam$hiu$base21 * r]
  if (fast_f) {
    fam$Sp <- F26$fam$Sp * r
    g <- proj_unins_g(fam$hiu$fpl, fam$hiu$income, prm)
    fmom <- fm_parts_moments(hom$parts, g, r); fca <- lapply(F26$ca, function(x) x * r)
  } else {
    fmom <- fm_all_moments(fam, plans, prm); fca <- fm_claims_all(fam, plans, prm)
  }
  F <- list(fam = fam, mom = fmom, tc = fm_type_counts(fam, dual = !is.null(F26$cal$dual), split_mcd = isTRUE(prm$regularize_shifters)), oa = F26$oa, alpha = F26$alpha,
            probs = F26$probs, cal = F26$cal, cal0 = F26$cal, A0 = F26$A0, ca = fca)
  if (!is.null(F26$pubdom_m)) F$pubdom_m <- F26$pubdom_m      # D87 Change 2 gate (base members; pid order asserted identical above); absent when the switch is off
  list(S = S, F = F, plans = plans, fast = c(singles = fast_s, families = fast_f), fast_note = paste(why, collapse = " | "))
}

# ---- Public option with the offer response in a projection year (run_projection.R po_offers, po_enh_offers) -------------------------
# Step 6 Wave 2: the same offer inputs as score_policy() (R/16_scenario.R). kappa: eo_kappa(prm, "perm") (size-specific on L and A; was the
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
# c: named vector (MCD, MKT, ESI, OFF), annual dollars in 2026 income units,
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
# alternatives (as in analysis/premium_coverage_check.R; SMk alternatives and,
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

# ---- CBO's June 2024 baseline marketplace path (60039 extract; vintage tests, 2026-12-08; default OFF) ----
# Marketplace only (the extract has no Medicaid row): under 65 = 0.982 x all-ages "Subtotal, purchased through
# marketplaces" (same under-65 share as proj_cbo_baseline). Used by run_projection.R --align_source=60039 with --align=MKT.
proj_cbo_baseline_60039 <- function(f) {
  j <- data.table::fread(f)[series == "Subtotal, purchased through marketplaces"]
  yy <- intersect(proj_years, as.integer(names(j)[grepl("^[0-9]{4}$", names(j))]))
  data.table::data.table(year = yy, MKT = 0.982 * as.numeric(unlist(j[, as.character(yy), with = FALSE])))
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
