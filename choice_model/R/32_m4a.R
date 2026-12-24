# =============================================================================
# 32_m4a.R: Medicare for America (H.R. 10924), stage 1: who moves where, and which dollars end. Plan: docs/specs/medicare_for_america_build.md.
# ACCOUNTING ONLY. No choices, no public plan cost or premium (stage 2), no 8% payments (stage 4, needs whole firms). NOT A SCORE.
# Employer case 1: no employer drops and workers are held in place. People under 65, 2026.
#   m4a_people(bc)           one row per person under 65 with baseline mass by place, held-constant people included at observed coverage
#   m4a_assign(x, ...)       moves mass between places by rule
#   m4a_dollars(bc, x, y)    baseline program dollars tied to those people, split into what ends, what stays, and what has no rule yet
# =============================================================================
M4A_PLACES <- c("UN", "MCD", "MCR", "MKT", "OFF", "ESI", "PAR", "MIL", "IHS")   # MCR = Medicare under 65; PAR = a parent's employer plan; MIL = TRICARE, VA and other public
M4A_MOVES  <- c("UN", "MCD", "MCR", "MKT", "OFF")                                # to the public plan by rule; the rest stay put in the first version

# Observed place of a held-constant person. Employer coverage comes first because case 1 holds it in place, then Medicare (the bill moves people
# under 65 off it), then Indian Health Service only (the base file counts it as other coverage), military and other public coverage, then Medicaid. People with two sources are counted once here and listed by m4a_overlaps().
m4a_held_place <- function(d) {
  data.table::fcase(d$cov_esi_adj %in% 1 | d$cov_esi_out %in% 1, "ESI", d$cov_medicare_adj %in% 1, "MCR", d$cov_ihs_only %in% 1 & d$cov_other_adj %in% 1, "IHS", d$cov_other_adj %in% 1, "MIL",
                    d$cov_medicaid_adj %in% 1, "MCD", d$cov_marketplace_adj %in% 1, "MKT", d$cov_offmarket_adj %in% 1 | d$cov_nongroup_adj %in% 1, "OFF", default = "UN")
}

m4a_people <- function(bc) {
  S <- bc$S; F <- bc$F; p <- readRDS(bc$p_file)
  mod <- p5_mass_by_pid(S, F, bc$base_eval); g <- c("UN", "MCD", "ESI", "PAR", "MKT", "OFF"); mod[, (c("w", g)) := lapply(.SD, `*`, 1e6), .SDcols = c("w", g)]
  mod[, `:=`(MCR = 0, MIL = 0, IHS = 0, held = FALSE)]
  hc <- data.table::rbindlist(list(S$sg$held_constant, F$fam$held_constant), use.names = TRUE, fill = TRUE)[A_AGE <= 64]
  pl <- m4a_held_place(hc); h <- data.table::data.table(pid = hc$pid, w = hc$wgt); for (k in M4A_PLACES) h[, (k) := w * (pl == k)]; h[, held := TRUE]
  x <- rbind(mod, h, use.names = TRUE)
  if (anyDuplicated(x$pid)) stop("m4a_people: someone is both modeled and held constant.", call. = FALSE)
  x <- merge(x, p[, .(pid, A_AGE, GESTFIPS, pe_medicaid_group, pe_chip_eligible, cov_ihs_only, cov_medicaid_adj, cov_medicare_adj, cov_other_adj, cov_esi_adj, cov_esi_out, w_file = wgt)], by = "pid", all.x = TRUE)[A_AGE <= 64]
  miss <- setdiff(p[A_AGE <= 64, pid], x$pid); extra <- setdiff(x$pid, p[A_AGE <= 64, pid])
  if (length(miss) || length(extra)) stop(sprintf("m4a_people: %d people under 65 missing, %d not on the file.", length(miss), length(extra)), call. = FALSE)
  if (max(abs(x$w - x$w_file)) > 1e-6) stop("m4a_people: weights differ from the person file.", call. = FALSE)
  x[]
}

