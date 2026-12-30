# =============================================================================
# 07_family_data.R
# Multiperson HIU data for the family choice model, pass 1.
#
# Members held constant (CBO guide pp. 5-6), as for singles: age 65+,
# Medicare, military/VA/other coverage, employer coverage from outside the
# home, disability Medicaid, and adults with both Medicaid and employer
# coverage. The rest are the HIU's modeled members; an HIU with none drops out.
# Nondependent children (19-25) are their own HIUs in our base file and are
# modeled as singles; their option of joining a parent's plan is pass 2.
#
# Offers: CBO's family alternatives come from the HIU heads' offers (ESI_F_1,
# ESI_F_2). A head has an offer if they hold employer coverage or report
# being eligible (NOW_OWNGRP = 1 or ESICOULD = 1). No HIU in the 2026 CPS has
# more than two such heads. Policyholders are listed first.
# =============================================================================

fm_member_held_constant <- function(m) {
  m$A_AGE > 64 | m$cov_medicare_adj == 1 | m$cov_other_adj == 1 | m$cov_esi_out == 1 |
    m$pe_medicaid_category %in% disability_medicaid_categories |
    (m$A_AGE >= 19 & m$cov_esi_adj == 1 & m$cov_medicaid_adj == 1)
}

# Sp (optional): a previously drawn member x draw spending matrix for the SAME member rows (same order) and seed, reused so
# scenario states (R/16_scenario.R) skip the redraw; it is checked against the rows here. NULL = draw as always.
# gain_pids: pids of family heads that are given an offer in the 'full-offer universe'; they take the first free slot after the existing
# holders (existing holders keep their slots). NULL = as always.
# Is EPOk a choice of its own? n_off: members not eligible for Medicaid; holder_pub: the policyholder is eligible for Medicaid.
# Behind an imputed offer the policyholder is usually a held-constant member (a spouse's job), so EPO repeats the head-only choice
# only if the head is the one member it covers.
fm_epo_ok <- function(n_off, holder_pub, imputed = FALSE) (n_off >= 2 & !holder_pub) | (imputed & (n_off >= 2 | holder_pub))

# Uniforms for the spending draws, one row per member and one column per draw. They belong to the person: drawn for everyone in the file in pid
# order, so a few people entering or leaving families change nobody else's. Each person gets one draw in each of R equal slices of (0, 1), in
# random order, so their average spending over the draws is close to its true mean and members' draws stay independent of each other.
fm_spending_u <- function(pid, roster, R) {
  up <- sort(unique(roster)); k <- match(pid, up); n <- length(pid); stopifnot(!anyNA(k), !anyDuplicated(pid))
  draw <- function() { x <- matrix(0, n, R); for (r in seq_len(R)) x[, r] <- stats::runif(length(up))[k]; x }
  a <- draw(); v <- draw()
  slice <- matrix(0, R, n); slice[order(rep(seq_len(n), each = R), c(t(a)))] <- rep(seq_len(R), n)
  (t(slice) - 1 + v) / R
}

