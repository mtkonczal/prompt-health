# =============================================================================
# 29_pl119_switches.R   (PROMPT; Step 6 group G2: P.L. 119-21 reversal switches)
# Design: docs/research/designs/step6_policy_modules_design.md (Debate 2; flags 3, 4, 8). Registration:
# docs/research/preregistrations/pl119_reversal_score_decisions.md (and its dated addenda) and _expectations.md.
#
# Modifiers in the 17_switches.R contract: function(p) -> p on a COPY of the person table, with attr "describe" returning COUNTS of
# affected people only (no coverage outcome is computed here). All are default off: nothing in this file runs unless a caller builds a
# modifier and passes it to score_policy() / build_scenario_state(). 17_switches.R (p3_switch_b, p3_compose) is NOT edited: the frozen
# D81 work-requirement forecasts depend on it.
#
#   p3_switch_redeterm()      sec. 71107 six-month redeterminations: a churn draw of applicable adults loses Medicaid; procedural losers
#                             are barred from the credit (central) or credit-eligible (sensitivity); ineligible losers follow the usual rules.
#   p3_switch_state_fiscal()  sec. 71115 provider-tax limits: fed_cut_share is in PEOPLE (millions), CBO's 2.4M Medicaid loss at 0% backfill,
#                             scaled linearly by (1 - backfill_share). Reported only.
#   p3_switch_71301()         sec. 71301 credit bar as a modifier (wraps R/27_pl119_ptc_bar.R), for the MKT and ALL compositions.
#   p3_pl119_71302()          REPEAL of sec. 71302 (the model base already has it in force; see below): lawfully present people below 100%
#                             FPL who are Medicaid-ineligible only because of status become credit "reporters".
#   p3_pl119_compose()        first-cause-precedence composer for the ALL and MKT arms.
#
# NOT here (Wave 2, serial): sec. 71303 (pl119_71303_cost) and 71304 (pl119_71304_friction) frictions need R/04_utility.R and
# R/08_family_utility.R; the provisions in proj_inputs() (R/13_projection.R); run_projection.R columns. Both params stay 0 and are read
# nowhere in this file. A modifier cannot carry a utility friction: STOP here and build those in Wave 2.
# =============================================================================

# Weighted draw: shuffle `pool` (row indices) with a fixed seed, then take the leading rows whose cumulative weight is closest to
# `target` (persons). Unlike p3_switch_b's draw, a target of 0 takes no rows.
p3_pl119_draw <- function(w, pool, target, seed) {
  if (!length(pool) || target <= 0) return(integer(0))
  ord <- pool[p3_with_seed(seed, sample.int(length(pool)))]
  k <- which.min(abs(c(0, cumsum(w[ord])) - target)) - 1L
  ord[seq_len(k)]
}
# Leading rows of an already shuffled vector whose cumulative weight is closest to share x its total (0 = none, 1 = all).
p3_pl119_split <- function(w, rows, share) {
  if (!length(rows)) return(integer(0))
  k <- which.min(abs(c(0, cumsum(w[rows])) - share * sum(w[rows]))) - 1L
  rows[seq_len(k)]
}
p3_pl119_pool <- function(p, adult_i, pool) {
  keep <- !p3_held_dual(p)[adult_i]                                     # held-constant Medicaid+ESI duals cannot move: never drawn
  if (pool == "enrolled") keep <- keep & p$cov_medicaid_adj[adult_i] %in% 1
  adult_i[keep]
}