# on = FALSE: policy off. join_un: share of the uninsured who are actually enrolled (1 = full automatic enrollment, the bill's rule; no source for other values).
m4a_assign <- function(x, on = TRUE, join_un = 1) {
  stopifnot(length(join_un) == 1, join_un >= 0, join_un <= 1)
  y <- data.table::copy(x)[, PUB := 0]; if (!isTRUE(on)) return(y[])
  for (k in M4A_MOVES) { s <- if (k == "UN") join_un else 1; y[, PUB := PUB + s * get(k)]; y[, (k) := (1 - s) * get(k)] }
  y[]
}

# Largest gap for any one person between their weight and the sum of places, in people.
m4a_gap <- function(y) max(abs(rowSums(as.matrix(y[, c(M4A_PLACES, if ("PUB" %in% names(y)) "PUB"), with = FALSE])) - y$w))

# Two sources of coverage, counted once above. Millions.
m4a_overlaps <- function(x) x[held == TRUE, .(people_m = sum(w) / 1e6), keyby = .(employer = cov_esi_adj %in% 1 | cov_esi_out %in% 1, medicare = cov_medicare_adj %in% 1, military_other = cov_other_adj %in% 1, medicaid = cov_medicaid_adj %in% 1)][employer + medicare + military_other + medicaid >= 2]

# Baseline dollars, $B a year, for people under 65. x = m4a_people(), y = m4a_assign(x). `ends` follows people: a program's dollars end only for mass that left it for the
# public plan in y. `no_rule_yet`: Medicaid for people who stay on an employer or military plan. Medicaid ends for them too, but what replaces it as second
# coverage isn't settled, so it is neither a saving nor a continuing cost. Medicaid is priced as in the ledger. Not priced: Medicare under 65, employer plans of held-constant people.
m4a_dollars <- function(bc, x, y) {
  stopifnot(identical(x$pid, y$pid)); prm <- bc$prm; per <- ledger_medicaid_per_enrollee(); fmap <- if (isTRUE(prm$ledger_state_fmap)) ledger_state_fmap() else NULL
  g <- as.character(ledger_member_group(x$A_AGE, x$pe_medicaid_group, x$pe_chip_eligible)); on <- sum(y$PUB) > 0
  fed1 <- ledger_medicaid_fed_price(g, x$GESTFIPS, per, fmap); st1 <- per$per_enrollee_total_memo[match(g, per$group)] - fed1
  m <- ifelse(x$held, x$w * (x$cov_medicaid_adj %in% 1), x$MCD); moved <- ifelse(x$held, m * y$PUB / x$w, x$MCD - y$MCD); second <- if (on) ifelse(x$held, m - moved, 0) else 0 * m
  left <- function(k) { b <- sum(x[[k]]); if (b > 0) (b - sum(y[[k]])) / b else 0 }                     # share of a place's people who left it
  bw <- ledger_bhp_1332(bc$S, bc$F, bc$base_eval, bc$factors_base, bc$sched_base)
  es <- ledger_esi_tax_state(bc$S, bc$F, bc$base_eval, prm, if (is.null(prm$esi_prem_growth_2026)) LEDGER_ESI_GROWTH_2026 else prm$esi_prem_growth_2026, ledger_mtr(bc$S, bc$F), isTRUE(prm$ledger_esi_budget_split))
  row <- function(line, before, ends, no_rule_yet = 0) data.table::data.table(line, before, ends, no_rule_yet)
  d <- rbind(row("Marketplace credits", bc$base_ptc_full$B, bc$base_ptc_full$B * left("MKT")),
             row("Basic Health Program and state waiver payments", sum(bw), sum(bw) * left("MKT")),
             row("Medicaid and CHIP, federal", sum(m * fed1) / 1e9, sum(moved * fed1) / 1e9, sum(second * fed1) / 1e9),
             row("Medicaid and CHIP, state", sum(m * st1) / 1e9, sum(moved * st1) / 1e9, sum(second * st1) / 1e9),
             row("Employer plan premiums, modeled enrollees only", es$base_B, es$base_B * left("ESI")))
  d[, stays := before - ends - no_rule_yet]; attr(d, "esi_tax_B") <- es$tax_B; attr(d, "second_m") <- sum(second) / 1e6; d[]
}