build_families <- function(p, prm, Sp = NULL, gain_pids = NULL) {
  p <- data.table::copy(p)
  u_of <- if (!cm_esi_is_flat(prm)) cm_esi_u_of(p$pid, prm$esi_contrib_seed)   # ranks from the FULL person table
  person_benchmark(p, prm$prem_scale)
  m <- p[hiu_size >= 2]
  m[, held_constant := fm_member_held_constant(m)]
  hc <- m[held_constant == TRUE]
  mem <- m[held_constant == FALSE]
  data.table::setorder(mem, hiu_id, hiu_member_type, -A_AGE, pid)
  mem[, h := match(hiu_id, unique(hiu_id))]

  # ptc_barred: person-level statutory bar on the credit; absent or FALSE = no bar (no effect).
  if (!"ptc_barred" %in% names(mem)) mem[, ptc_barred := FALSE]
  mem[, ptc_barred := ptc_barred %in% TRUE]
  mem[, `:=`(pub = medicaid_chip_elig_hisim == TRUE, lawful = lawful_present == TRUE,
             is_head = hiu_member_type %in% c(1L, 2L),
             mtr = pmin(pmax(data.table::fcoalesce(pe_fed_payroll_mtr_wages, 0), 0), 0.5))]
  if (is.null(gain_pids)) mem[, offer := is_head & A_AGE >= 19 & (NOW_OWNGRP == 1 | ESICOULD == 1)]
  else mem[, offer := is_head & A_AGE >= 19 & (NOW_OWNGRP == 1 | ESICOULD == 1 | pid %in% gain_pids)]
  mem[, policyholder := cov_esi_adj == 1 & NOW_OWNGRP == 1]
  # Age rating: only the three oldest children under 21 are charged (45 CFR
  # 147.102(c)(3)(iii)); ranked among children who would be on a nongroup plan.
  mem[, kid_rank := NA_integer_]
  mem[A_AGE < 21 & !pub, kid_rank := data.table::frank(-A_AGE, ties.method = "first"), by = h]
  mem[, rate_w := data.table::fifelse(A_AGE < 21 & !pub & kid_rank > 3, 0, ac)]
  mem[, `:=`(on_plan = lawful & !pub, off_plan = !pub)]

  # ---- HIU table ----------------------------------------------------------------
  head1 <- mem[!duplicated(h)]                     # first head (type 1, else oldest of couple)
  hiu <- mem[, .(hiu_id = hiu_id[1], W = sum(wgt), n_mod = .N, n_pub = sum(pub), n_on = sum(on_plan), n_off = sum(off_plan),
                 n_kids = sum(A_AGE < 19), any_lawful = any(lawful), any_reporter = any(NOW_MRKS == 1 & lawful),
                 rate_on = sum(rate_w * on_plan), rate_off = sum(rate_w * off_plan),
                 has_esi = any(cov_esi_adj == 1), has_mcd = any(cov_medicaid_adj == 1),
                 has_mkt = any(cov_marketplace_adj == 1), has_off = any(cov_offmarket_adj == 1),
                 any_pub_rules_only = all(pub == FALSE | medicaid_chip_elig_rules == TRUE)), by = h]
  hiu[head1, on = "h", `:=`(head_age = i.A_AGE, fpl = i.pe_aca_magi_fpl_pct, magi = i.pe_aca_magi_2026,
                            income = pmax(i.pe_disposable_income_hiu, 0), base21 = i.base21,
                            tax_unit_size = i.tax_unit_size, GESTFIPS = i.GESTFIPS, head_wgt = i.wgt)]
  hiu[head1, on = "h", hiu_size := i.hiu_size]
  if ("RatingAreaId" %in% names(head1)) {
    cols <- c("RatingAreaId", "ra_bench21", "ra_s_min", "ra_ratio_b", "ra_ratio_s", "ra_ratio_g", "ra_issuers")
    hiu[head1, on = "h", (cols) := mget(paste0("i.", cols))]
  }
  if (isTRUE(prm$un_wealth)) cm_attach_wealth(hiu, prm$wealth_file)   # liq, networth (R/12_uninsured_wealth.R)

  # Offers: up to two heads, policyholders first, then older.
  offers <- if (is.null(gain_pids)) mem[offer == TRUE][order(h, -policyholder, -A_AGE)][, .(k = seq_len(.N), mtr, pid), by = h][k <= 2]
            else mem[offer == TRUE][order(h, pid %in% gain_pids, -policyholder, -A_AGE)][, .(k = seq_len(.N), mtr, pid), by = h][k <= 2]   # gainers last
  if (any(mem[offer == TRUE, .N, by = h]$N > 2)) warning("Some HIUs have more than two heads with offers; extras ignored.", call. = FALSE)
  hiu[, `:=`(offer1 = FALSE, offer2 = FALSE, mtr1 = 0, mtr2 = 0, pid1 = NA_real_, pid2 = NA_real_)]
  hiu[offers[k == 1], on = "h", `:=`(offer1 = TRUE, mtr1 = i.mtr, pid1 = i.pid)]
  hiu[offers[k == 2], on = "h", `:=`(offer2 = TRUE, mtr2 = i.mtr, pid2 = i.pid)]
  # Observed employer coverage with no head offer (usually a held-constant member's job, such as a spouse's; rarely a child's own job):
  # give the HIU an imputed first offer at the first head's tax rate so the
  # observed choice is in the choice set. Counted and reported.
  # The tax rate is that member's own when they hold the plan, because the first head modeled here can be a child.
  hold <- hc[cov_esi_adj == 1 & NOW_OWNGRP == 1][order(hiu_id, -A_AGE, pid)][!duplicated(hiu_id)]
  hc_mtr <- stats::setNames(pmin(pmax(data.table::fcoalesce(hold$pe_fed_payroll_mtr_wages, 0), 0), 0.5), hold$hiu_id)
  hiu[, offer_imputed := has_esi & !offer1]
  hiu[offer_imputed == TRUE, `:=`(offer1 = TRUE, mtr1 = data.table::fcoalesce(hc_mtr[match(hiu_id, names(hc_mtr))], head1$mtr[match(h, head1$h)]), pid1 = head1$pid[match(h, head1$h)])]
  # Where that member is known, the offer is priced, taxed and tested as their job: firm size, pay, tax rate and tax return are theirs.
  hh <- match(hiu$hiu_id, hold$hiu_id); yes <- hiu$offer_imputed & !is.na(hh); own <- function(v) ifelse(yes, as.numeric(v)[hh], NA_real_)
  hiu[, `:=`(held_holder1 = yes, held_pid1 = own(hold$pid), held_noemp1 = own(hold$NOEMP), held_wage1 = own(cm_wages(hold)), held_mtr1 = own(hold$pe_fed_payroll_mtr_wages), held_tu1 = own(hold$tu_id))]
  # T2b (esi_contrib_mode != "flat"): per-offer worker and employer premium from each offer holder's own firm size, single and family tier.
  if (!cm_esi_is_flat(prm)) cm_esi_attach_hiu(hiu, mem, prm, u_of)
  # Members held constant (a spouse of 65 or older, say) who are on a plan held inside the unit: its dependents, and its holder if the holder is
  # held constant too. They aren't in mem, but they decide whether the plan covers one, two or more people.
  on_plan_hc <- hc[(cov_esi_adj == 1 & !(NOW_OWNGRP %in% 1) & !(cov_esi_out %in% 1)) | pid %in% hiu$held_pid1]
  hiu[, n_hc_on_plan := 0]; hiu[on_plan_hc[, .N, by = hiu_id], on = "hiu_id", n_hc_on_plan := as.numeric(i.N)]
  mem[, n_held_ret := 0]; mem[on_plan_hc[, .N, by = .(hiu_id, tu_id)], on = .(hiu_id, tu_id), n_held_ret := as.numeric(i.N)]   # those on the member's own return
  # Workers given an offer they don't have now: their pay, for cm_esi_cost_fam().
  if (!is.null(gain_pids)) for (k in 1:2) { pid_k <- hiu[[paste0("pid", k)]]; data.table::set(hiu, j = paste0("gain_wage", k), value = ifelse(pid_k %in% gain_pids, cm_wages(mem)[match(pid_k, mem$pid)], NA_real_)) }
  # Which members hold offer 1 and offer 2 (they are the takers in CBO's
  # single-coverage alternatives ESI_S / ESI_Spo).
  mem[, `:=`(is_o1 = pid == hiu$pid1[h] & !is.na(hiu$pid1[h]), is_o2 = pid == hiu$pid2[h] & !is.na(hiu$pid2[h]))]
  stopifnot(identical(hiu$h, unique(mem$h)))   # the by = h sums below are matched to hiu by position
  hiu[, `:=`(pub_not_o1 = mem[, any(pub & !is_o1), by = h]$V1, pub_not_o2 = mem[, any(pub & !is_o2), by = h]$V1,
             pub_not_o12 = mem[, any(pub & !is_o1 & !is_o2), by = h]$V1, has_pubkid = mem[, any(pub & A_AGE < 19), by = h]$V1)]
  # EPOk is a choice of its own only if it covers two or more non-public members including its policyholder (prm$fam_split_dedupe).
  hiu[, `:=`(epo_ok1 = fm_epo_ok(n_off, mem[, any(pub & is_o1), by = h]$V1, offer_imputed), epo_ok2 = fm_epo_ok(n_off, mem[, any(pub & is_o2), by = h]$V1))]

  # ---- Credit eligibility and projected income (as for singles) -----------------------
  hiu[, `:=`(lawful_present = any_lawful, NOW_MRKS = data.table::fifelse(any_reporter, 1L, 2L))]
  if ("fpl_proj_mkt" %in% names(mem)) {
    # Base file v4: the HIU's CMS-calibrated projected income comes from its
    # (lawful, under-65) marketplace enrollees; members are ordered heads first.
    # Members can file separate returns. If anyone reports a credit, use that person's income, so the credit and the income go together.
    pj <- mem[!is.na(fpl_proj_mkt), .(fpl_proj_mkt = fpl_proj_mkt[which.max(mkt_sub_adj %in% TRUE)], mkt_sub_adj = any(mkt_sub_adj)), by = h]
    hiu[, `:=`(fpl_proj_mkt = NA_real_, mkt_sub_adj = FALSE)]
    hiu[pj, on = "h", `:=`(fpl_proj_mkt = i.fpl_proj_mkt, mkt_sub_adj = i.mkt_sub_adj)]
  }
  # The return behind each of the family's two incomes, so that pay restored to a worker goes on that worker's return only (cm_esi_pt_apply_hiu).
  tu_of <- function(pids) mem$tu_id[match(pids, mem$pid)]; j <- head1[match(hiu$h, h), .(tu_id, tax_unit_size)]
  hiu[, `:=`(tu_magi = j$tu_id, tu_proj = j$tu_id, size_proj = j$tax_unit_size, tu_o1 = ifelse(held_holder1, held_tu1, tu_of(pid1)), tu_o2 = tu_of(pid2))]
  proj_on <- "fpl_proj_mkt" %in% names(mem) && isTRUE(prm$mkt_proj_income) && isTRUE(prm$ptc_reporters_eligible)   # as project_ptc_income()
  if (proj_on) {
    pj <- mem[!is.na(fpl_proj_mkt), .(tu = tu_id[which.max(mkt_sub_adj %in% TRUE)], size = tax_unit_size[which.max(mkt_sub_adj %in% TRUE)]), by = h]
    hiu[pj, on = "h", `:=`(tu_proj = i.tu, size_proj = i.size)]
  }
  project_ptc_income(hiu, prm)
  # Where projected income comes from another return than the first head's, its dollars use that return's size, even if the two percentages match.
  if (proj_on) hiu[!is.na(fpl_proj_mkt) & tu_proj != tu_magi, magi_proj := fpl_proj / 100 * poverty_line(size_proj, GESTFIPS, prm$pov_scale, prm$pov_guideline_year)]
  # Each member's own tax-return income, by the same rule. A family's income above is its first head's return (ledger_bhp_people(), R/18_ledger.R).
  ret <- mem[, intersect(c("lawful_present", "NOW_MRKS", "tax_unit_size", "GESTFIPS", "fpl_proj_mkt", "mkt_sub_adj"), names(mem)), with = FALSE]
  ret[, `:=`(fpl = mem$pe_aca_magi_fpl_pct, magi = mem$pe_aca_magi_2026)]; project_ptc_income(ret, prm)
  mem[, `:=`(fpl_ret = ret$fpl_proj, magi_ret = ret$magi_proj, rep_ret = ret$ptc_reporter %in% TRUE)]
  # Projected income is on the Marketplace enrollee's row only. It applies to everyone on that return, and so does having reported a credit.
  mem[, src_ret := if ("fpl_proj_mkt" %in% names(mem)) rep_ret + !is.na(fpl_proj_mkt) else as.numeric(rep_ret)]
  mem[, `:=`(fpl_ret = fpl_ret[which.max(src_ret)], magi_ret = magi_ret[which.max(src_ret)], rep_ret = any(rep_ret)), by = tu_id]
  mem[, src_ret := NULL]
  # fixed baseline projected FPL stamped before any offer-drop wage pass-through,
  # so beta(age, fpl) stays strictly invariant across with-offer and without-offer states.
  hiu[, fpl_proj_base := fpl_proj]
  # Employer-offer firewall after the 2023 "family glitch" fix (26 CFR 1.36B-2(c)(3)(v)):
  #  - family members are barred if the worker's contribution for FAMILY
  #    coverage is affordable (<= 9.96% of household income);
  #  - the worker is barred if their SELF-ONLY contribution is affordable.
  # So a worker with affordable self-only but unaffordable family coverage is
  # barred while the rest of the family can get the credit. (Pass 1 used the
  # family test for everyone, which made workers eligible too.)
  fm_ptc_eligibility(hiu, mem, prm)

  # ---- Observed choice (modeled members, adjusted coverage) -------------------------------
  hiu[, split_ok := n_pub > 0 & n_pub < n_mod]      # CBO split_decision_hiu: 0 < N_eligible < size
  hiu[, obs := data.table::fcase(has_esi & has_mcd & split_ok, "ESIPO",
                                 has_esi, "ESIF",
                                 has_mkt & n_on > 0, "MKT",
                                 has_mkt | has_off, "OFF",
                                 has_mcd, "PUB",
                                 default = "UN")]
  # Member-level observed coverage type (priority employer, Medicaid, marketplace,
  # outside, uninsured); children with employer coverage and Medicaid count as employer.
  mem[, obs_type := data.table::fcase(cov_esi_adj == 1, "ESI", cov_medicaid_adj == 1, "MCD", cov_marketplace_adj == 1 & on_plan, "MKT",
                                      cov_marketplace_adj == 1 | cov_offmarket_adj == 1, "OFF", default = "UN")]
  hiu[, age_band := cm_age_band(head_age, prm)]   # CBO's bands unless prm$shifter_age_cuts
  # HIU logit scale, stored so member-less variants (eo_family_variant) use the same scale; NA when scalar.
  hiu[, `:=`(beta_hiu = if (cm_beta_is_heterog(prm)) fm_beta_hiu(list(hiu = hiu, mem = mem), prm) else NA_real_,
             beta_sig = cm_beta_sig(prm))]
  # Cell income: projected income for marketplace enrollees when cells_on_proj_income
  # (base file v4: CMS-measured income, as in CBO's targets), annual otherwise.
  hiu[, fpl_cell := if (isTRUE(prm$cells_on_proj_income)) fpl_proj else fpl]
  hiu[, fpl_band := data.table::fcase(fpl_cell < 100, "f_lt100", fpl_cell <= 138, "f_100_138", fpl_cell <= 250, "f_138_250",
                                      fpl_cell <= 400, "f_250_400", default = "f_gt400")]

  # ---- Spending draws: member x draw, common across alternatives ---------------------------
  Pm <- as.matrix(mem[, paste0("hs_prob_", 1:16), with = FALSE])
  Sm <- as.matrix(mem[, paste0("hs_spend_", 1:16), with = FALSE]) * prm$spend_scale
  if (anyNA(Pm) || anyNA(Sm)) stop("Missing health spending for some modeled family members.", call. = FALSE)
  cumP <- t(apply(Pm, 1, cumsum)); cumP[, 16] <- 1
  R <- prm$family_draws
  if (!is.null(Sp)) {
    if (nrow(Sp) != nrow(mem) || ncol(Sp) != R) stop("build_families: the supplied Sp does not match the member rows or the number of draws.", call. = FALSE)
  } else {
    old <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
    on.exit(if (is.null(old)) suppressWarnings(rm(".Random.seed", envir = globalenv())) else assign(".Random.seed", old, envir = globalenv()), add = TRUE)   # also after an error
    set.seed(prm$family_seed)
    U <- fm_spending_u(mem$pid, p$pid, R)
    Sp <- matrix(0, nrow(mem), R)
    for (r in seq_len(R)) {
      st <- pmin(rowSums(U[, r] > cumP) + 1L, 16L)
      Sp[, r] <- Sm[cbind(seq_len(nrow(mem)), st)]
    }
  }

  # Does a job offer count as affordable for each member on their own return? An offer reaches the holder and the people on the holder's return.
  ee <- cm_esi_ee_fam(hiu, prm); lives_ret <- pmax(mem[, n := .N, by = .(h, tu_id)]$n + mem$n_held_ret, 2); mem[, n := NULL]; hh1 <- cm_held_holder(hiu)
  cut <- prm$affordability_pct / 100 * pmax(mem$magi_ret, 0); ok1 <- numeric(nrow(mem)) > 0
  for (k in 1:2) {
    offer <- hiu[[paste0("offer", k)]] & !(k == 1 & isFALSE(prm$fam_imputed_offer_real) & hiu$offer_imputed %in% TRUE); holder <- mem$tu_id[match(hiu[[paste0("pid", k)]], mem$pid)]
    if (k == 1) holder <- ifelse(hh1, hiu$held_tu1, holder)
    s_k <- rep_len(ee[[paste0("s", k)]], nrow(hiu)); f_k <- rep_len(ee[[paste0("f", k)]], nrow(hiu))
    ok1 <- ok1 | (offer[mem$h] & holder[mem$h] == mem$tu_id & (cm_esi_by_lives(lives_ret, NA_real_, f_k[mem$h], prm) <= cut | (mem[[paste0("is_o", k)]] & !(k == 1 & hh1[mem$h]) & s_k[mem$h] <= cut)))
  }
  mem[, job_ok_ret := ok1 %in% TRUE]

  if (!is.null(prm$mandate)) mand_attach_families(hiu, mem, prm$mandate, mand_shared_returns(p))   # individual mandate (R/31_mandate.R); NULL = off

  list(mem = mem, hiu = hiu, Sp = Sp, held_constant = hc)
}

