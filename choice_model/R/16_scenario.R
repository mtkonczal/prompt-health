# =============================================================================
# 16_scenario.R   (NewPath Phase 2; design: choice_model/output/p2_design.md, decisions:
#                  choice_model/output/p2_consensus_2026-11-28.md)
# Separates the immutable BASE calibration from SCENARIO state, so that eligibility changes (Medicaid loss or gain, lawful
# presence, a statutory credit bar) are scored on rebuilt family and singles objects instead of the base year's baked-in flags
# (mem$pub, on_plan, rate_on, moments, claims, type counts and the pre-multiplied shifter matrix). In the no-change case every
# output is bit-identical to the existing path.
#
#   calibrate_baseline(p_base, prm, sched_base)                    -> base_cal (never modified downstream)
#   build_scenario_state(base_cal, elig_modifier, shifter_rule, alpha_rule) -> scenario S, F, V0 (fast path when eligibility is unchanged)
#   score_policy(base_cal, scenario_spec)                          -> coverage, premiums, offers, PTC (complete and own-marketplace-only)
#
# RULES (empirical meaning, p2_design.md section 3). A "displaced" member is one who is Medicaid/CHIP-eligible in the base and not in the
# scenario (singles: elig_mcd TRUE -> FALSE). The rules touch only the MKT and OFF shifters of displaced members, never ESI and never MCD:
#   shifter_rule "base_cell" (default, the headline): base delta_t[cell_t] carried over, base cell keys, base tau and segment terms.
#   shifter_rule "neutral"  (sensitivity): displaced members' MKT and OFF shifters are 0 (their taste for marketplace / outside plans
#                           equals the uninsured reference); only tau remains. Not presumed a lower bound.
#   shifter_rule "donor_cell" (sensitivity): displaced members take the MKT / OFF delta of a DONOR cell: the nearest income band (ties
#                           go to the higher band) with at least prm$min_cell_n observed type-t choosers who were never Medicaid-eligible
#                           in the base, same age band; pooled to the band, then to "all"; no donor found = neutral.
#   new_mcd_rule (Phase 5 kids switch; default "base_cell" = bit-identical to a run without the field): the same idea for NEWLY ELIGIBLE members
#                           (not eligible in the base, eligible in the scenario). shifter_rule never touches them (it acts on DISPLACED members only).
#                           "base_cell": the base MCD delta of the member's HIU cell (today). "neutral": newly eligible members' MCD shifter is 0
#                           (their segment term, if MCD is a segment type, goes too, as for displaced members). "donor_cell": the MCD delta of a DONOR
#                           cell, p5_donor_mcd() (nearest band with enough observed RULE-ELIGIBLE children on MCD, ties to the higher band, then
#                           "all"; none = neutral). It acts on members of cover type MCD only (PUB, EPO, SPO, marketplace and outside alternatives);
#                           cover-D children (ECD1/2) are type ESI and are NOT touched. Not combinable with offer_two_way (score_policy stops).
#   alpha_rule "base" (default): the base GNL nest allocation. "scenario" (sensitivity): recomputed from the scenario's members and
#                           availability, entries that are undefined (an alternative available to no HIU, den == 0) take the base value.
#                           The shifters were calibrated under the base alpha; this is flagged, not repaired.
# Observed-alternative forcing is applied only where the observed choice is still reachable under the scenario's eligibility
# (04_utility.R cm_availability no_force_*, F$force in eval_both / eo_f_eval); fm_observed_alt() is never re-run in a scenario.
# =============================================================================

# ---- helpers ------------------------------------------------------------------------------------
p2_elig_cols <- c("medicaid_chip_elig_hisim", "medicaid_chip_elig_rules", "lawful_present", "ptc_barred")
p2_elig_col <- function(p, nm) if (nm %in% names(p)) as.logical(p[[nm]]) else rep(FALSE, nrow(p))
# Person columns that fix the benchmark premium (person_benchmark()): the weighted state median uses wgt, A_AGE, tax_unit_size, pe_slcsp_tu
# and GESTFIPS, the share uses tu_id, and rows with a rating area use ra_bench21. A scenario that leaves all of them unchanged must keep
# the base benchmark exactly: on a projected year proj_build() sets bench_own = 2026 x r_t and base21 = 2026 x r_t, which a rebuild from the
# reweighted person file would otherwise replace by a re-estimated state median (Addendum 1, December 11, 2026).
p2_bench_cols <- c("wgt", "A_AGE", "tax_unit_size", "tu_id", "GESTFIPS", "pe_slcsp_tu", "ra_bench21")
p2_bench_snap <- function(p) stats::setNames(lapply(intersect(p2_bench_cols, names(p)), function(nm) data.table::copy(p[[nm]])), intersect(p2_bench_cols, names(p)))
p2_bench_same <- function(p, snap) identical(intersect(p2_bench_cols, names(p)), names(snap)) && all(vapply(names(snap), function(nm) identical(p[[nm]], snap[[nm]]), NA))
p2_elig_same <- function(p1, p2) nrow(p1) == nrow(p2) && all(vapply(p2_elig_cols, function(nm) identical(p2_elig_col(p1, nm), p2_elig_col(p2, nm)), NA))

# FPL bands of the coverage tables: [0,50), [50,100), [100,138], (138,200], (200,Inf). Same edge convention as the model's own
# fpl_band (100 and 138 belong to the 100-138 band).
p2_band <- function(x) data.table::fcase(is.na(x), "NA", x < 50, "0-50", x < 100, "50-100", x <= 138, "100-138", x <= 200, "138-200", default = "200+")

p2_time <- function(tm, label, expr) { t0 <- proc.time()[["elapsed"]]; v <- force(expr); tm[[label]] <- proc.time()[["elapsed"]] - t0; list(v = v, tm = tm) }

p2_band_order <- c("f_lt100", "f_100_138", "f_138_250", "f_250_400", "f_gt400")

# Donor cell for each (income band, age band) combination and type t in MKT, OFF (donor_cell rule). n_full / n_band: unweighted
# counts of never-Medicaid-eligible observed type-t choosers by cell key; delta_names: the calibrated cell keys of type t.
p2_donor_map <- function(delta_names, n_full, n_band, min_n, ages = c("a_le30", "a_31_50", "a_51p")) {
  out <- character(0)   # ages: the shifter age bands in use (v0.2.5: cm_age_levels(prm); CBO's three by default)
  for (b in p2_band_order) for (a in ages) {
    bi <- match(b, p2_band_order); d <- abs(seq_along(p2_band_order) - bi)
    ord <- p2_band_order[order(d, -seq_along(p2_band_order))]        # nearest first; ties to the higher band
    key <- NA_character_
    for (cb in ord) {
      kf <- paste(cb, a, sep = "|")
      if (kf %in% delta_names && isTRUE(n_full[kf] >= min_n)) { key <- kf; break }
      if (cb %in% delta_names && isTRUE(n_band[cb] >= min_n)) { key <- cb; break }
    }
    if (is.na(key) && "all" %in% delta_names) key <- "all"
    out[paste(b, a, sep = "|")] <- key
  }
  out
}
# Donor cell for the MCD shifter of newly ELIGIBLE members (new_mcd_rule = "donor_cell"). Same search as p2_donor_map (nearest band; ties to the higher
# band; pooled to the band, then "all"; none found = NA = neutral) but the support counted is OBSERVED, RULE-ELIGIBLE CHILDREN on MCD in the base
# (A_AGE <= 18 and medicaid_chip_elig_rules TRUE), not every MCD member: observed MCD members at 200%+ FPL are mostly adults and reporters-only, so counting
# them would make the donor a statement about adults. The delta itself is per HIU cell and calibrated on all MCD members of those HIUs (not child-specific).
# Computed on demand (never when new_mcd_rule is "base_cell", so the OFF path and base_cal are untouched).
p5_donor_mcd <- function(S, F, prm) {
  cnt <- function(sel, band, age) list(full = c(tapply(sel, paste(band, age, sep = "|"), sum)), band = c(tapply(sel, band, sum)))
  hu <- F$fam$hiu; mem <- F$fam$mem; d <- S$d
  # Step 6 G5: under regularize_shifters (L) the rule-eligible MCD shifter is MCD_elig (no "MCD" type exists), and the support counted here is
  # rule-eligible children, so the donor keys come from MCD_elig. Without the split this is the old call exactly.
  mt <- function(cal) if (!is.null(cal$delta[["MCD_elig"]])) "MCD_elig" else "MCD"
  mt_f <- mt(F$cal); mt_s <- mt(S$cal)
  ab_f <- if (is.null(prm$shifter_age_cuts_groups)) hu$age_band else cm_age_band_group(hu$head_age, prm, mt_f)
  ab_s <- if (is.null(prm$shifter_age_cuts_groups)) d$age_band else cm_age_band_group(d$A_AGE, prm, mt_s)
  sel_f <- (mem$obs_type %in% "MCD") & (mem$A_AGE %in% 0:18) & (mem$medicaid_chip_elig_rules %in% TRUE)
  nf <- cnt(sel_f, hu$fpl_band[mem$h], ab_f[mem$h])
  sel_s <- (d$obs %in% "MCD") & (d$A_AGE %in% 0:18) & (d$medicaid_chip_elig_rules %in% TRUE)
  ns <- cnt(sel_s, d$fpl_band, ab_s)
  list(F = p2_donor_map(names(F$cal$delta[[mt_f]]), nf$full, nf$band, prm$min_cell_n, cm_age_levels_group(prm, mt_f)),
       S = p2_donor_map(names(S$cal$delta[[mt_s]]), ns$full, ns$band, prm$min_cell_n, cm_age_levels_group(prm, mt_s)))
}

# MediKids Phase A: empirically anchored income-decay MCD shifter for newly eligible members (new_mcd_rule = "anchored_decay").
# Avoids extrapolating the reporters-only selection-inflated f_250_400 / f_gt400 shifters (+$4.3k to +$7.9k) to higher-income
# newly eligible populations. Below fpl0 (default 200% FPL), uses the unit's own clean cell. Above fpl0, anchors to the clean
# rule-eligible f_138_250|<age_band> cell and decays smoothly by exp(-rate * (fpl - fpl0) / 100) (default rate = 0.50 per 100% FPL).
p5_anchored_decay_delta <- function(fpl, age_band, delta_mcd, fpl_band, fpl0 = 200, rate = 0.50) {
  dnames <- names(delta_mcd)
  lookup <- function(b, a) {
    kf <- paste(b, a, sep = "|")
    out <- ifelse(kf %in% dnames, unname(delta_mcd[kf]),
           ifelse(b %in% dnames, unname(delta_mcd[b]),
           ifelse("all" %in% dnames, unname(delta_mcd["all"]), 0)))
    out[is.na(out)] <- 0
    as.numeric(out)
  }
  above <- !is.na(fpl) & fpl > fpl0
  own_v <- lookup(fpl_band, age_band)
  anc_v <- lookup(rep("f_138_250", length(age_band)), age_band)
  decay <- exp(-rate * pmax(ifelse(is.na(fpl), 0, fpl) - fpl0, 0) / 100)
  ifelse(above, anc_v * decay, own_v)
}