# =============================================================================
# STAGE 2: plan design, cost and premium for the people stage 1 moves. Long-term care is left out everywhere. NOT A SCORE.
# Spending states are what each person would spend in a typical private plan at employer-plan prices (docs/methods.md 2.5), so they are repriced service by service.
# Household premiums and out-of-pocket limits are worked out for each combination of members on the plan, then averaged over the model's choice probabilities.
#   m4a_config(...)          settings; defaults are the main case
#   m4a_setup2(bc, x, y)     people, spending states and draws (once)
#   m4a_plan(Z, cfg)         cost, cost sharing, premium and federal money, by person
#   m4a_medicaid_basis(...)  the second cost basis for people leaving Medicaid: what Medicaid spends, less long-term care, at the bill's prices
# =============================================================================
M4A_CATS <- c("inpatient", "outpatient", "er", "er_prof", "prof", "home", "rx", "dental", "other")
M4A_SHARED <- c("inpatient", "outpatient", "prof", "dental", "other")   # 20% cost sharing; emergency care, prescriptions and home health are free (sec. 2205(a); Medicare home health has none)
M4A_PARTB <- 12 * 202.90                                                  # 2026 standard Part B premium, the cap for people already on Part B (sec. 2204(a)(2))
# Long-term care as a share of Medicaid spending per enrollee, MACPAC MACStats Exhibit 19, FY2023 (institutional plus non-institutional, fee for service). Long-term
# care inside managed care isn't separated there, so the disabled share is a floor.
M4A_LTSS <- c(child = (39 + 73) / 4040, chip = (39 + 73) / 4040, aca_adult = (55 + 84) / 8021, adult_other = (46 + 116) / 5757, disabled = (1880 + 8345) / 27361)
# Medicaid spending through managed care plans, share of all spending per enrollee (same exhibit), and plans' administration as a share of premiums (about 10%, Milliman).
M4A_MCO <- c(child = 2813 / 4040, chip = 2813 / 4040, aca_adult = 5938 / 8021, adult_other = 4173 / 5757, disabled = 11240 / 27361); M4A_MCO_ADMIN <- 0.10
M4A_FEE <- 0.72                                                           # Medicaid physician fees relative to Medicare, all services (KFF/Urban fee index)

# hosp, prof: price relative to Medicare. visits_up: share of professional spending that gets the bill's 30% increase. use: "av" = (AV/AV of employer plan)^0.3, "none".
# frail: "adl" (disability Medicaid, SSI, Medicare under 65, or trouble walking, dressing or running errands), "any" (any of six disability questions), "health" (plus fair or poor health).
m4a_config <- function(hosp = 1.10, prof = 1, visits_up = 0.5, reprice = TRUE, use = c("av", "none"), use_eta = 0.3, admin = 0.03, frail = c("adl", "any", "health"), scale = c("percent", "dollar"), shared = 0.2, cap = c(person = 3500, household = 5000), top_pct = 0.08, pool_medicare = TRUE) {
  r <- provider_price_ratios(); r <- r[r$market == "commercial_esi", ]; pr <- prof * (1 + 0.3 * visits_up)
  price <- if (reprice) c(inpatient = hosp / r$inpatient_hospital, outpatient = hosp / r$outpatient_hospital, er = hosp / r$outpatient_hospital, er_prof = pr / r$professional, prof = pr / r$professional, home = 1, rx = 1, dental = 1, other = 1)
           else stats::setNames(rep(1, 9), M4A_CATS)
  list(price = price, hosp = hosp, prof = pr, use = match.arg(use), use_eta = use_eta, admin = admin, frail = match.arg(frail), scale = match.arg(scale), shared = shared, cap = cap, top_pct = top_pct, pool_medicare = pool_medicare, nursing = if (reprice) 0 else 1)
}

