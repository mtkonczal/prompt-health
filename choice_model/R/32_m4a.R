# =============================================================================
# 32_m4a.R: Medicare for America (H.R. 10924), who moves where, and which dollars end. Plan: docs/specs/medicare_for_america_build.md.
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
  mod <- p5_mass_by_pid(S, F, bc$base_eval); g <- c("UN", "MCD", "ESI", "MKT", "OFF"); mod[, (c("w", g)) := lapply(.SD, `*`, 1e6), .SDcols = c("w", g)]
  mod[, `:=`(MCR = 0, PAR = 0, MIL = 0, IHS = 0, held = FALSE)]   # people in these places are all held constant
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
# Spending states are what each person would spend in a typical private plan at employer-plan prices, so they are repriced service by service.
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

# What a household owes: the lesser of the income scale and the full premium less any employer contribution that came along (sec. 2204(b)(5)).
m4a_owed <- function(F, fpl, inc, con, cfg) { net <- pmax(F - con, 0); if (cfg$scale == "percent") pmin(net, cfg$top_pct * m4a_ramp(fpl) * inc) else pmin(F * m4a_ramp(fpl), net, cfg$top_pct * inc) }

# Share of what its insurance units would pay separately that a tax unit owes when its total can't pass lim. One row per tax unit (tu), part (insurance unit) and
# alternative: v paid, pr probability. The model's insurance units choose independently, so the joint distribution is their product. Exact, before any averaging.
m4a_joint_cap <- function(q, lim) {
  q <- q[pr > 0 & v > 0, .(pr = sum(pr)), keyby = .(tu, part, v)]; q[, `:=`(np = data.table::uniqueN(part), lim = lim[tu]), by = tu]
  one <- function(part, v, pr, L) { V <- 0; P <- 1; for (h in unique(part)) { i <- part == h; vi <- c(0, v[i]); pi <- c(1 - sum(pr[i]), pr[i]); nv <- pmin(as.vector(outer(V, vi, `+`)), L); np <- as.vector(outer(P, pi)); k <- match(nv, u <- unique(nv)); P <- as.vector(rowsum(np, k, reorder = TRUE)); V <- u }
    sum(V * P) / sum(v * pr) }
  q[, .(keep = if (np[1] == 1) sum(pmin(v, lim[1]) * pr) / sum(v * pr) else one(part, v, pr, lim[1])), by = tu]
}

# For each insurance unit whose tax unit could reach its limit: every amount (O, probability P) the tax unit's other insurance units might owe. q as in m4a_joint_cap().
m4a_others <- function(q, lim) {
  q <- q[pr > 0 & v > 0, .(pr = sum(pr)), keyby = .(tu, part, v)]; big <- q[, .(m = max(v)), by = .(tu, part)][, .(np = .N, m = sum(m)), by = tu]; q <- q[tu %in% big[np > 1 & m > lim[tu], tu]]; if (!nrow(q)) return(NULL)
  q[, { ps <- unique(part); data.table::rbindlist(lapply(ps, function(me) { V <- 0; P <- 1; for (h in setdiff(ps, me)) { i <- part == h; V <- as.vector(outer(V, c(0, v[i]), `+`)); P <- as.vector(outer(P, c(1 - sum(pr[i]), pr[i]))); k <- match(V, u <- unique(V)); P <- as.vector(rowsum(P, k, reorder = TRUE)); V <- u }; data.table::data.table(part = me, O = V, P = P) })) }, by = tu]
}
# A unit's expected payment when it would owe `own`: the tax unit pays one amount, split in proportion to what each unit owes, averaged over what the others might owe.
m4a_share <- function(own, part, lim, others) {
  if (is.null(others)) return(own); me <- data.table::data.table(part = part, own = own, lim = lim, id = seq_along(own)); x <- merge(me, others[, c("part", "O", "P"), with = FALSE], by = "part", allow.cartesian = TRUE)
  if (nrow(x)) { y <- x[own > 0, .(e = sum(P * own * pmin(1, lim / (own + O)))), by = id]; own[y$id] <- y$e }; own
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

# Z$combos, Z$con_s (stage 3 only): household alternatives with the employer contribution each brings, and singles' contributions. NULL = stage 2.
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
  if (!is.null(Z$combos)) combos <- Z$combos else for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(Z$mem, a)); key <- paste(which(ty != "ESI"), collapse = ","); pr <- ifelse(is.na(hp), as.numeric(a == fm_alts[1]), Z$fP[cbind(ifelse(is.na(hp), 1L, hp), match(a, colnames(Z$fP)))])
    j <- match(key, seen); if (is.na(j)) { seen <- c(seen, key); combos[[length(combos) + 1]] <- list(is_on = ifelse(held, always, (ty != "ESI")[m]), pr = pr) } else combos[[j]]$pr <- combos[[j]]$pr + pr }
  onp <- numeric(nf); oo <- numeric(nf); for (cc in combos) { w <- cc$pr[hh]; k <- which(cc$is_on & w > 0); if (!length(k)) next
    O <- Od[k, , drop = FALSE]; f <- match(hh[k], sort(unique(hh[k]))); T <- rowsum(O, f, reorder = TRUE); cp <- cap2[k][!duplicated(f)][order(unique(f))]; cut <- pmin(cp / pmax(T, 1e-9), 1); oo[k] <- oo[k] + w[k] * rowMeans(O * cut[f, , drop = FALSE]); onp[k] <- onp[k] + w[k] }
  if (max(abs(onp - on[i])) > 1e-8) stop("m4a_plan: family combinations don't reproduce the stage 1 people.", call. = FALSE)
  oop[i] <- oo; plan <- on * cost - oop
  # Full premium: average plan cost with administration, one rate for adults and one for children (premiums vary by family composition only).
  mc <- d$cov_medicare_adj %in% 1; pool <- cfg$pool_medicare | !mc; avg <- function(z) load * sum((d$w * plan)[z & pool]) / sum(d$PUB[z & pool]); rate <- c(child = avg(!adult), adult = avg(adult)); full <- ifelse(adult, rate[["adult"]], rate[["child"]])
  owed <- function(F, f, inc, con = 0) m4a_owed(F, f, inc, con, cfg); con_s <- if (is.null(Z$con_s)) numeric(n) else Z$con_s; contrib <- on * pmin(con_s, full); excess <- on * pmax(con_s - full, 0)   # by person; families are filled in below
  prem <- numeric(n); s <- if (nf < n) (nf + 1):n else integer(0); one <- owed(full[s], d$fpl[s], d$inc[s], con_s[s]); one[mc[s]] <- pmin(one[mc[s]], M4A_PARTB); prem[s] <- on[s] * one   # already on Medicare: never more than the Part B premium
  paid <- list(data.table::data.table(tu = d$tu[s], part = -s, v = one, pr = on[s])); tu_hh <- d$tu[match(seq_len(nh), d$hh)]
  for (cc in combos) { w <- cc$pr[hh]; k <- which(cc$is_on & w > 0); if (!length(k)) next; Fh <- numeric(nh); t <- rowsum(full[k], hh[k]); Fh[as.integer(rownames(t))] <- t[, 1]
    con <- if (is.null(cc$con)) numeric(nh) else cc$con; part <- full[k] / Fh[hh[k]]; contrib[k] <- contrib[k] + w[k] * pmin(con, Fh)[hh[k]] * part; excess[k] <- excess[k] + w[k] * pmax(con - Fh, 0)[hh[k]] * part; pay <- owed(Fh, Z$hx$fpl, pmax(Z$hx$inc, 0), con); each <- pay[hh[k]] * full[k] / Fh[hh[k]]; each[mc[k]] <- pmin(each[mc[k]], M4A_PARTB); prem[k] <- prem[k] + w[k] * each; t <- rowsum(each, hh[k]); j <- as.integer(rownames(t)); paid[[length(paid) + 1]] <- data.table::data.table(tu = tu_hh[j], part = j, v = t[, 1], pr = cc$pr[j]) }
  # One tax unit can hold several insurance units (a grown child, say). Together they pay the income-based amount once.
  t1 <- d[, .(fpl = fpl[1], inc = inc[1]), keyby = tu]; lim <- cfg$top_pct * t1$inc * (if (cfg$scale == "percent") m4a_ramp(t1$fpl) else 1)
  paid <- data.table::rbindlist(paid); asked <- if (is.null(Z$combos)) NULL else m4a_others(paid, lim)
  jc <- m4a_joint_cap(paid, lim); keep <- rep(1, nrow(t1)); keep[jc$tu] <- jc$keep; prem <- prem * keep[d$tu]
  list(cfg = cfg, on = on, use = use, cost = on * cost, oop = oop, oop_person_only = oop_person_only, plan = plan, admin = cfg$admin * plan, premium = prem, federal = load * plan - prem, contrib = contrib, excess = excess, asked = asked, rate = rate, zero = zero)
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

