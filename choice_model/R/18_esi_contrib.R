# =============================================================================
# 18_esi_contrib.R
# Worker and employer ESI premium by firm size, in place of the flat worker contributions of 00_params.R
# (esi_ee_contrib_single / esi_ee_contrib_family).  [EMPIRICAL MEANING when switched on]
#
# prm$esi_contrib_mode:
#   "flat"      (default) NOTHING here runs. The builders use the scalar prm$esi_ee_contrib_*; bit-identical to before.
#   "size_mean" worker contribution = KFF EHBS 2025 Figure 6.7 mean for the firm-size class, times prm$esi_prem_growth_2026. No RNG.
#   "size_bins" worker contribution drawn per worker from KFF Figure 6.13 (single) / 6.14 (family) bin shares for the size class;
#               ONE common uniform rank per pid for both tiers (a worker who is high on the single scale is high on the family
#               scale), uniform within bounded bins, the $0 bin a point mass, the open top bin an exponential tail whose mean is
#               pinned algebraically so the whole distribution has the Figure 6.7 mean; clamped to [0, total premium]; then x growth.
#               The uniform ranks are drawn for the sorted unique pids of the FULL person table with set.seed(prm$esi_contrib_seed)
#               (the global RNG state is restored), so a worker's rank does not depend on which subset a builder sees.
# Source numbers: choice_model/data/kff_ehbs_2025_esi_contrib.csv (every row carries figure, printed page and PDF page; the KFF
# PDFs are git-ignored and are not in worktrees).
#
# SIZE MAP (published Figure 6.7 only; eo_size() in 11_employer_offers.R is unchanged):
#   lt100 (NOEMP 1-3)        -> KFF Small (10-199 workers)
#   100_999 and 1000p        -> KFF Large (200+ workers)
#   unknown / missing NOEMP  -> KFF All Firms
# FLAGS. (1) 100-199 STRADDLE: KFF Small runs to 199, the model's lt100 stops at 99, so firms with 100-199 workers (model class
# 100_999) get Large values although KFF counts them in Small. (2) <10 OMISSION: KFF dropped firms with 3-9 workers in 2025
# (KFF p. 32), so the model's NOEMP 1 (<10) is given the Small (10-199) values. (3) Large (200+) pools 200-999 with 1000+, so the
# model's 1000p is not matched to a 1000+ mean. (4) The model has two tiers; every multiperson HIU (n >= 2) is on the FAMILY tier,
# as before (08_family_utility.R), although KFF's family tier is family coverage in general, not employee+1.
# Employer-paid premium = total - worker, so worker + employer == total exactly (the one published employer figure that differs by
# $1, All Firms single, is rounding in KFF's table). All 2025 dollars are scaled by prm$esi_prem_growth_2026 (5% a year). Projection years scale the per-offer premiums and contributions through this growth factor.
#
# Columns attached (2026 dollars, per offer; 0 where there is no offer), for T2a / T1:
#   singles (S$d):          esi_tot_s, esi_ee_s, esi_er_s
#   families (F$fam$hiu):   esi_{tot,ee,er}_{s,f}{1,2}   (single / family tier of offer 1 and offer 2, from that offer holder's firm)
#   esi_er = pmax(esi_tot - esi_ee, 0).
# =============================================================================

# TRUE when the flat path applies (a prm without the field counts as flat).
cm_esi_is_flat <- function(prm) is.null(prm$esi_contrib_mode) || identical(prm$esi_contrib_mode, "flat")

# KFF table (long format) from the committed CSV; `dir` as in cm_apply_real_plans().
cm_esi_kff_table <- function(prm) {
  dir <- prm$plan_data_dir
  if (!grepl("^(/|~)", dir)) dir <- file.path(normalizePath("."), dir)
  x <- data.table::fread(file.path(dir, "kff_ehbs_2025_esi_contrib.csv"), colClasses = list(character = "figure"))
  stopifnot(all(c("figure", "firm_class", "tier", "item", "lo", "hi", "value") %in% names(x)))
  x
}

# Figure 6.7 means: list(single = c(Small, Large, All) totals ...), as a data.table (class, tier, total, worker).
cm_esi_means <- function(kff) {
  m <- kff[figure == "6.7" & item %in% c("total", "worker")]
  m <- data.table::dcast(m, firm_class + tier ~ item, value.var = "value")
  stopifnot(nrow(m) == 6L, !anyNA(m$total), !anyNA(m$worker))
  m[]
}