m4a_ramp <- function(fpl) pmin(pmax((fpl - 200) / 400, 0), 1)             # 0 at 200% of poverty, 1 at 600%

# Share of what its insurance units would pay separately that a tax unit owes when its total can't pass lim. One row per tax unit (tu), part (insurance unit) and
# alternative: v paid, pr probability. The model's insurance units choose independently, so the joint distribution is their product. Exact, before any averaging.
m4a_joint_cap <- function(q, lim) {
  q <- q[pr > 0 & v > 0, .(pr = sum(pr)), keyby = .(tu, part, v)]; q[, `:=`(np = data.table::uniqueN(part), lim = lim[tu]), by = tu]
  one <- function(part, v, pr, L) { V <- 0; P <- 1; for (h in unique(part)) { i <- part == h; vi <- c(0, v[i]); pi <- c(1 - sum(pr[i]), pr[i]); nv <- pmin(as.vector(outer(V, vi, `+`)), L); np <- as.vector(outer(P, pi)); k <- match(nv, u <- unique(nv)); P <- as.vector(rowsum(np, k, reorder = TRUE)); V <- u }
    sum(V * P) / sum(v * pr) }
  q[, .(keep = if (np[1] == 1) sum(pmin(v, lim[1]) * pr) / sum(v * pr) else one(part, v, pr, lim[1])), by = tu]
}

m4a_setup2 <- function(bc, x, y, draws = 100L, seed = 10924L) {
  if (!is.null(bc$base_eval$fk)) stop("m4a_setup2: the split Medicaid/Marketplace family alternatives are not supported.", call. = FALSE)
  p <- readRDS(bc$p_file); pc <- paste0("hs_prob_", 1:16); sc <- paste0("hs_spend_", 1:16); dq <- c("PEDISEAR", "PEDISEYE", "PEDISREM", "PEDISPHY", "PEDISDRS", "PEDISOUT")
  d <- merge(y[, c("pid", "w", "held", "PUB"), with = FALSE], p[, c("pid", "hiu_id", "hiu_size", "A_AGE", "pe_aca_magi_fpl_pct", "pe_aca_magi_2026", "PH_SEQ", "taxunit_ID", "HEA", "SSI_VAL", "pe_medicaid_category", "cov_medicare_adj", "cov_medicaid_adj", dq, pc, sc), with = FALSE], by = "pid")
  before <- x[match(d$pid, pid), M4A_MOVES, with = FALSE]; tot <- rowSums(before); for (k in M4A_MOVES) d[, paste0("from_", k) := ifelse(tot > 0, before[[k]] / tot, 0)]
  mem <- bc$F$fam$mem; d[, h := mem$h[match(pid, mem$pid)]]; d <- d[PUB > 0 | !is.na(h)]                  # families keep members who may not move; others only if they move
  d[, tu := .GRP, by = .(PH_SEQ, taxunit_ID)]; if (d[, max(pe_aca_magi_2026) - min(pe_aca_magi_2026) + max(pe_aca_magi_fpl_pct) - min(pe_aca_magi_fpl_pct), by = tu][, max(V1)] > 1) stop("m4a_setup2: income or poverty percent differs inside a tax unit.", call. = FALSE)
  d[, fam := hiu_size >= 2]; d[fam == TRUE, hh := .GRP, by = .(hiu_id, tu)]; d[fam == FALSE, hh := NA]; data.table::setorder(d, -fam, hh, pid)
  hx <- d[fam == TRUE, .(h = h[!is.na(h)][1], fpl = pe_aca_magi_fpl_pct[1], inc = pe_aca_magi_2026[1]), keyby = hh]            # household = tax unit; an insurance unit with two tax units pays two premiums
  d[fam == TRUE, `:=`(fpl = hx$fpl[hh], inc = hx$inc[hh])]; d[fam == FALSE, `:=`(fpl = pe_aca_magi_fpl_pct, inc = pe_aca_magi_2026)]; d[, inc := pmax(inc, 0)]
  base_frail <- d$pe_medicaid_category %in% disability_medicaid_categories | d$SSI_VAL > 0 | d$cov_medicare_adj %in% 1; q <- function(v) rowSums(as.matrix(d[, v, with = FALSE]) == 1) > 0
  d[, `:=`(frail_adl = base_frail | q(c("PEDISPHY", "PEDISDRS", "PEDISOUT")), frail_any = base_frail | q(dq))][, frail_health := frail_any | HEA >= 4]
  P <- as.matrix(d[, pc, with = FALSE]); S <- as.matrix(d[, sc, with = FALSE]) * bc$prm$spend_scale; d[, c(pc, sc) := NULL]
  sh <- data.table::fread("choice_model/data/meps_m4a_service_shares.csv"); d[, ages := cut(A_AGE, c(-Inf, 20, 44, 64), labels = c("0-20", "21-44", "45-64"))]
  shares <- lapply(stats::setNames(M4A_CATS, M4A_CATS), function(v) { m <- matrix(sh[order(match(ages, levels(d$ages)), g)][[v]], 3, 16, byrow = TRUE); m[as.integer(d$ages), , drop = FALSE] })
  nurse <- matrix(sh[order(match(ages, levels(d$ages)), g)]$nursing, 3, 16, byrow = TRUE)[as.integer(d$ages), , drop = FALSE]
  nf <- sum(d$fam); u <- p3_with_seed(seed, matrix(stats::runif(nf * draws), nf)); cp <- t(apply(P[seq_len(nf), ], 1, cumsum)); st <- matrix(1L, nf, draws); for (g in 1:15) st <- st + (u > cp[, g])
  list(d = d, P = P, S = S, shares = shares, nurse = nurse, st = st, nf = nf, hx = hx, fP = bc$base_eval$fP, mem = mem, av_ref = bc$plans[plan == "ESI", av_our_pop])
}