# =============================================================================
# STAGE 3: worker choice. Every firm that offers today keeps offering (employer case 1). NOT A SCORE.
# Households with an offer choose between employer plans and the public plan with the locked log utility, nests and calibrated employer values. Medicaid, the Marketplace
# and being uninsured are gone as choices, so the alternatives are new and don't depend on Medicaid eligibility. People held constant stay where stage 1 put them.
#   m4a_choice_config(...)      settings; defaults are the main case
#   m4a_choice_setup(bc, Z)     everything that doesn't depend on premiums
#   m4a_choice_probs(K, ch, rate, cfg)
#   m4a_choice_solve(bc, Z, K, ch, cfg)   loop on the full premium until it settles
# =============================================================================
M4A_CH <- c("PUB", "EF1", "EF2", "S1", "S2", "S12")
# pref: value of the public plan, in the model's calibrated units, between the household's own Marketplace value (0) and employer value (1); 2 is the mirror case, as far
# above the employer value as the Marketplace value is below. bump: a constant added per person (tests only). extra: premium added for dental, vision and hearing. claims: claims share of the employer
# premium (1 - l_priv of the public option). min_share: employer's least share. small_pays: firms under 100 workers also send a contribution. actual: today's share if higher. plus_one: price of a two-person plan as a share of the family price, for the premium and the
# worker's part alike. NULL = the model's own two-person prices (prm$esi_ee1_prem_ratio and prm$esi_ee1_contrib_ratio); 1 = the family price. strip: take the nursing-home part out of employer-plan spending too (off only to reproduce the locked model).
m4a_choice_config <- function(pref = 1, bump = 0, reprice = TRUE, extra = 0.06, claims = 0.83, min_share = 0.70, small_pays = FALSE, actual = FALSE, second_single = TRUE, plus_one = NULL, strip = TRUE)
  list(pref = pref, bump = bump, reprice = reprice, extra = extra, claims = claims, min_share = min_share, small_pays = small_pays, actual = actual, second_single = second_single, plus_one = plus_one, strip = strip)

# Spending state of every family draw (Sp holds hs_spend_g exactly; same rule as mbi_fam_setup()).
m4a_draw_state <- function(mem, Sp, scale) { Sm <- as.matrix(mem[, paste0("hs_spend_", 1:16), with = FALSE]) * scale; st <- matrix(0L, nrow(Sp), ncol(Sp))
  for (r in seq_len(ncol(Sp))) { eq <- Sm == Sp[, r]; if (any(rowSums(eq) != 1)) stop("m4a_draw_state: a family draw matches no spending state, or more than one.", call. = FALSE); st[, r] <- max.col(eq, ties.method = "first") }
  st }

