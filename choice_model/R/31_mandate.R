# =============================================================================
# 31_mandate.R   Individual mandate penalty. Default OFF.
#
# prm$mandate (NULL = off) holds the rules and makes build_singles() / build_families() add the penalty inputs to each record.
# sched$mandate (NULL = off) is the share of the statutory penalty people act on; it is set on the POLICY schedule only, so the
# baseline is calibrated and evaluated with no penalty. cm_premiums() / fm_premiums() then return $pen, dollars added to the cost of
# the alternatives that leave someone uninsured. It stays out of $C, so it never enters the budget test or a premium total.
#
# Penalty of a unit = share x min(cap, max(flat, pct)):
#   flat = $895 per uninsured adult, half per child, at most three adults' worth
#   pct  = 2.5% of tax-unit income above the filing threshold, in full: it is owed if anyone in the tax unit is uninsured
#   cap  = the average bronze premium per uninsured member, five at most
# Nobody pays: not lawfully present; income under the filing threshold; states with their own mandate; adults under 138% of
# poverty, not eligible for Medicaid, in states that did not expand. Not Medicaid-eligible and coverage above 8.05% of income: exempt.
# The filer owes a dependent's penalty. A dependent who chooses alone here (an adult child, say) often has no income of their own, so
# the penalty is valued at the tax unit's disposable income: beta x log((Y - penalty) / Y), added to the utility of being uninsured.
# Two records of one tax unit can both be charged the full amount; mand_revenue() reports the range that leaves.
# Affordability uses base-year premiums, so the exemption does not flip on and off while the solver moves prices.
# Not modeled: short gaps, hardship, religion, tribe.
# =============================================================================

mandate_rules <- function(...) utils::modifyList(list(
  # 26 USC 5000A(c)(3) before the 2017 law: $695 plus a cost-of-living increase rounded DOWN to a multiple of $50. CPI-U and chained
  # CPI-U both put the 2015-to-2025 increase between $200 and $250.
  flat = 895, child = 0.5, fam_cap = 3, pct = 0.025,
  filing = c(SINGLE = 16100, HEAD_OF_HOUSEHOLD = 24150, JOINT = 32200),   # 2026 standard deductions (in 2018 the threshold equaled it)
  afford_pct = 8.05,                                                      # 2018 value; the statute indexes it, the spec holds it fixed
  own_mandate = c(6, 11, 25, 34, 44),                                     # CA, DC, MA, NJ, RI
  nonexpansion = c(1, 12, 13, 20, 28, 45, 47, 48, 55, 56),
  bronze_cap = NA_real_                                                   # per person a year; NA = no cap. Set from the model's own bronze premiums.
), list(...))

# Penalty inputs that do not depend on offers or prices. x: person rows; returns the static exemption and the income-based amount.
mand_static <- function(x, r) {
  thr <- unname(r$filing[as.character(x$pe_filing_status)])
  if (anyNA(thr)) stop("mand_static(): unknown filing status.", call. = FALSE)
  if (anyNA(x$pe_aca_magi_2026) || anyNA(x$pe_aca_magi_fpl_pct)) stop("mand_static(): income is missing.", call. = FALSE)
  magi <- pmax(x$pe_aca_magi_2026, 0)
  gap <- x$GESTFIPS %in% r$nonexpansion & x$pe_aca_magi_fpl_pct < 138 & !(x$medicaid_chip_elig_hisim %in% TRUE) & x$A_AGE >= 19
  list(exempt = !(x$lawful_present %in% TRUE) | magi < thr | x$GESTFIPS %in% r$own_mandate | gap,
       pct = r$pct * pmax(magi - thr, 0), magi = magi)
}

mand_amount <- function(units, n, pct, r) {
  z <- pmax(r$flat * pmin(units, r$fam_cap), pct) * (units > 0)
  if (is.finite(r$bronze_cap)) z <- pmin(z, r$bronze_cap * pmin(n, 5))
  z
}

# ---- Singles -----------------------------------------------------------------
mand_attach_singles <- function(s, r) {
  m <- mand_static(s, r)
  s[, `:=`(mand_units = (!m$exempt) * ifelse(A_AGE < 18, r$child, 1), mand_pct = m$pct, mand_magi = m$magi,
             mand_dep = status_on_tax_return %in% c("qualifying child", "qualifying relative"), mand_ytu = pmax(pe_disposable_income_tu, 0))]
  invisible(s)
}
# Cheapest coverage: Medicaid is free; a worker's own offer; otherwise bronze after the credit.
mand_pen_singles <- function(d, prm, sched, bronze1, ptc1) {
  r <- prm$mandate
  ee <- if ("esi_ee_s" %in% names(d)) d$esi_ee_s else prm$esi_ee_contrib_single
  cost <- ifelse(d$elig_mcd, 0, ifelse(d$elig_esi, ee, pmax(bronze1 - ptc1, 0)))
  pay <- cost <= r$afford_pct / 100 * d$mand_magi
  sched$mandate * mand_amount(d$mand_units * pay, 1, d$mand_pct, r)
}

