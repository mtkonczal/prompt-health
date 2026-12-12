# =============================================================================
# 30_d88_hold.R   (PROMPT; Step 6 group G1: the D88 hold-at-base sensitivity for the credit extension's arm P)
# Rulings and registration: DECISIONS.md D88; docs/research/preregistrations/eptc_extension_score_decisions.md ("D88 sensitivity" and the
# December 12 addendum on held vs carried lines); design docs/research/designs/step6_policy_modules_design.md (G1, flag 3/5);
# docs/research/designs/d86_family_medicaid_fix_design.md (Addendum: gated vs ungated families).
#
# What it does. A REPORTING-LEVEL override of a finished arm-P score; the model's choices are not re-solved. In families the D87 gate does not
# reach (fm_pub_dominance(), R/08_family_utility.R: no public-eligible child observed enrolled), Medicaid/CHIP-eligible members as D88 counts
# them (mem$pub = medicaid_chip_elig_hisim; children carry 99% of the mass) keep their BASE coverage distribution over UN, MCD, ESI, MKT, OFF
# (and the any_source DUAL memo). Every other member, and every gated family, stays at arm P. The hold is member-level: a family's other
# members keep their arm-P choice, so the held distribution is not an HIU-level alternative distribution.
#
# Lines. HELD (recomputed): the coverage table (families and total scopes; singles are untouched) and the person-priced Medicaid/CHIP
# federal line (ledger_medicaid() pricing, same per-enrollee prices, FMAP, age and dual options as the arm-P ledger). CARRIED from arm P,
# labeled: PTC outlays, revenue reductions and gross; the ESI exclusion offset; any BHP/1332 or other line. Net federal cost = arm-P net
# with the Medicaid/CHIP change swapped, labeled PARTIAL. The PTC and ESI lines are priced per HIU from the family's alternative and cannot follow a
# member-level hold without re-solving choices (prereg addendum); the size of what they miss is reported as memo lines (held members'
# arm-P minus base mass on ESI and MKT).
#
# Contract (R/16_scenario.R, score_policy()): d88_hold_apply(out, base_cal, ss, e, prm) reads the finished score and RETURNS ONLY the
# sensitivity, attached as out$d88; it never alters out's arm-P elements.
# =============================================================================

D88_KINDS <- c("UN", "MCD", "ESI", "MKT", "OFF")

# Expected persons (not millions) of each family member by coverage type at the HIU choice probabilities fP (members x 6):
# esi_priority types UN, MCD, ESI, MKT, OFF (fm_member_type, as F$tc$W and ledger_member_prob) plus DUAL_ESI_MCD (cover "D", as fm_dual_weights).
d88_member_mass <- function(F, fP) {
  mem <- F$fam$mem
  if (!all(fm_alts %in% colnames(fP))) stop("d88_member_mass: fP lacks family alternatives.", call. = FALSE)
  m <- matrix(0, nrow(mem), length(D88_KINDS) + 1L, dimnames = list(NULL, c(D88_KINDS, "DUAL_ESI_MCD")))
  for (a in fm_alts) {
    cv <- fm_member_cover(mem, a); ty <- fm_member_type(a, cv); pr <- mem$wgt * fP[mem$h, a]
    for (k in D88_KINDS) { s <- ty == k; if (any(s)) m[s, k] <- m[s, k] + pr[s] }
    d <- cv == "D"; if (any(d)) m[d, "DUAL_ESI_MCD"] <- m[d, "DUAL_ESI_MCD"] + pr[d]
  }
  m
}

# Gate of the scenario state, per HIU (as fm_pub_dominance and the D87 check script): an HIU with a member observed enrolled (pubdom_m)
# who is still public-eligible.
d88_gated_hiu <- function(F) {
  mem <- F$fam$mem
  c(rowsum(as.numeric(F$pubdom_m & mem$pub), mem$h, reorder = TRUE)) > 0
}

# Held members (logical over the scenario state's members): public-eligible in the scenario AND the base, in an ungated HIU.
d88_held_members <- function(F, Fb) {
  mem <- F$fam$mem; ib <- match(mem$pid, Fb$fam$mem$pid)
  pub_b <- !is.na(ib) & (Fb$fam$mem$pub[ib] %in% TRUE)
  !d88_gated_hiu(F)[mem$h] & (mem$pub %in% TRUE) & pub_b
}