p2_donor_cells <- function(S, F, prm) {
  cnt <- function(sel, band, age) list(full = c(tapply(sel, paste(band, age, sep = "|"), sum)), band = c(tapply(sel, band, sum)))
  hu <- F$fam$hiu; mem <- F$fam$mem; d <- S$d
  never_h <- hu$n_pub[mem$h] == 0
  list(F = stats::setNames(lapply(c("MKT", "OFF"), function(t) {
         ab_f <- if (is.null(prm$shifter_age_cuts_groups)) hu$age_band else cm_age_band_group(hu$head_age, prm, t)
         n <- cnt(mem$obs_type == t & never_h, hu$fpl_band[mem$h], ab_f[mem$h])
         p2_donor_map(names(F$cal$delta[[t]]), n$full, n$band, prm$min_cell_n, cm_age_levels_group(prm, t)) }), c("MKT", "OFF")),
       S = stats::setNames(lapply(c("MKT", "OFF"), function(g) {
         ab_s <- if (is.null(prm$shifter_age_cuts_groups)) d$age_band else cm_age_band_group(d$A_AGE, prm, g)
         n <- cnt(d$obs == g & !d$elig_mcd, d$fpl_band, ab_s)
         p2_donor_map(names(S$cal$delta[[g]]), n$full, n$band, prm$min_cell_n, cm_age_levels_group(prm, g)) }), c("MKT", "OFF")))
}

# ---- 1. Base calibration ---------------------------------------------------------------------------
# Runs today's setup_singles() + setup_families() + base evaluation once and freezes the result.
# p_file (optional): path of the person file p_base was read from. If given, base_cal does NOT keep p_base (about 200 MB); the file is
# re-read when an elig_modifier needs it (build_scenario_state), and the caller must not have modified p_base after reading it.
# cm_base_align_mkt(): default-OFF base-year alignment (prm$base_align_mkt_u65; vintage tests, 2026-12-07).
# Adds one constant c (annual dollars, the shifter unit) to the MKT delta of every singles cell and every family member
# cell, rebuilds the family shift matrix from those parts (so any later fm_apply_shifters() call, e.g. the offer response,
# keeps the alignment), and solves c by secant so the under-65 marketplace level at factor 1 equals the target.
cm_base_align_mkt <- function(S, F, prm, sched_base, target, tol = 0.002, maxit = 15L) {
  seg0 <- F$cal$segment
  seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
  if (is.null(S$cal$delta$MKT) || is.null(F$cal$delta$MKT)) stop("cm_base_align_mkt: no MKT shifters.", call. = FALSE)
  held <- proj_held(S, F)[["MKT"]]
  apply_c <- function(c) {
    S2 <- S; F2 <- F
    S2$cal$delta$MKT <- S$cal$delta$MKT + c
    F2$cal$delta$MKT <- F$cal$delta$MKT + c
    F2$cal$shift <- fm_apply_shifters(F2$tc$N, F2$cal$delta, F2$cal$cells, F2$cal$tau, seg, fm_dual_arg(F2$cal, F2$tc$ND), tau_scale = fm_tau_scale_of(F2$cal))
    list(S = S2, F = F2)
  }
  lev <- function(c) { x <- apply_c(c); proj_modeled(eval_both(x$S, x$F, prm, sched_base, 1))[["MKT"]] + held }
  x0 <- 0; f0 <- lev(x0) - target; level0 <- f0 + target
  x1 <- -50 * f0; n <- 1L
  while (abs(f0) > tol) {
    if (n >= maxit) stop(sprintf("cm_base_align_mkt: no convergence after %d evaluations (residual %.4fM).", n, f0), call. = FALSE)
    f1 <- lev(x1) - target; n <- n + 1L
    if (f1 == f0) stop("cm_base_align_mkt: flat response.", call. = FALSE)
    x2 <- x1 - f1 * (x1 - x0) / (f1 - f0); x0 <- x1; f0 <- f1; x1 <- x2
  }
  out <- apply_c(x0)
  out$info <- list(target = target, c = x0, level_before = level0, level_after = f0 + target, evaluations = n)
  out
}

calibrate_baseline <- function(p_base, prm, sched_base, plans = NULL, p_file = NULL) {
  tm <- list(); t00 <- proc.time()[["elapsed"]]
  tk <- function(label, expr) { r <- p2_time(tm, label, expr); tm <<- r$tm; r$v }
  cm_check_pov_guideline(p_base, prm)   # the base file's poverty percentages must use the guideline year the parameters name (Addendum 1 to D80)
  # P.L. 119-21 sec. 71301 (default OFF): a static base at the 2027+ law. p_base is copied and barred; a p_file would be re-read
  # unbarred by build_scenario_state(), so it is refused.
  if (!is.na(prm$ptc_bar_71301_from) && prm$ptc_bar_71301_from <= 2026L) {
    if (!is.null(p_file)) stop("calibrate_baseline: ptc_bar_71301_from <= 2026 needs p_base in memory, not p_file.", call. = FALSE)
    p_base <- data.table::copy(p_base)
    p_base[, ptc_bar_71301 := cm_ptc_bar_71301(p_base, prm)]
    cm_apply_ptc_bar_71301(p_base, p_base$ptc_bar_71301)
  }
  if (is.null(plans)) plans <- build_plan_designs(p_base, prm)
  if (isTRUE(prm$sg_par)) {     # Route S: P_parent needs the families pass first
    F <- tk("setup_families", setup_families(p_base, prm, sched_base, plans))
    pp_a <- par_parent_prob(F, prm); pp_base <- par_parent_prob(F, prm, sched_base, 1)       # prem0/A0 version and the scenario path (same function, schedule and factor 1)
    if (!identical(pp_a$alt, pp_base$alt) || max(abs(pp_a$P - pp_base$P)) > 1e-12) stop("calibrate_baseline: P_parent through the scenario path differs from the F$prem0 / F$A0 version (zero-policy identity would fail).", call. = FALSE)
    S <- tk("setup_singles", setup_singles(p_base, prm, sched_base, plans, pp_base))
  } else {
    S <- tk("setup_singles", setup_singles(p_base, prm, sched_base, plans))
    F <- tk("setup_families", setup_families(p_base, prm, sched_base, plans))
  }
  # The shifter matrix must be exactly what fm_apply_shifters() gives from the calibrated parts (one code path).
  seg0 <- F$cal$segment
  seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
  if (!identical(fm_apply_shifters(F$tc$N, F$cal$delta, F$cal$cells, F$cal$tau, seg, fm_dual_arg(F$cal, F$tc$ND), tau_scale = fm_tau_scale_of(F$cal)), F$cal$shift))
    stop("calibrate_baseline: fm_apply_shifters() does not reproduce the calibrated shift matrix.", call. = FALSE)
  align <- NULL
  if (!is.na(prm$base_align_mkt_u65)) {   # default OFF; see cm_base_align_mkt()
    if (isTRUE(prm$sg_par)) stop("calibrate_baseline: base_align_mkt_u65 is not built for sg_par.", call. = FALSE)
    a <- tk("base_align", cm_base_align_mkt(S, F, prm, sched_base, prm$base_align_mkt_u65)); S <- a$S; F <- a$F; align <- a$info
  }
  be <- tk("base_eval", eval_both(S, F, prm, sched_base, 1))
  b0 <- if (isTRUE(prm$silver_load)) silver_components(S, F, be) else NULL
  holders <- tk("holders", eo_holders(p_base, S, F, prm))
  V0 <- tk("eo_setup", eo_setup(S, F, prm))
  fac1 <- tier_factor(1)
  ptc_full <- if (!is.null(V0)) tk("ptc_full", proj_ptc_full(S, F, prm, V0, sched_base, fac1)) else NULL
  hc_s <- S$sg$held_constant; hc_f <- F$fam$held_constant
  held <- list(persons_m = (sum(hc_s$wgt) + sum(hc_f$wgt)) / 1e6, medicaid_m = (sum(hc_s$wgt[hc_s$cov_medicaid_adj == 1]) + sum(hc_f$wgt[hc_f$cov_medicaid_adj == 1])) / 1e6)
  tm$total <- proc.time()[["elapsed"]] - t00
  bc <- structure(list(prm = prm, sched_base = sched_base, plans = plans, p_base = if (is.null(p_file)) p_base else NULL, p_file = p_file, S = S, F = F, V0 = V0, base_eval = be,
                 R0 = be$R, b0 = b0, holders = holders, phi_base = 1, factors_base = fac1, donor = p2_donor_cells(S, F, prm),
                 held_constant = held, forced_base = p2_forced_counts(S, F, prm, be),
                 base_ptc_full = ptc_full, base_ptc_own = p2_ptc_own_mkt(S, F, be, fac1), timing_s = tm, align = align), class = "base_cal")
  if (isTRUE(prm$sg_par)) bc$par <- c(list(pp_base = pp_base), par_omission_base(p_base, pp_base))   # Route S: only when ON
  bc
}

# Forced observed choices (units and persons, in millions) at an evaluation's premiums: singles through cm_availability(),
# families through the F$force index. "Over budget" = the observed choice was eligible but the budget test had removed it.
p2_forced_counts <- function(S, F, prm, e) {
  A <- cm_availability(S$d, prm, e$sp)
  fa <- fm_availability(F$fam, prm, e$fp); ix <- fm_force_index(F, nrow(fa)); pre <- fa[ix]
  list(singles_units = sum(attr(A, "forced_rows")), singles_persons_m = sum(S$d$wgt[attr(A, "forced_rows")]) / 1e6,
       singles_over_budget_units = sum(attr(A, "forced_over_budget_rows")), singles_over_budget_persons_m = sum(S$d$wgt[attr(A, "forced_over_budget_rows")]) / 1e6,
       singles_by_group = attr(A, "forced"), singles_over_budget_by_group = attr(A, "forced_over_budget"),
       families_units = sum(!pre), families_persons_m = sum(F$fam$hiu$W[ix[!pre, 1]]) / 1e6,
       families_over_budget_units = sum(!pre), families_over_budget_persons_m = sum(F$fam$hiu$W[ix[!pre, 1]]) / 1e6,
       note = "families: the observed alternative is forced only where reachable, so every forced family choice is over budget")
}

# The base person file: kept in base_cal, or re-read from p_file (see calibrate_baseline).
p2_person_file <- function(base_cal) {
  if (!is.null(base_cal$p_base)) return(base_cal$p_base)
  if (is.null(base_cal$p_file)) stop("base_cal has neither p_base nor p_file.", call. = FALSE)
  readRDS(base_cal$p_file)
}