m4a_plan <- function(Z, cfg) {
  d <- Z$d; n <- nrow(d); nf <- Z$nf; on <- d$PUB / d$w; mix <- function(k) Reduce(`+`, lapply(k, function(v) Z$shares[[v]] * cfg$price[[v]])); T0 <- Z$S * (mix(M4A_CATS) + cfg$nursing * Z$nurse); C0 <- Z$S * mix(M4A_SHARED)
  free <- d$A_AGE < 21 | d[[paste0("frail_", cfg$frail)]]; zero <- free | d$fpl < 200; ramp <- m4a_ramp(d$fpl); cap1 <- cfg$cap[["person"]] * ramp; cap2 <- cfg$cap[["household"]] * ramp
  use <- rep(1, n)
  if (cfg$use == "av") { av <- rep(1, n); i <- !zero; o <- pmin(cfg$shared * C0[i, ], cap1[i]); av[i] <- 1 - sum(d$PUB[i] * rowSums(Z$P[i, ] * o)) / sum(d$PUB[i] * rowSums(Z$P[i, ] * T0[i, ])); use <- (av / Z$av_ref)^cfg$use_eta }
  cost <- rowSums(Z$P * T0) * use                                          # a year on the plan, if on it all year
  own <- pmin(cfg$shared * C0 * use, cap1) * !zero                       # cost sharing by spending state, before the household limit
  oop <- on * rowSums(Z$P * own); oop_person_only <- oop
  adult <- d$A_AGE >= 19; load <- 1 + cfg$admin
  # Families: exact joint combinations. Which members are on the plan depends on the family's alternative; held-constant movers are always on it.
  i <- seq_len(nf); hh <- d$hh[i]; nh <- nrow(Z$hx); Od <- matrix(own[cbind(rep(i, ncol(Z$st)), as.vector(Z$st))], nf); m <- match(d$pid[i], Z$mem$pid); held <- is.na(m); always <- held & d$PUB[i] > 0
  hp <- Z$hx$h; combos <- list(); seen <- character(0)
  for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(Z$mem, a)); key <- paste(which(ty != "ESI"), collapse = ","); pr <- ifelse(is.na(hp), as.numeric(a == fm_alts[1]), Z$fP[cbind(ifelse(is.na(hp), 1L, hp), match(a, colnames(Z$fP)))])
    j <- match(key, seen); if (is.na(j)) { seen <- c(seen, key); combos[[length(combos) + 1]] <- list(is_on = ifelse(held, always, (ty != "ESI")[m]), pr = pr) } else combos[[j]]$pr <- combos[[j]]$pr + pr }
  onp <- numeric(nf); oo <- numeric(nf); for (cc in combos) { w <- cc$pr[hh]; k <- which(cc$is_on & w > 0); if (!length(k)) next
    O <- Od[k, , drop = FALSE]; f <- match(hh[k], sort(unique(hh[k]))); T <- rowsum(O, f, reorder = TRUE); cp <- cap2[k][!duplicated(f)][order(unique(f))]; cut <- pmin(cp / pmax(T, 1e-9), 1); oo[k] <- oo[k] + w[k] * rowMeans(O * cut[f, , drop = FALSE]); onp[k] <- onp[k] + w[k] }
  if (max(abs(onp - on[i])) > 1e-8) stop("m4a_plan: family combinations don't reproduce the stage 1 people.", call. = FALSE)
  oop[i] <- oo; plan <- on * cost - oop
  # Full premium: average plan cost with administration, one rate for adults and one for children (premiums vary by family composition only).
  mc <- d$cov_medicare_adj %in% 1; pool <- cfg$pool_medicare | !mc; avg <- function(z) load * sum((d$w * plan)[z & pool]) / sum(d$PUB[z & pool]); rate <- c(child = avg(!adult), adult = avg(adult)); full <- ifelse(adult, rate[["adult"]], rate[["child"]])
  owed <- function(F, f, inc) if (cfg$scale == "percent") pmin(F, cfg$top_pct * m4a_ramp(f) * inc) else pmin(F * m4a_ramp(f), cfg$top_pct * inc)
  prem <- numeric(n); s <- if (nf < n) (nf + 1):n else integer(0); one <- owed(full[s], d$fpl[s], d$inc[s]); one[mc[s]] <- pmin(one[mc[s]], M4A_PARTB); prem[s] <- on[s] * one   # already on Medicare: never more than the Part B premium
  paid <- list(data.table::data.table(tu = d$tu[s], part = -s, v = one, pr = on[s])); tu_hh <- d$tu[match(seq_len(nh), d$hh)]
  for (cc in combos) { w <- cc$pr[hh]; k <- which(cc$is_on & w > 0); if (!length(k)) next; Fh <- numeric(nh); t <- rowsum(full[k], hh[k]); Fh[as.integer(rownames(t))] <- t[, 1]
    pay <- owed(Fh, Z$hx$fpl, pmax(Z$hx$inc, 0)); each <- pay[hh[k]] * full[k] / Fh[hh[k]]; each[mc[k]] <- pmin(each[mc[k]], M4A_PARTB); prem[k] <- prem[k] + w[k] * each; t <- rowsum(each, hh[k]); j <- as.integer(rownames(t)); paid[[length(paid) + 1]] <- data.table::data.table(tu = tu_hh[j], part = j, v = t[, 1], pr = cc$pr[j]) }
  # One tax unit can hold several insurance units (a grown child, say). Together they pay the income-based amount once.
  t1 <- d[, .(fpl = fpl[1], inc = inc[1]), keyby = tu]; lim <- cfg$top_pct * t1$inc * (if (cfg$scale == "percent") m4a_ramp(t1$fpl) else 1)
  jc <- m4a_joint_cap(data.table::rbindlist(paid), lim); keep <- rep(1, nrow(t1)); keep[jc$tu] <- jc$keep; prem <- prem * keep[d$tu]
  list(cfg = cfg, on = on, use = use, cost = on * cost, oop = oop, oop_person_only = oop_person_only, plan = plan, admin = cfg$admin * plan, premium = prem, federal = load * plan - prem, rate = rate, zero = zero)
}