m4a_choice_setup <- function(bc, Z, cfg) {
  prm <- bc$prm; p <- readRDS(bc$p_file); d <- Z$d; med <- setdiff(M4A_CATS, c("dental", "other")); add <- function(k, z) Reduce(`+`, lapply(k, function(v) Z$shares[[v]] * z[[v]]))
  one <- stats::setNames(rep(1, 9), M4A_CATS); all_in <- add(M4A_CATS, one)
  ratio <- add(M4A_CATS, cfg$price)                                              # price of this person's care under the bill, by spending state, as a share of the base file's spending; the nursing-home part is dropped
  r0 <- m4a_plan(Z, cfg); free <- r0$zero; work <- !free & d$A_AGE >= 21; use_n <- r0$use[which(work)[1]]
  pubshare <- add(M4A_SHARED, cfg$price) * cfg$shared * use_n                             # cost sharing per dollar of the base file's spending
  S <- bc$S; sd <- S$d; js <- match(sd$pid, d$pid); F <- bc$F; mem <- F$fam$mem; hu <- F$fam$hiu; jf <- match(mem$pid, d$pid); if (anyNA(js) || anyNA(jf)) stop("m4a_choice_setup: someone modeled is missing.", call. = FALSE)
  e <- d$PUB >= 0; esi_w <- numeric(nrow(d)); esi_w[js] <- sd$wgt * bc$base_eval$sP[, "ESI"]; esi_w[jf] <- mem$wgt * ledger_member_prob(F, bc$base_eval$fP, "ESI")
  num <- rowSums(Z$P * Z$S * add(med, cfg$price)); den <- rowSums(Z$P * Z$S * add(med, one)); med_ratio <- sum(esi_w * num) / sum(esi_w * den)   # medical claims of people on employer plans; stand-alone dental and vision aren't in the premium data
  # firm size: CPS NOEMP, longest job last year; 1 to 3 = under 100 workers, 0 or missing (no job last year) = treated as large
  small <- function(pid) { v <- p$NOEMP[match(pid, p$pid)]; v %in% 1:3 }
  st <- m4a_draw_state(mem, F$fam$Sp, prm$spend_scale); pick <- function(M) matrix(M[cbind(rep(jf, ncol(st)), as.vector(st))], nrow(st))
  ramp <- m4a_ramp(d$fpl); Opub <- pmin(F$fam$Sp * pick(pubshare), cfg$cap[["person"]] * ramp[jf]) * !free[jf]
  top <- data.table::data.table(h = mem$h, r = ramp[jf])[, .(r = max(r)), keyby = h]; if (!identical(as.integer(top$h), seq_len(nrow(hu)))) stop("m4a_choice_setup: households misaligned.", call. = FALSE); cap_h <- cfg$cap[["household"]] * top$r
  # calibrated values: member of an insurance unit on type t, as in fm_apply_shifters() (member cells plus the segment term); missing Marketplace cells take the weighted mean
  seg <- F$cal$segment; fval <- function(t) { v <- unname(F$cal$delta[[t]][F$cal$cells[[t]]]); if (!is.null(seg) && t %in% names(seg$d)) v <- v + seg$d[[t]] * as.numeric(seg$exposed); v }
  off <- hu$offer1 | hu$offer2; fE <- fval("ESI"); fM <- fval("MKT"); fM[is.na(fM)] <- stats::weighted.mean(fM[off], hu$W[off], na.rm = TRUE)
  sval <- function(t) unname(S$cal$delta[[t]][S$cal$cells[[t]]]); sE <- sval("ESI"); sM <- sval("MKT"); so <- sd$elig_esi; sM[is.na(sM)] <- stats::weighted.mean(sM[so], sd$wgt[so], na.rm = TRUE)
  A0 <- F$A0; had <- function(k) rowSums(A0[, k, drop = FALSE]) > 0
  A <- cbind(PUB = TRUE, EF1 = had(c("EF1", "EPO1", "ECD1")), EF2 = had(c("EF2", "EPO2", "ECD2")), S1 = had(c("S1", "SPO1", "SM1B", "SM1S", "SM1G")), S2 = had(c("S2", "SPO2", "SM2B", "SM2S", "SM2G")), S12 = had(c("S12", "SPO12")))
  on_esi <- cbind(PUB = FALSE, EF1 = rep(TRUE, nrow(mem)), EF2 = TRUE, S1 = mem$is_o1, S2 = mem$is_o2, S12 = mem$is_o1 | mem$is_o2)
  nE <- rowsum(on_esi * 1, mem$h, reorder = TRUE); nP <- hu$n_mod - nE
  A[, "S12"] <- A[, "S12"] & nE[, "S12"] == 2; A[, "S1"] <- A[, "S1"] & nP[, "S1"] > 0; A[, "S2"] <- A[, "S2"] & nP[, "S2"] > 0        # no two alternatives put the same people in the same places
  # nests: mixed alternatives are allocated by where their members are, over units that can choose them (as in fm_alpha())
  al <- sapply(M4A_CH, function(a) { k <- A[mem$h, a]; if (!any(k)) return(as.numeric(a != "PUB")); sum((mem$wgt * on_esi[, a])[k]) / sum(mem$wgt[k]) }); alpha <- cbind(ESI = al, PUB = 1 - al)
  list(prm = prm, d = d, S = S, F = F, js = js, jf = jf, ratio = ratio, med_ratio = med_ratio, use_n = use_n, pubshare = pubshare, free = free, ramp = ramp, st = st, Rf = pick(ratio), Rf1 = pick(all_in), all_in = all_in, Opub = Opub, cap_h = cap_h,
       fE = fE, fM = fM, sE = sE, sM = sM, A = A, on_esi = on_esi, nE = nE, nP = nP, alpha = alpha, small1 = small(hu$pid1), small2 = small(hu$pid2), small_s = small(sd$pid), esi_plan = bc$plans[plan == "ESI"], esi_w = esi_w)
}

# Two-person price as a share of the family price: whole premium and worker's part.
m4a_two <- function(prm, ch) if (!is.null(ch$plus_one)) c(tot = ch$plus_one, ee = ch$plus_one) else if (isTRUE(prm$esi_ee1_tier)) c(tot = prm$esi_ee1_prem_ratio, ee = prm$esi_ee1_contrib_ratio) else c(tot = 1, ee = 1)
# Price of offer k's plan with n people on it, from today's prices on the family table. item: "tot" (whole premium) or "ee" (worker's part). Same tiers as cm_esi_by_lives().
m4a_price <- function(hu, item, k, n, two) { n <- rep_len(n, nrow(hu)); z <- function(v) ifelse(is.na(v), 0, v); f <- z(hu[[paste0("esi_", item, "_f", k)]]); ifelse(n >= 3, f, ifelse(n == 2, f * two[[item]], z(hu[[paste0("esi_", item, "_s", k)]]))) }

# Employer plan prices, worker costs and contributions under a set of choice assumptions. What a plan costs depends on everyone on it, people held constant included, as in the
# main model (fm_esi_costs()). What an employer sends to the public plan depends on who goes there: the worker and the dependents, without a second worker who brings an amount of their own.
m4a_employer <- function(K, ch) {
  k <- if (ch$reprice) 1 - ch$claims * (1 - K$med_ratio) else 1; kp <- k + ch$extra * k; hu <- K$F$fam$hiu; sd <- K$S$d; prm <- K$prm; z <- function(v) ifelse(is.na(v), 0, v)
  ee <- function(e, t) pmin(z(e) * kp, (1 - ch$min_share) * z(t) * kp); con <- function(e, t, small) ifelse(small & !ch$small_pays, 0, if (ch$actual) pmax(ch$min_share * z(t) * kp, z(t) * kp - z(e) * kp) else ch$min_share * z(t) * kp)
  two <- m4a_two(prm, ch); pr <- function(item, k, n) m4a_price(hu, item, k, n, two); all <- hu$n_mod + cm_esi_held(hu); both <- hu$offer1 & hu$offer2; goes <- pmax(hu$n_mod - both, 2); every <- pmax(hu$n_mod - (ch$second_single & both), 2)
  cost <- function(k, n) ee(pr("ee", k, n), pr("tot", k, n)) * (1 - z(hu[[paste0("mtr", k)]])); send <- function(k, n, small) con(pr("ee", k, n), pr("tot", k, n), small)
  list(k = k, kp = kp, R = if (ch$reprice) K$med_ratio else 1, s1 = cost(1, cm_esi_self_lives(hu)), s2 = cost(2, 1), f1 = cost(1, all), f2 = cost(2, all),
       cs1 = send(1, 1, K$small1), cs2 = send(2, 1, K$small2), cf1 = send(1, goes, K$small1), cf2 = send(2, goes, K$small2), ca1 = send(1, every, K$small1), ca2 = send(2, every, K$small2),   # cf: the other worker stays or brings their own; ca: the whole household comes
       single = ee(sd$esi_ee_s, sd$esi_tot_s) * (1 - z(sd$mtr)), cs = con(sd$esi_ee_s, sd$esi_tot_s, K$small_s) * sd$elig_esi)
}