# Per-HIU group change (millions) from replacing held members' arm-P mass by their base mass, in both conventions (layout of p2_family_groups).
d88_hiu_delta <- function(dm, h, H) {
  D <- matrix(0, H, ncol(dm), dimnames = list(NULL, colnames(dm)))
  if (nrow(dm)) { r <- rowsum(dm, h, reorder = TRUE); D[as.integer(rownames(r)), ] <- r }
  D <- D / 1e6
  ep <- D[, D88_KINDS, drop = FALSE]
  as <- ep; as[, "MCD"] <- as[, "MCD"] + D[, "DUAL_ESI_MCD"]; as <- cbind(as, DUAL_ESI_MCD = D[, "DUAL_ESI_MCD"])
  list(esi_priority = ep, any_source = as)
}

# Long table of the per-HIU change in the layout of p2_coverage(): families and total scopes, both FPL definitions, three unit sets, bands + ALL.
d88_delta_table <- function(dl, hu, chg_h) {
  sets <- list(all = rep(TRUE, nrow(hu)), changed_only = chg_h, unchanged_spillover = !chg_h)
  data.table::rbindlist(lapply(names(dl), function(cv) {
    G <- dl[[cv]]
    data.table::rbindlist(lapply(c("fpl", "fpl_cell"), function(def) {
      b0 <- p2_band(if (def == "fpl_cell") hu$fpl_cell else hu$fpl)
      data.table::rbindlist(lapply(names(sets), function(set) {
        mk <- sets[[set]]; b <- b0[mk]; Gm <- G[mk, , drop = FALSE]
        long <- data.table::data.table(band = rep(b, ncol(Gm)), group = rep(colnames(Gm), each = nrow(Gm)), d = as.vector(Gm))
        r <- rbind(long[, .(d = sum(d)), by = .(band, group)], long[, .(band = "ALL", d = sum(d)), by = group], use.names = TRUE)
        fam <- r[, `:=`(scope = "families", fpl_def = def, unit_set = set, convention = cv)]
        rbind(fam, data.table::copy(fam)[, scope := "total"], use.names = TRUE)
      }))
    }))
  }))
}

# Medicaid/CHIP federal line with held members' MCD (and, if priced, dual) probability at base. Same pricing as ledger_medicaid().
d88_medicaid <- function(led_med, Fs, dmcd, ddual, prm) {
  per <- led_med$per_enrollee; ms <- led_med$scen; mb <- led_med$base
  age_r <- if (!is.null(prm$ledger_age_19_25_ratio)) prm$ledger_age_19_25_ratio else NA_real_
  dual_s <- if (!is.null(prm$ledger_dual_cost_share)) prm$ledger_dual_cost_share else 0
  fmap <- if (isTRUE(prm$ledger_state_fmap)) ledger_state_fmap() else NULL
  m <- Fs$fam$mem; gf <- ledger_member_group(m$A_AGE, m$pe_medicaid_group, m$pe_chip_eligible)
  sum_by <- function(w) { r <- tapply(w, gf, sum); r[is.na(r)] <- 0; stats::setNames(as.numeric(r[LEDGER_A1$group]), LEDGER_A1$group) }
  d_persons <- sum_by(dmcd) / 1e6                                    # dmcd: persons (wgt x probability change), held members only
  modeled <- ms$modeled_m + d_persons; persons <- modeled + ms$held_m
  if (is.null(fmap) && is.na(age_r) && identical(as.numeric(dual_s), 0)) {
    fed_B <- persons * per$per_enrollee_fed / 1e3                    # ledger_medicaid() default path, recomputed on the held persons
  } else {
    price_f <- ledger_medicaid_fed_price(gf, m$GESTFIPS, per, fmap); mf <- ledger_age_mult(m$A_AGE, gf, age_r)
    fed_B <- ms$fed_B + sum_by(dmcd * mf * price_f) / 1e9            # persons x dollars -> billions (sum_by here does not divide by 1e6)
    if (dual_s > 0) fed_B <- fed_B + sum_by(ddual * price_f) * dual_s / 1e9
  }
  scen <- list(persons_m = persons, modeled_m = modeled, held_m = ms$held_m, fed_B = fed_B, total_B = sum(fed_B))
  list(per_enrollee = per, base = mb, scen = scen, change_B = scen$total_B - mb$total_B,
       by_group = data.frame(group = per$group, label = per$label, per_enrollee_fed = per$per_enrollee_fed, base_m = mb$persons_m, scen_m = persons,
                             change_m = persons - mb$persons_m, base_B = mb$fed_B, scen_B = fed_B, change_B = fed_B - mb$fed_B, stringsAsFactors = FALSE),
       arm_p_change_B = led_med$change_B)
}