# ---- 2. Scenario state -----------------------------------------------------------------------------
# elig_modifier: NULL or function(p) -> p. It receives a COPY of the base person file and may change medicaid_chip_elig_hisim,
# medicaid_chip_elig_rules (rules must never be TRUE where _hisim is FALSE), lawful_present and ptc_barred. Row set, pid and order
# must not change, and neither may the held-constant membership.
# displaced_income (Phase 4 T3a, R/19_displaced_income.R): list(rule = "none" | "cps_runrate" | "donor_map", band, seed); NULL / "none" = as always.
build_scenario_state <- function(base_cal, elig_modifier = NULL, shifter_rule = "base_cell", alpha_rule = "base", displaced_income = NULL, new_mcd_rule = "base_cell", mk_family_alt = FALSE, mk_lambda = 0.1, mcd_oop_1925 = NA_real_, force_full = FALSE, mk_test_mask_k = FALSE) {
  # mcd_oop_1925: scenario Medicaid cost-sharing share for rows marked mk_oop_1925 (sg_par only; NA = unchanged). force_full: TEST ONLY, bypasses the fast paths (zero-policy identity tiers).
  if (!(length(mcd_oop_1925) == 1 && (is.na(mcd_oop_1925) || (is.numeric(mcd_oop_1925) && mcd_oop_1925 >= 0 && mcd_oop_1925 <= 1)))) stop("mcd_oop_1925 must be NA or a number in [0, 1].", call. = FALSE)
  if (!is.na(mcd_oop_1925) && !cm_par_on(base_cal$S$d)) stop("mcd_oop_1925 needs a base calibration with sg_par ON.", call. = FALSE)
  if (!is.logical(force_full) || length(force_full) != 1 || is.na(force_full)) stop("force_full must be TRUE or FALSE.", call. = FALSE)
  prm <- base_cal$prm; tm <- list(); t00 <- proc.time()[["elapsed"]]
  tk <- function(label, expr) { r <- p2_time(tm, label, expr); tm <<- r$tm; r$v }
  base_state <- list(S = base_cal$S, F = base_cal$F, V0 = base_cal$V0, fast_path = TRUE, n_changed_singles = 0L, n_changed_hiu = 0L,
                     n_struct_hiu = 0L, changed_hiu = integer(0), chg_s = rep(FALSE, nrow(base_cal$S$d)), chg_h = rep(FALSE, nrow(base_cal$F$fam$hiu)),
                     n_displaced_singles = 0L, n_displaced_members = 0L, disp_adult_w = numeric(nrow(base_cal$F$fam$hiu)), disp_adult_n = integer(nrow(base_cal$F$fam$hiu)),
                     timing_s = list(total = 0))
  # new_mcd_rule: validated before any heavy work (and before cm_displaced_income below)
  if (!new_mcd_rule %in% c("base_cell", "neutral", "donor_cell", "anchored_decay")) stop("new_mcd_rule must be base_cell, neutral, donor_cell or anchored_decay.", call. = FALSE)
  # The singles donor key uses the BASE band (S0$d$fpl_band) while the family donor key uses the SCENARIO band (fam$hiu$fpl_band; pre-patch 16_scenario.R:167 vs :214).
  # With a displaced_income rule the two bands differ for displaced HIUs, so the rule is refused with it (documented limitation, not a silent mix).
  if (new_mcd_rule != "base_cell" && !is.null(displaced_income) && !identical(displaced_income$rule, "none"))
    stop("new_mcd_rule != base_cell is not supported together with displaced_income != none (base vs scenario FPL band asymmetry in the donor key).", call. = FALSE)
  # mBk (design v4): validated before any heavy work
  if (!(is.logical(mk_family_alt) && length(mk_family_alt) == 1 && !is.na(mk_family_alt))) stop("mk_family_alt must be TRUE or FALSE.", call. = FALSE)
  if (!(is.numeric(mk_lambda) && length(mk_lambda) == 1 && is.finite(mk_lambda) && mk_lambda > 0 && mk_lambda <= 1)) stop("mk_lambda must be a number in (0, 1].", call. = FALSE)
  # nested-logit consistency (design v8): lambda_rel = lambda / min(mu) must be in (0, 1], where mu runs over EVERY nest with positive alpha for the composite's column
  # (base_cal$F$alpha rows of m{B,S,G} and o{B,S,G}: the own nest plus PUB and UN, per fm_alpha); mu read per nest from prm$mu_family
  if (mk_family_alt) {                              # the SAME function (p5_mk_mu_min) gives the bound here and lambda_rel in p5_mbk_summary
    mu_min <- p5_mk_mu_min(prm, base_cal$F$alpha); bad <- which(!(mk_lambda / mu_min > 0 & mk_lambda / mu_min <= 1))
    if (length(bad)) stop(sprintf("mk_lambda (%.3f) must not exceed mu of the nests the %s column is allocated to (nests %s; smallest mu = %.3f): lambda_rel = lambda / mu = %.2f must be in (0, 1].",
                                  mk_lambda, names(mu_min)[bad[1]], paste(attr(mu_min, "nests")[[bad[1]]], collapse = ", "), mu_min[[bad[1]]], mk_lambda / mu_min[[bad[1]]]), call. = FALSE)
  }
  if (mk_family_alt && !identical(alpha_rule, "base")) stop("mk_family_alt is not supported with alpha_rule = \"scenario\" (the six composite columns keep the base nest allocation).", call. = FALSE)
  if (mk_family_alt && !is.null(displaced_income) && !identical(displaced_income$rule, "none")) stop("mk_family_alt is not supported together with displaced_income != none.", call. = FALSE)
  if (mk_family_alt && cm_par_on(base_cal$S$d)) stop("build_scenario_state: mk_family_alt with sg_par is not built (P_parent would need the composite family probabilities, p2_family_groups fk).", call. = FALSE)   # Route S x mBk
  if (is.null(elig_modifier)) { if (!force_full) return(base_state); elig_modifier <- function(p) p }
  p0 <- p2_person_file(base_cal)                                           # base_cal$p_base, or re-read from base_cal$p_file
  # Snapshot of the base eligibility columns and keys; with p_file the freshly read table goes to the modifier as is (no 200 MB copy).
  snap <- stats::setNames(lapply(p2_elig_cols, function(nm) p2_elig_col(p0, nm) & TRUE), p2_elig_cols); pid0 <- p0$pid; n0 <- nrow(p0)   # '& TRUE' makes real copies: data.table's := edits columns in place
  bsnap <- p2_bench_snap(p0)                                               # benchmark inputs, copied before the modifier can edit them in place
  p_scen <- elig_modifier(if (is.null(base_cal$p_base)) p0 else data.table::copy(p0))
  rm(p0)
  if (!data.table::is.data.table(p_scen) || nrow(p_scen) != n0 || !identical(p_scen$pid, pid0))
    stop("elig_modifier must return a data.table with the same rows (pid) in the same order.", call. = FALSE)
  if (!force_full && all(vapply(p2_elig_cols, function(nm) identical(p2_elig_col(p_scen, nm), snap[[nm]]), NA))) return(base_state)   # fast path: no eligibility column changed
  if (!is.null(displaced_income) && !identical(displaced_income$rule, "none"))   # T3a: projected income of displaced enrollees, on the scenario person file
    p_scen <- cm_displaced_income(p_scen, snap$medicaid_chip_elig_hisim, displaced_income$rule, prm, displaced_income$band, displaced_income$seed)
  # Contract: rules TRUE implies _hisim TRUE (the model flag is rules OR reports) on every row the modifier touched.
  chr_h <- p2_elig_col(p_scen, "medicaid_chip_elig_hisim") != snap$medicaid_chip_elig_hisim
  chr_r <- p2_elig_col(p_scen, "medicaid_chip_elig_rules") != snap$medicaid_chip_elig_rules
  viol <- (chr_h | chr_r) & (p2_elig_col(p_scen, "medicaid_chip_elig_rules") %in% TRUE) & !(p2_elig_col(p_scen, "medicaid_chip_elig_hisim") %in% TRUE)
  if (any(viol)) stop(sprintf("elig_modifier: medicaid_chip_elig_rules is TRUE where medicaid_chip_elig_hisim is FALSE on %d touched rows (rules must imply the model flag).", sum(viol)), call. = FALSE)
  if (!shifter_rule %in% c("base_cell", "neutral", "donor_cell")) stop("shifter_rule must be base_cell, neutral or donor_cell.", call. = FALSE)
  if (!alpha_rule %in% c("base", "scenario")) stop("alpha_rule must be base or scenario.", call. = FALSE)
  S0 <- base_cal$S; F0 <- base_cal$F
  bench_kept <- p2_bench_same(p_scen, bsnap)                              # benchmark inputs untouched by the modifier: keep the base benchmark columns
  # ---- singles: rebuild the data, reuse moments and calibration (spending and cells do not depend on eligibility)
  par_pp <- if (cm_par_on(S0$d)) base_cal$par$pp_base else NULL         # Route S: the base release set (obs_fam is base data), so rows and pids equal the base's
  sg <- tk("build_singles", if (is.null(par_pp)) build_singles(p_scen, prm) else build_singles(p_scen, prm, par_parents = par_pp)); d <- sg$d
  if (!identical(d$pid, S0$d$pid) || !identical(sg$held_constant$pid, S0$sg$held_constant$pid) || !identical(sg$P, S0$sg$P) || !identical(sg$S, S0$sg$S))
    stop("Scenario singles differ from the base in rows, held-constant membership or spending.", call. = FALSE)
  if (bench_kept) {                                                          # same rows (pid checked above); copy() avoids aliasing S0's columns
    stopifnot(nrow(d) == nrow(S0$d))
    data.table::set(d, j = "bench_own", value = data.table::copy(S0$d$bench_own))
    data.table::set(d, j = "bench_share", value = data.table::copy(S0$d$bench_share))
  }
  chg_s <- d$elig_mcd != S0$d$elig_mcd | d$elig_mkt != S0$d$elig_mkt | d$ptc_base_elig != S0$d$ptc_base_elig | d$ptc_barred != S0$d$ptc_barred
  disp_s <- S0$d$elig_mcd & !d$elig_mcd                                      # displaced singles
  d[, obs := S0$d$obs]                                                    # the observed base-year choice is data, not scenario
  if (cm_par_on(S0$d)) for (nm in c("par_row", "par_P", "par_type", "par_avail", "wgt0")) data.table::set(d, j = nm, value = S0$d[[nm]])   # Route S: base PAR columns (the split comes later, par_apply_scenario)
  d[, `:=`(no_force_mcd = S0$d$elig_mcd & !elig_mcd, no_force_mkt = S0$d$elig_mkt & !elig_mkt)]   # lost eligibility is not forced back (cm_availability)
  sg$d <- d
  S <- S0; S$sg <- sg; S$d <- d; S$prem0 <- NULL; S$A0 <- NULL
  # Route S (bill as written): Medicaid cost sharing for the marked 19-25 rows (scenario_spec$mcd_oop_1925); base moments untouched otherwise
  if (cm_par_on(S0$d) && !is.na(mcd_oop_1925) && any(d$mk_oop_1925 %in% TRUE)) S$mom$mcd <- oop_moments(sg$P, cm_mcd_share(d, prm, mcd_oop_1925) * sg$S)
  if (shifter_rule != "base_cell" && any(disp_s)) {                          # MKT and OFF shifters of displaced singles only (never ESI, never MCD)
    cal <- S0$cal
    for (g in c("MKT", "OFF")) {
      k <- cal$cells[[g]]
      ab_s <- if (is.null(prm$shifter_age_cuts_groups)) S0$d$age_band[disp_s] else cm_age_band_group(S0$d$A_AGE[disp_s], prm, g)
      k[disp_s] <- if (shifter_rule == "neutral") NA_character_ else unname(base_cal$donor$S[[g]][paste(S0$d$fpl_band[disp_s], ab_s, sep = "|")])
      cal$cells[[g]] <- k                                                    # an NA key has no delta: cm_shift_matrix() gives 0 (neutral)
    }
    S$cal <- cal
  }
  # ---- Phase 5: MCD shifter of newly ELIGIBLE singles (new_mcd_rule). Nothing is computed when the rule is "base_cell".
  # Step 6 G5: under regularize_shifters (L) the MCD shifter is split into MCD_elig (rule-eligible) and MCD_rep (reporters only); there is no "MCD"
  # cell or delta, so the rules below act on the split types (mcd_split). Before G5 neutral and donor_cell did nothing (singles) or failed (families)
  # on L. The meaning is the registered one: neutral = no MCD shifter for newly eligible members; donor_cell = the donor cell's delta of the type
  # the member is counted in (MCD_elig; a newly eligible reporter-only member has no donor support and is refused). anchored_decay is not built
  # for the split (MediKids v0.2 does not use it: memo Workstream D).
  mcd_split <- !is.null(F0$cal$delta[["MCD_elig"]]) || !is.null(S0$cal$delta[["MCD_elig"]])
  if (mcd_split && new_mcd_rule == "anchored_decay") stop("new_mcd_rule = \"anchored_decay\" is not built for regularized (split MCD_elig / MCD_rep) shifters.", call. = FALSE)
  donor_mcd <- if (new_mcd_rule == "donor_cell") p5_donor_mcd(S0, F0, prm) else NULL
  if (new_mcd_rule != "base_cell" && mcd_split) {
    new_s <- !S0$d$elig_mcd & d$elig_mcd
    if (any(new_s)) {
      cal <- S$cal; rl <- cm_rules_mcd(d)                                     # the scenario's rule flag picks MCD_elig or MCD_rep (cm_shift_matrix)
      if (new_mcd_rule == "donor_cell" && any(new_s & !rl)) stop(sprintf("new_mcd_rule = \"donor_cell\": %d newly eligible singles are reporters only (MCD_rep), which has no donor rule.", sum(new_s & !rl)), call. = FALSE)
      for (g in c("MCD_elig", "MCD_rep")) {
        sel <- new_s & (if (g == "MCD_elig") rl else !rl)
        if (!any(sel)) next
        k <- cal$cells[[g]]
        ab_s <- if (is.null(prm$shifter_age_cuts_groups)) S0$d$age_band[sel] else cm_age_band_group(S0$d$A_AGE[sel], prm, g)
        k[sel] <- if (new_mcd_rule == "neutral") NA_character_ else unname(donor_mcd$S[paste(S0$d$fpl_band[sel], ab_s, sep = "|")])
        cal$cells[[g]] <- k                                                  # an NA key has no delta: cm_shift_matrix() gives 0 (neutral)
      }
      S$cal <- cal
    }
  } else if (new_mcd_rule != "base_cell") {
    new_s <- !S0$d$elig_mcd & d$elig_mcd
    if (any(new_s)) {
      cal <- S$cal
      k <- cal$cells[["MCD"]]
      ab_m <- if (is.null(prm$shifter_age_cuts_groups)) S0$d$age_band[new_s] else cm_age_band_group(S0$d$A_AGE[new_s], prm, "MCD")
      if (new_mcd_rule == "anchored_decay") {
        fpl0 <- prm$new_mcd_decay_fpl0; rate <- prm$new_mcd_decay_rate
        fp <- S0$d$fpl[new_s]; ab <- ab_m; fb <- S0$d$fpl_band[new_s]
        above <- !is.na(fp) & fp > fpl0
        if (any(above)) {
          fbin <- pmin(round(pmax(fp[above] - fpl0, 0) / 10) * 10, 1000)
          skeys <- paste0("anc|", ab[above], "|", fbin)
          uk <- unique(skeys); idx_u <- match(uk, skeys)
          uvals <- p5_anchored_decay_delta(fpl0 + fbin[idx_u], ab[above][idx_u], cal$delta[["MCD"]], rep("f_138_250", length(uk)), fpl0, rate)
          names(uvals) <- uk
          cal$delta[["MCD"]] <- c(cal$delta[["MCD"]], uvals)
          k_new <- k[new_s]; k_new[above] <- skeys; k[new_s] <- k_new
        }
      } else {
        k[new_s] <- if (new_mcd_rule == "neutral") NA_character_ else unname(donor_mcd$S[paste(S0$d$fpl_band[new_s], ab_m, sep = "|")])
      }
      cal$cells[["MCD"]] <- k                                                # an NA key has no delta: cm_shift_matrix() gives 0 (neutral)
      S$cal <- cal
    }
  }
  # ---- families: rebuild hiu / mem without redrawing Sp, then recompute only the HIUs whose structure changed
  fam <- tk("build_families", build_families(p_scen, prm, Sp = F0$fam$Sp))
  if (!identical(fam$mem$pid, F0$fam$mem$pid) || !identical(fam$hiu$hiu_id, F0$fam$hiu$hiu_id) || !identical(fam$held_constant$pid, F0$fam$held_constant$pid))
    stop("Scenario families differ from the base in rows or held-constant membership.", call. = FALSE)
  stopifnot(identical(fam$hiu$h, seq_len(nrow(fam$hiu))))   # hiu row i is HIU h = i (the row-wise replacement relies on it)
  if (bench_kept) {                                                          # same HIUs (hiu_id checked above)
    stopifnot(nrow(fam$hiu) == nrow(F0$fam$hiu), identical(fam$hiu$hiu_id, F0$fam$hiu$hiu_id))
    data.table::set(fam$hiu, j = "base21", value = data.table::copy(F0$fam$hiu$base21))
  }
  fam$mem[, obs_type := F0$fam$mem$obs_type]; fam$hiu[, obs := F0$fam$hiu$obs]
  m0 <- F0$fam$mem; m1 <- fam$mem
  chg_struct_m <- m1$pub != m0$pub | m1$lawful != m0$lawful | m1$medicaid_chip_elig_rules != m0$medicaid_chip_elig_rules
  chg_bar_m <- m1$ptc_barred != m0$ptc_barred
  # Step 6 Wave 2: HIUs whose credit rule changed with no member flag change (the sec. 71302 reporter route sets only mkt_sub_adj /
  # fpl_proj_mkt, R/29_pl119_switches.R) are changed units too: F$fam must carry their new credit eligibility (before, with no other HIU
  # changed, the scenario kept the base families) and chg_h must count them ("changed_only"). Moments, claims, type counts and shifters do not
  # read credit eligibility, so, like ptc_barred-only HIUs, they are not in struct. Under the eligibility-column modifiers these columns move only
  # in HIUs that already have a member flag change, so those scenarios are unchanged.
  neq <- function(a, b) (is.na(a) != is.na(b)) | (!is.na(a) & !is.na(b) & a != b)
  h0c <- F0$fam$hiu; h1c <- fam$hiu
  chg_ptc_h <- rep(FALSE, nrow(h1c))
  for (nm in intersect(c("ptc_reporter", "ptc_base_elig", "fpl_proj", "magi_proj", "fpl_proj_mkt", "mkt_sub_adj", "n_ptc_elig", "rate_elig"), intersect(names(h0c), names(h1c))))
    chg_ptc_h <- chg_ptc_h | neq(h1c[[nm]], h0c[[nm]])
  if (all(c("ptc_elig_m") %in% names(m0)) && "ptc_elig_m" %in% names(m1)) chg_ptc_h[unique(m1$h[neq(m1$ptc_elig_m, m0$ptc_elig_m)])] <- TRUE
  rm(h0c, h1c)
  struct <- sort(unique(m1$h[chg_struct_m])); anyc <- sort(union(unique(m1$h[chg_struct_m | chg_bar_m]), which(chg_ptc_h)))
  chg_h <- logical(nrow(fam$hiu)); chg_h[anyc] <- TRUE
  disp_m <- m0$pub & !m1$pub
  disp_ad <- disp_m & m1$A_AGE >= 19                                         # displaced ADULTS (the ECD exposure guardrail, p2_ecd_guardrail)
  disp_adult_w <- c(rowsum(m1$wgt * disp_ad, m1$h, reorder = TRUE)); disp_adult_n <- c(rowsum(as.integer(disp_ad), m1$h, reorder = TRUE))
  F <- F0
  if (length(anyc)) F$fam <- fam        # hiu / mem now carry the scenario's flags and credit eligibility (fm_ptc_eligibility ran in build_families)
  if (length(struct)) {                 # ptc_barred-only HIUs need nothing more: moments, claims, type counts and shifters do not read the bar
    plans <- base_cal$plans
    im <- which(m1$h %in% struct)
    ms <- data.table::copy(m1[im]); ms[, h := match(h, struct)]
    hs <- data.table::copy(fam$hiu[struct]); hs[, h := seq_len(.N)]
    sub <- list(mem = ms, hiu = hs, Sp = fam$Sp[im, , drop = FALSE])
    mom_s <- tk("moments_changed", fm_all_moments(sub, plans, prm)); ca_s <- tk("claims_changed", fm_claims_all(sub, plans, prm)); tc_s <- tk("tc_changed", fm_type_counts(sub, dual = !is.null(F0$cal$dual), split_mcd = isTRUE(prm$regularize_shifters)))
    mom <- F0$mom
    for (k in names(mom)) {
      mom[[k]]$e[struct] <- mom_s[[k]]$e
      mom[[k]]$v[struct] <- mom_s[[k]]$v
      if (!is.null(mom_s[[k]]$O)) mom[[k]]$O[struct, ] <- mom_s[[k]]$O
    }
    ca <- F0$ca; for (k in names(ca)) ca[[k]][struct] <- ca_s[[k]]
    tc <- F0$tc; for (t in names(tc$N)) { tc$N[[t]][struct, ] <- tc_s$N[[t]]; tc$W[[t]][struct, ] <- tc_s$W[[t]] }
    if (!is.null(tc_s$ND)) tc$ND[struct, ] <- tc_s$ND
    seg0 <- F0$cal$segment
    seg <- if (is.null(seg0)) NULL else list(d = seg0$d, ex_num = as.numeric(seg0$exposed), types = names(seg0$d))
    # Member counts of DISPLACED members by type MKT / OFF per alternative (rows of changed HIUs), for the sensitivity rules.
    Nd <- NULL
    if (shifter_rule != "base_cell" && any(disp_m)) {
      Nd <- stats::setNames(lapply(c("MKT", "OFF"), function(t) matrix(0, nrow(fam$hiu), length(fm_alts), dimnames = list(NULL, fm_alts))), c("MKT", "OFF"))
      dsub <- disp_m[im]
      for (a in fm_alts) {
        ty <- fm_member_type(a, fm_member_cover(ms, a))
        for (t in c("MKT", "OFF")) Nd[[t]][struct, a] <- c(rowsum(as.numeric(ty == t & dsub), ms$h, reorder = TRUE))
      }
    }
    Nn <- NULL                                                              # Phase 5: newly ELIGIBLE members of type MCD, per alternative (only when the rule is on)
    Nn_rep <- NULL                                                          # G5 (mcd_split only): the part of Nn that is reporters only (MCD_rep)
    if (new_mcd_rule != "base_cell") {
      new_m <- !m0$pub & m1$pub
      if (any(new_m)) {
        Nn <- matrix(0, nrow(fam$hiu), length(fm_alts), dimnames = list(NULL, fm_alts))
        if (mcd_split) Nn_rep <- Nn
        nsub <- new_m[im]; rsub <- !(ms$medicaid_chip_elig_rules %in% TRUE)
        for (a in fm_alts) {
          ty <- fm_member_type(a, fm_member_cover(ms, a))
          Nn[struct, a] <- c(rowsum(as.numeric(ty == "MCD" & nsub), ms$h, reorder = TRUE))
          if (mcd_split) Nn_rep[struct, a] <- c(rowsum(as.numeric(ty == "MCD" & nsub & rsub), ms$h, reorder = TRUE))
        }
      }
    }
    if (!is.null(Nn_rep) && new_mcd_rule == "donor_cell" && any(Nn_rep > 0)) stop("new_mcd_rule = \"donor_cell\": newly eligible family members who are reporters only (MCD_rep) have no donor rule.", call. = FALSE)
    tcN <- tc$N
    if (!is.null(Nd) && shifter_rule == "neutral") for (t in c("MKT", "OFF")) tcN[[t]] <- tcN[[t]] - Nd[[t]]    # displaced members contribute 0 for MKT / OFF
    if (!is.null(Nn) && new_mcd_rule == "neutral") {                          # newly eligible members contribute 0 for MCD (Phase 5)
      if (mcd_split) { tcN[["MCD_elig"]] <- tcN[["MCD_elig"]] - (Nn - Nn_rep); tcN[["MCD_rep"]] <- tcN[["MCD_rep"]] - Nn_rep }   # G5: the split types
      else tcN[["MCD"]] <- tcN[["MCD"]] - Nn
    }
    shift <- fm_apply_shifters(tcN, F0$cal$delta, F0$cal$cells, F0$cal$tau, seg, fm_dual_arg(F0$cal, tc$ND), tau_scale = fm_tau_scale_of(F0$cal))     # base delta / cells / tau / segment on the scenario's counts
    if (!is.null(Nd) && shifter_rule == "donor_cell") for (t in c("MKT", "OFF")) {
      ab_f <- if (is.null(prm$shifter_age_cuts_groups)) fam$hiu$age_band else cm_age_band_group(fam$hiu$head_age, prm, t)
      dk <- unname(base_cal$donor$F[[t]][paste(fam$hiu$fpl_band, ab_f, sep = "|")])
      dv <- unname(F0$cal$delta[[t]][dk]); dv[is.na(dv)] <- 0                        # no donor = neutral
      cv <- unname(F0$cal$delta[[t]][F0$cal$cells[[t]]])
      shift <- shift + Nd[[t]] * (dv - cv)
    }
    if (!is.null(Nn) && new_mcd_rule == "donor_cell") {                       # Phase 5: newly eligible members take the donor cell's MCD delta
      mt <- if (mcd_split) "MCD_elig" else "MCD"                              # G5: under the split the newly eligible (rule-eligible) members are counted in MCD_elig
      ab_f <- if (is.null(prm$shifter_age_cuts_groups)) fam$hiu$age_band else cm_age_band_group(fam$hiu$head_age, prm, mt)
      dkm <- unname(donor_mcd$F[paste(fam$hiu$fpl_band, ab_f, sep = "|")])
      dvm <- unname(F0$cal$delta[[mt]][dkm]); dvm[is.na(dvm)] <- 0         # no donor = neutral
      cvm <- unname(F0$cal$delta[[mt]][F0$cal$cells[[mt]]]); if (mcd_split) cvm[is.na(cvm)] <- 0   # an NA own cell (MCD_elig pools zero-target cells to NA) has shifter 0, as cm_cell_value
      shift <- shift + Nn * (dvm - cvm)
    }
    if (!is.null(Nn) && new_mcd_rule == "anchored_decay") {                   # MediKids Phase A: anchored f_138_250 donor with exponential income decay above fpl0
      ab_f <- if (is.null(prm$shifter_age_cuts_groups)) fam$hiu$age_band else cm_age_band_group(fam$hiu$head_age, prm, "MCD")
      dvm <- p5_anchored_decay_delta(fam$hiu$fpl, ab_f, F0$cal$delta[["MCD"]], fam$hiu$fpl_band, prm$new_mcd_decay_fpl0, prm$new_mcd_decay_rate)
      cvm <- unname(F0$cal$delta[["MCD"]][F0$cal$cells[["MCD"]]])
      shift <- shift + Nn * (dvm - cvm)
    }
    F$mom <- mom; F$ca <- ca; F$tc <- tc; F$cal$shift <- shift
    # G5: the rule's correction to the shifter matrix (rule minus the base_cell matrix on the same counts), kept only when a rule is on, so that the
    # full-offer universe (eo_gain_universe(), which recomputes the matrix from the counts) can re-apply it (score_policy). Affine shifters: exact as
    # long as offer gains do not change the newly eligible members' counts (checked there).
    if (new_mcd_rule != "base_cell" && !is.null(Nn))
      F$cal$rule_adj <- shift - fm_apply_shifters(tc$N, F0$cal$delta, F0$cal$cells, F0$cal$tau, seg, fm_dual_arg(F0$cal, tc$ND), tau_scale = fm_tau_scale_of(F0$cal))
    # Observed alternative forced available only where it is still reachable (budget ignored); fm_observed_alt() is not re-run.
    pf <- fm_premiums(fam, prm, base_cal$sched_base); pf$C[] <- 0
    Ael <- fm_availability(fam, prm, pf)
    F$force <- Ael[cbind(seq_len(nrow(Ael)), F0$oa$idx)]
    F$prem0 <- NULL; F$A0 <- NULL
    if (alpha_rule == "scenario") {      # sensitivity: nest allocation from the scenario's members and availability (undefined entries keep the base value)
      pf1 <- fm_premiums(fam, prm, base_cal$sched_base)
      A1 <- fm_availability(fam, prm, pf1); A1[cbind(seq_len(nrow(A1)), F0$oa$idx)[F$force, , drop = FALSE]] <- TRUE; A1 <- fm_pub_dominance(A1, F, prm)   # D87
      alpha <- fm_alpha(fam, A1, fallback = F0$alpha)
      F$alpha <- alpha; F$probs <- function(V, A) gnl_probs(V, A, alpha, prm$mu_family, cm_choice_beta(prm))
    }
  }
  # mBk (design v4): the second family object and the composite pieces; nothing is computed when the field is FALSE
  if (isTRUE(mk_family_alt) && length(struct)) F$k <- tk("fam_k", p5_build_fam_k(fam, p_scen, snap, F0, base_cal, prm, seg, mk_lambda, mk_test_mask_k))
  V0 <- tk("eo_setup", eo_setup(S, F, prm))
  tm$total <- proc.time()[["elapsed"]] - t00
  ss_out <- list(S = S, F = F, V0 = V0, fast_path = FALSE, n_changed_singles = sum(chg_s), n_changed_hiu = length(anyc), n_struct_hiu = length(struct),
       changed_hiu = anyc, chg_s = chg_s, chg_h = chg_h, n_displaced_singles = sum(disp_s), n_displaced_members = sum(disp_m),
       disp_adult_w = disp_adult_w, disp_adult_n = disp_adult_n, timing_s = tm)
  # Route S: n_changed_singles and n_displaced_singles are counts of BASE rows (pre-split); chg_s is split-aligned later in par_apply_scenario (chg_s0 keeps the unsplit mask)
  if (cm_par_on(S0$d)) { ss_out$par <- list(applied = FALSE); ss_out$held_newly_eligible <- par_held_newly_eligible(p_scen, snap$medicaid_chip_elig_hisim, S0, F0) }   # Route S only
  ss_out
}