# Contribution each alternative brings to the public plan, by the worker who opts out (H x 6 for each worker). A worker brings the family amount if dependents come too; in a
# two-worker household the other worker brings a single amount, so nobody is counted twice; the family amount goes with whichever worker makes the total larger. A worker
# who stays on an employer plan brings nothing (sec. 125(c)). So does an imputed offer: it stands for the job of someone held constant, usually a spouse who stays on that plan.
m4a_contributions <- function(K, E, ch) {
  hu <- K$F$fam$hiu; H <- nrow(hu); o1 <- hu$offer1; o2 <- hu$offer2; dep <- hu$n_mod - o1 - o2 > 0; w1 <- w2 <- matrix(0, H, 6, dimnames = list(NULL, M4A_CH))
  o <- if (ch$second_single) 1 else 0; first <- !o2 | (o1 & E$ca1 + o * E$cs2 >= E$ca2 + o * E$cs1)
  w1[, "PUB"] <- ifelse(o1, ifelse(dep, ifelse(first, E$ca1, o * E$cs1), E$cs1), 0); w2[, "PUB"] <- ifelse(o2, ifelse(dep, ifelse(first, o * E$cs2, E$ca2), E$cs2), 0)
  w2[, "S1"] <- ifelse(o2, ifelse(dep, E$cf2, E$cs2), 0); w1[, "S2"] <- ifelse(o1, ifelse(dep, E$cf1, E$cs1), 0); w1[hu$offer_imputed %in% TRUE, ] <- 0
  list(w1 = w1, w2 = w2)
}

# Employer-side utilities and the pieces that don't move with the full premium.
m4a_choice_base <- function(K, ch, cfg) {
  prm <- K$prm; F <- K$F; fam <- F$fam; mem <- fam$mem; hu <- fam$hiu; h <- mem$h; E <- m4a_employer(K, ch); pl <- data.table::copy(K$esi_plan); pl[, `:=`(D = D * E$R, M = M * E$R)]     # deductible and limit fall with prices, so the plan stays as generous
  fam2 <- fam; if (ch$reprice) fam2$Sp <- fam$Sp * K$Rf else if (ch$strip) fam2$Sp <- fam$Sp * K$Rf1; costs <- lapply(stats::setNames(M4A_CH, M4A_CH), function(a) { e <- K$on_esi[, a]; cv <- if (a %in% c("EF1", "EF2")) rep("F", nrow(mem)) else ifelse(e, "S", "X")
    O <- if (any(e)) fm_oop_moments(fam2, cv, pl, prm, pl)$O else 0; if (any(!e)) O <- O + pmin(rowsum(K$Opub * !e, h, reorder = TRUE), K$cap_h); O })
  C <- cbind(PUB = 0, EF1 = E$f1, EF2 = E$f2, S1 = E$s1, S2 = E$s2, S12 = E$s1 + E$s2)
  fP <- K$fM + ch$pref * (K$fE - K$fM) + ch$bump; sP <- K$sM + ch$pref * (K$sE - K$sM) + ch$bump
  shift <- K$nE * ifelse(is.na(K$fE), 0, K$fE) + ifelse(K$nP > 0, K$nP * ifelse(is.na(fP), 0, fP), 0)
  sd <- K$S$d; Ss <- K$S$sg$S; Rs <- if (ch$reprice) K$ratio[K$js, ] else if (ch$strip) K$all_in[K$js, ] else 1; Oe <- oop(Ss * Rs, D = pl$D, c0 = 1, c1 = pl$c1, M = pl$M); Op <- pmin(Ss * K$pubshare[K$js, ], cfg$cap[["person"]] * K$ramp[K$js]) * !K$free[K$js]
  list(E = E, con = m4a_contributions(K, E, ch), costs = costs, C = C, shift = shift, Oe = Oe, Op = Op, s_shift = cbind(PUB = sP, ESI = K$sE), beta_f = fm_beta_hiu(fam, prm), beta_s = cm_beta_single(sd, prm))
}

# Tax-unit parts of family households: which are on the public plan in each alternative, and the contributions they bring. Members held constant on the public plan always count.
m4a_choice_combos <- function(K, Z, con) {
  i <- seq_len(Z$nf); d <- Z$d; m <- match(d$pid[i], Z$mem$pid); held <- is.na(m); always <- held & d$PUB[i] > 0; hh <- d$hh[i]; nh <- nrow(Z$hx); offer <- K$F$fam$hiu$offer1 | K$F$fam$hiu$offer2; hp <- Z$hx$h
  at <- function(who) { j <- which(!held & K$F$fam$mem[[who]][m]); v <- rep(NA_integer_, nrow(K$F$fam$hiu)); v[d$h[j]] <- hh[j]; v }; p1 <- at("is_o1"); p2 <- at("is_o2")
  lapply(stats::setNames(M4A_CH, M4A_CH), function(a) { cn <- numeric(nh); for (z in list(list(p1, con$w1), list(p2, con$w2))) { k <- which(!is.na(z[[1]]) & z[[2]][, a] > 0); cn[z[[1]][k]] <- cn[z[[1]][k]] + z[[2]][k, a] }
    is_on <- ifelse(held, always, !K$on_esi[m, a]); if (!is.null(K$ext)) { k <- which(is_on & K$ext[i] > 0); t <- rowsum(K$ext[i][k], hh[k]); g <- as.integer(rownames(t)); cn[g] <- cn[g] + t[, 1] }   # stage 5: uncovered full-time workers at large firms bring a contribution too
    list(is_on = is_on, con = cn, hp = hp) })
}

# asked: what the other insurance units on the same tax return might owe, from the last round of the accounting (NULL = first round). See m4a_share().
m4a_choice_probs <- function(K, Z, B, combos, rate, cfg, asked = NULL) {
  prm <- K$prm; hu <- K$F$fam$hiu; d <- Z$d; i <- seq_len(Z$nf); hh <- d$hh[i]; nh <- nrow(Z$hx); full <- ifelse(d$A_AGE >= 19, rate[["adult"]], rate[["child"]]); inc <- pmax(Z$hx$inc, 0); mc <- d$cov_medicare_adj[i] %in% 1; most <- function(f, y) cfg$top_pct * y * (if (cfg$scale == "percent") m4a_ramp(f) else 1); lh <- most(Z$hx$fpl, inc)
  C <- B$C; for (a in M4A_CH) { Fh <- numeric(nh); t <- rowsum(full[i] * combos[[a]]$is_on, hh); Fh[as.integer(rownames(t))] <- t[, 1]; pay <- m4a_owed(Fh, Z$hx$fpl, inc, combos[[a]]$con, cfg); g <- which(combos[[a]]$is_on); each <- pay[hh[g]] * full[g] / Fh[hh[g]]; each[mc[g]] <- pmin(each[mc[g]], M4A_PARTB); pay <- numeric(nh); t <- rowsum(each, hh[g]); pay[as.integer(rownames(t))] <- t[, 1]; pay <- m4a_share(pay, seq_len(nh), lh, asked); k <- !is.na(Z$hx$h); u <- rowsum(pay[k], Z$hx$h[k]); C[as.integer(rownames(u)), a] <- C[as.integer(rownames(u)), a] + u[, 1] }
  V <- log_choice_utility(1 / ncol(K$Opub), B$costs, hu$income, C, prm$log_cons_floor, fm_log_scale(hu), B$beta_f) + B$shift
  fQ <- gnl_probs(V, K$A, K$alpha, prm$mu_family[c("ESI", "PUB")], 1)
  sd <- K$S$d; js <- K$js; ps <- m4a_owed(full[js], d$fpl[js], d$inc[js], B$E$cs, cfg); sm <- d$cov_medicare_adj[js] %in% 1; ps[sm] <- pmin(ps[sm], M4A_PARTB); ps <- m4a_share(ps, -js, most(d$fpl[js], d$inc[js]), asked); Vs <- log_choice_utility(K$S$mom$P, list(PUB = B$Op, ESI = B$Oe), sd$income, cbind(PUB = ps, ESI = B$E$single), prm$log_cons_floor, 1, B$beta_s) + ifelse(is.na(B$s_shift), 0, B$s_shift)
  sQ <- nl_probs(Vs, cbind(PUB = TRUE, ESI = sd$elig_esi), c("PUB", "ESI"), c(PUB = 1, ESI = 1), 1)
  list(fQ = fQ, sQ = sQ, V = V, Vs = Vs, C = C, ps = ps)
}