# By where people came from. Someone with more than one possible origin is split in proportion. $B and millions.
m4a_by_origin <- function(Z, r) {
  d <- Z$d; v <- c("cost", "oop", "plan", "admin", "premium", "federal")
  o <- data.table::rbindlist(lapply(M4A_MOVES, function(k) { f <- d$w * d[[paste0("from_", k)]]; data.table::data.table(from = k, people_m = sum(f * r$on) / 1e6, t(sapply(v, function(z) sum(f * r[[z]]) / 1e9))) }))
  rbind(o, o[, c(list(from = "All"), lapply(.SD, sum)), .SDcols = -1])
}

# Second basis, people leaving Medicaid (not those on Medicare): Medicaid's average cost less long-term care, moved to the bill's prices with Medicaid's own service mix.
# Hospitals: Medicaid is taken to pay Medicare's rate once supplemental payments are counted (assumption). reprice = FALSE keeps Medicaid's prices. Total spending, $B, and the same for what ends.
m4a_medicaid_basis <- function(bc, x, y, cfg = m4a_config(), reprice = TRUE, mltss = 0) {
  per <- ledger_medicaid_per_enrollee(); g <- as.character(ledger_member_group(x$A_AGE, x$pe_medicaid_group, x$pe_chip_eligible)); m <- x$MCD - y$MCD; sh <- data.table::fread("choice_model/data/meps_m4a_medicaid_shares.csv"); p <- readRDS(bc$p_file); dis_kid <- p$pe_medicaid_category[match(x$pid, p$pid)] %in% disability_medicaid_categories
  up <- c(inpatient = cfg$hosp, outpatient = cfg$hosp, er = cfg$hosp, er_prof = cfg$prof / M4A_FEE, prof = cfg$prof / M4A_FEE, home = 1, rx = 1, dental = 1, other = 1)
  strip <- 1 - M4A_LTSS - M4A_MCO * M4A_MCO_ADMIN - M4A_MCO * mltss * (1 - M4A_MCO_ADMIN) * (names(M4A_LTSS) == "disabled")   # mltss: share of managed care spending on the disabled that is long-term care
  f <- function(dis, ch) if (reprice) sum(unlist(sh[disabled == dis & child == ch, M4A_CATS, with = FALSE]) * up) else 1
  lift <- c(child = f(FALSE, TRUE), chip = f(FALSE, TRUE), aca_adult = f(FALSE, FALSE), adult_other = f(FALSE, FALSE), disabled = f(TRUE, FALSE)); up1 <- ifelse(x$A_AGE <= 18 & dis_kid, f(TRUE, TRUE), lift[g]); each <- per$per_enrollee_total_memo[match(g, per$group)] * strip[g]
  fm <- if (isTRUE(bc$prm$ledger_state_fmap)) ledger_state_fmap() else NULL; keep <- 1 - M4A_LTSS - M4A_MCO * mltss * (names(M4A_LTSS) == "disabled"); fed <- ledger_medicaid_fed_price(g, x$GESTFIPS, per, fm) * keep[g]
  out <- data.table::data.table(g, m, now = m * per$per_enrollee_total_memo[match(g, per$group)] * keep[g], new = m * each * up1, fed = m * fed)[m > 0, .(people_m = sum(m) / 1e6, now_b = sum(now) / 1e9, federal_now_b = sum(fed) / 1e9, new_b = sum(new) / 1e9), keyby = g]; out[]
}