# held: TEST ONLY override of the held-member mask (logical over the scenario members); NULL = the D88 rule.
d88_hold_apply <- function(out, base_cal, ss, e, prm, held = NULL) {
  Fs <- ss$F; Fb <- base_cal$F; be <- base_cal$base_eval
  if (!isTRUE(prm$fam_pub_dominance) || is.null(Fs$pubdom_m)) stop("d88_hold_apply: D88 is defined on the D87 code (fam_pub_dominance on, gate carried on the state).", call. = FALSE)
  if (!is.null(e$fk) || !is.null(e$po)) stop("d88_hold_apply: not defined with mBk or the public option (D88 applies to the extension's arm P only).", call. = FALSE)
  if (!is.null(be$fk)) stop("d88_hold_apply: the base evaluation carries an mBk composite.", call. = FALSE)
  mem <- Fs$fam$mem; ib <- match(mem$pid, Fb$fam$mem$pid)
  if (is.null(held)) held <- d88_held_members(Fs, Fb)
  stopifnot(is.logical(held), length(held) == nrow(mem), !anyNA(held))
  if (anyNA(ib[held])) stop("d88_hold_apply: a held member has no base row.", call. = FALSE)
  if (!isTRUE(all.equal(mem$wgt[held], Fb$fam$mem$wgt[ib[held]], tolerance = 0))) stop("d88_hold_apply: held members' weights differ between base and scenario.", call. = FALSE)
  ms <- d88_member_mass(Fs, e$fP); mb <- d88_member_mass(Fb, be$fP)
  hb <- mb[ib[held], , drop = FALSE]; hs <- ms[held, , drop = FALSE]
  dm <- hb - hs                                                      # persons; rows of held members only
  # Coverage: arm-P scenario column plus the held change; the base column is the arm-P base column, untouched.
  dl <- d88_hiu_delta(dm, mem$h[held], nrow(Fs$fam$hiu))
  dt <- d88_delta_table(dl, Fs$fam$hiu, if (is.null(ss$chg_h)) rep(FALSE, nrow(Fs$fam$hiu)) else ss$chg_h)
  key <- c("scope", "fpl_def", "unit_set", "convention", "band", "group")
  cov <- data.table::copy(out$coverage)
  dt <- dt[group %in% unique(cov$group)]                             # PAR (Route S) has no family mass
  cov[, d := 0][dt, d := i.d, on = key]                             # rows and order of the arm-P table; rows with no held change stay bit-identical
  add <- dt[!cov, on = key][abs(d) > 0]                              # a band the arm-P table dropped (NA band, zero mass) that now has mass
  if (nrow(add)) {
    add[, `:=`(base = 0, scen = 0, change = 0, primary = fpl_def == "fpl")]
    cov <- rbind(cov, add, use.names = TRUE); data.table::setorderv(cov, key)
  }
  cov[d != 0, scen := scen + d][d != 0, change := scen - base][, d := NULL]
  # Medicaid/CHIP federal line.
  ddual <- numeric(nrow(mem)); dmcd <- numeric(nrow(mem))
  dmcd[held] <- dm[, "MCD"]; ddual[held] <- dm[, "DUAL_ESI_MCD"]
  med <- d88_medicaid(out$ledger$medicaid, Fs, dmcd, ddual, prm)   # ddual is priced only when ledger_dual_cost_share > 0
  # Held members: base vs arm-P vs held mass (millions), by age; the ESI and MKT rows are the size of what the carried lines miss.
  kid <- mem$A_AGE[held] < 19
  summ <- function(sel, lab) data.table::data.table(members = lab, type = colnames(dm), base_m = colSums(hb[sel, , drop = FALSE]) / 1e6,
                                                    arm_p_m = colSums(hs[sel, , drop = FALSE]) / 1e6)[, `:=`(held_m = base_m, hold_effect_m = base_m - arm_p_m)][]
  members <- rbind(summ(rep(TRUE, nrow(hs)), "all held"), summ(kid, "held under 19"), summ(!kid, "held 19+"))
  # Ledger: Medicaid/CHIP held; every other line carried from arm P, labeled.
  cy <- out$ledger$cy
  i_med <- which(cy$line == "Medicaid/CHIP federal"); i_net <- which(cy$line == "Net federal cost")
  stopifnot(length(i_med) == 1L, length(i_net) == 1L)
  cy$source <- "carried from arm P (not held; PTC and ESI are priced per family alternative)"
  cy$change_B[i_med] <- med$change_B; cy$source[i_med] <- "D88 hold (held members' Medicaid/CHIP at base)"
  net_B <- out$ledger$net_change_B - out$ledger$medicaid$change_B + med$change_B
  cy$change_B[i_net] <- net_B
  cy$source[i_net] <- "PARTIAL: arm-P net with only the Medicaid/CHIP change held; the PTC and ESI lines are carried from arm P and miss the held members' ESI and Marketplace moves (memo rows)"
  # Person-level gaps of the carried lines, in the same table (millions of persons; dollar columns NA on these rows).
  gap <- members[members == "all held"]; g_esi <- gap[type == "ESI", hold_effect_m]; g_mkt <- gap[type == "MKT", hold_effect_m]
  cy$carried_gap_persons_m <- NA_real_
  cy <- rbind(cy, data.frame(line = c("Memo: held members' ESI persons moved by the hold (not reflected in the carried ESI line)",
                                      "Memo: held members' Marketplace persons moved by the hold (not reflected in the carried PTC lines)"),
                             base_B = NA_real_, scen_B = NA_real_, change_B = NA_real_,
                             source = "D88 hold, persons (millions); the carried lines' gap", carried_gap_persons_m = c(g_esi, g_mkt), stringsAsFactors = FALSE)[, names(cy)])
  fy <- data.frame(line = cy$line, cy_change_B = cy$change_B, fy_first_year_B = ledger_fiscal(cy$change_B, 0 * cy$change_B),
                   fy_steady_state_B = ledger_fiscal(cy$change_B, cy$change_B), source = cy$source, carried_gap_persons_m = cy$carried_gap_persons_m, stringsAsFactors = FALSE)
  gated <- d88_gated_hiu(Fs)
  list(
    label = "D88 sensitivity: arm P with ungated families' Medicaid/CHIP-eligible members held at their base coverage distribution",
    coverage = cov[],
    medicaid = med,
    ledger = list(cy = cy, fy = fy, net_change_B = net_B, net_partial = TRUE, arm_p_net_change_B = out$ledger$net_change_B,
                  carried = c("PTC outlays", "PTC revenue reductions", "PTC gross", "ESI exclusion offset", "any BHP/1332 line"),
                  memo_carried_gap_m = members[members == "all held" & type %in% c("ESI", "MKT"), .(type, hold_effect_m)]),
    held = list(n_members = sum(held), persons_m = sum(mem$wgt[held]) / 1e6, persons_under19_m = sum(mem$wgt[held][kid]) / 1e6,
                n_hiu_held = length(unique(mem$h[held])), n_hiu_gated = sum(gated), mass = members),
    note = paste("Reporting-level override; choices are not re-solved. Held: coverage (families, total) and the person-priced Medicaid/CHIP line.",
                 "Carried from arm P with labels: PTC and ESI lines (and BHP/1332 if on), so the net is PARTIAL; the memo rows of ledger$cy (carried_gap_persons_m) give held members' ESI and MKT persons moved by the hold.",
                 "Held = public-eligible (medicaid_chip_elig_hisim) members, in base and scenario, of HIUs the D87 gate does not reach. Millions of persons; billions of dollars.")
  )
}