# ---- 3. Reporting helpers ------------------------------------------------------------------------------------
# Neumaier compensated summation (v0.3.10 N1): eliminates O(N * eps) drift on arm64 without any residual plug.
neumaier_sum <- function(x, block = 64L) {
  n <- length(x)
  if (n == 0L) return(0)
  if (n <= 512L) {
    s <- 0; c_err <- 0
    for (i in seq_len(n)) {
      xi <- x[i]; t <- s + xi
      if (abs(s) >= abs(xi)) c_err <- c_err + ((s - t) + xi) else c_err <- c_err + ((xi - t) + s)
      s <- t
    }
    return(s + c_err)
  }
  s <- 0; c_err <- 0
  starts <- seq.int(1L, n, by = block)
  for (st in starts) {
    en <- min(st + block - 1L, n)
    xi <- sum(x[st:en])
    t <- s + xi
    if (abs(s) >= abs(xi)) c_err <- c_err + ((s - t) + xi) else c_err <- c_err + ((xi - t) + s)
    s <- t
  }
  s + c_err
}

neumaier_colsums <- function(M, block = 64L) {
  n <- nrow(M); k <- ncol(M)
  if (n == 0L) return(stats::setNames(numeric(k), colnames(M)))
  s <- numeric(k); c_err <- numeric(k)
  starts <- seq.int(1L, n, by = block)
  for (st in starts) {
    en <- min(st + block - 1L, n)
    x <- colSums(M[st:en, , drop = FALSE])
    t <- s + x
    hi <- abs(s) >= abs(x)
    c_err <- c_err + ifelse(hi, (s - t) + x, (x - t) + s)
    s <- t
  }
  stats::setNames(s + c_err, colnames(M))
}

