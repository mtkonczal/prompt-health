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
# People act on what their own household unit would pay. Where several units share one return, the government collects one payment
# (mand_revenue()).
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
mand_attach_singles <- function(s, r, shared = NULL) {
  m <- mand_static(s, r)
  s[, `:=`(mand_units = (!m$exempt) * ifelse(A_AGE < 18, r$child, 1), mand_pct = m$pct, mand_magi = m$magi,
             mand_shared = tu_id %in% shared, mand_dep = status_on_tax_return %in% c("qualifying child", "qualifying relative"), mand_ytu = pmax(pe_disposable_income_tu, 0))]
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
# A family can hold more than one tax return (two unmarried parents, say). Each return owes its own penalty on its own income, so the columns
# are kept by return: mand_u_1_p1 is the first return's count for class p1.
mand_attach_families <- function(hiu, mem, r, shared = NULL) {
  m <- mand_static(mem, r); H <- nrow(hiu)
  k <- stats::ave(match(mem$tu_id, unique(mem$tu_id)), mem$h, FUN = function(z) match(z, unique(z)))   # 1, 2, ... within the family
  cls <- paste0(ifelse(mem$pub, "p", "n"), ifelse(mem$is_o1, "1", ifelse(mem$is_o2, "2", "0")))
  u <- (!m$exempt) * ifelse(mem$A_AGE < 18, r$child, 1)
  put <- function(nm, v) data.table::set(hiu, j = nm, value = v)
  for (j in seq_len(max(k))) {
    for (c0 in MAND_CLASSES) {
      put(paste("mand_u", j, c0, sep = "_"), c(rowsum(u * (cls == c0 & k == j), mem$h, reorder = TRUE)))
      put(paste("mand_n", j, c0, sep = "_"), c(rowsum((u > 0) * (cls == c0 & k == j), mem$h, reorder = TRUE)))
    }
    i <- match(paste(hiu$h, j), paste(mem$h, k)); z <- function(v) ifelse(is.na(i), 0, v[i])
    put(paste0("mand_pct_", j), z(m$pct)); put(paste0("mand_magi_", j), z(m$magi)); put(paste0("mand_tu_", j), mem$tu_id[i])
    put(paste0("mand_shared_", j), mem$tu_id[i] %in% shared); put(paste0("mand_size_", j), c(rowsum(as.numeric(k == j), mem$h, reorder = TRUE)) + z(if (is.null(mem$n_held_ret)) numeric(nrow(mem)) else mem$n_held_ret))
    # What a return's own bronze plan and credit depend on. Bronze is the test only for people with no job offer, so offers play no part here.
    put(paste0("mand_fpl_", j), z(mem$fpl_ret)); put(paste0("mand_mret_", j), z(mem$magi_ret))
    el <- mem$on_plan & !(mem$ptc_barred %in% TRUE) & (mem$fpl_ret >= 100 | mem$rep_ret)
    put(paste0("mand_on_", j), c(rowsum(mem$rate_w * mem$on_plan * (k == j), mem$h, reorder = TRUE))); put(paste0("mand_el_", j), c(rowsum(mem$rate_w * el * (k == j), mem$h, reorder = TRUE)))
    for (o in 1:2) { pid <- hiu[[paste0("pid", o)]]; tu <- mem$tu_id[match(pid, mem$pid)]; if (o == 1 && any(cm_held_holder(hiu))) tu <- ifelse(hiu$held_holder1, hiu$held_tu1, tu)
      put(paste0("mand_o", o, "_", j), (if (is.null(pid)) TRUE else tu == mem$tu_id[i]) %in% TRUE) }
  }
  put("mand_returns", rep(as.integer(max(k)), H))
  invisible(hiu)
}
# Tax returns split over more than one household unit here (an adult child who chooses alone, say). p: the whole population.
mand_shared_returns <- function(p) { x <- unique(p[A_AGE <= 64, c("tu_id", "hiu_id"), with = FALSE]); unique(x$tu_id[duplicated(x$tu_id)]) }
# Which classes each alternative leaves uninsured (fm_member_cover). Marketplace alternatives leave out only people not lawfully
# present, who are exempt.
MAND_ALTS <- list(UN = MAND_CLASSES, PUB = c("n1", "n2", "n0"), S1 = c("p2", "p0", "n2", "n0"), S2 = c("p1", "p0", "n1", "n0"),
                  S12 = c("p0", "n0"), SPO1 = c("n2", "n0"), SPO2 = c("n1", "n0"), SPO12 = "n0")
# Penalty units (children count half) and people who owe, for one return (j) of each family, by alternative.
mand_units_families <- function(hu, prm, sched, bronze_ratio, j) {
  cut <- prm$mandate$afford_pct / 100 * hu[[paste0("mand_magi_", j)]]
  ee <- cm_esi_ee_fam(hu, prm); one <- function(v) rep_len(v, nrow(hu))
  size <- pmax(hu[[paste0("mand_size_", j)]], 2)   # people on the return, with anyone held constant who is on the plan, for the two-person or family contribution
  s1 <- one(ee$s1); s2 <- one(ee$s2); f1 <- cm_esi_by_lives(size, NA_real_, one(ee$f1), prm); f2 <- cm_esi_by_lives(size, NA_real_, one(ee$f2), prm)
  # A worker is tested on their own self-only cost. The others on the return are tested on the cheapest family contribution of a worker on that
  # return, or on the return's own bronze premium after its credit if there is none.
  on <- hu$base21 * hu[[paste0("mand_on_", j)]]; el <- hu$base21 * hu[[paste0("mand_el_", j)]]; fpl <- hu[[paste0("mand_fpl_", j)]]
  bronze <- on * bronze_ratio - pmin(ptc_amount(el > 0 & fpl <= sched$max_fpl, fpl, hu[[paste0("mand_mret_", j)]], el, 1, sched), el * bronze_ratio)
  fam_cost <- pmin(ifelse(hu$offer1 & hu[[paste0("mand_o1_", j)]], f1, Inf), ifelse(hu$offer2 & hu[[paste0("mand_o2_", j)]], f2, Inf)); fam_cost <- ifelse(is.finite(fam_cost), fam_cost, bronze)
  pay <- list(p1 = TRUE, p2 = TRUE, p0 = TRUE, n1 = ifelse(hu$offer1 & !cm_held_holder(hu), s1, fam_cost) <= cut, n2 = ifelse(hu$offer2, s2, fam_cost) <= cut, n0 = fam_cost <= cut)
  u <- n <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))
  for (a in names(MAND_ALTS)) for (k in MAND_ALTS[[a]]) {
    u[, a] <- u[, a] + hu[[paste("mand_u", j, k, sep = "_")]] * pay[[k]]; n[, a] <- n[, a] + hu[[paste("mand_n", j, k, sep = "_")]] * pay[[k]]
  }
  list(u = u, n = n)
}
# A family's penalty in each alternative: the sum over its returns. bronze_ratio: bronze price over the benchmark, one per family. shared: units for returns that also have people in other household units.
mand_pen_families <- function(hu, prm, sched, bronze_ratio) {
  pen <- 0; shared <- list()
  for (j in seq_len(hu$mand_returns[1])) {
    x <- mand_units_families(hu, prm, sched, bronze_ratio, j); pct <- hu[[paste0("mand_pct_", j)]]
    pen <- pen + matrix(mand_amount(x$u, x$n, pct, prm$mandate), nrow(hu), dimnames = dimnames(x$u))
    i <- which(hu[[paste0("mand_shared_", j)]] & rowSums(x$u) > 0)
    if (length(i)) shared[[length(shared) + 1L]] <- list(row = i, tu = hu[[paste0("mand_tu_", j)]][i], pct = pct[i], u = x$u[i, , drop = FALSE], n = x$n[i, , drop = FALSE])
  }
  list(pen = sched$mandate * pen, shared = shared)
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

# For returns split over household units: how likely each unit is to have u penalty units and n people uninsured. w: weight of the offer state.
mand_dist_s <- function(d, P, sp, w = 1) { i <- which(d$mand_shared & sp$pen > 0); w <- rep_len(w, nrow(d))
  data.table::data.table(src = "s", row = i, tu = d$tu_id[i], pct = d$mand_pct[i], u = d$mand_units[i], n = 1, pr = (w * P[, "UN"])[i]) }
mand_dist_f <- function(P, fp, w = 1) { w <- rep_len(w, nrow(P))
  data.table::rbindlist(lapply(fp$pen_shared, function(x) { K <- ncol(x$u); data.table::data.table(src = "f", row = rep(x$row, K), tu = rep(x$tu, K), pct = rep(x$pct, K),
    u = c(x$u), n = c(x$n), pr = c((w * P)[x$row, , drop = FALSE])) })) }

# Penalties at a solved state, $B, if everyone who chooses to be uninsured pays the amount on the schedule. 26 USC 5000A assesses one payment per
# tax return: one income amount, and one flat amount of at most three adults' worth. Household units on the same return choose separately in the
# model, so the return's expected payment is the average over all combinations of their choices.
#   revenue   one payment per return
#   separate  what the total would be if each household unit paid on its own (the amounts people act on)
mand_revenue <- function(S, F, e) {
  if (is.null(e$sp$pen)) return(c(revenue = 0, separate = 0))
  x <- if (is.null(e$pen_exp)) list(s = mand_expected(e$sP, e$sp$pen), f = mand_expected(e$fP, e$fp$pen), dist = rbind(mand_dist_s(S$d, e$sP, e$sp), mand_dist_f(e$fP, e$fp))) else e$pen_exp
  r <- e$sp$pen_rules; hu <- F$fam$hiu; ws <- S$d$wgt; wf <- hu$W / hu$n_mod
  separate <- sum(ws * x$s) + sum(wf * x$f)
  q <- x$dist[u > 0 & pr > 0, .(pr = sum(pr)), by = .(tu, src, row, pct, u, n)]
  if (!nrow(q)) return(c(revenue = separate, separate = separate) / 1e9)
  q[, part := match(paste(src, row), unique(paste(src, row)))]; q <- q[tu %in% q[, data.table::uniqueN(part), by = tu][V1 > 1, tu]]
  if (!nrow(q)) return(c(revenue = separate, separate = separate) / 1e9)
  q[, own := pr * mand_amount(u, n, pct, r)]
  joint <- function(part, u, n, pr, pct) {
    U <- 0; N <- 0; P <- 1
    for (h in unique(part)) {
      i <- part == h; m <- 1 + sum(i); U2 <- as.vector(outer(U, c(0, u[i]), `+`)); N2 <- as.vector(outer(N, c(0, n[i]), `+`)); P2 <- as.vector(outer(P, c(1 - sum(pr[i]), pr[i])))
      key <- U2 * 1000 + N2; first <- !duplicated(key); P <- as.vector(rowsum(P2, match(key, key[first]), reorder = TRUE)); U <- U2[first]; N <- N2[first]
    }
    sum(P * mand_amount(U, N, pct, r))
  }
  one <- q[, .(keep = joint(part, u, n, pr, pct[1]) / sum(own)), by = tu]
  q[, w := ifelse(src == "s", ws[row], wf[row])]
  over <- sum(q[one, on = "tu", w * own * (1 - i.keep)]) * e$sp$pen_share
  c(revenue = separate - over, separate = separate) / 1e9
}
