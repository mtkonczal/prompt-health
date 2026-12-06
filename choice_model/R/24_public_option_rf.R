# =============================================================================
# 24_public_option_rf.R
# Tier-1 reduced-form Public Option module for PROMPT (Public Reform Outlay Microsimulation & Premium Testbed).
#
# Purpose:
#   Score ACA Marketplace Public Option scenarios (including replication and
#   stress-testing of Neale Mahoney's Nov 10, 2026 Substack post, "The Case for
#   a Public Option on the ACA Marketplace") WITHOUT modifying existing
#   choice_model/R/ files or expanding cm_alts / fm_alts.
#
# Economic mechanism:
#   A Medicare-based public option lowers unit medical claims via provider
#   reimbursement compression (pi_po) and administrative load compression
#   (1 - admin_priv) / (1 - admin_po), partially offset by any utilization
#   increase from broader networks / looser care management (util_mult):
#     c_po = pi_po * util_mult * (1 - admin_priv) / (1 - admin_po)
#   With benchmark pass-through psi in [0, 1] (psi = 1.0 corresponds to
#   Mahoney's statutory benchmark override where the PO sets the benchmark
#   whenever cheaper than the private SLCSP; psi < 1.0 stress-tests partial
#   competitive pass-through under current ACA SLCSP rules), the effective
#   Marketplace cost multiplier is:
#     m_po = 1 - psi * (1 - c_po)
#   Inside solve_premiums() / solve_premiums_silver() (10_premium_loop.R),
#   anchoring b0_po$Rstd = b0$Rstd / m_po (and R0_po = R0 / m_po) solves the
#   exact endogenous risk-pool + silver-loading equilibrium at the lower cost
#   structure: phi_std = m_po * Rstd(phi) / Rstd0.
#
# Dependencies:
#   Assumes choice_model/R/00_params.R .. 18_ledger.R are already sourced.
#   Does NOT modify any existing objects in place.
# =============================================================================