# Credit eligibility given the HIU's offers (moved out of build_families in
# so the employer offer module, R/11_employer_offers.R, can recompute
# it after a firm drops an offer; logic unchanged). Modifies hiu and mem by
# reference. Needs offer1/offer2, magi_proj, fpl_proj, ptc_reporter on hiu and
# on_plan, is_o1/is_o2, rate_w on mem.
fm_ptc_eligibility <- function(hiu, mem, prm) {
  cut <- prm$affordability_pct / 100 * pmax(hiu$magi_proj, 0)
  o1 <- if (isFALSE(prm$fam_imputed_offer_real)) hiu$offer1 & !(hiu$offer_imputed %in% TRUE) else hiu$offer1   # an imputed offer bars no one
  # Covering the family costs the two-person or the family contribution, by how many people the plan would cover.
  ee <- cm_esi_ee_fam(hiu, prm); lives <- pmax(hiu$n_mod + cm_esi_held(hiu), 2)
  fam1 <- cm_esi_by_lives(lives, NA_real_, ee$f1, prm); fam2 <- cm_esi_by_lives(lives, NA_real_, ee$f2, prm)
  if (cm_esi_is_flat(prm)) {
    hiu[, `:=`(affordable_family = (o1 & fam1 <= cut) | (offer2 & fam2 <= cut),
               self_aff1 = o1 & prm$esi_ee_contrib_single <= cut,
               self_aff2 = offer2 & prm$esi_ee_contrib_single <= cut)]
  } else {
    # each offer is tested on ITS holder's own firm-size contribution (offer 1 and offer 2 can be at different firms).
    hiu[, `:=`(affordable_family = (o1 & fam1 <= cut) | (offer2 & fam2 <= cut),
               self_aff1 = o1 & esi_ee_s1 <= cut,
               self_aff2 = offer2 & esi_ee_s2 <= cut)]
  }
  # setting family_glitch (default "0" = off, the 2023 fix
  # above). "1" or "2" = the pre-2023 "family glitch" rule (26 CFR 1.36B-2(c)(3)(v)
  # before T.D. 9993): affordability of the offer for EVERY family member is tested
  # on the worker's SELF-ONLY contribution, so if self-only is affordable the
  # whole family is barred from the credit. "2" additionally lets the firewall
  # bind families that report subsidized coverage (ptc_reporter) in the CPS; "1"
  # keeps the reporter override (observed enrollees stay eligible).
  if (isTRUE(prm$family_glitch %in% c("1", "2"))) hiu[, affordable_family := self_aff1 | self_aff2]
  # Member-level eligibility: on a marketplace plan (lawful, not public-eligible)
  # and not barred; or the family reports subsidized coverage (projected-income
  # rule, as for singles), which overrides the firewall for all plan members.
  rep_ok <- if (identical(prm$family_glitch, "2")) rep(FALSE, nrow(hiu)) else hiu$ptc_reporter
  mem[, ptc_elig_m := on_plan & !ptc_barred & (rep_ok[h] |
                                  (hiu$fpl_proj[h] >= 100 & !hiu$affordable_family[h] &
                                     !(is_o1 & (hiu$self_aff1 & !cm_held_holder(hiu))[h]) & !(is_o2 & hiu$self_aff2[h])))]
  stopifnot(identical(hiu$h, unique(mem$h)))
  hiu[, `:=`(n_ptc_elig = mem[, sum(ptc_elig_m), by = h]$V1, rate_elig = mem[, sum(rate_w * ptc_elig_m), by = h]$V1)]
  hiu[, ptc_base_elig := n_ptc_elig > 0]
  # For "worker on self-only ESI, rest of the family in the marketplace"
  # (SMk): marketplace members, rating weights and credit-eligible weights
  # excluding offer holder k.
  ex <- mem[, .(n_on_x1 = sum(on_plan & !is_o1), n_on_x2 = sum(on_plan & !is_o2),
                rate_on_x1 = sum(rate_w * on_plan * !is_o1), rate_on_x2 = sum(rate_w * on_plan * !is_o2),
                rate_elig_x1 = sum(rate_w * ptc_elig_m * !is_o1), rate_elig_x2 = sum(rate_w * ptc_elig_m * !is_o2),
                elig_x1 = any(ptc_elig_m & !is_o1), elig_x2 = any(ptc_elig_m & !is_o2)), by = h]
  hiu[ex, on = "h", names(ex)[-1] := mget(paste0("i.", names(ex)[-1]))]
  invisible(NULL)
}