# Put probabilities into the stage 2 accounting.
m4a_choice_state <- function(K, Z, B, combos, Q) {
  Z3 <- Z; d <- data.table::copy(Z$d); hp <- Z$hx$h; hh <- d$hh[seq_len(Z$nf)]; on <- numeric(Z$nf); Z3$combos <- lapply(M4A_CH, function(a) { cc <- combos[[a]]; cc$pr <- ifelse(is.na(hp), as.numeric(a == "PUB"), Q$fQ[cbind(ifelse(is.na(hp), 1L, hp), match(a, M4A_CH))]); on <<- on + cc$is_on * cc$pr[hh]; cc })
  pub <- d$PUB; pub[seq_len(Z$nf)] <- d$w[seq_len(Z$nf)] * on; pub[K$js] <- K$S$d$wgt * Q$sQ[, "PUB"]; d[, PUB := pub]; Z3$d <- d; Z3$con_s <- if (is.null(K$ext)) numeric(nrow(d)) else ifelse(d$fam, 0, K$ext); Z3$con_s[K$js] <- B$E$cs; Z3
}

m4a_choice_solve <- function(K, Z, ch, cfg, start = c(child = 4000, adult = 10000), tol = 0.01, tol_p = 1e-5, maxit = 60L) {
  B <- m4a_choice_base(K, ch, cfg); if (!is.null(K$ext)) B$E$cs <- B$E$cs + K$ext[K$js]; combos <- m4a_choice_combos(K, Z, B$con); rate <- start; asked <- NULL; old <- NULL   # settled = the full premium within tol dollars, and either every household's choice probabilities within tol_p or fewer than one person still moving in all (two units on one tax return can take hundreds of rounds to settle who pays what)
  for (it in seq_len(maxit)) { Q <- m4a_choice_probs(K, Z, B, combos, rate, cfg, asked); Z3 <- m4a_choice_state(K, Z, B, combos, Q); r <- m4a_plan(Z3, cfg); gap <- max(abs(r$rate - rate)); gp <- if (is.null(old)) Inf else max(abs(Q$fQ - old$fQ), abs(Q$sQ - old$sQ)); if (!is.null(old) && sum(K$F$fam$hiu$W * rowSums(abs(Q$fQ - old$fQ))) + sum(K$S$d$wgt * rowSums(abs(Q$sQ - old$sQ))) < 1) gp <- 0; old <- Q; rate <- r$rate; asked <- r$asked; if (gap < tol && gp < tol_p) break }
  if (gap >= tol || gp >= tol_p) stop(sprintf("m4a_choice_solve: didn't settle (full premium gap $%.3f, probability gap %.1e).", gap, gp), call. = FALSE)
  list(r = r, Z = Z3, Q = Q, B = B, rate = rate, asked = asked, iterations = it)
}

# One line of results: millions and $B, people not on Medicare unless said. from_leavers_b and from_decliners_b split contributions in proportion to each person's net fall in
# employer coverage. That is an allocation: the model gives net changes, not who left. excess_b: employer payments above a worker's full public premium. The bill sends them
# to the trust fund and doesn't say anyone gets them back, so they count as receipts here, as in stage 5. Employer coverage is the modeled part; people held constant are the same before and after.
m4a_choice_row <- function(K, s, cfg) {
  d <- s$Z$d; r <- s$r; mc <- d$cov_medicare_adj %in% 1; b <- function(v, k = !mc) sum((d$w * v)[k]) / 1e9; new_esi <- numeric(nrow(d)); jm <- c(K$js, K$jf); new_esi[jm] <- d$w[jm] - d$PUB[jm]; left <- pmin(pmax(K$esi_w - new_esi, 0) / pmax(d$PUB, 1e-9), 1)
  data.table::data.table(employer_before_m = sum(K$esi_w) / 1e6, employer_after_m = sum(new_esi) / 1e6, employer_change_m = (sum(new_esi) - sum(K$esi_w)) / 1e6, public_m = sum(d$PUB[!mc]) / 1e6, plan_b = b(r$plan), admin_b = b(cfg$admin * r$plan), premium_b = b(r$premium), contributions_b = b(r$contrib), from_leavers_b = b(r$contrib * left), from_decliners_b = b(r$contrib * (1 - left)), contributions_medicare_b = b(r$contrib, mc), excess_b = b(r$excess),
                         federal_b = b(r$federal - r$contrib - r$excess), full_adult = s$rate[["adult"]], full_child = s$rate[["child"]], employer_price = s$B$E$kp, iterations = s$iterations)
}

# =============================================================================
# STAGE 4: whole firms. Every wage worker with a job last year is on some firm's payroll, covered or not. Each worker anchors one firm and draws coworkers from the same
# sector, size and offer status, so sums over anchors with their own weights add up to the workforce. NOT A SCORE.
#   m4a_workers(p, x, seed)      workers: pay in 2026 dollars, size, sector, whether the employer offers to anyone
#   m4a_firm_draw(w, rho, seed)  coworkers; rho = share of the variation in pay ranks that lies between firms, by size group
#   m4a_firm_rho(w)              rho that matches the share of workers in establishments where at least half earn low wages (MEPS-IC I.B.1)
#   m4a_firm_mean(f, v)          average of v over each anchor's firm
# =============================================================================
M4A_SIZES <- c("lt10", "s10_24", "s25_99", "s100_999", "s1000p"); M4A_GROUP <- c(1L, 1L, 1L, 2L, 3L); M4A_GROUP_NAMES <- c("under 100", "100 to 999", "1,000 or more")
M4A_WAGE_GROWTH <- 0.032                                                 # private wages and salaries, 2025 to 2026, CBO December 2026 outlook
m4a_firm_targets <- function() list(ic = data.table::fread("choice_model/data/mepsic_2025_firm_size_targets.csv"), susb = data.table::fread("choice_model/data/susb_2022_firm_size.csv"))