# Model size class -> KFF class (see SIZE MAP above). `noemp` = CPS NOEMP.
cm_esi_kff_class <- function(noemp) {
  sz <- eo_size(noemp)
  data.table::fcase(sz == "lt100", "Small", sz %in% c("100_999", "1000p"), "Large", default = "All")
}

# Uniform ranks per pid: returns a function pid -> u (see header).
cm_esi_u_of <- function(pid_all, seed) {
  up <- sort(unique(pid_all))
  old <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  set.seed(as.integer(seed))
  u <- stats::runif(length(up))
  if (is.null(old)) rm(".Random.seed", envir = globalenv()) else assign(".Random.seed", old, envir = globalenv())
  function(pid) u[match(pid, up)]
}

# Quantile function of the binned worker-contribution distribution at ranks u (2025 dollars, before the clamp).
# lo, hi: bin bounds (hi NA for the open top bin); share: bin shares (normalized here); mean_target: Figure 6.7 mean.
cm_esi_bin_quantile <- function(u, lo, hi, share, mean_target) {
  B <- length(share); p <- share / sum(share)
  c0 <- c(0, cumsum(p)[-B])                         # lower cumulative bound of each bin
  b <- pmin(pmax(findInterval(u, c0), 1L), B)
  r <- (u - c0[b]) / p[b]; r <- pmin(pmax(r, 0), 1 - 1e-12)   # rank within the bin
  mids <- (lo[-B] + hi[-B]) / 2
  m_top <- (mean_target - sum(p[-B] * mids)) / p[B]   # mean of the open top bin that makes the whole mean equal mean_target
  if (!is.finite(m_top) || m_top <= lo[B]) stop("cm_esi_bin_quantile: Figure 6.7 mean is inconsistent with the bin shares (top-bin mean ", round(m_top, 1), " <= its floor ", lo[B], ").", call. = FALSE)
  x <- lo[b] + r * (hi[b] - lo[b])                  # bounded bins (the $0 bin has lo == hi: a point mass)
  top <- !is.na(b) & b == B                         # NA ranks (no offer holder) stay NA; callers zero them
  x[top] <- lo[B] - (m_top - lo[B]) * log1p(-r[top])  # exponential tail above the floor with mean m_top
  x
}

# Per-offer dollars for a vector of firm sizes and ranks: list(s_tot, s_ee, f_tot, f_ee), all 2026 dollars.
# `noemp`, `u`: equal-length vectors. NA u in "size_bins" gives NA (callers pass u for real offer holders only).
cm_esi_contrib <- function(prm, noemp, u, kff = cm_esi_kff_table(prm)) {
  mode <- prm$esi_contrib_mode
  if (!mode %in% c("size_mean", "size_bins")) stop("cm_esi_contrib: esi_contrib_mode must be size_mean or size_bins (flat uses the scalars).", call. = FALSE)
  g <- prm$esi_prem_growth_2026
  cls <- cm_esi_kff_class(noemp); mn <- cm_esi_means(kff)
  out <- list()
  for (tr in c("single", "family")) {
    mt <- mn[mn$tier == tr, ]
    i <- match(cls, mt$firm_class)
    tot <- mt$total[i]; wrk <- mt$worker[i]
    if (mode == "size_bins") {
      bn <- kff[figure == (if (tr == "single") "6.13" else "6.14") & item == "bin_share_pct"]
      wrk <- rep(NA_real_, length(cls))
      for (cl in unique(cls)) {
        j <- which(cls == cl)
        b <- bn[firm_class == cl][order(lo)]
        stopifnot(nrow(b) >= 2L)
        wrk[j] <- cm_esi_bin_quantile(u[j], b$lo, b$hi, b$value, mt$worker[mt$firm_class == cl])
      }
      wrk <- pmin(pmax(wrk, 0), tot)                # clamp to [0, total premium] (2025 dollars)
    }
    key <- substr(tr, 1, 1)
    out[[paste0(key, "_tot")]] <- tot * g
    sh <- if (is.null(prm$esi_ee_share_factor)) 1 else prm$esi_ee_share_factor
    if (is.null(prm$esi_contrib_growth_2026)) {
      out[[paste0(key, "_ee")]] <- pmin(wrk * sh, tot) * g
    } else {
      g_ee <- unname(prm$esi_contrib_growth_2026[[tr]])
      out[[paste0(key, "_ee")]] <- pmin(wrk * sh * g_ee, tot * g)
    }
  }
  out
}