# ---- Families ----------------------------------------------------------------
# Members who would owe, in six classes: Medicaid-eligible or not, by whether they hold offer 1, offer 2 or none.
MAND_CLASSES <- c("p1", "p2", "p0", "n1", "n2", "n0")
mand_attach_families <- function(hiu, mem, r) {
  m <- mand_static(mem, r)
  cls <- paste0(ifelse(mem$pub, "p", "n"), ifelse(mem$is_o1, "1", ifelse(mem$is_o2, "2", "0")))
  u <- (!m$exempt) * ifelse(mem$A_AGE < 18, r$child, 1)
  for (k in MAND_CLASSES) {
    data.table::set(hiu, j = paste0("mand_u_", k), value = c(rowsum(u * (cls == k), mem$h, reorder = TRUE)))
    data.table::set(hiu, j = paste0("mand_n_", k), value = c(rowsum((u > 0) * (cls == k), mem$h, reorder = TRUE)))
  }
  first <- match(hiu$h, mem$h)
  data.table::set(hiu, j = "mand_pct", value = m$pct[first]); data.table::set(hiu, j = "mand_magi", value = m$magi[first])
  invisible(hiu)
}
# Which classes each alternative leaves uninsured (fm_member_cover). Marketplace alternatives leave out only people not lawfully
# present, who are exempt.
MAND_ALTS <- list(UN = MAND_CLASSES, PUB = c("n1", "n2", "n0"), S1 = c("p2", "p0", "n2", "n0"), S2 = c("p1", "p0", "n1", "n0"),
                  S12 = c("p0", "n0"), SPO1 = c("n2", "n0"), SPO2 = c("n1", "n0"), SPO12 = "n0")
mand_pen_families <- function(hu, prm, sched, bronze1_net) {
  r <- prm$mandate; cut <- r$afford_pct / 100 * hu$mand_magi
  ee <- cm_esi_ee_fam(hu, prm); one <- function(v) rep_len(v, nrow(hu))
  s1 <- one(ee$s1); s2 <- one(ee$s2); f1 <- one(ee$f1); f2 <- one(ee$f2)
  # A worker is tested on their own self-only cost; the rest of the family on the cheapest family contribution, or bronze if no offer.
  fam_cost <- pmin(ifelse(hu$offer1, f1, Inf), ifelse(hu$offer2, f2, Inf)); fam_cost <- ifelse(is.finite(fam_cost), fam_cost, bronze1_net)
  pay <- list(p1 = TRUE, p2 = TRUE, p0 = TRUE, n1 = ifelse(hu$offer1, s1, fam_cost) <= cut, n2 = ifelse(hu$offer2, s2, fam_cost) <= cut, n0 = fam_cost <= cut)
  pen <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))
  for (a in names(MAND_ALTS)) {
    u <- n <- numeric(nrow(hu))
    for (k in MAND_ALTS[[a]]) { u <- u + hu[[paste0("mand_u_", k)]] * pay[[k]]; n <- n + hu[[paste0("mand_n_", k)]] * pay[[k]] }
    pen[, a] <- mand_amount(u, n, hu$mand_pct, r)
  }
  sched$mandate * pen
}

mand_on <- function(sched) !is.null(sched$mandate) && sched$mandate > 0
# Cost of each alternative in the utility function: the premium plus any penalty the chooser pays themself.
cm_utility_cost <- function(prem) {
  if (is.null(prem$pen)) return(prem$C)
  if (is.matrix(prem$pen)) return(prem$C + prem$pen)
  C <- prem$C; C[, "UN"] <- C[, "UN"] + ifelse(prem$pen_dep, 0, prem$pen); C
}
# Dependents: the utility of being uninsured falls by the filer's loss (singles only; V has a UN column).
mand_dep_utility <- function(V, d, prm, prem) {
  if (is.null(prem$pen) || !any(prem$pen_dep)) return(V)
  y <- pmax(d$mand_ytu, prm$log_cons_floor)
  V[, "UN"] <- V[, "UN"] + ifelse(prem$pen_dep, cm_beta_single(d, prm) * log(pmax(y - prem$pen, prm$log_cons_floor) / y), 0)
  V
}

# Expected penalties of each record: P(alternative) x penalty, dollars.
mand_expected <- function(P, pen) if (is.matrix(pen)) rowSums(P * pen) else P[, "UN"] * pen

# Penalties at a solved state, $B, if everyone who chooses to be uninsured pays the amount on the schedule. With an offer response the
# offer states have different penalties, so eval_both_offers() mixes them and returns $pen_exp. "low" counts one record per tax unit.
mand_revenue <- function(S, F, e) {
  if (is.null(e$sp$pen)) return(c(total = 0, low = 0))
  x <- if (is.null(e$pen_exp)) list(s = mand_expected(e$sP, e$sp$pen), f = mand_expected(e$fP, e$fp$pen)) else e$pen_exp
  hu <- F$fam$hiu; first <- match(hu$h, F$fam$mem$h)
  a <- data.table::data.table(PH_SEQ = c(S$d$PH_SEQ, F$fam$mem$PH_SEQ[first]), tu = c(S$d$taxunit_ID, F$fam$mem$taxunit_ID[first]),
                              v = c(S$d$wgt * x$s, hu$W / hu$n_mod * x$f) / 1e9)
  c(total = sum(a$v), low = sum(a[, .(v = max(v)), by = .(PH_SEQ, tu)]$v))
}