# Family group persons (millions) per HIU for an evaluation's probabilities fP, in BOTH counting conventions (reporting only):
#   esi_priority: the model's convention (a cover-D child counts as ESI only; tc$W), columns UN, MCD, ESI, MKT, OFF;
#   any_source:   CBO's convention (a person with several sources counts in each): the D children also count in MCD, and the memo
#                 column DUAL_ESI_MCD holds them, so UN + MCD + ESI + MKT + OFF - DUAL_ESI_MCD = persons (51298 Table 1 fn i).
# fk (mBk, design v4): NULL = as always; else fP is the COMPOSITE probability, the M-variant part is fP * (1 - Pi) and the k-variant part is fk$Pk on the k-eligible HIUs.
p2_family_groups <- function(F, fP, fk = NULL) {
  gn <- c("UN", "MCD", "ESI", "MKT", "OFF")
  fPM <- if (is.null(fk)) fP else fP * (1 - fk$Pi)
  gp <- do.call(cbind, stats::setNames(lapply(gn, function(t) rowSums(fPM * F$tc$W[[t]]) / 1e6), gn))
  if (!is.null(fk)) for (t in gn) gp[fk$kk, t] <- gp[fk$kk, t] + rowSums(fk$Pk * fk$tc$W[[t]]) / 1e6
  dual <- rowSums(fPM * fm_dual_weights(F$fam)) / 1e6
  ga <- gp; ga[, "MCD"] <- ga[, "MCD"] + dual; ga <- cbind(ga, DUAL_ESI_MCD = dual)
  list(esi_priority = gp, any_source = ga)
}