# Draws the ranks and, for singles, adds esi_tot_s / esi_ee_s / esi_er_s to the singles table `s` by reference
# (0 where the worker has no offer). `pid_all`: pids of the full person table.
cm_esi_attach_singles <- function(s, prm, u_of) {
  has <- s$elig_esi %in% TRUE
  ct <- cm_esi_contrib(prm, s$NOEMP, u_of(s$pid))
  tot <- ifelse(has, ct$s_tot, 0); ee <- ifelse(has, ct$s_ee, 0)
  data.table::set(s, j = "esi_tot_s", value = tot); data.table::set(s, j = "esi_ee_s", value = ee)
  data.table::set(s, j = "esi_er_s", value = pmax(tot - ee, 0))
  invisible(s)
}

# Family HIUs: per-offer columns esi_{tot,ee,er}_{s,f}{1,2} on `hiu` by reference. Needs offer1/2, pid1/2 and mem$pid, mem$NOEMP.
cm_esi_attach_hiu <- function(hiu, mem, prm, u_of) {
  kff <- cm_esi_kff_table(prm)
  for (k in 1:2) {
    off <- hiu[[paste0("offer", k)]] %in% TRUE
    pid <- hiu[[paste0("pid", k)]]; noemp <- mem$NOEMP[match(pid, mem$pid)]
    if (k == 1) { i <- cm_held_holder(hiu); pid <- ifelse(i, hiu$held_pid1, pid); noemp <- ifelse(i, hiu$held_noemp1, noemp) }   # the plan is the held-constant holder's
    ct <- cm_esi_contrib(prm, noemp, u_of(pid), kff)
    for (tr in c("s", "f")) {
      tot <- ifelse(off, ct[[paste0(tr, "_tot")]], 0); ee <- ifelse(off, ct[[paste0(tr, "_ee")]], 0)
      data.table::set(hiu, j = paste0("esi_tot_", tr, k), value = tot)
      data.table::set(hiu, j = paste0("esi_ee_", tr, k), value = ee)
      data.table::set(hiu, j = paste0("esi_er_", tr, k), value = pmax(tot - ee, 0))
    }
  }
  invisible(hiu)
}

# Worker contributions the utility and the affordability test read, for families: list(s1, s2, f1, f2).
# flat: the scalar parameters (same numbers as before); otherwise the per-offer columns.
cm_esi_ee_fam <- function(hu, prm) {
  if (cm_esi_is_flat(prm)) return(list(s1 = prm$esi_ee_contrib_single, s2 = prm$esi_ee_contrib_single,
                                                             f1 = prm$esi_ee_contrib_family, f2 = prm$esi_ee_contrib_family))
  list(s1 = hu$esi_ee_s1, s2 = hu$esi_ee_s2, f1 = hu$esi_ee_f1, f2 = hu$esi_ee_f2)
}

# One value per plan from the number of people on it: self-only for one; for two, two_ratio of the family amount if two-person plans have a
# price of their own (prm$esi_ee1_tier), otherwise the family amount; family for three or more. Choice, eligibility, pay and the ledger all use this.
cm_esi_by_lives <- function(n, single, family, prm, two_ratio = prm$esi_ee1_contrib_ratio) {
  n <- rep_len(n, max(length(n), length(single), length(family)))   # ifelse() returns the length of its test
  ifelse(n >= 3, family, ifelse(n == 2, if (isTRUE(prm$esi_ee1_tier)) family * two_ratio else family, single))
}
# People held constant who are on the plan: dependents, and the holder when the holder is held constant. They count toward the tier when the plan covers dependents.
cm_esi_held <- function(hu) if (is.null(hu$n_hc_on_plan)) stop("n_hc_on_plan is missing from the family table.", call. = FALSE) else hu$n_hc_on_plan

# TRUE where offer 1 is the job of someone held constant (an imputed offer), so whoever takes it here is a dependent on that person's plan.
cm_held_holder <- function(hu) if (is.null(hu$held_holder1)) rep(FALSE, nrow(hu)) else hu$held_holder1 %in% TRUE
# People on the plan when only the taker of offer 1 enrolls: one, unless the holder is held constant.
cm_esi_self_lives <- function(hu) 1 + ifelse(cm_held_holder(hu), cm_esi_held(hu), 0)