# x: raw ASEC columns PH_SEQ, A_LINENO, LJCW, ERN_VAL, WEMIND (longest job last year). growth: 2025 to 2026 wage growth. low: hourly pay that MEPS-IC counts as low (under $18 in 2025).
m4a_workers <- function(p, x, growth, seed = 10924L, low = 18, tg = m4a_firm_targets()) {
  w <- merge(p[, .(PH_SEQ, A_LINENO, pid, wgt, age = A_AGE, NOEMP, HRSWK, WKSWORK, own = NOW_OWNGRP == 1 | ESICOULD == 1, cov = cov_esi_own == 1, fam = NOW_GRPFTYP == 1, says = ESIOFFER)], x, by = c("PH_SEQ", "A_LINENO"))[LJCW %in% 1:4 & ERN_VAL > 0 & wgt > 0]
  data.table::setorder(w, pid); w[, own := own | cov]; w[, `:=`(private = LJCW == 1L, federal = LJCW == 2L, pay = ERN_VAL * (1 + growth), low = ERN_VAL / pmax(HRSWK * WKSWORK, 1) < low, full = HRSWK >= 30)]
  ic <- tg$ic[scope == "all"]; emp <- ic[measure == "employees"][match(M4A_SIZES, size), value]; sb <- tg$susb[, .(e = sum(employees)), by = size][match(M4A_SIZES, size), e]; share <- (emp / sum(emp) + sb / sum(sb)) / 2
  p3_with_seed(seed, {
    # Private size: CPS brackets kept in order, cut at the published shares. Government keeps its own brackets.
    w[, sz := c(1L, 2L, 3L, 4L, 4L, 5L)[NOEMP]]; o <- w[, which(private)]; o <- o[order(w$NOEMP[o], stats::runif(length(o)))]; m <- w$wgt[o]; w[o, sz := findInterval((cumsum(m) - m / 2) / sum(m), cumsum(share)[-5]) + 1L]
    w[is.na(sz), sz := 5L]; w[, grp := M4A_GROUP[sz]]
    for (s in 1:5) { b <- tg$susb[size == M4A_SIZES[s]]; k <- which(w$sz == s); j <- b[sample.int(nrow(b), length(k), TRUE, prob = employees)]; w[k, n := as.integer(j$lo + floor(stats::runif(length(k)) * (j$hi - j$lo + 1)))] }   # headcount
    # Does the employer offer to anyone? Yes if this worker has or could have the plan, or says so. Then switch only workers with no offer of their own, by size class, to reach
    # the published share; a switch is likelier where the industry's other workers have offers.
    w[, offers := own | says %in% 1]; w[, ind := stats::weighted.mean(offers, wgt), by = .(private, grp, WEMIND)]
    for (g in 1:5) { goal <- ic[measure == "offer_pct"][match(M4A_SIZES[g], size), value] / 100; k <- w[, which(private & sz == g)]; gap <- goal * sum(w$wgt[k]) - sum((w$wgt * w$offers)[k]); up <- gap > 0
      c1 <- k[!w$own[k] & w$offers[k] != up]; c1 <- c1[order(stats::rexp(length(c1)) / (if (up) w$ind[c1] else 1 - w$ind[c1] + 0.01))]; take <- c1[cumsum(w$wgt[c1]) <= abs(gap)]; w[take, offers := up] }
  })
  w[]
}

m4a_firm_draw <- function(w, rho, seed = 10924L, cap = 150L) {
  cell <- w[, paste(private, federal, sz, offers)]; z <- numeric(nrow(w)); i <- j <- vector("list", 0)
  p3_with_seed(seed, for (g in unique(cell)) {
    k <- which(cell == g); k <- k[order(w$pay[k], w$pid[k])]; cw <- cumsum(w$wgt[k]); tot <- cw[length(cw)]; z[k] <- stats::qnorm((cw - w$wgt[k] / 2) / tot); r <- rho[w$grp[k[1]]]
    m <- pmin(w$n[k], cap) - 1L; a <- rep(seq_along(k), m); if (!length(a)) next
    mu <- r * z[k] + sqrt(r * (1 - r)) * stats::rnorm(length(k)); u <- stats::pnorm(mu[a] + sqrt(1 - r) * stats::rnorm(length(a))); i[[g]] <- k[a]; j[[g]] <- k[pmin(findInterval(u * tot, cw) + 1L, length(k))]
  })
  i <- unlist(i, use.names = FALSE); list(i = i, j = unlist(j, use.names = FALSE), m = tabulate(i, nrow(w)) + 1L)
}
m4a_firm_mean <- function(f, v) { s <- numeric(length(f$m)); t <- rowsum(v[f$j], f$i); s[as.integer(rownames(t))] <- t[, 1]; (s + v) / f$m }

# Share of the variance of log pay that lies between firms (firms of 50 or more, private), by size group.
m4a_between <- function(w, f) { z <- log(w$pay); m1 <- m4a_firm_mean(f, z); m2 <- m4a_firm_mean(f, z^2); sapply(2:3, function(g) { k <- which(w$private & w$grp == g); wt <- w$wgt[k]; mm <- stats::weighted.mean(m1[k], wt); stats::weighted.mean((m1[k] - mm)^2, wt) / (stats::weighted.mean(m2[k], wt) - mm^2) }) }
# Under 100 workers: matches the low-wage establishment share. 100 or more: "firm" matches the between-firm share of the variance of log earnings, 41% (Song et al., "Firming Up Inequality", 2007 to
# 2013, men 20 to 60, NBER conference draft Table 2), because the 8% is charged on whole firms and big firms have many locations; "establishment" matches the low-wage establishment share there too (strong clustering).
m4a_firm_rho <- function(w, large = c("firm", "establishment"), seed = 10924L, tg = m4a_firm_targets(), between = 0.41) {
  large <- match.arg(large); ic <- tg$ic[measure == "employees"]; goal <- sapply(1:3, function(g) { s <- M4A_SIZES[M4A_GROUP == g]; ic[scope == "low_wage_half" & size %in% s, sum(value)] / ic[scope == "all" & size %in% s, sum(value)] })
  if (large == "firm") goal[2:3] <- between
  at <- function(r) { f <- m4a_firm_draw(w, r, seed); h <- m4a_firm_mean(f, w$low * 1) >= 0.5; v <- sapply(1:3, function(g) { k <- w$private & w$grp == g; stats::weighted.mean(h[k], w$wgt[k]) }); if (large == "firm") v[2:3] <- m4a_between(w, f); v }
  lo <- rep(0.02, 3); hi <- rep(0.95, 3); for (it in 1:9) { mid <- (lo + hi) / 2; v <- at(mid); up <- v < goal; lo[up] <- mid[up]; hi[!up] <- mid[!up] }
  list(rho = (lo + hi) / 2, goal = goal, got = at((lo + hi) / 2))
}