# Coverage by group in millions of persons for the MODELED population only (singles and families; held-constant persons, among them
# Medicaid enrollees with other coverage or disability, are outside S and F and are reported separately). Bands on BOTH income
# measures: annual MAGI FPL (fpl = pe_aca_magi_fpl_pct, the PRIMARY measure) and fpl_cell (projected income for marketplace enrollees,
# what the shifter cells use). unit_set: "all", "changed_only" (units whose eligibility columns changed) and "unchanged_spillover"
# (units whose eligibility did not change; their coverage moves through premiums and offers). convention: "esi_priority" (the model's
# old count) and "any_source" (headline; people with two sources count in both, with the DUAL_ESI_MCD memo group; singles have no duals).
p2_coverage <- function(S, F, e, chg_s = NULL, chg_h = NULL, stable_sum = FALSE) {
  gs <- cbind(UN = e$sP[, "UN"], MCD = e$sP[, "MCD"], ESI = e$sP[, "ESI"], MKT = rowSums(e$sP[, c("mB", "mS", "mG")]), OFF = rowSums(e$sP[, c("oB", "oS", "oG")]))
  if ("PAR" %in% colnames(e$sP)) gs <- cbind(gs, PAR = e$sP[, "PAR"])      # Route S: PAR on its own line beside ESI (never inside ESI)
  gs <- gs * (S$d$wgt / 1e6)
  fg <- p2_family_groups(F, e$fP, e$fk)
  if ("PAR" %in% colnames(gs)) fg <- lapply(fg, function(m) cbind(m, PAR = 0))
  hu <- F$fam$hiu
  if (is.null(chg_s)) chg_s <- rep(FALSE, nrow(gs)); if (is.null(chg_h)) chg_h <- rep(FALSE, nrow(hu))
  if (length(chg_s) != nrow(gs) || length(chg_h) != nrow(hu)) stop("p2_coverage: the unit-set masks do not match the rows of the evaluation (split vs unsplit singles?).", call. = FALSE)
  sets <- list(all = list(s = rep(TRUE, nrow(gs)), f = rep(TRUE, nrow(hu))), changed_only = list(s = chg_s, f = chg_h), unchanged_spillover = list(s = !chg_s, f = !chg_h))
  one <- if (isTRUE(stable_sum)) {
    function(scope, G, fc, fa, mask, set) data.table::rbindlist(lapply(c("fpl", "fpl_cell"), function(def) {
      b <- p2_band(if (def == "fpl_cell") fc else fa)[mask]; Gm <- G[mask, , drop = FALSE]
      gnames <- colnames(Gm)
      bnames <- unique(b)
      if (!length(bnames)) {
        r <- data.table::data.table(band = rep("ALL", length(gnames)), group = gnames, millions = 0)
      } else {
        rows_b <- lapply(bnames, function(bn) {
          idx <- which(b == bn)
          cs <- neumaier_colsums(Gm[idx, , drop = FALSE])
          data.table::data.table(band = bn, group = gnames, millions = unname(cs))
        })
        rb <- data.table::rbindlist(rows_b, use.names = TRUE)
        all_vals <- vapply(gnames, function(gn) neumaier_sum(rb[group == gn, millions]), numeric(1))
        r <- rbind(rb, data.table::data.table(band = "ALL", group = gnames, millions = unname(all_vals)), use.names = TRUE)
      }
      r[, `:=`(scope = scope, fpl_def = def, unit_set = set)]
      r }))
  } else {
    function(scope, G, fc, fa, mask, set) data.table::rbindlist(lapply(c("fpl", "fpl_cell"), function(def) {
      b <- p2_band(if (def == "fpl_cell") fc else fa)[mask]; G <- G[mask, , drop = FALSE]
      long <- data.table::data.table(band = rep(b, ncol(G)), group = rep(colnames(G), each = nrow(G)), millions = as.vector(G))
      r <- long[, .(millions = sum(millions)), by = .(band, group)]
      r <- rbind(r, long[, .(band = "ALL", millions = sum(millions)), by = group], use.names = TRUE)
      r[, `:=`(scope = scope, fpl_def = def, unit_set = set)]
      r }))
  }
  conv <- function(cv) {
    G_f <- fg[[cv]]; G_s <- if (cv == "any_source") cbind(gs, DUAL_ESI_MCD = 0) else gs
    out <- data.table::rbindlist(lapply(names(sets), function(nm) {
      s <- one("singles", G_s, S$d$fpl_cell, S$d$fpl, sets[[nm]]$s, nm); f <- one("families", G_f, hu$fpl_cell, hu$fpl, sets[[nm]]$f, nm)
      tot <- if (isTRUE(stable_sum)) {
        rbind(s, f)[, .(millions = neumaier_sum(millions)), by = .(band, group, fpl_def, unit_set)][, scope := "total"]
      } else {
        rbind(s, f)[, .(millions = sum(millions)), by = .(band, group, fpl_def, unit_set)][, scope := "total"]
      }
      rbind(s, f, tot, use.names = TRUE) }))
    # Fill empty band x group cells with 0 so base and scenario tables line up.
    grid <- data.table::CJ(scope = c("singles", "families", "total"), fpl_def = c("fpl", "fpl_cell"), band = c("0-50", "50-100", "100-138", "138-200", "200+", "NA", "ALL"),
                           group = colnames(G_f), unit_set = names(sets))
    out <- out[grid, on = names(grid)][is.na(millions), millions := 0]
    out <- out[!(band == "NA" & millions == 0)]
    out[, convention := cv]; out
  }
  out <- rbind(conv("any_source"), conv("esi_priority"))
  data.table::setcolorder(out, c("scope", "fpl_def", "unit_set", "convention", "band", "group", "millions")); data.table::setorder(out, scope, fpl_def, unit_set, convention, band, group)
  out[]
}

# ECD EXPOSURE GUARDRAIL (design decision, Phase 3): displaced ADULTS (Medicaid-eligible in the base, not in the scenario, age 19+) who sit in
# HIUs where the dual-coverage alternative ECD1 is live: the scenario HIU has a public-eligible child (has_pubkid), a first offer and two
# or more members who can buy non-public coverage (n_off >= 2). Reports the count (persons, millions, and unweighted members), the share in
# such HIUs, and the predicted ECD1 probability of those displaced adults' HIUs (weighted by the displaced adults) and of all such HIUs.
p2_ecd_guardrail <- function(ss, F, e) {
  hu <- F$fam$hiu; w <- ss$disp_adult_w; q <- hu$has_pubkid & hu$offer1 & hu$n_off >= 2
  fw <- hu$W / hu$n_mod; p1 <- e$fP[, "ECD1"]
  list(displaced_adults_m = sum(w) / 1e6, displaced_adults_unweighted = sum(ss$disp_adult_n),
       in_exposed_hiu_m = sum(w[q]) / 1e6, in_exposed_hiu_unweighted = sum(ss$disp_adult_n[q]),
       share_in_exposed_hiu = if (sum(w) > 0) sum(w[q]) / sum(w) else NA_real_,
       n_exposed_hiu = sum(q), n_exposed_hiu_with_displaced_adults = sum(q & w > 0),
       ecd1_prob_displaced_adults = if (sum(w[q]) > 0) sum(w[q] * p1[q]) / sum(w[q]) else NA_real_,
       ecd1_prob_all_exposed_hiu = if (any(q)) sum(fw[q] * p1[q]) / sum(fw[q]) else NA_real_,
       definition = "displaced adults = base pub TRUE, scenario pub FALSE, age >= 19; exposed HIU = has_pubkid & offer1 & n_off >= 2 (scenario table)")
}

# Credit outlay of the own-marketplace alternatives only (the old proj_ptc(): excludes SM1/SM2 and offer-dropped states).
# Billions, annual, 2026 income units. A local copy so that this file does not depend on 13_projection.R.
p2_ptc_own_mkt <- function(S, F, e, fac) {
  if (!is.null(e$po)) return(po_ptc_own(S, F, e))   # public option (R/28)
  mk <- c(B = "mB", S = "mS", G = "mG")
  s <- sum(S$d$wgt * rowSums(sapply(names(mk), function(t) e$sP[, mk[[t]]] * pmin(e$sp$ptc, e$sp$gross[, t]))))
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  fv <- tier_factor(fac)
  g_elig <- sweep(e$fp$gross1_elig[, c("mB", "mS", "mG")], 2, unlist(fv[c("B", "S", "G")]), "*")
  fk <- e$fk                                          # mBk (stage B): NULL = as always
  PM <- if (is.null(fk)) e$fP else e$fP * (1 - fk$Pi)
  f <- sum(fw * rowSums(sapply(1:3, function(j) PM[, mk[[j]]] * pmin(e$fp$ptc, g_elig[, j]))))
  if (!is.null(fk)) { g_k <- sweep(fk$fp$gross1_elig[, c("mB", "mS", "mG")], 2, unlist(fv[c("B", "S", "G")]), "*")
    f <- f + sum(fw[fk$kk] * rowSums(sapply(1:3, function(j) fk$Pk[, mk[[j]]] * pmin(fk$fp$ptc, g_k[, j])))) }
  (s + f) / 1e9
}