# ---- sec. 71107: six-month redeterminations ---------------------------------------------------------------------------------
# churn_rate: share of the pool's weighted mass that loses coverage (CBO 61837: 10%); procedural_share: share of the losers who are
# procedural (CBO: 70%; still Medicaid-eligible in truth), the rest (30%) are ineligible at redetermination. Both groups lose the model's
# eligibility flags (rules and hisim, so rules implies hisim). procedural_ptc = "barred" (central; IRC 36B(c)(2)(B): a person eligible for
# Medicaid cannot take the credit) sets ptc_barred on procedural losers; "eligible" (sensitivity) leaves them credit-eligible. Ineligible
# losers are never barred. Pool: applicable adults (p3_applicable_adult, as Switch B; the sec. 71107 population is the expansion group and
# its 1115 equivalents) in the state set, minus held-constant duals; pool = "enrolled" (default; CBO's 10% is of enrollees) also requires
# cov_medicaid_adj == 1. The headcount is not scaled to CBO's 2034 population (reported, not graded).
p3_switch_redeterm <- function(churn_rate = 0.10, procedural_share = 0.70, procedural_ptc = c("barred", "eligible"), states = "all_adult_group",
                               pool = c("enrolled", "eligible"), seed = 20261212L) {
  procedural_ptc <- match.arg(procedural_ptc); pool <- match.arg(pool); force(states); force(seed)
  if (!(is.numeric(churn_rate) && length(churn_rate) == 1 && is.finite(churn_rate) && churn_rate >= 0 && churn_rate <= 1)) stop("churn_rate must be a number in [0, 1].", call. = FALSE)
  if (!(is.numeric(procedural_share) && length(procedural_share) == 1 && is.finite(procedural_share) && procedural_share >= 0 && procedural_share <= 1)) stop("procedural_share must be a number in [0, 1].", call. = FALSE)
  select <- function(p) {
    fips <- p3_resolve_states(p, states, p3_applicable_adult, "all_adult_group")
    pool_i <- p3_pl119_pool(p, which(p3_applicable_adult(p) & p$GESTFIPS %in% fips), pool)
    target <- churn_rate * sum(p$wgt[pool_i])
    lost <- p3_pl119_draw(p$wgt, pool_i, target, seed)                 # in shuffled order, so the split below is random too
    proc <- p3_pl119_split(p$wgt, lost, procedural_share)
    list(states = fips, pool = pool_i, lost = lost, procedural = proc, ineligible = setdiff(lost, proc), target_m = target / 1e6)
  }
  f <- function(p) {
    sel <- select(p)
    if (!"ptc_barred" %in% names(p)) p[, ptc_barred := FALSE]
    if (length(sel$lost)) p[sel$lost, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
    if (procedural_ptc == "barred" && length(sel$procedural)) p[sel$procedural, ptc_barred := TRUE]
    p
  }
  attr(f, "describe") <- function(p) {
    sel <- select(p); fips <- p3_state_fips()
    list(switch = "RD", provision = "71107", states_fips = sel$states, states = names(fips)[match(sel$states, fips)], n_states = length(sel$states),
         churn_rate = churn_rate, procedural_share = procedural_share, procedural_ptc = procedural_ptc, pool = pool, seed = seed,
         pool_rows = length(sel$pool), pool_persons_m = p3_wsum_m(p, sel$pool), target_m = sel$target_m,
         lost_rows = length(sel$lost), lost_persons_m = p3_wsum_m(p, sel$lost),
         procedural_rows = length(sel$procedural), procedural_persons_m = p3_wsum_m(p, sel$procedural),
         ineligible_rows = length(sel$ineligible), ineligible_persons_m = p3_wsum_m(p, sel$ineligible),
         barred_rows = if (procedural_ptc == "barred") length(sel$procedural) else 0L,
         note = "counts of affected people only; held-constant duals are excluded from the pool; the headcount is not scaled to CBO")
  }
  f
}

# ---- sec. 71115: provider-tax limits (state fiscal response) ------------------------------------------------------------------
# fed_cut_share is defined in PEOPLE (flag 4): millions of people who lose Medicaid when states backfill none of the federal cut, CBO 61837's
# 2.4M. The loss at backfill b is fed_cut_share x (1 - b) (linear: 1.2M at the central 50%, 0.6M at 75%). The 2.4M is itself the eligibility
# response, so elig_cut_share / rate_cut_share (30 / 70, the split of the state response between eligibility and provider-rate cuts) are
# validated and REPORTED, not multiplied into the count (that would count the split twice). Rate cuts change no eligibility in the model.
# Losers: a fixed-seed weighted draw of expansion adults (p3_expansion_adult) in the expansion states, minus held-constant duals,
# enrolled by default (CBO's 2.4M is an enrollment loss). Their eligibility truly ends, so they are NOT barred from the credit.
# Reported only (with CBO's 1.3M other coverage beside it): the count is set by a CBO parameter.
p3_switch_state_fiscal <- function(fed_cut_share = 2.4, backfill_share = 0.5, elig_cut_share = 0.30, rate_cut_share = 0.70, states = "all_expansion",
                                   pool = c("enrolled", "eligible"), seed = 20261213L) {
  pool <- match.arg(pool); force(states); force(seed)
  num1 <- function(x) is.numeric(x) && length(x) == 1 && is.finite(x)
  if (!(num1(fed_cut_share) && fed_cut_share >= 0)) stop("fed_cut_share must be a number >= 0 (millions of people losing Medicaid at 0% backfill).", call. = FALSE)
  if (!(num1(backfill_share) && backfill_share >= 0 && backfill_share <= 1)) stop("backfill_share must be a number in [0, 1].", call. = FALSE)
  if (!(num1(elig_cut_share) && num1(rate_cut_share) && elig_cut_share >= 0 && rate_cut_share >= 0 && isTRUE(all.equal(elig_cut_share + rate_cut_share, 1))))
    stop("elig_cut_share and rate_cut_share must be in [0, 1] and sum to 1.", call. = FALSE)
  lose_m <- fed_cut_share * (1 - backfill_share)
  select <- function(p) {
    fips <- p3_resolve_states(p, states, p3_expansion_adult, "all_expansion")
    pool_i <- p3_pl119_pool(p, which(p3_expansion_adult(p) & p$GESTFIPS %in% fips), pool)
    if (lose_m * 1e6 > sum(p$wgt[pool_i])) stop(sprintf("p3_switch_state_fiscal: the loss (%.2fM) exceeds the pool (%.2fM).", lose_m, sum(p$wgt[pool_i]) / 1e6), call. = FALSE)
    list(states = fips, pool = pool_i, lost = p3_pl119_draw(p$wgt, pool_i, lose_m * 1e6, seed))
  }
  f <- function(p) {
    sel <- select(p)
    if (length(sel$lost)) p[sel$lost, `:=`(medicaid_chip_elig_rules = FALSE, medicaid_chip_elig_hisim = FALSE)]
    p
  }
  attr(f, "describe") <- function(p) {
    sel <- select(p); fips <- p3_state_fips()
    list(switch = "PT", provision = "71115", states_fips = sel$states, states = names(fips)[match(sel$states, fips)], n_states = length(sel$states),
         fed_cut_share_people_m = fed_cut_share, backfill_share = backfill_share, target_m = lose_m,
         elig_cut_share = elig_cut_share, rate_cut_share = rate_cut_share, pool = pool, seed = seed,
         pool_rows = length(sel$pool), pool_persons_m = p3_wsum_m(p, sel$pool),
         lost_rows = length(sel$lost), lost_persons_m = p3_wsum_m(p, sel$lost),
         note = "counts of affected people only; reported, not graded; CBO's 1.3M other coverage is reported beside it")
  }
  f
}

# ---- sec. 71301: the credit bar as a modifier ---------------------------------------------------------------------------------
p3_switch_71301 <- function(prm, seed = 71301L) {
  force(prm); force(seed)
  f <- function(p) cm_apply_ptc_bar_71301(p, cm_ptc_bar_71301(p, prm, seed))
  attr(f, "describe") <- function(p) {
    bar <- cm_ptc_bar_71301(p, prm, seed); i <- which(bar)
    list(switch = "71301", provision = "71301", barred_rows = length(i), barred_persons_m = p3_wsum_m(p, i), note = "counts of barred people only")
  }
  f
}

# ---- sec. 71302: repeal (lawfully present below 100% FPL) ---------------------------------------------------------------------
# DIRECTION. The model base already has sec. 71302 in force: the credit's income test is projected FPL >= 100 (R/03_singles_data.R:100,
# R/07_family_data.R:182 to 185) and every CMS reporter has projected FPL >= 100. So this modifier is the REPEAL: it restores the credit
# (IRC 36B(c)(1)(B) before P.L. 119-21) to lawfully present people below 100% FPL who are Medicaid-ineligible only because of status.
# It belongs in the scenario of a 71302 reversal, never in the reference.
#
# TARGET (persons). Lawful noncitizens (lawful_present, PRCITSHP 5), age <= 64, with a PolicyEngine Medicaid category (pe_medicaid_category
# != "NONE") but pe_medicaid_eligible FALSE: in the 2026 file no citizen has a category without eligibility, so this is the status test
# (the 5-year bar) and excludes the coverage gap of non-expansion states, where a citizen would also be ineligible. Also: not eligible on
# the model's rules or flag (medicaid_chip_elig_rules and _hisim FALSE) and credit income below 100% FPL (fpl_proj_mkt if present, else
# pe_aca_magi_fpl_pct).
#
# ROUTE (flag 3, verified in code). The person file has no ptc_reporter column: project_ptc_income() (R/03_singles_data.R:74 to 79)
# DERIVES ptc_reporter from lawful_present, fpl_proj_mkt and mkt_sub_adj when prm$mkt_proj_income (L: TRUE), and build_families() takes
# the HIU's fpl_proj_mkt from its first member with a value and mkt_sub_adj = any() (R/07_family_data.R:95 to 102). So the modifier sets
# mkt_sub_adj = TRUE and, where fpl_proj_mkt is NA, fpl_proj_mkt = the unit's own credit FPL (the single's, or the HIU head's), which
# leaves fpl_proj, magi_proj and the shifter cells (fpl_band) unchanged. ptc_reporter = TRUE then admits them through
# cm_single_ptc_base_elig() (03:100) and the family rep_ok (07:182); ptc_barred still overrides both, so 71301-barred people stay barred.
# The applicable percentage below 100% FPL is the schedule's bottom (applicable_pct(), rule = 2), on actual income.
#
# UNIT RULES (each exclusion counted in describe):
#  - offer units: the reporter route also skips the employer-offer firewall, which sec. 71302 does not. Units (HIUs) with any member who
#    holds or could take ESI (NOW_OWNGRP 1, ESICOULD 1 or cov_esi_adj 1) are excluded when exclude_offer_units = TRUE (default);
#  - families with a real CMS projected income (any non-held member with fpl_proj_mkt) are skipped (precedence guard, as T3a);
#  - families whose head (the first non-held member in build_families() order) has FPL >= 100 already pass the HIU income test: not binding.
# REFUSED: prm$family_glitch == "2" (rep_ok is FALSE for every HIU, so the family route is blocked: flag 7 moves sec. 71302 to 03_/07_
# edits in Wave 2), prm$mkt_proj_income FALSE (the NOW_MRKS route would clamp fpl_proj to 100 and move shifter cells), and
# prm$ptc_reporters_eligible FALSE.
# FAST PATH. build_scenario_state() (R/16_scenario.R:269) returns the base state when no column in p2_elig_cols changed, and mkt_sub_adj /
# fpl_proj_mkt are not in that list: a score with this modifier ALONE must set scenario_spec force_full = TRUE (attr "needs_force_full").
# The family "changed_only" coverage set (chg_h, 16_scenario.R:348) also misses HIUs changed only through this route.
# TODO (Wave 2, serial edits to 16_scenario.R, not made here): score_policy() should stop when a modifier with needs_force_full = TRUE
# arrives without force_full = TRUE, and chg_h should include families changed only through mkt_sub_adj / fpl_proj_mkt.
p3_pl119_71302 <- function(prm, exclude_offer_units = TRUE) {
  if (identical(prm$family_glitch, "2")) stop("p3_pl119_71302: family_glitch = \"2\" zeroes the family reporter override (R/07_family_data.R:182); sec. 71302 needs the 03_/07_ route (Wave 2, design flag 7).", call. = FALSE)
  if (!isTRUE(prm$mkt_proj_income)) stop("p3_pl119_71302: needs mkt_proj_income = TRUE (the NOW_MRKS reporter route clamps fpl_proj to 100% FPL and moves shifter cells).", call. = FALSE)
  if (!isTRUE(prm$ptc_reporters_eligible)) stop("p3_pl119_71302: needs ptc_reporters_eligible = TRUE (the reporter route).", call. = FALSE)
  if (!(is.logical(exclude_offer_units) && length(exclude_offer_units) == 1 && !is.na(exclude_offer_units))) stop("exclude_offer_units must be TRUE or FALSE.", call. = FALSE)
  need <- c("pid", "hiu_id", "hiu_size", "hiu_member_type", "A_AGE", "wgt", "lawful_present", "PRCITSHP", "pe_medicaid_category", "pe_medicaid_eligible",
            "medicaid_chip_elig_rules", "medicaid_chip_elig_hisim", "pe_aca_magi_fpl_pct", "fpl_proj_mkt", "mkt_sub_adj", "NOW_OWNGRP", "ESICOULD", "cov_esi_adj",
            "cov_medicare_adj", "cov_other_adj", "cov_esi_out", "cov_medicaid_adj")
  select <- function(p) {
    miss <- setdiff(need, names(p)); if (length(miss)) stop("p3_pl119_71302: person file lacks ", paste(miss, collapse = ", "), call. = FALSE)
    n <- nrow(p)
    fc <- data.table::fifelse(is.na(p$fpl_proj_mkt), p$pe_aca_magi_fpl_pct, p$fpl_proj_mkt)
    person <- p$lawful_present %in% TRUE & p$PRCITSHP %in% 5 & !(p$pe_medicaid_category %in% c("NONE", NA)) & !(p$pe_medicaid_eligible %in% TRUE) &
      !(p$medicaid_chip_elig_rules %in% TRUE) & !(p$medicaid_chip_elig_hisim %in% TRUE) & p$A_AGE <= 64 & !is.na(fc) & fc < 100 &
      !(p$mkt_sub_adj %in% TRUE & !is.na(p$fpl_proj_mkt))
    single <- p$hiu_size == 1
    fam_held <- !single & fm_member_held_constant(p)                    # family members build_families() holds constant (not in mem)
    # family head = first non-held member in build_families() order (hiu_id, hiu_member_type, -A_AGE, pid)
    fm <- which(!single & !fam_held)
    o <- fm[order(p$hiu_id[fm], p$hiu_member_type[fm], -p$A_AGE[fm], p$pid[fm])]
    heads <- o[!duplicated(p$hiu_id[o])]
    head_fpl <- p$pe_aca_magi_fpl_pct[heads][match(p$hiu_id, p$hiu_id[heads])]
    real_hiu <- unique(p$hiu_id[fm[!is.na(p$fpl_proj_mkt[fm])]])
    offer_hiu <- unique(p$hiu_id[p$NOW_OWNGRP %in% 1 | p$ESICOULD %in% 1 | p$cov_esi_adj %in% 1])
    cand <- which(person & (single | !fam_held))
    x_offer <- if (exclude_offer_units) cand[p$hiu_id[cand] %in% offer_hiu] else integer(0)
    c1 <- setdiff(cand, x_offer)
    x_real <- c1[!single[c1] & p$hiu_id[c1] %in% real_hiu]
    c2 <- setdiff(c1, x_real)
    x_head <- c2[!single[c2] & !((head_fpl[c2] < 100) %in% TRUE)]
    tgt <- setdiff(c2, x_head)
    list(person = which(person), held = which(person & fam_held), x_offer = x_offer, x_real = x_real, x_head = x_head, target = tgt,
         set_fpl = tgt[is.na(p$fpl_proj_mkt[tgt])], fpl_value = data.table::fifelse(single, p$pe_aca_magi_fpl_pct, head_fpl))
  }
  f <- function(p) {
    sel <- select(p)
    if (length(sel$set_fpl)) data.table::set(p, i = sel$set_fpl, j = "fpl_proj_mkt", value = as.numeric(sel$fpl_value[sel$set_fpl]))
    if (length(sel$target)) data.table::set(p, i = sel$target, j = "mkt_sub_adj", value = TRUE)
    p
  }
  attr(f, "describe") <- function(p) {
    sel <- select(p); bar <- if ("ptc_barred" %in% names(p)) p$ptc_barred %in% TRUE else rep(FALSE, nrow(p))
    list(switch = "71302", provision = "71302", direction = "repeal", exclude_offer_units = exclude_offer_units,
         status_ineligible_lt100_rows = length(sel$person), status_ineligible_lt100_m = p3_wsum_m(p, sel$person),
         held_constant_family_rows = length(sel$held), held_constant_family_m = p3_wsum_m(p, sel$held),
         excluded_offer_rows = length(sel$x_offer), excluded_offer_m = p3_wsum_m(p, sel$x_offer),
         excluded_real_proj_income_rows = length(sel$x_real), excluded_real_proj_income_m = p3_wsum_m(p, sel$x_real),
         not_binding_head_fpl_rows = length(sel$x_head), not_binding_head_fpl_m = p3_wsum_m(p, sel$x_head),
         target_rows = length(sel$target), target_m = p3_wsum_m(p, sel$target),
         target_single_rows = sum(p$hiu_size[sel$target] == 1), target_hius = length(unique(p$hiu_id[sel$target[p$hiu_size[sel$target] > 1]])),
         target_ptc_barred_rows = sum(bar[sel$target]), target_ptc_barred_m = p3_wsum_m(p, sel$target[bar[sel$target]]),
         note = "counts of affected people only; ptc_barred (e.g. 71301) still overrides; a score with this modifier alone needs force_full = TRUE")
  }
  attr(f, "needs_force_full") <- TRUE
  attr(f, "direction") <- "repeal"                                      # widens eligibility: scenario only, refused by p3_pl119_compose()
  f
}

# ---- First-cause-precedence composer (flag 8; the ALL and MKT arms) -------------------------------------------------------------
# p3_compose (17_switches.R) stays as is for D81: it applies modifiers in sequence and refuses overlapping state sets. This composer
# instead lets the provisions overlap. Rules:
#  1. Every modifier is evaluated on the SAME input table (its own copy), so each arm's selection, and its own describe() counts, do not
#     depend on the order.
#  2. Cell values: for each tracked column, a row takes the value set by the FIRST modifier in order that changed that cell. The P.L. 119-21
#     modifiers are monotone (Medicaid flags only go FALSE, ptc_barred only TRUE, mkt_sub_adj only TRUE), so the result is the union of
#     their restrictions whatever the order.
#  3. Attribution: each changed row is attributed to the first modifier in order that changed any tracked cell (its first cause). The
#     attributed counts sum to the union (conservation); own minus attributed is the overlap with earlier causes. describe() records the order.
#  4. A modifier may change only the tracked columns (and may add ptc_barred); anything else, or a change of rows or order, is an error.
#     After composition, rules TRUE must imply hisim TRUE on every row (the build_scenario_state() contract).
#  5. The composer builds the REFERENCE (provisions in force), so it accepts only restricting modifiers. A repeal (eligibility-widening)
#     modifier such as p3_pl119_71302() (attr direction = "repeal") is refused, and so is any cell change that widens eligibility (a
#     Medicaid flag FALSE -> TRUE, ptc_barred TRUE -> FALSE, mkt_sub_adj -> TRUE). Repeals belong in the scenario, applied on their own.
# Modifiers are given as named arguments (names label the causes), e.g. p3_pl119_compose(WR = p3_switch_b(), RD = p3_switch_redeterm(),
# PT = p3_switch_state_fiscal(), `71301` = p3_switch_71301(prm)). With no modifiers it is the identity.
P3_PL119_TRACKED <- c("medicaid_chip_elig_rules", "medicaid_chip_elig_hisim", "ptc_barred", "mkt_sub_adj", "fpl_proj_mkt")

p3_pl119_cell_changed <- function(a, b) {
  if (is.numeric(a) || is.numeric(b)) return((is.na(a) != is.na(b)) | (!is.na(a) & !is.na(b) & a != b))
  xor(a %in% TRUE, b %in% TRUE) | xor(is.na(a), is.na(b))
}

p3_pl119_compose <- function(...) {
  mods <- list(...)
  if (length(mods) && (is.null(names(mods)) || any(!nzchar(names(mods))) || anyDuplicated(names(mods)))) stop("p3_pl119_compose: give every modifier a unique name (the cause label).", call. = FALSE)
  for (nm in names(mods)) if (!is.function(mods[[nm]]) || is.null(attr(mods[[nm]], "describe"))) stop("p3_pl119_compose: ", nm, " is not a switch modifier (needs a describe attribute).", call. = FALSE)
  for (nm in names(mods)) if (identical(attr(mods[[nm]], "direction"), "repeal"))
    stop("p3_pl119_compose: ", nm, " is a repeal (it widens eligibility); the composer builds the reference with provisions in force. Apply repeals in the scenario.", call. = FALSE)
  run <- function(p) {
    n <- nrow(p); pid0 <- p$pid
    cols <- intersect(P3_PL119_TRACKED, names(p)); add_bar <- FALSE
    base <- lapply(stats::setNames(cols, cols), function(nm) p[[nm]])
    out <- base; set_by <- lapply(base, function(x) rep(0L, n))        # 0 = no modifier changed the cell yet
    own <- list(); cause <- rep(0L, n)
    for (k in seq_along(mods)) {
      pk <- mods[[k]](data.table::copy(p))
      if (!data.table::is.data.table(pk) || nrow(pk) != n || !identical(pk$pid, pid0)) stop("p3_pl119_compose: ", names(mods)[k], " changed the rows or their order.", call. = FALSE)
      extra <- setdiff(names(pk), names(p))
      if (length(setdiff(extra, "ptc_barred"))) stop("p3_pl119_compose: ", names(mods)[k], " added columns ", paste(setdiff(extra, "ptc_barred"), collapse = ", "), call. = FALSE)
      for (nm in setdiff(names(p), P3_PL119_TRACKED)) if (!identical(p[[nm]], pk[[nm]])) stop("p3_pl119_compose: ", names(mods)[k], " changed an untracked column (", nm, ").", call. = FALSE)
      if ("ptc_barred" %in% extra && !"ptc_barred" %in% names(out)) {
        add_bar <- TRUE; out$ptc_barred <- rep(FALSE, n); base$ptc_barred <- rep(FALSE, n); set_by$ptc_barred <- rep(0L, n)
      }
      chg_any <- rep(FALSE, n)
      for (nm in names(out)) {
        if (!nm %in% names(pk)) next
        ch <- p3_pl119_cell_changed(base[[nm]], pk[[nm]])
        widen <- switch(nm, medicaid_chip_elig_rules = , medicaid_chip_elig_hisim = ch & pk[[nm]] %in% TRUE, ptc_barred = ch & !(pk[[nm]] %in% TRUE),
                        mkt_sub_adj = ch & pk[[nm]] %in% TRUE, rep(FALSE, n))
        if (any(widen)) stop("p3_pl119_compose: ", names(mods)[k], " widens eligibility (", nm, ") on ", sum(widen), " rows; repeals belong in the scenario, not the reference composition.", call. = FALSE)
        first <- ch & set_by[[nm]] == 0L
        out[[nm]][first] <- pk[[nm]][first]; set_by[[nm]][first] <- k
        chg_any <- chg_any | ch
      }
      own[[k]] <- which(chg_any)
      cause[chg_any & cause == 0L] <- k
      rm(pk)
    }
    list(out = out, own = own, cause = cause, add_bar = add_bar)
  }
  f <- function(p) {
    if (!length(mods)) return(p)
    r <- run(p)
    if (r$add_bar) p[, ptc_barred := FALSE]
    for (nm in names(r$out)) if (!identical(p[[nm]], r$out[[nm]])) data.table::set(p, j = nm, value = r$out[[nm]])
    viol <- p$medicaid_chip_elig_rules %in% TRUE & !(p$medicaid_chip_elig_hisim %in% TRUE)
    if (any(viol & r$cause > 0L)) stop(sprintf("p3_pl119_compose: rules TRUE where hisim is FALSE on %d changed rows.", sum(viol & r$cause > 0L)), call. = FALSE)
    p
  }
  attr(f, "describe") <- function(p) {
    arms <- lapply(mods, function(m) attr(m, "describe")(p))
    if (!length(mods)) return(list(switch = "pl119_compose", order = character(0), arms = arms, union_rows = 0L, union_persons_m = 0))
    r <- run(p); nm <- names(mods)
    attributed <- lapply(seq_along(nm), function(k) which(r$cause == k))
    ov <- matrix(0, length(nm), length(nm), dimnames = list(nm, nm))  # persons (millions) changed by both arms
    for (a in seq_along(nm)) for (b in seq_along(nm)) ov[a, b] <- p3_wsum_m(p, intersect(r$own[[a]], r$own[[b]]))
    union_i <- which(r$cause > 0L)
    stopifnot(sum(lengths(attributed)) == length(union_i))           # conservation: every changed row has exactly one first cause
    list(switch = "pl119_compose", rule = "first-cause precedence", order = nm, arms = arms,
         own_rows = stats::setNames(lengths(r$own), nm), own_persons_m = stats::setNames(vapply(r$own, function(i) p3_wsum_m(p, i), 0), nm),
         attributed_rows = stats::setNames(lengths(attributed), nm), attributed_persons_m = stats::setNames(vapply(attributed, function(i) p3_wsum_m(p, i), 0), nm),
         overlap_persons_m = ov, union_rows = length(union_i), union_persons_m = p3_wsum_m(p, union_i),
         note = "counts of affected people only; own = changed by the arm alone; attributed = first cause in this order; sum(attributed) = union")
  }
  attr(f, "needs_force_full") <- any(vapply(mods, function(m) isTRUE(attr(m, "needs_force_full")), NA))
  f
}