# =============================================================================
# STAGE 5: employers decide, then workers choose again. A firm compares what it would spend on coverage with 8% of its payroll (large) or nothing (small). Large = 100 or
# more workers and payroll above $2M (the approved reading). These are cost rules, not predictions. NOT A SCORE.
# =============================================================================
# Whose job an employer plan comes from: the person's own, else a spouse's or parent's, else someone else's in the household. NA = outside the household or unknown.
m4a_policyholder <- function(p) { own <- p$pid[p$cov_esi_own %in% 1]; hit <- function(v) ifelse(v %in% own, v, NA_real_); o <- p[cov_esi_own %in% 1][order(-wgt)][!duplicated(PH_SEQ)]; data.table::fcoalesce(hit(p$pid), hit(p$spouse_pid), hit(p$par1_pid), hit(p$par2_pid), ifelse(p$cov_esi_out %in% 1, NA_real_, as.numeric(o$pid[match(p$PH_SEQ, o$PH_SEQ)]))) }

# Employer plan premiums by worker in the solved state: total premium (tot), worker share (ee) and contributions sent to the public plan (sent). $ per worker, 2026.
m4a_worker_spend <- function(K, s, ch) {
  z <- function(v) ifelse(is.na(v), 0, v); hu <- K$F$fam$hiu; sd <- K$S$d; kp <- s$B$E$kp; cut <- function(e, t) pmin(z(e) * kp, (1 - ch$min_share) * z(t) * kp); two <- m4a_two(K$prm, ch); all <- hu$n_mod + cm_esi_held(hu); q <- s$Q$fQ; real <- !(hu$offer_imputed %in% TRUE)
  one <- function(k, pid, qf, qs, W, on, n1 = 1, stay = 0) { pr <- function(item, n) m4a_price(hu, item, k, n, two); t1 <- pr("tot", n1); e1 <- pr("ee", n1); t2 <- pr("tot", all); e2 <- pr("ee", all); t0 <- pr("tot", pmax(cm_esi_held(hu), 1)); e0 <- pr("ee", pmax(cm_esi_held(hu), 1))
    data.table::data.table(pid = pid, tot = (qf * t2 + qs * t1 + stay * t0) * kp, ee = qf * cut(e2, t2) + qs * cut(e1, t1) + stay * cut(e0, t0), sent = rowSums(q * W))[on] }
  a <- rbind(one(1, hu$pid1, q[, "EF1"], q[, "S1"] + q[, "S12"], s$B$con$w1, hu$offer1 & real), one(2, hu$pid2, q[, "EF2"], q[, "S2"] + q[, "S12"], s$B$con$w2, hu$offer2),
             one(1, hu$held_pid1, q[, "EF1"], q[, "S1"] + q[, "S12"], s$B$con$w1, hu$offer1 & cm_held_holder(hu), cm_esi_self_lives(hu), pmax(1 - q[, "EF1"] - q[, "S1"] - q[, "S12"], 0)),   # someone held constant keeps the plan whoever here joins it
             data.table::data.table(pid = sd$pid, tot = s$Q$sQ[, "ESI"] * z(sd$esi_tot_s) * kp, ee = s$Q$sQ[, "ESI"] * cut(sd$esi_ee_s, sd$esi_tot_s), sent = s$Q$sQ[, "PUB"] * s$B$E$cs)[sd$elig_esi])
  if (anyDuplicated(a$pid)) stop("m4a_worker_spend: a worker appears twice.", call. = FALSE); a
}

# People, plan accounts and choices once the employers in `drop` (worker ids) have stopped offering. Everyone those plans covered goes to the public plan or a spouse's plan.
# holder: whose job each held-constant person's plan comes from. large: worker ids at firms that count as large. ext: contribution by worker id for full-time workers with no offer today.
m4a_after_drop <- function(bc, x, y, cfg, drop, large, w, holder, ext = NULL) {
  y2 <- data.table::copy(y); mv <- which(y2$held & y2$ESI > 0 & holder$job[match(y2$pid, holder$pid)] %in% drop); y2[mv, `:=`(PUB = PUB + ESI, ESI = 0)]
  Z <- m4a_setup2(bc, x, y2); K <- m4a_choice_setup(bc, Z, cfg); hu <- data.table::copy(K$F$fam$hiu); sm <- function(pid, old) ifelse(pid %in% w$pid, !(pid %in% large), old); K$small1 <- sm(hu$pid1, K$small1); K$small2 <- sm(hu$pid2, K$small2); K$small_s <- sm(K$S$d$pid, K$small_s)
  src <- ifelse(cm_held_holder(hu), hu$held_pid1, ifelse(hu$offer_imputed %in% TRUE, holder$job[match(K$F$fam$mem$pid[match(seq_len(nrow(hu)), K$F$fam$mem$h)], holder$pid)], hu$pid1)); d1 <- hu$offer1 & src %in% drop; d2 <- hu$offer2 & hu$pid2 %in% drop      # an imputed offer ends with the job it stands for
  K$A[d1, c("EF1", "S1", "S12")] <- FALSE; K$A[d2, c("EF2", "S2", "S12")] <- FALSE; hu[d1, offer1 := FALSE]; hu[d2, offer2 := FALSE]; hc <- bc$F$fam$held_constant; hc <- hc[holder$job[match(pid, holder$pid)] %in% drop & ((cov_esi_adj == 1 & !(NOW_OWNGRP %in% 1) & !(cov_esi_out %in% 1)) | pid %in% hu$held_pid1), .N, by = hiu_id]; gone_h <- hc$N[match(hu$hiu_id, hc$hiu_id)]; hu[, n_hc_on_plan := pmax(n_hc_on_plan - ifelse(is.na(gone_h), 0, gone_h), 0)]   # they no longer count toward the price of a plan still offered
  K$F$fam$hiu <- hu
  # A worker who loses an offer can still be covered on the spouse's: with one offer left, "only the offer holder" is the single plan and everyone else is on the public plan.
  sd <- data.table::copy(K$S$d); sd[pid %in% drop, elig_esi := FALSE]; K$S$d <- sd; if (!is.null(ext)) { K$ext <- ext[match(Z$d$pid, ext$pid)]$amount; K$ext[is.na(K$ext)] <- 0 }
  # Some of the people moved have someone else at home who still has an offer. They might have joined that plan, which isn't modeled; the count is reported.
  other <- unique(bc$F$fam$hiu$hiu_id[hu$offer1 | hu$offer2]); alt <- mv[Z$d$hiu_id[match(y$pid[mv], Z$d$pid)] %in% other]
  list(Z = Z, K = K, y = y2, moved_held = y$pid[mv], moved_alt_m = sum(y$ESI[alt]) / 1e6)
}