# Employer share of a plan with n people on it: the whole premium less the worker's part, each at its own two-person ratio.
cm_esi_er_by_lives <- function(n, k, hu, prm) {
  ee <- cm_esi_ee_fam(hu, prm); s <- rep_len(ee[[paste0("s", k)]], nrow(hu)); f <- rep_len(ee[[paste0("f", k)]], nrow(hu))
  er <- if (cm_esi_is_flat(prm)) cm_esi_pt_er_flat(prm) else list(single = hu[[paste0("esi_er_s", k)]], family = hu[[paste0("esi_er_f", k)]])
  pmax(cm_esi_by_lives(n, er$single + s, er$family + f, prm, prm$esi_ee1_prem_ratio) - cm_esi_by_lives(n, s, f, prm), 0)
}
# What the holder of offer k pays, after tax, for a plan with n people on it. A worker whose employer starts offering a plan also gives up the
# pay that covers the employer's share if they enroll (total compensation is fixed, as when a plan is dropped). hu$gain_wage: that worker's pay; NA for others.
# scale: the plan's premium relative to the private one (the public option's employer plan).
cm_esi_cost_fam <- function(n, k, hu, prm, scale = 1) {
  ee <- cm_esi_ee_fam(hu, prm); cost <- scale * cm_esi_by_lives(n, rep_len(ee[[paste0("s", k)]], nrow(hu)), rep_len(ee[[paste0("f", k)]], nrow(hu)), prm)
  pay <- hu[[paste0("gain_wage", k)]]
  if (!is.null(pay) && cm_esi_pt_on(prm)) cost <- cost + ifelse(is.na(pay), 0, cm_esi_pt_wage_cut(scale * cm_esi_er_by_lives(n, k, hu, prm), prm, wages = pay))
  cost * (1 - hu[[paste0("mtr", k)]])
}
# The same for a single worker with an offer (d$esi_gain: newly offered).
cm_esi_cost_single <- function(d, prm, scale = 1) {
  flat <- cm_esi_is_flat(prm); ee <- if (flat) prm$esi_ee_contrib_single else d$esi_ee_s; cost <- rep_len(scale * ee, nrow(d))
  if (!is.null(d$esi_gain) && cm_esi_pt_on(prm)) cost <- cost + ifelse(d$esi_gain, cm_esi_pt_wage_cut(scale * (if (flat) cm_esi_pt_er_flat(prm)$single else d$esi_er_s), prm, wages = cm_wages(d)), 0)
  cost * (1 - d$mtr)
}
# After-tax cost of each employer alternative for families. scale1, scale2: as above, by offer.
fm_esi_costs <- function(hu, prm, scale1 = 1, scale2 = 1) {
  held <- cm_esi_held(hu); sc <- list(scale1, scale2); cost <- function(n, k) cm_esi_cost_fam(n + held, k, hu, prm, sc[[k]])
  s1 <- cm_esi_cost_fam(cm_esi_self_lives(hu), 1, hu, prm, scale1); s2 <- cm_esi_cost_fam(1, 2, hu, prm, scale2)
  cbind(EF1 = cost(hu$n_mod, 1), EF2 = cost(hu$n_mod, 2), EPO1 = cost(hu$n_off, 1), EPO2 = cost(hu$n_off, 2), ECD1 = cost(hu$n_mod, 1), ECD2 = cost(hu$n_mod, 2),
        S1 = s1, S2 = s2, S12 = s1 + s2, SPO1 = s1, SPO2 = s2, SPO12 = s1 + s2)
}

# =============================================================================
# fixed-total-compensation wage pass-through (prm$esi_passthrough). Applied ONLY in the no-offer states of the employer-offer
# module (eo_singles_no_offer, eo_family_variant), so the base year, the shifters and the kept-offer states are unchanged.
#   w = er / (1 + prm$esi_passthrough_fica)          wage that costs the employer the same as the premium it stops paying
#   magi, magi_proj += w ; fpl, fpl_proj += 100 w / poverty line ; income (disposable) += w x (1 - mtr)
# who: POLICYHOLDERS observed enrolled through their own job in the base year (singles: esi_own; families: mem$policyholder); offer-eligible
# non-enrollees and dependents-only get w = 0 (the employer saves nothing individually). tier (families): observed, see cm_esi_pt_hiu_w.
# er: size_mean / size_bins = the per-offer esi_er_* columns; flat = KFF All Firms total x growth minus the flat worker contribution.
# NOT modeled (flagged): Medicaid eligibility is not recomputed; state income tax; the 1.45% employer rate above the Social Security
# wage base; the (unverified) assumption that pe_fed_payroll_mtr_wages carries no credit phase-in; MAGI is taken as gross of Sec. 125.
# =============================================================================
cm_esi_pt_on <- function(prm) isTRUE(prm$esi_passthrough)

