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