# Workers the choice model doesn't cover (held constant, 65 and over): KFF averages by firm size in 2026 dollars, with the same two-person ratios as everyone else.
# lives: how many people in the household get coverage from this worker's job (missing or one with a family plan = family price).
m4a_outside <- function(w, ch, prm) {
  m <- cm_esi_means(cm_esi_kff_table(prm)); two <- m4a_two(prm, ch); g <- prm$esi_contrib_growth_2026; g <- if (is.null(g)) c(single = prm$esi_prem_growth_2026, family = prm$esi_prem_growth_2026) else g
  at <- function(tr, v) m[tier == tr][[v]][match(ifelse(w$grp == 1, "Small", "Large"), m[tier == tr]$firm_class)] * (if (v == "total") prm$esi_prem_growth_2026 else g[[tr]]); pair <- if (is.null(w$lives)) FALSE else w$lives %in% 2; fam <- w$fam %in% TRUE
  data.table::data.table(tot = ifelse(fam, at("family", "total") * ifelse(pair, two[["tot"]], 1), at("single", "total")), ee = ifelse(fam, at("family", "worker") * ifelse(pair, two[["ee"]], 1), at("single", "worker")))
}

# Worker-level spending on coverage: today (before) and in the solved state. $ per worker, 2026. Includes people the model holds constant and workers 65 and over, at KFF averages.
m4a_firm_spend <- function(w, st, s, ch, prm, drop) {
  kp <- s$B$E$kp; a <- m4a_worker_spend(st$K, s, ch); u <- data.table::copy(w)[, .(pid, grp, cov, own, fam, pay)]; j <- match(u$pid, a$pid); o <- m4a_outside(w, ch, prm); tot <- o$tot; ee <- o$ee
  on <- s$Z$d$PUB / s$Z$d$w; on <- on[match(u$pid, s$Z$d$pid)]; on[is.na(on)] <- 0; ex <- if (is.null(st$K$ext)) 0 else { e <- st$K$ext[match(u$pid, st$Z$d$pid)]; ifelse(is.na(e), 0, e) * on }
  held <- is.na(j) & u$cov & !(u$pid %in% drop); z <- function(v) ifelse(is.na(v), 0, v)
  u[, `:=`(prem = z(a$tot[j]) + ifelse(held, tot * kp, 0), ee = z(a$ee[j]) + ifelse(held, pmin(ee, (1 - ch$min_share) * tot) * kp, 0), sent = z(a$sent[j]) + ex)][, employer := prem - ee + sent][]
}

# Premiums today by worker, from the locked model's baseline choices, in the same units as m4a_firm_spend(): total employer plan premium and the worker's share.
m4a_spend_today <- function(w, K0, bc, ch, prm) {
  hu <- bc$F$fam$hiu; q <- bc$base_eval$fP; g <- function(k) rowSums(q[, intersect(k, colnames(q)), drop = FALSE]); z <- function(v) ifelse(is.na(v), 0, v); two <- m4a_two(prm, ch); held <- cm_esi_held(hu); real <- !(hu$offer_imputed %in% TRUE); sd <- bc$S$d
  one <- function(k, on, pid = hu[[paste0("pid", k)]], keeps = FALSE) { v <- function(item) { pr <- function(n) m4a_price(hu, item, k, n, two); a1 <- pr(if (k == 1) cm_esi_self_lives(hu) else 1); full <- pr(hu$n_mod + held); part <- pr(hu$n_off + held)   # part: some members have Medicaid, so the plan covers n_off people
      g(paste0(c("EF", "ECD"), k)) * full + g(paste0("EPO", k)) * part + g(c(paste0("S", k), paste0("SPO", k), paste0("SM", k, c("B", "S", "G")), "S12", "SPO12")) * a1 +
        (if (keeps) pmax(1 - g(c(paste0(c("EF", "ECD", "EPO", "S", "SPO"), k), paste0("SM", k, c("B", "S", "G")), "S12", "SPO12")), 0) * pr(pmax(held, 1)) else 0) }   # keeps: a holder held constant has the plan whoever here joins it
    data.table::data.table(pid = pid, tot = v("tot"), ee = v("ee"))[on] }
  a <- rbind(one(1, hu$offer1 & real), one(2, hu$offer2), one(1, hu$offer1 & cm_held_holder(hu), hu$held_pid1, TRUE), data.table::data.table(pid = sd$pid, tot = bc$base_eval$sP[, "ESI"] * z(sd$esi_tot_s), ee = bc$base_eval$sP[, "ESI"] * z(sd$esi_ee_s))[sd$elig_esi]); o <- m4a_outside(w, ch, prm)
  j <- match(w$pid, a$pid); pick <- function(col) ifelse(is.na(j), ifelse(w$cov, o[[col]], 0), a[[col]][j]); data.table::data.table(tot = pick("tot"), ee = pick("ee"))
}

# Which workers' firms stop offering. need: least saving, as a share of what the firm spends on coverage. small_drop: whether small firms follow the same rule (they pay nothing if they stop).
m4a_drop_rule <- function(w, f, cost, need, rate = 0.08, public_drop = FALSE) {
  C <- m4a_firm_mean(f, cost); P <- m4a_firm_mean(f, w$pay) * rate * w$is_large; save <- ifelse(C > 0, (C - P) / C, 0); drop <- w$offers & (w$private | (public_drop & !w$federal)) & is.finite(save) & save > need; list(drop = drop, save = save, cost = C, charge = P)
}

# Federal income and payroll tax, both sides, on compensation that moves between untaxed coverage and wages. er: what the employer stops spending (negative = spends more), with total
# compensation fixed; ee: pretax worker premiums that end. One signed change in wages against one Social Security cap. Same rates and rule as ledger_esi_tax_prorated() in the locked ledger.
# ended: the worker's plan is dropped, so its whole cost, both shares, becomes pay with the employer's total cost fixed (dr in ledger_esi_tax_prorated()).
m4a_wage_tax <- function(er, ee, mtr, wages, ended = FALSE) {
  ss <- LEDGER_OASDI_RATE; hi <- LEDGER_HI_RATE; cap <- LEDGER_OASDI_CAP_2026; w0 <- pmax(wages, 0); in_mtr <- ss * pmin(pmax((LEDGER_PE_OASDI_CAP_2025 - w0) / LEDGER_PE_MTR_STEP, 0), 1)
  rate <- ifelse(is.na(mtr), hi, pmin(pmax(mtr, LEDGER_MTR_CLIP[1]), LEDGER_MTR_CLIP[2]) - in_mtr) + hi                          # everything but Social Security
  a <- pmax(w0 + ee * !ended, 0); er <- er + ee * ended; g <- a * (1 + hi) + ss * pmin(a, cap) + er; top <- cap * (1 + hi + ss); w1 <- pmax(ifelse(g <= top, g / (1 + hi + ss), cap + (g - top) / (1 + hi)), 0)   # wages that keep the employer's total cost fixed
  rate * (w1 - w0) + 2 * ss * (pmin(w1, cap) - pmin(w0, cap))
}