cm_esi_pt_wage <- function(er, prm, wages = NULL) {
  if (!isTRUE(prm$esi_passthrough_oasdi_cap) || is.null(wages)) return(er / (1 + prm$esi_passthrough_fica))
  r_full <- prm$esi_passthrough_fica
  r_hi <- if (exists("LEDGER_HI_RATE")) LEDGER_HI_RATE else 0.0145
  oasdi_cap <- if (exists("LEDGER_OASDI_CAP_2026")) LEDGER_OASDI_CAP_2026 else 184500
  w0 <- pmax(data.table::fcoalesce(as.numeric(wages), 0), 0)
  room <- pmax(oasdi_cap - w0, 0)
  er_oasdi_max <- room * (1 + r_full)
  ifelse(er <= er_oasdi_max, er / (1 + r_full), room + (er - er_oasdi_max) / (1 + r_hi))
}

# The other direction: the pay cut that costs a worker the employer's share of a new plan. Pay above the Social Security cap goes first, at the
# Medicare rate, then pay below it, so gaining a plan and losing it again returns the starting pay.
cm_esi_pt_wage_cut <- function(er, prm, wages = NULL) {
  if (!isTRUE(prm$esi_passthrough_oasdi_cap) || is.null(wages)) return(er / (1 + prm$esi_passthrough_fica))
  r_hi <- if (exists("LEDGER_HI_RATE")) LEDGER_HI_RATE else 0.0145
  oasdi_cap <- if (exists("LEDGER_OASDI_CAP_2026")) LEDGER_OASDI_CAP_2026 else 184500
  above <- pmax(data.table::fcoalesce(as.numeric(wages), 0) - oasdi_cap, 0)
  ifelse(er <= above * (1 + r_hi), er / (1 + r_hi), above + (er - above * (1 + r_hi)) / (1 + prm$esi_passthrough_fica))
}

# Flat-mode employer-paid premium (2026 dollars) by tier: list(single, family), from the All Firms row of the same CSV and inflator.
cm_esi_pt_er_flat <- function(prm) {
  a <- cm_esi_means(cm_esi_kff_table(prm)); a <- a[firm_class == "All"]; g <- prm$esi_prem_growth_2026
  tot_s <- a[tier == "single", total]; tot_f <- a[tier == "family", total]
  if (isTRUE(all.equal(g, 1.06))) stopifnot(abs(tot_s * g - 9885) < 1, abs(tot_f * g - 28613) < 1)
  list(single = tot_s * g - prm$esi_ee_contrib_single, family = tot_f * g - prm$esi_ee_contrib_family)
}

# Wages for the Social Security cap: the column the ledger uses (ledger_wages()). The two are equal in the current base file.
cm_wages <- function(d) if ("pe_wages" %in% names(d)) d$pe_wages else d$WSAL_VAL

# Singles: wage gain per row of the singles table d (0 unless the worker is observed ESI-enrolled with an offer).
cm_esi_pt_singles_w <- function(d, prm) {
  er <- if (cm_esi_is_flat(prm)) cm_esi_pt_er_flat(prm)$single else d$esi_er_s
  ok <- d$elig_esi %in% TRUE & d$esi_own %in% TRUE
  if (!isTRUE(prm$esi_passthrough_reporters)) ok <- ok & !(d$ptc_reporter %in% TRUE)   # sensitivity: no wage gain for reporter units
  ifelse(ok, cm_esi_pt_wage(er, prm, wages = cm_wages(d)), 0)
}