# ---- 4. score_policy -------------------------------------------------------------------------------------------
# scenario_spec fields (all optional except sched_scen):
#   label; sched_scen (credit schedule list, e.g. applicable_pct_schedules()$enhanced); elig_modifier (function(p) -> p or NULL);
#   shifter_rule ("base_cell" | "neutral" | "donor_cell"); alpha_rule ("base" | "scenario"); new_mcd_rule ("base_cell" | "neutral" | "donor_cell", Phase 5);
#   offers (list(mode = "none"|"perm"|"temp"|"kappa", kappa = NULL)); premium_loop ("solve" | "fixed" = base premium factors); year (2026 only).
#   d88_hold_ungated (TRUE | FALSE, default FALSE; Step 6): the D88 sensitivity, attached as out$d88 by d88_hold_apply(out, base_cal, ss, e, prm).
# The premium loop and the offer response are anchored on the BASE calibration (R0, b0 silver components, base evaluation, base phi,
# and the base state's offer values), never on the scenario state they are run on.
# The base-state gain universe for a public option run (Step 6 G4): the scenario universe with the plan removed. With offer_gain_dw = "holders"
# eo_scenario() otherwise takes the gainers' BASE offer value from the scenario universe, which carries the plan, so a gainer's own dW would
# omit the plan's direct effect. eo_setup() variants (V0) do not depend on $po, so they are reused.
# The no-plan base applies only where eo_scenario() reads gain$base at all (p2_gain_reads_base(): offer_gain_dw != "holders" or synthetic
# firms on); otherwise the gainers' cell-level gain rule never reads a gainer's own base value. p2_gain_base() selects it.
p2_gain_base_noplan <- function(gain) { gb <- gain; gb$S$po <- NULL; gb$F$po <- NULL; gb$base <- NULL; gb }
# Step 6 Wave 2 (code-error fix, the class of the G4 gainer bug): eo_scenario() (R/11_employer_offers.R, the gainers' base WTP block) reads
# gain$base for the gainers' BASE offer value whenever offer_gain_dw != "holders" OR synthetic firms are on (L and A set
# synthetic_firms_file), and falls back to the scenario universe when gain$base is NULL. Before the fix score_policy() built the base-world
# universe only when offer_gain_dw != "holders" (and for mBk), so on L and A an eligibility scenario's gainers took their base offer value
# from the scenario universe, which carries the eligibility change: a gainer's own dW omitted the change's direct effect.
p2_gain_reads_base <- function(prm) !identical(prm$offer_gain_dw, "holders") || !is.null(prm$synthetic_firms_file)
# gain$base for score_policy() (and the projection's public option, run_projection.R). same_world: the scenario state IS the base world
# apart from a public option (no elig_modifier, the fast-path state, no mBk composite); then the scenario universe without the plan is the
# base-world universe (NULL = eo_scenario() uses the scenario universe itself, identical inputs). Otherwise the base-world universe is built from
# the base calibration state and a FRESH base person file (with p_file the modifier edits the read table in place). NULL when not read.
p2_gain_base <- function(gain, base_cal, same_world, po) {
  if (!p2_gain_reads_base(base_cal$prm)) return(NULL)
  if (same_world) return(if (po) p2_gain_base_noplan(gain) else NULL)
  eo_gain_universe(base_cal$S, base_cal$F, p2_person_file(base_cal), base_cal$prm, base_cal$plans)
}