# ---- 1. Parameter constructor ------------------------------------------------
po_params <- function(preset = c("mahoney_125_110", "mahoney_100_100", "custom"), ...) {
  preset <- match.arg(preset)
  ov <- list(...)
  if (length(ov) && (is.null(names(ov)) || any(!nzchar(names(ov))))) {
    stop("po_params(): every override must be named.", call. = FALSE)
  }

  # Service-category spending shares for under-65 ACA Marketplace claims
  # (approximated from MEPS-HC / CBO WP 2020-08: inpatient+outpatient hospital,
  # physician/clinical, prescription drugs, other covered services).
  prm <- list(
    name = preset,
    # Provider reimbursement rates as multiples of Medicare FFS
    po_hosp_rate   = if (preset == "mahoney_100_100") 1.00 else 1.25,
    po_phys_rate   = if (preset == "mahoney_100_100") 1.00 else 1.10,
    po_rx_rate     = 0.95,    # modest Rx negotiation / rebate parity vs commercial
    po_other_rate  = 1.00,
    # Baseline private Marketplace payment rates as multiples of Medicare FFS.
    # Mahoney cites "roughly 150 percent of Medicare rates" blended across
    # medical services; split here reflects higher hospital vs physician ratios
    # (blended medical average ~1.50 when hosp=1.68, phys=1.25, other=1.30).
    mkt_hosp_rate  = 1.68,
    mkt_phys_rate  = 1.25,
    mkt_rx_rate    = 1.00,    # private Marketplace net Rx = 1.00 reference
    mkt_other_rate = 1.30,
    # Service weights (must sum to 1)
    w_hosp  = 0.45,
    w_phys  = 0.30,
    w_rx    = 0.18,
    w_other = 0.07,
    # Optional scalar override: if non-NULL, bypasses service-weight blend and
    # sets pi_po = po_blended_rate / mkt_blended_rate directly.
    po_blended_rate  = NULL,
    mkt_blended_rate = 1.50,
    # Utilization multiplier from broader network / looser prior authorization
    # (1.00 = no offset; 1.05-1.08 = CBO WP 2020-08 sensitivity range).
    util_mult = 1.00,
    # Payer administrative load shares (CBO WP 2020-08 p. 144: private ~12%,
    # Medicare FFS ~2%; CBO 57020 notes Marketplace PO admin is higher than FFS).
    priv_admin_load = 0.13,
    po_admin_load   = 0.05,
    # Benchmark (SLCSP) pass-through psi in [0, 1]:
    #   1.0 = Mahoney statutory benchmark override (PO sets benchmark)
    #   0.5 = partial private-insurer repricing under unchanged ACA SLCSP rule
    bench_passthrough = 1.00,
    # Timing for 10-year fiscal scoring (Mahoney: Jan 2029 or Jan 2030, 3-yr ramp)
    start_year = 2029L,
    ramp_weights = c(1 / 3, 2 / 3, 1.0)
  )

  unknown <- setdiff(names(ov), names(prm))
  if (length(unknown)) {
    stop("po_params(): unknown override(s): ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  for (nm in names(ov)) prm[[nm]] <- ov[[nm]]

  w_sum <- prm$w_hosp + prm$w_phys + prm$w_rx + prm$w_other
  if (abs(w_sum - 1) > 1e-6) {
    stop(sprintf("po_params(): service weights must sum to 1 (got %.6f).", w_sum), call. = FALSE)
  }
  stopifnot(
    prm$util_mult > 0,
    prm$priv_admin_load >= 0, prm$priv_admin_load < 1,
    prm$po_admin_load >= 0, prm$po_admin_load < 1,
    prm$bench_passthrough >= 0, prm$bench_passthrough <= 1
  )
  prm
}

# ---- 2. Provider-rate, admin, and benchmark cost multiplier ------------------
po_cost_multiplier <- function(po) {
  if (!is.null(po$po_blended_rate)) {
    pi_po <- po$po_blended_rate / po$mkt_blended_rate
  } else {
    pi_po <- po$w_hosp  * (po$po_hosp_rate  / po$mkt_hosp_rate) +
             po$w_phys  * (po$po_phys_rate  / po$mkt_phys_rate) +
             po$w_rx    * (po$po_rx_rate    / po$mkt_rx_rate) +
             po$w_other * (po$po_other_rate / po$mkt_other_rate)
  }
  admin_mult <- (1 - po$priv_admin_load) / (1 - po$po_admin_load)
  c_po <- pi_po * po$util_mult * admin_mult
  m_po <- 1 - po$bench_passthrough * (1 - c_po)

  list(
    pi_po = pi_po,
    util_mult = po$util_mult,
    admin_mult = admin_mult,
    c_po = c_po,
    m_po = m_po,
    pct_gross_cost_cut = 100 * (1 - c_po),
    pct_bench_cut_static = 100 * (1 - m_po)
  )
}

# ---- 3. Solve single-year equilibrium under Tier-1 Public Option -------------
# Solves the endogenous Marketplace risk-pool + silver-loading equilibrium
# (and optional employer offer response via eo_run()) for a given subsidy
# schedule `sched` and public option config `po`.
#
# Arguments:
#   S, F       : calibrated singles and families objects from setup_singles/setup_families
#   prm        : model parameters from cm_params()
#   sched      : subsidy schedule (e.g. applicable_pct_schedules()$enhanced_2026)
#   base       : base-year eval_both(S, F, prm, sched_base, 1)
#   po         : output of po_params(), or NULL for no public option
#   V0         : eo_setup(S, F, prm) (required if kappa > 0 or for full PTC)
#   holders    : eo_holders(p, S, F, prm) (required if kappa > 0)
#   sched_base : baseline current-law schedule (required if kappa > 0)
#   kappa      : employer-offer logit slope (0 = household-only; prm$offer_kappa_perm = permanent)
#   verbose    : print solver progress
po_solve_state <- function(S, F, prm, sched, base, po = NULL,
                           V0 = NULL, holders = NULL, sched_base = NULL,
                           kappa = 0, verbose = FALSE) {
  if (is.null(V0)) V0 <- eo_setup(S, F, prm)
  cm <- if (is.null(po)) list(pi_po = 1, util_mult = 1, admin_mult = 1, c_po = 1, m_po = 1) else po_cost_multiplier(po)
  m_po <- cm$m_po

  # Scale R0 and b0$Rstd by 1 / m_po so solve_premiums() / solve_premiums_silver()
  # equilibrates phi_std = m_po * Rstd(phi) / Rstd0 (exact for both single-factor
  # and silver-only CSR loading loops).
  R0_eff <- base$R / m_po
  b0_base <- silver_components(S, F, base)
  b0_eff <- list(Rstd = b0_base$Rstd / m_po, L = b0_base$L)

  if (kappa > 0) {
    if (is.null(holders) || is.null(sched_base)) {
      stop("po_solve_state(): holders and sched_base are required when kappa > 0.", call. = FALSE)
    }
    res <- eo_scenario(
      S = S, F = F, prm = prm,
      sched_base = sched_base, sched_scen = sched,
      R0 = R0_eff, kappa = kappa,
      V0 = V0, h = holders, base = base, b0 = b0_eff, verbose = verbose
    )
    dv <- if (!is.null(res$dv)) res$dv else eo_drop_vectors(res$holders, S, F)
    fac <- if (!is.null(res$factors)) res$factors else res$phi
    ptc <- proj_ptc_full(S, F, prm, V0, sched, fac, dv = dv)
  } else {
    res <- solve_premiums(
      S = S, F = F, prm = prm, sched = sched,
      R0 = R0_eff, lower = 0.35, upper = 1.25,
      verbose = verbose, eval_fun = eval_both,
      base = base, b0 = b0_eff
    )
    dv <- NULL
    fac <- if (!is.null(res$factors)) res$factors else res$phi
    ptc <- proj_ptc_full(S, F, prm, V0, sched, fac, dv = NULL)
  }

  # Aggregate modeled enrollment (millions) from s_enr / f_enr data.tables
  enr_s <- stats::setNames(res$s_enr$predicted, res$s_enr$group)
  enr_f <- stats::setNames(res$f_enr$predicted, res$f_enr$group)
  enr_tot <- stats::setNames(numeric(length(enr_s)), names(enr_s))
  for (nm in names(enr_s)) {
    enr_tot[[nm]] <- enr_s[[nm]] + (if (nm %in% names(enr_f)) enr_f[[nm]] else 0)
  }

  list(
    eval = res,
    cost = cm,
    phi = res$phi,
    phi_std = if (!is.null(res$phi_std)) res$phi_std else res$phi,
    csr_load = if (!is.null(res$csr_load)) res$csr_load else NA_real_,
    ptc_B = ptc$B,
    ptc_singles_B = ptc$singles_B,
    ptc_families_B = ptc$families_B,
    enr = enr_tot,
    dv = dv
  )
}

# ---- 4. Mahoney FY2027-2036 15-scenario fiscal table builder -----------------
# Replicates Mahoney's Technical Note two-step fiscal accounting:
#   1) Anchors to CBO's FY2027-2036 EPTC baseline ($340B for 2028 start:
#      FY27=0, FY28=30, FY29=31, FY30=33, FY31=35, FY32-36=42/yr) and the
#      implied total PTC base (current-law + EPTC) in each fiscal year.
#   2) Applies CRFB scalar modifications (-7% for 600% FPL cap; -20% for
#      steeper phase-up above 300% FPL).
#   3) Applies simulated % savings on total PTC spending (`pct_save_125_110`,
#      `pct_save_100_100`) phased in over 3 years starting Jan 2029 or Jan 2030.
#
# By passing pct_save_125_110 = 0.20, pct_save_100_100 = 0.30, this reproduces
# Mahoney's published Appendix Table verbatim; passing our HISIM2-simulated
# % savings provides a direct apples-to-apples comparison free of D34 level bias.
po_mahoney_10yr_table <- function(pct_save_125_110 = 0.20,
                                  pct_save_100_100 = 0.30,
                                  ramp_fy = c(1 / 3, 2 / 3, 0.85, 1.0)) {
  # Fiscal years FY2027..FY2036 (10 years)
  yrs <- 2027:2036
  # Mahoney's CBO-anchored EPTC annual net cost ($B, 2028 plan-year start; sums to 339 ~ 340B)
  eptc_full <- c(0, 30, 31, 33, 35, 42, 42, 42, 42, 42)
  # Implied total PTC spending base (current-law + EPTC, $B) calibrated from
  # Mahoney's FY32-36 20%/30% saving steps ($33B/yr at 20%, $50B/yr at 30% => ~$165B/yr
  # in FY32-36, growing smoothly from ~$135B in FY28).
  ptc_base_full <- c(100, 135, 140, 148, 156, 165, 165, 165, 165, 165)

  phase_vec <- function(start_yr) {
    v <- numeric(length(yrs))
    for (i in seq_along(yrs)) {
      k <- yrs[i] - start_yr + 1L
      if (k >= 1L) v[i] <- ramp_fy[min(k, length(ramp_fy))]
    }
    v
  }

  designs <- list(
    list(group = "Full Enhanced Credits",   crfb_cut = 0.00),
    list(group = "Capped at 600% FPL",      crfb_cut = 0.07),
    list(group = "Progressive (>300% FPL)", crfb_cut = 0.20)
  )

  po_opts <- list(
    list(label = "No public option",               save = 0.00,             start = NA_integer_),
    list(label = "125/110 PO, January 2029",       save = pct_save_125_110, start = 2029L),
    list(label = "125/110 PO, January 2030",       save = pct_save_125_110, start = 2030L),
    list(label = "100/100 PO, January 2029",       save = pct_save_100_100, start = 2029L),
    list(label = "100/100 PO, January 2030",       save = pct_save_100_100, start = 2030L)
  )

  rows <- list()
  for (ds in designs) {
    eptc_y <- eptc_full * (1 - ds$crfb_cut)
    # Total PTC spending under this EPTC design = current-law PTC + modified EPTC
    cl_y <- ptc_base_full - eptc_full
    tot_ptc_y <- cl_y + eptc_y
    for (op in po_opts) {
      ph <- if (is.na(op$start)) rep(0, length(yrs)) else phase_vec(op$start)
      net_y <- eptc_y - op$save * ph * tot_ptc_y
      rows[[length(rows) + 1L]] <- data.table::data.table(
        eptc_design = ds$group,
        po_option   = op$label,
        FY28        = round(net_y[yrs == 2028], 1),
        FY29        = round(net_y[yrs == 2029], 1),
        FY30        = round(net_y[yrs == 2030], 1),
        FY31        = round(net_y[yrs == 2031], 1),
        FY32_36_yr  = round(mean(net_y[yrs >= 2032]), 1),
        FY27_36_tot = round(sum(net_y), 1)
      )
    }
  }
  data.table::rbindlist(rows)
}