# d0: the no-offer copy of d; modified by reference. Needs magi, magi_proj, fpl, fpl_proj, income, mtr, tax_unit_size, GESTFIPS.
cm_esi_pt_apply_singles <- function(d, d0, prm) {
  w <- cm_esi_pt_singles_w(d, prm)
  pl <- poverty_line(d0$tax_unit_size, d0$GESTFIPS, prm$pov_scale, prm$pov_guideline_year)
  d0[, `:=`(magi = magi + w, magi_proj = magi_proj + w, fpl = fpl + 100 * w / pl, fpl_proj = fpl_proj + 100 * w / pl,
            income = income + w * (1 - mtr))]
  invisible(d0)
}

# Families: wage gain of offer k's holder per HIU. Reviewer fixes:
#  - WHO: the holder must be a POLICYHOLDER (cov_esi_adj == 1 and NOW_OWNGRP == 1, mem$policyholder), not merely covered by ESI (that includes
#    dependents, whose employer pays nothing for them as holders).
#  - TIER: OBSERVED tier. Family tier (family er) if at least one HIU member, modeled or held constant, is covered by ESI as a non-policyholder (a dependent), else the single
#    tier; with prm$esi_ee1_tier, exactly one dependent makes it a two-person plan. When both heads are policyholders the dependents are attributed to offer 1 (the policyholder-first, older head), so the family premium
#    is never counted twice (flag: an arbitrary assignment; the plan the dependents are actually on is not observed separately).
cm_esi_pt_hiu_w <- function(fam, prm, k) {
  hu <- fam$hiu; mem <- fam$mem; H <- nrow(hu)
  ph <- function(j) hu[[paste0("offer", j)]] %in% TRUE & mem$policyholder[match(hu[[paste0("pid", j)]], mem$pid)] %in% TRUE
  nd <- numeric(H); r <- rowsum(as.numeric(mem$cov_esi_adj == 1 & !mem$policyholder), mem$h); nd[as.integer(rownames(r))] <- r[, 1]
  nd <- nd + cm_esi_held(hu)                       # dependents held constant (65 or older, on Medicare) aren't in mem
  hh <- cm_held_holder(hu); ph1 <- ph(1) | (hh & hu$offer1 %in% TRUE); ph2 <- ph(2)
  lives <- ifelse(hh & k == 1, 0, 1) + nd * (if (k == 1) ph1 else ph2 & !ph1)   # dependents go on the first holder's plan
  enrolled <- if (k == 1) ph1 else ph2
  er <- cm_esi_er_by_lives(lives, k, hu, prm)
  if (!isTRUE(prm$esi_passthrough_reporters)) enrolled <- enrolled & !(hu$ptc_reporter %in% TRUE)   # sensitivity: no wage gain for reporter units
  wk_wages <- cm_wages(mem)[match(hu[[paste0("pid", k)]], mem$pid)]
  if (k == 1 && any(hh)) wk_wages <- ifelse(hh, hu$held_wage1, wk_wages)
  ifelse(enrolled, cm_esi_pt_wage(er, prm, wages = wk_wages), 0)
}

# hiu: the variant's (copied) HIU table, modified by reference; fam: the ORIGINAL family object (offers before the drop).
cm_esi_pt_apply_hiu <- function(hiu, fam, prm, drop1, drop2) {
  w1 <- if (drop1) cm_esi_pt_hiu_w(fam, prm, 1) else 0
  w2 <- if (drop2) cm_esi_pt_hiu_w(fam, prm, 2) else 0
  # The pay is on the worker's own tax return. It raises the family's credit income only if that income comes from the same return, and always
  # raises the family's disposable income. (Tables without the return IDs are one-return families.)
  on <- function(w, tu, ret) if (is.null(hiu[[tu]])) w else w * (hiu[[tu]] == hiu[[ret]]) %in% TRUE
  dw <- on(w1, "tu_o1", "tu_magi") + on(w2, "tu_o2", "tu_magi"); dp <- on(w1, "tu_o1", "tu_proj") + on(w2, "tu_o2", "tu_proj")
  pl <- poverty_line(hiu$tax_unit_size, hiu$GESTFIPS, prm$pov_scale, prm$pov_guideline_year)
  plp <- if (is.null(hiu$size_proj)) pl else poverty_line(hiu$size_proj, hiu$GESTFIPS, prm$pov_scale, prm$pov_guideline_year)
  hiu[, `:=`(magi = magi + dw, magi_proj = magi_proj + dp, fpl = fpl + 100 * dw / pl, fpl_proj = fpl_proj + 100 * dp / plp,
             income = income + w1 * (1 - mtr1) + w2 * (1 - mtr2))]
  invisible(hiu)
}