# include: any of "state" (scenario S, F, V0), "eval" (the raw evaluation, for tests and follow-on work).
score_policy <- function(base_cal, scenario_spec, include = character(0)) {
  stopifnot(inherits(base_cal, "base_cal"))
  known <- c("label", "sched_scen", "elig_modifier", "shifter_rule", "alpha_rule", "offers", "premium_loop", "year", "displaced_income", "displaced_band", "displaced_seed", "new_mcd_rule", "mk_family_alt", "mk_lambda", "mcd_oop_1925", "force_full", "par_iter_tol", "mk_test_mask_k", "po", "d88_hold_ungated")
  bad <- setdiff(names(scenario_spec), known)
  if (length(bad)) stop("score_policy: unknown scenario_spec field(s): ", paste(bad, collapse = ", "), ". Known: ", paste(known, collapse = ", "), ".", call. = FALSE)
  sp <- utils::modifyList(list(label = "scenario", elig_modifier = NULL, shifter_rule = "base_cell", alpha_rule = "base", new_mcd_rule = "base_cell", mk_family_alt = FALSE, mk_lambda = 0.1, mk_test_mask_k = FALSE,
                               offers = list(mode = "none", kappa = NULL), premium_loop = "solve", year = 2026L, mcd_oop_1925 = NA_real_, force_full = FALSE, par_iter_tol = 0.02), scenario_spec)
  if (is.null(sp$sched_scen)) stop("score_policy: scenario_spec$sched_scen is required.", call. = FALSE)
  if (!sp$shifter_rule %in% c("base_cell", "neutral", "donor_cell")) stop("shifter_rule must be \"base_cell\", \"neutral\" or \"donor_cell\".", call. = FALSE)
  if (!sp$alpha_rule %in% c("base", "scenario")) stop("alpha_rule must be \"base\" or \"scenario\".", call. = FALSE)
  if (!sp$new_mcd_rule %in% c("base_cell", "neutral", "donor_cell", "anchored_decay")) stop("new_mcd_rule must be \"base_cell\", \"neutral\", \"donor_cell\" or \"anchored_decay\".", call. = FALSE)
  if (!identical(as.integer(sp$year), 2026L)) stop("score_policy: year 2026 only (a year-t base_cal comes from the projection code).", call. = FALSE)
  # Step 6 Wave 2: a modifier that changes columns outside p2_elig_cols (attr needs_force_full, e.g. p3_pl119_71302(): mkt_sub_adj / fpl_proj_mkt)
  # would hit build_scenario_state()'s fast path and be scored as the base world; refuse it rather than return a silent zero.
  if (isTRUE(attr(sp$elig_modifier, "needs_force_full")) && !isTRUE(sp$force_full))
    stop("score_policy: the elig_modifier changes columns the fast path does not compare (attr needs_force_full, e.g. p3_pl119_71302()); set scenario_spec$force_full = TRUE.", call. = FALSE)
  if (!sp$premium_loop %in% c("solve", "fixed")) stop("premium_loop must be \"solve\" or \"fixed\".", call. = FALSE)
  if (!is.null(sp$d88_hold_ungated) && !(isTRUE(sp$d88_hold_ungated) || isFALSE(sp$d88_hold_ungated))) stop("d88_hold_ungated must be TRUE or FALSE.", call. = FALSE)
  # D88 is preregistered for the credit extension's arm P only; with another module's composite it would have no registered meaning.
  if (isTRUE(sp$d88_hold_ungated) && (!is.null(sp$po) || isTRUE(sp$mk_family_alt))) stop("score_policy: d88_hold_ungated does not combine with po or mk_family_alt (D88 applies to the extension's arm P only).", call. = FALSE)
  mode <- sp$offers$mode
  if (isTRUE(base_cal$prm$sg_par) && !identical(mode, "none")) stop("score_policy: sg_par supports offers$mode = \"none\" only (the drop logic and pid matches are not built for split rows).", call. = FALSE)
  if (!is.na(sp$mcd_oop_1925) && !isTRUE(base_cal$prm$sg_par)) stop("score_policy: mcd_oop_1925 is set but sg_par is OFF.", call. = FALSE)
  if (!mode %in% c("none", "perm", "temp", "kappa")) stop("offers$mode must be none, perm, temp or kappa.", call. = FALSE)
  if (mode != "none" && is.null(base_cal$V0)) stop("Offer response needs calibrated kept- and dropped-offer states.", call. = FALSE)
  prm <- base_cal$prm; sched_base <- base_cal$sched_base; sched_scen <- sp$sched_scen
  tm <- list(); t00 <- proc.time()[["elapsed"]]
  tk <- function(label, expr) { r <- p2_time(tm, label, expr); tm <<- r$tm; r$v }
  di <- list(rule = if (is.null(sp$displaced_income)) "none" else sp$displaced_income, band = if (is.null(sp$displaced_band)) c(50, 100) else sp$displaced_band,
             seed = if (is.null(sp$displaced_seed)) 20261129L else sp$displaced_seed)
  if (!identical(di$rule, "none") && isTRUE(base_cal$prm$offer_two_way)) stop("score_policy: displaced_income with offer_two_way is not supported.", call. = FALSE)
  # Step 6 Wave 0: these refusals lift only when the module registers an offer evaluator (11_employer_offers.R registry) and,
  # for two-way offers, claims the gain universe; a module that has not been built keeps the old refusal.
  mbk_eo <- eo_composite_get("mbk"); po_eo <- eo_composite_get("po")
  if (isTRUE(sp$mk_family_alt) && mode != "none" && is.null(mbk_eo)) stop("score_policy: mk_family_alt does not support offer response (offers$mode must be \"none\").", call. = FALSE)
  if (isTRUE(sp$mk_family_alt) && isTRUE(base_cal$prm$offer_two_way) && !isTRUE(mbk_eo$gain_universe)) stop("score_policy: mk_family_alt does not support offer_two_way.", call. = FALSE)
  if (!is.null(sp$po)) {   # public option (R/28_public_option.R): a po_config() list; unsupported combinations are refused, not approximated
    if (isTRUE(sp$mk_family_alt)) stop("score_policy: po does not support mk_family_alt.", call. = FALSE)
    if (isTRUE(prm$offer_two_way) && !isTRUE(po_eo$gain_universe)) stop("score_policy: po does not support offer_two_way (the gain universe has no public-option evaluator).", call. = FALSE)
    if (isTRUE(prm$sg_par)) stop("score_policy: po does not support sg_par.", call. = FALSE)
    if (sp$premium_loop != "solve") stop("score_policy: po needs premium_loop = \"solve\".", call. = FALSE)
    if (is.null(base_cal$b0)) stop("score_policy: po needs the silver-load base components (b0).", call. = FALSE)
  }
  ss <- tk("scenario_state", build_scenario_state(base_cal, sp$elig_modifier, sp$shifter_rule, sp$alpha_rule, displaced_income = di, new_mcd_rule = sp$new_mcd_rule, mk_family_alt = sp$mk_family_alt, mk_lambda = sp$mk_lambda, mcd_oop_1925 = sp$mcd_oop_1925, force_full = sp$force_full, mk_test_mask_k = sp$mk_test_mask_k))
  if (cm_par_on(ss$S$d)) ss <- tk("par_scenario", par_apply_scenario(ss, base_cal, sched_scen, prm))   # Route S: transition sub-rows (needs the scenario schedule)
  if (!is.null(sp$po)) { ss$S <- po_attach_singles(ss$S, sp$po, base_cal$b0$L); ss$F <- po_attach_families(ss$F, sp$po, base_cal$b0$L) }
  S <- ss$S; F <- ss$F; V0 <- ss$V0; R0 <- base_cal$R0; be <- base_cal$base_eval
  dv <- NULL; offers <- NULL
  if (mode == "none") {
    e <- tk("premium_loop", if (sp$premium_loop == "solve") solve_premiums(S, F, prm, sched_scen, R0, verbose = FALSE, base = be, b0 = base_cal$b0)
                            else { x <- eval_both(S, F, prm, sched_scen, base_cal$factors_base); x$factors <- base_cal$factors_base; x$phi <- 1; x })
  } else {
    if (sp$premium_loop != "solve") stop("Offers need the premium loop (premium_loop = \"solve\").", call. = FALSE)
    kappa <- if (mode == "kappa") sp$offers$kappa else eo_kappa(prm, mode)
    if (!is.numeric(kappa) || (mode == "kappa" && length(kappa) != 1L)) stop("offers$kappa must be one number.", call. = FALSE)
    gain <- NULL
    if (isTRUE(prm$offer_two_way)) {   # Phase 4 T2d: the full-offer universe of the scenario state (same person file as the state)
      if (sp$shifter_rule != "base_cell") stop("offer_two_way: shifter_rule must be base_cell.", call. = FALSE)
      # G5: neutral and donor_cell are carried into the universe through F$cal$rule_adj (below); anchored_decay is not.
      if (sp$new_mcd_rule == "anchored_decay") stop("offer_two_way: new_mcd_rule = \"anchored_decay\" is not supported (eo_gain_universe recomputes the shifter matrix from the base delta).", call. = FALSE)
      p0 <- p2_person_file(base_cal)
      snap_k <- if (is.null(F$k)) NULL else stats::setNames(lapply(c("medicaid_chip_elig_hisim", "medicaid_chip_elig_rules"), function(nm) p2_elig_col(p0, nm) & TRUE),
                                                             c("medicaid_chip_elig_hisim", "medicaid_chip_elig_rules"))   # BASE flags, copied before the modifier can edit p0 in place
      p_s <- if (is.null(sp$elig_modifier)) data.table::copy(p0) else sp$elig_modifier(if (is.null(base_cal$p_base)) p0 else data.table::copy(p0))
      gain <- tk("gain_universe", eo_gain_universe(S, F, p_s, prm, base_cal$plans))
      if (!is.null(F$cal$rule_adj) && gain$n_struct_hiu > 0) {   # G5: the universe recomputed the shifter matrix from the counts; re-apply the new_mcd_rule correction
        # The pid check suffices: a gained offer changes the type counts of its holder only (is_o1 / is_o2 mark holders only,
        # R/07_family_data.R:89), so if no gainer is newly eligible, no newly eligible member's counts move with the offer.
        newm <- F$fam$mem$pid[F$fam$mem$pub & !base_cal$F$fam$mem$pub]
        if (any(gain$nh$pid %in% newm)) stop("offer_two_way: a gainer is a newly eligible member; the new_mcd_rule correction would change with the offer.", call. = FALSE)
        gain$F$cal$shift <- gain$F$cal$shift + F$cal$rule_adj
      }
      if (!is.null(F$k)) gain$F$k <- tk("fam_k_universe", p5_k_gain_universe(F$k, gain, p_s, snap_k, S, F, base_cal, prm))   # G5: the k variant with the gainers' offers
      rm(p_s, snap_k)
      # The gainers' base offer value comes from the BASE world, as the holders' comes from base_state: built whenever eo_scenario() reads it
      # (Wave 2 fix; subsumes the G4 public-option rule, p2_gain_base_noplan, and the G5 mBk rule: for mBk the program is the eligibility change).
      same_world <- is.null(sp$elig_modifier) && isTRUE(ss$fast_path) && is.null(F$k)
      gain$base <- tk("gain_universe_base", p2_gain_base(gain, base_cal, same_world, !is.null(sp$po)))
      rm(p0)
    }
    e <- tk("offers_and_loop", eo_scenario(S, F, prm, sched_base, sched_scen, R0, kappa, V0 = V0, h = base_cal$holders, base = be, phi_base = base_cal$phi_base,
                                           b0 = base_cal$b0, base_state = list(S = base_cal$S, F = base_cal$F, V0 = base_cal$V0), gain = gain,
                                           P_prev = sp$offers$P_prev, P0_override = sp$offers$P0_override))
    if (is.null(gain)) dv <- eo_drop_vectors(e$holders, S, F)
    else {
      ss$esi_fixed_offers <- list(S = S, F = F)
      dv <- e$dv; S <- gain$S; F <- gain$F; V0 <- gain$V0; ss$S <- S; ss$F <- F; ss$V0 <- V0
    }
    offers <- list(mode = mode, kappa = kappa, offers_lost_m = e$passes[.N, offers_lost_m], passes = e$passes, drop_vectors = dv,
                   P_state = e$P_state, P0_state = e$P0_state, outer_gap = e$outer_gap, outer_converged = e$outer_converged,
                   diagnostic_only = isTRUE(e$diagnostic_only), cycle_diag = e$cycle_diag)
  }
  par_iter <- NULL                                                            # Route S (pre-declared): one pass of P_scen at the solved factors; adopted only if the PAR -> MCD flow moves > 2 percent
  if (cm_par_on(ss$S$d) && identical(prm$sg_par_p, "scenario") && sp$premium_loop == "solve") {
    it <- par_iterate_once(ss, base_cal, e, sched_scen, prm, if (!is.null(e$factors)) e$factors else tier_factor(e$phi), R0, be, tol_rel = sp$par_iter_tol); par_iter <- it$report
    if (it$adopted) { ss <- it$ss; S <- ss$S; F <- ss$F; V0 <- ss$V0; e <- it$e }
  }
  fac <- if (!is.null(e$factors)) e$factors else tier_factor(e$phi)
  fb <- base_cal$factors_base
  ptc_full_scen <- tk("ptc_full", proj_ptc_full(S, F, prm, V0, sched_scen, fac, dv))
  ptc_own_scen <- p2_ptc_own_mkt(S, F, e, fac)
  use_stable <- isTRUE(prm$cov_stable_sum)
  cov_scen <- tk("coverage", p2_coverage(S, F, e, ss$chg_s, ss$chg_h, stable_sum = use_stable))
  cov_base <- p2_coverage(base_cal$S, base_cal$F, be, if (cm_par_on(S$d)) ss$par$chg_s0 else ss$chg_s, ss$chg_h, stable_sum = use_stable)            # same unit sets, base evaluation (Route S: the UNSPLIT mask)
  cov <- merge(cov_base[, .(scope, fpl_def, unit_set, convention, band, group, base = millions)], cov_scen[, .(scope, fpl_def, unit_set, convention, band, group, scen = millions)],
               by = c("scope", "fpl_def", "unit_set", "convention", "band", "group"), all = TRUE)
  cov[is.na(base), base := 0][is.na(scen), scen := 0][, change := scen - base]
  cov[, primary := fpl_def == "fpl"]; data.table::setorder(cov, scope, fpl_def, unit_set, convention, band, group)
  forced <- p2_forced_counts(S, F, prm, e)
  if (isTRUE(sp$mk_family_alt)) forced$note <- "M-variant availability (the scenario family; the k variant is not included)"   # a new element ONLY when mBk is on
  if (cm_par_on(S$d)) { forced$singles_rows <- forced$singles_units; forced$singles_over_budget_rows <- forced$singles_over_budget_units; forced$singles_units <- NULL; forced$singles_over_budget_units <- NULL   # Route S: split rows are not units
    forced$note_sg_par <- "sg_par: singles_*_rows count transition ROWS, not units; persons are exact" }
  led <- tk("ledger", ledger_compute(base_cal, ss, e, fac, dv, sched_scen, ptc_full_scen))   # Phase 4 T1: accounting only (R/18_ledger.R)
  tm$total <- proc.time()[["elapsed"]] - t00
  out <- list(
    spec = sp[setdiff(names(sp), "elig_modifier")],
    coverage = cov[],
    coverage_note = paste("Modeled population only (singles and families); held-constant persons are excluded (see held_constant).",
                          "Bands: annual MAGI FPL (fpl, primary) and fpl_cell (secondary). unit_set: all / changed_only / unchanged_spillover.",
                          "convention: any_source (headline; a person with ESI and Medicaid counts in both, memo group DUAL_ESI_MCD; ESI+MCD+MKT+OFF+UN-DUAL = persons) and esi_priority (the model's old count)."),
    held_constant = base_cal$held_constant,
    premiums = list(factors_base = fb, factors_scen = fac, bench_pct = 100 * (unname(fac[["S"]]) / unname(fb[["S"]]) - 1),
                    csr_load = e$csr_load, phi_std = e$phi_std, iterations = e$iterations,
                    prem_resid = e$prem_resid, any_cap_hit = isTRUE(e$any_cap_hit),
                    prem_discontinuous = isTRUE(e$prem_discontinuous),
                    prem_jump_width = if (!is.null(e$prem_jump_width)) e$prem_jump_width else NA_real_),
    offers = offers,
    ledger = led,
    ptc = list(full = list(base_B = base_cal$base_ptc_full$B, scen_B = ptc_full_scen$B, change_B = ptc_full_scen$B - base_cal$base_ptc_full$B,
                           singles_B = ptc_full_scen$singles_B, families_B = ptc_full_scen$families_B,
                           note = "complete credit outlay, proj_ptc_full(): includes SM1/SM2 and offer-dropped states; billions, annual, 2026 dollars"),
               own_mkt_only = list(base_B = base_cal$base_ptc_own, scen_B = ptc_own_scen, change_B = ptc_own_scen - base_cal$base_ptc_own,
                                   note = "own-marketplace alternatives only; excludes SM1/SM2 and offer-dropped states (understates the cost)")),
    diagnostics = list(R = e$R, R0 = R0, fast_path = ss$fast_path, n_changed_singles = ss$n_changed_singles, n_changed_hiu = ss$n_changed_hiu,
                       n_struct_hiu = ss$n_struct_hiu, n_displaced_singles = ss$n_displaced_singles, n_displaced_members = ss$n_displaced_members,
                       shifter_rule = sp$shifter_rule, alpha_rule = sp$alpha_rule, new_mcd_rule = sp$new_mcd_rule, forced = forced, forced_base = base_cal$forced_base,
                       ecd_guardrail = p2_ecd_guardrail(ss, F, e),
                       timing_s = c(tm, state = list(ss$timing_s))))
  if (cm_par_on(S$d)) out$stage2 <- list(par_line_m = par_line(base_cal, ss, e), flows = par_flows(ss, e), p_rule = ss$par$p_rule, iteration = par_iter, sg_par_oop = prm$sg_par_oop, mcd_oop_1925 = sp$mcd_oop_1925,
                                         omission_base = base_cal$par[c("tally_m", "on_plan_total_m", "omission_other_alt_m")], held_newly_eligible = ss$held_newly_eligible,
                                         mcd_oop_note = "mcd_oop_1925 applies to SINGLES aged 19-25 only; 19-25 members of married HIUs in the family pass keep mcd_oop_share (limitation, not modeled)",
                                         note = "PAR is dependent employer coverage with marginal premium 0: no employer cost saved when a person leaves PAR (ESI lines understate by construction)")
  if (!is.null(sp$po)) out$public_option <- list(cfg = sp$po[setdiff(names(sp$po), "avail")], run_table = po_run_table(S, F, e), off_decomp = po_off_decomp(S, be, e),
                                                  ledger = led$public_option, silver_load_private = e$csr_load, silver_load_public = e$po$L_po,
                                                  converged = e$po$converged, inner_gap = e$po$inner_gap, any_cap_hit = e$po$any_cap_hit)
  if (isTRUE(sp$mk_family_alt)) out$mbk <- p5_mbk_summary(ss, e, prm)   # a new element ONLY when mBk is on
  # D88 sensitivity (Step 6, R/30_d88_hold.R, Wave 1). Contract: d88_hold_apply(out, base_cal, ss, e, prm) reads the finished
  # arm-P score and RETURNS ONLY the sensitivity, which is attached as out$d88; every other element of out stays arm P, so the
  # headline and the sensitivity come from one run and cannot be confused. out$d88 carries the held coverage and person-priced
  # Medicaid/CHIP lines, with the PTC and ESI lines labeled as carried from arm P (eptc prereg).
  if (isTRUE(sp$d88_hold_ungated)) {
    if (!exists("d88_hold_apply", mode = "function")) stop("score_policy: d88_hold_ungated needs d88_hold_apply() (R/30_d88_hold.R, Step 6 Wave 1).", call. = FALSE)
    out$d88 <- d88_hold_apply(out, base_cal, ss, e, prm)
  }
  if ("state" %in% include) out$state <- ss
  if ("eval" %in% include) out$eval <- e
  structure(out, class = "policy_score")
}
