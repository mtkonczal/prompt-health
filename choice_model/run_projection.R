# =============================================================================
# run_projection.R
# Projection years 2026-2036 (session 12; design in choice_model/README.md,
# "Projection years 2027-2036"; functions in R/13_projection.R).
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_projection.R <mode> <years> [scenarios] [tag] [options]
#
# mode:      drift   - no year-specific alignment (structural path)
#            aligned - year constants on Medicaid and marketplace shifters so
#                      the baseline's under-65 changes since 2026 match CBO's
#                      February 2026 baseline (D18)
#            profile - one year, timing of every step (aligned)
# years:     2027 | 2027:2030 | 2027,2031,2036
# scenarios: comma list of baseline, perm_hh, perm_offers, s3385_offers, grid_low, grid_mid (grid arms only when named)
#            (default: all; s3385_offers runs only in 2026-2028, enhanced
#            credits; from 2029 S. 3385 is current law, so its static effect is 0)
# options (NewPath Phase 1: no environment variables are read; every setting is an explicit argument):
#   --align=MCD,MKT     aligned groups (aligned mode; default MCD,MKT; single groups isolate each constant's effect)
#   --parts=pop,price,income   drift decomposition (cm_params proj_parts, R/13_projection.R)
#   --fixprem           also report the insured effect at the BASELINE premium factors (input to the transition layer)
#   --ledger            also report Medicaid/CHIP and employer-exclusion lines and net federal cost per policy (nominal; R/18_ledger.R)
#   --esi_path=jct|model  employer premium growth in the ledger: JCT exclusion value per enrollee (default) or the model's own premium path H_t
#   --persist           gradual employer response: each worker's offer moves from last year's position toward the new long-run one, at the
#                       config's offer_persistence_r. Years must be consecutive; the first is the policy's first year. perm_offers only.
#   --decomp=<year>     with po scenarios and --ledger: PTC decomposition (steps a-d, both orders) of the no-offer arms in that year (po_decomp_* rows; R/28 po_decompose)
#   --set=name=value,name=value   cm_params() overrides, validated (unknown names are an error); a vector value is
#                       separated by semicolons (--set=proj_parts=pop;price). Example (a sensitivity, not a calibration):
#                       --set=budget_frac=0.5,log_cons_floor=2000
#   --preset=v02        parameter preset (default v02; overrides the preset of --config)
#   --fast=1|0          1 (default): proj_build() reuses the 2026 moments scaled by r_t, with the uninsured piece exact
#                       (R/13b_projection_fast.R); 0: full rebuild every year.
#                       The path that ran is written per year as measures fast_singles / fast_families (1 = fast) in the CSV
#                       and in the progress file, with any fallback reason.
#   --config=<path>     REQUIRED: path to a locked config file (e.g. choice_model/config/v0310_literature.R); --set values go on top.
#   --trace-offers      log timing and convergence for the employer-offer passes.
# PTC FIGURE (CHANGE IN MEANING, NewPath Phase 1): the headline credit outlay is now proj_ptc_full()
# (R/14_ptc_full.R), written as ptc_full_outlay_*_b and d_ptc_full_*_b. It includes the worker-ESI plus
# marketplace alternatives (SM1*, SM2*) and the offer-dropped states. Base-year enhanced-credit change:
# about $49.8B a year with proj_ptc_full() against about $37.0B with proj_ptc(). proj_ptc() is still
# computed and written, but under the explicit names ptc_ownmkt_only_outlay_*_b and d_ptc_ownmkt_only_*_b:
# it is the own-marketplace-alternatives-only figure and excludes SM1/SM2 and offer-dropped states, so it
# understates the cost. Files written before this change carry it as ptc_outlay_nominal_b / d_ptc_nominal_b.
# Writes choice_model/output/projection_<mode>_<tag>.csv (long, appended year
# by year) and a progress file choice_model/output/projection_<mode>_<tag>.progress.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
a_all <- commandArgs(trailingOnly = TRUE)
opts <- a_all[startsWith(a_all, "--")]; a <- a_all[!startsWith(a_all, "--")]
opt <- function(key, default = NULL) { h <- opts[startsWith(opts, paste0("--", key, "="))]; if (length(h)) sub("^[^=]*=", "", h[1]) else default }
unknown_opts <- setdiff(sub("^--([^=]*).*$", "\\1", opts), c("align", "parts", "fixprem", "set", "preset", "config", "fast",
                                                              "sched", "vintage", "hgrowth", "align_source", "ledger", "po", "po_start", "decomp",
                                                              "trace-offers", "esi_path", "persist"))
if (length(unknown_opts)) stop("Unknown option(s): ", paste(unknown_opts, collapse = ", "), call. = FALSE)
# --set=a=1,b=x;y -> list(a = 1, b = c("x", "y")); values typed by utils::type.convert (numbers, TRUE/FALSE, else text).
parse_set <- function(x) {
  if (is.null(x) || !nzchar(x)) return(list())
  kv <- strsplit(strsplit(x, ",", fixed = TRUE)[[1]], "=", fixed = TRUE)
  if (any(lengths(kv) != 2L)) stop("--set expects name=value pairs separated by commas.", call. = FALSE)
  stats::setNames(lapply(kv, function(z) utils::type.convert(strsplit(z[2], ";", fixed = TRUE)[[1]], as.is = TRUE)), vapply(kv, `[`, "", 1))
}
# --po=name=value,...: po_config() arguments for the po scenarios (po, po_enh, po_offers, po_enh_offers; R/28_public_option.R), active from --po_start (default 2028).
# The public rate-growth path enters through years_since = year - po_start (po_pi_rate). Not a reported score without pre-registration.
po_args <- parse_set(opt("po")); po_start <- as.integer(opt("po_start", "2028"))
mode <- if (length(a) >= 1) a[1] else "drift"   # v0.2.5: statutory drift by default; "profile"/"aligned" (CBO alignment) are opt-in diagnostics
if (length(a) > 4L) stop("run_projection.R: unexpected extra positional argument(s): ", paste(a[5:length(a)], collapse = " "),
                         ". Pass config files via --config=<path>.", call. = FALSE)
stopifnot(mode %in% c("drift", "aligned", "profile"))
years <- if (length(a) >= 2) eval(parse(text = paste0("c(", a[2], ")"))) else 2030L
scen <- if (length(a) >= 3 && a[3] != "all") strsplit(a[3], ",")[[1]] else c("baseline", "perm_hh", "perm_offers", "s3385_offers")
known_scen <- c("baseline", "perm_hh", "perm_offers", "s3385_offers", "grid_low", "grid_mid", "po", "po_enh", "po_offers", "po_enh_offers")
if (length(setdiff(scen, known_scen))) stop("Unknown scenario(s): ", paste(setdiff(scen, known_scen), collapse = ", "),
                                            ". Known: ", paste(known_scen, collapse = ", "), call. = FALSE)
if (length(setdiff(years, proj_years))) stop("Unknown year(s): ", paste(setdiff(years, proj_years), collapse = ", "), ". Projection years are 2026-2036.", call. = FALSE)
tag <- if (length(a) >= 4) a[4] else format(Sys.time(), "%Y%m%d_%H%M%S")
out_dir <- file.path(root, "choice_model/output")
fn <- file.path(out_dir, sprintf("projection_%s_%s.csv", mode, tag))
pfile <- sub("[.]csv$", ".progress", fn)
prog <- function(...) { msg <- sprintf("%s %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(msg, "\n"); cat(msg, "\n", file = pfile, append = TRUE) }
tick <- function() proc.time()[["elapsed"]]
timing <- list()
timed <- function(label, expr) { t0 <- tick(); v <- force(expr); timing[[label]] <<- tick() - t0; prog("  %-28s %6.1f s", label, timing[[label]]); v }

# ---- Base year: calibrate once ---------------------------------------------------------------
set_ov <- parse_set(opt("set"))
if (!is.null(opt("parts"))) set_ov$proj_parts <- strsplit(opt("parts"), ",")[[1]]
cfg_path <- opt("config")
if (is.null(cfg_path) || !nzchar(cfg_path)) {
  stop("run_projection.R requires --config=<path> (e.g. --config=choice_model/config/v0310_literature.R). --preset alone does not satisfy --config.", call. = FALSE)
}
cfg <- cm_read_config(cfg_path)
cfg_ov <- cfg$overrides; for (n in names(set_ov)) cfg_ov[n] <- list(set_ov[[n]])
prm <- do.call(cm_params, c(list(preset = opt("preset", cfg$preset)), cfg_ov)); sch <- applicable_pct_schedules()
persist_on <- "--persist" %in% opts
if (persist_on && (is.null(prm$offer_persistence_r) || !identical(as.integer(diff(years)), rep(1L, length(years) - 1L)) ||
                   !identical(intersect(scen, c("s3385_offers", "grid_low", "grid_mid", "po_offers", "po_enh_offers")), character(0))))
  stop("--persist needs a config with offer_persistence_r, consecutive years and no offer scenario but perm_offers.", call. = FALSE)
if (persist_on && years[1] != 2026L) message("WARNING: --persist treats ", years[1], " as the policy's first year, so employers have only begun to respond. To score a policy that starts in 2026, run from 2026.")
if (!persist_on && !is.null(prm$offer_persistence_r) && any(grepl("offers|grid", scen)))
  stop("This config has offer_persistence_r: add --persist, or every year would be scored as the policy's first year.", call. = FALSE)
# Vintage-test options (2026-12-08; all default OFF, so the default run is unchanged):
#   --sched=cbo2024       current-law schedule = CBO June 2024 path (60437 Table 1): the 2026 schedule from cbo2024_current_law()
#                         in calibration, and a_t = cbo2024_index(t) / cbo2024_index(2026) in place of the statutory indexing.
#                         Set --set=affordability_pct=<9.5 x cbo2024_index(2026)> beside it.
#   --vintage=<macro>     macro forecast vintage for I, P (default b251028i); --hgrowth=<column> premium path H from a growth
#                         column of pgm_r/output/baseline_2026/headline_premium_growth.csv (e.g. growth_b2025_pct).
#   --align_source=60039  aligned-mode targets from CBO's June 2024 marketplace path (needs --align=MKT).
sched_opt <- opt("sched", "statute"); stopifnot(sched_opt %in% c("statute", "cbo2024"))
if (sched_opt == "cbo2024") sch$current_law_2026 <- cbo2024_current_law(2026L)
align_src <- opt("align_source", "62539"); stopifnot(align_src %in% c("62539", "60039"))
if (!is.null(opt("config"))) prog("config file %s", opt("config"))
if (length(cfg_ov)) prog("cm_params overrides: %s", paste(names(cfg_ov), vapply(cfg_ov, paste, "", collapse = ";"), sep = "=", collapse = ", "))
format_kappa <- function(mode) {
  k <- eo_kappa(prm, mode)
  if (length(k) == 1L) return(format(k, digits = 4))
  paste(paste(names(k), format(k, digits = 4), sep = "="), collapse = ",")
}
prog("mode %s, years %s, scenarios %s; utility %s, beta %s, theta %.3f, kappa %s / %s, silver_load %s, real_plans %s, prem_scale %.3f, spend_scale %.4f",
     mode, paste(years, collapse = ","), paste(scen, collapse = ","), prm$utility_form,
     if (identical(prm$utility_form, "2021")) cm_beta_label(prm) else format(prm$beta, digits = 4),
     prm$un_debt_theta, format_kappa("perm"), format_kappa("temp"), prm$silver_load, prm$real_plans, prm$prem_scale, prm$spend_scale)
p26 <- readRDS(cm_base_file(root, prm$base_file))
# P.L. 119-21 sec. 71301 (default OFF): impute the barred group once; proj_inputs() applies it in years >= ptc_bar_71301_from,
# and the 2026 setup below uses it only if the first year is 2026.
if (!is.na(prm$ptc_bar_71301_from)) {
  p26[, ptc_bar_71301 := cm_ptc_bar_71301(p26, prm)]
  if (prm$ptc_bar_71301_from <= 2026L) cm_apply_ptc_bar_71301(p26, p26$ptc_bar_71301)
  prog("sec. 71301 bar from %d: %.2fM people barred (%.2fM under 65)", as.integer(prm$ptc_bar_71301_from),
       sum(p26$wgt[p26$ptc_bar_71301]) / 1e6, sum(p26$wgt[p26$ptc_bar_71301 & p26$A_AGE < 65]) / 1e6)
}
setup <- timed("setup_2026", {
  plans26 <- build_plan_designs(p26, prm)
  S26 <- setup_singles(p26, prm, sch$current_law_2026, plans26)
  F26 <- setup_families(p26, prm, sch$current_law_2026, plans26)
  TRUE })
S26$cal0 <- S26$cal; F26$cal0 <- F26$cal
# One-off 2026 decomposition for the fast projection path, computed here while only the 2026 objects are in memory.
fast <- !identical(opt("fast", "1"), "0")
hom <- if (fast && !length(proj_hom_static_ok(list(prm = prm, prm26 = prm, ix = list(r = 1))))) {
  timed("hom_prepare", proj_hom_prepare(S26, F26, prm))
} else NULL
b26 <- eval_both(S26, F26, prm, sch$current_law_2026, 1)
R0 <- b26$R
b0 <- if (isTRUE(prm$silver_load)) silver_components(S26, F26, b26) else NULL
held26 <- proj_held(S26, F26)
tot26 <- proj_modeled(b26) + held26[c("ESI", "MCD", "MKT", "OFF", "UN")]
ix <- if (is.null(opt("vintage")) && is.null(opt("hgrowth"))) proj_indices(root) else
  proj_indices(root, vintage = opt("vintage", "b251028i"), h_growth_col = opt("hgrowth", NULL))
if (sched_opt == "cbo2024") ix[, a := cbo2024_index(year) / cbo2024_index(2026)]
pop <- proj_pop_ratios(root)
cbo <- if (align_src == "62539") proj_cbo_baseline(file.path(root, "targets/coverage_targets_long.csv")) else
  proj_cbo_baseline_60039(file.path(root, "references/baselines/2024-06_cbo_60039/cbo_2024-06_marketplace_coverage_and_ptc_outlays.csv"))
if (sched_opt != "statute" || align_src != "62539" || !is.null(opt("vintage")) || !is.null(opt("hgrowth")))
  prog("vintage options: sched %s, macro %s, H %s, alignment source %s", sched_opt, opt("vintage", "b251028i"), opt("hgrowth", "level_b2026"), align_src)
prog("2026 base: R0 %.4f; modeled + held under 65: ESI %.2f MCD %.2f MKT %.2f OFF %.2f UN %.2f (M)", R0,
     tot26[["ESI"]], tot26[["MCD"]], tot26[["MKT"]], tot26[["OFF"]], tot26[["UN"]])

groups <- c("ESI", "MCD", "MKT", "OFF", "UN")
# --align (aligned mode): which groups get year constants; default MCD,MKT (D18j).
# Single groups isolate each constant's effect.
align_groups <- strsplit(opt("align", "MCD,MKT"), ",")[[1]]
stopifnot(all(align_groups %in% c("MCD", "MKT", "ESI", "OFF")))
if (align_src == "60039" && !identical(align_groups, "MKT")) stop("--align_source=60039 has a marketplace path only: use --align=MKT.", call. = FALSE)
rows <- function(yr, scenario, tot, extra) {
  data.table(year = yr, mode = mode, scenario = scenario,
             measure = c(paste0("level_", groups), names(extra)), value = c(unname(tot[groups]), unname(unlist(extra))))
}

offer_state <- list()   # --persist: last year's offer state by scenario
for (yr in years) {
  t_year <- tick()
  prog("== %d", yr)
  ixy <- ix[year == yr]
  inp <- timed("inputs", proj_inputs(p26, prm, sch, ixy, pop))
  po_on <- any(grepl("^po", scen)) && yr >= po_start
  if (po_on) inp$po <- TRUE            # 13b guard: the fast path refuses public-option years (proj_hom_static_ok)
  # Collect proj_build's fallback warnings so a background run's log shows which path ran (and why a fallback happened).
  build_warn <- character(0)
  ob <- timed("build", withCallingHandlers(proj_build(inp, S26, F26, fast = fast, hom = hom),
                                           warning = function(w) { build_warn <<- c(build_warn, conditionMessage(w)); invokeRestart("muffleWarning") }))
  prog("  proj_build path: singles %s, families %s%s", if (ob$fast[["singles"]]) "FAST" else "full", if (ob$fast[["families"]]) "FAST" else "full",
       if (fast && !all(ob$fast)) paste0(" (FALLBACK: ", ob$fast_note, ")") else "")
  for (w in setdiff(build_warn, ob$fast_note)) prog("  proj_build warning: %s", w)
  S <- ob$S; F <- ob$F; prm_t <- inp$prm; cl <- inp$sched$current_law; enh <- inp$sched$enhanced
  held <- proj_held(S, F)
  cst <- c(MCD = 0, MKT = 0, ESI = 0, OFF = 0)[union(c("MCD", "MKT"), align_groups)]
  # ---- Baseline (and alignment) ----
  if (mode %in% c("aligned", "profile") && yr > 2026) {
    tgt <- tot26[align_groups] + unlist(cbo[year == yr, ..align_groups]) - unlist(cbo[year == 2026, ..align_groups])
    n_mod <- sum(S$d$wgt) / 1e6 + sum(F$fam$mem$wgt) / 1e6
    bl <- timed("align_baseline", {
      for (outer in 1:6) {
        al <- proj_align(S, F, cst)
        bl <- proj_baseline(yr, al$S, al$F, prm_t, cl, R0, b0)
        e <- bl
        for (inner in 1:12) {
          mod <- proj_modeled(e)[align_groups]; gap <- tgt - (mod + held[align_groups])
          if (max(abs(gap)) < 0.005) break
          cst[align_groups] <- cst[align_groups] + (log(mod + gap) - log(mod)) / (cm_choice_beta(prm_t) * (1 - mod / n_mod))
          al <- proj_align(S, F, cst)
          e <- eval_both(al$S, al$F, prm_t, cl, bl$factors)
        }
        if (inner == 1) break                     # converged at the solved premium factors
      }
      prog("  alignment: %d outer passes, constants MCD %.0f, MKT %.0f (2026 income-equivalent $/yr); gaps %s", outer,
           cst[["MCD"]], cst[["MKT"]], paste(sprintf("%.3f", gap), collapse = " "))
      bl })
    S <- al$S; F <- al$F
  } else {
    bl <- timed("baseline", proj_baseline(yr, S, F, prm_t, cl, R0, b0))
  }
  tot_b <- proj_modeled(bl) + held[groups]
  # OWN-MARKETPLACE-ALTERNATIVES-ONLY credit outlay (proj_ptc): excludes SM1/SM2 and offer-dropped states; kept for comparison.
  ptc_b <- proj_ptc(S, F, bl, bl$factors)
  # COMPLETE credit outlay, the headline figure (proj_ptc_full, R/14_ptc_full.R): adds SMk alternatives and dropped-offer states.
  # Optional insured effect at the BASELINE premium factors (--fixprem), with the scenario's offer drops: the part of the
  # steady-state coverage effect that does not need a premium response (input to the transition layer, R/15_transition.R).
  fixp_on <- "--fixprem" %in% opts
  # --ledger (default OFF; grid addendum 2026-12-08): Medicaid/CHIP and employer-exclusion lines and net federal cost per policy, nominal $B,
  # priced at CBO 62539 Tables A-1/A-2 for the year (R/18_ledger.R, ledger_path_lines). Extra rows only.
  led_on <- "--ledger" %in% opts
  esi_path <- opt("esi_path", "jct"); stopifnot(esi_path %in% c("jct", "model"))
  state_program_base <- if (led_on && isTRUE(prm$ledger_bhp_1332)) ledger_bhp_1332(S, F, bl, bl$factors, cl, yr) else NULL
  V0f <- eo_setup(S, F, prm_t)
  ptcf_b <- proj_ptc_full(S, F, prm_t, V0f, cl, bl$factors)$B
  # Dual-coverage reporting (extra rows only; every other row is unchanged): modeled family members with ESI and Medicaid together
  # (cover D, children on the employer plan with Medicaid secondary). level_<group> rows count them in ESI only (the model's convention);
  # level_MCD_any_source counts them in Medicaid as well (CBO counts every source, 51298 Table 1 fn i), so
  # ESI + MCD_any_source + MKT + OFF + UN - dual_esi_mcd_modeled = population. held_* already count every source.
  Wd <- fm_dual_weights(F$fam); dual_b <- sum(bl$fP * Wd) / 1e6
  out <- rows(yr, "baseline", tot_b, list(
    bench_factor = bl$factors[["S"]], factor_B = bl$factors[["B"]], factor_G = bl$factors[["G"]], R = bl$R,
    fast_singles = as.numeric(ob$fast[["singles"]]), fast_families = as.numeric(ob$fast[["families"]]),   # 1 = fast path ran
    ptc_full_outlay_nominal_b = ptcf_b * ixy$I, ptc_full_outlay_2026inc_b = ptcf_b,
    ptc_ownmkt_only_outlay_nominal_b = ptc_b * ixy$I, ptc_ownmkt_only_outlay_2026inc_b = ptc_b, pop_u65 = held[["POP"]] + sum(S$d$wgt) / 1e6 + sum(F$fam$mem$wgt) / 1e6,
    held_ESI = held[["ESI"]], held_MCD = held[["MCD"]], align_MCD = cst[["MCD"]], align_MKT = cst[["MKT"]],
    dual_esi_mcd_modeled = dual_b, level_MCD_any_source = tot_b[["MCD"]] + dual_b,
    idx_I = ixy$I, idx_H = ixy$H, idx_r = ixy$r, idx_k = ixy$k, idx_a = ixy$a))
  # t8a: record the ESI and OFF alignment constants only when those groups are aligned (default MCD,MKT output unchanged).
  for (g in intersect(c("ESI", "OFF"), align_groups))
    out <- rbind(out, rows(yr, "baseline", tot_b, setNames(list(cst[[g]]), paste0("align_", g)))[measure == paste0("align_", g)])
  pair_e <- list(baseline = list(e = bl, e_nd = bl, sched = cl))   # no-option states the po scenarios are reported against (Phase 3; po runs only)
  # ---- Policies ----
  pol <- function(label, e, fac, extra = list(), dv = NULL, sch_p = enh, Sx = NULL, Fx = NULL, e_nd = NULL) {   # sch_p: the policy schedule (grid arms; default enhanced); S, F: the objects the evaluation ran on (public-option states carry the plan)
    S <- if (is.null(Sx)) S else Sx; F <- if (is.null(Fx)) F else Fx
    variants <- if (is.null(e$V0)) V0f else e$V0
    dual_weights <- if (is.null(Fx)) Wd else fm_dual_weights(F$fam)
    tot <- proj_modeled(e) + held[groups]
    ptc <- proj_ptc(S, F, e, fac)   # own-marketplace-alternatives only (see header); private gross premium for public enrollees (approximation, public line: ptc_full)
    pf <- proj_ptc_full(S, F, prm_t, variants, sch_p, fac, dv)$B
    dual <- sum(e$fP * dual_weights) / 1e6
    extra <- c(extra, list(ptc_full_outlay_nominal_b = pf * ixy$I, d_ptc_full_nominal_b = (pf - ptcf_b) * ixy$I,
                           d_ptc_full_2026inc_b = pf - ptcf_b, dual_esi_mcd_modeled = dual, level_MCD_any_source = tot[["MCD"]] + dual,
                           d_medicaid_any_source = (tot[["MCD"]] + dual) - (tot_b[["MCD"]] + dual_b)))
    if (led_on) {
      if (is.null(e_nd)) e_nd <- ledger_fixed_offer_eval(S, F, prm_t, sch_p, fac, e, dv)
      lp <- ledger_path_lines(S, F, bl, e, yr, prm, e_nd = e_nd, income_index = ixy$I, esi_index = if (esi_path == "model") ixy$H)   # marginal rates of the holders in this S, F
      net <- (pf - ptcf_b) * ixy$I + lp$medicaid_change_B - lp$esi_revenue_gain_B
      if (!is.null(state_program_base)) {
        dif <- proj_state_program_nominal(ledger_bhp_1332(S, F, e, fac, sch_p, yr) - state_program_base, ixy)
        net <- net + sum(dif)
        extra <- c(extra, list(led_bhp_change_nominal_b = dif[["bhp"]], led_section1332_change_nominal_b = dif[["section1332"]]))
      }
      if (!is.null(e$po)) net <- net + proj_po_net_outlay(po_ledger(S, F, e), yr, po_start, ixy$I)
      extra <- c(extra, list(led_medicaid_change_nominal_b = lp$medicaid_change_B, led_esi_revenue_gain_nominal_b = lp$esi_revenue_gain_B,
                             led_esi_voluntary_employer_gain_nominal_b = lp$esi_voluntary_employer_gain_B,
                             led_esi_voluntary_employee_gain_nominal_b = lp$esi_voluntary_employee_gain_B,
                             led_esi_offer_change_gain_nominal_b = lp$esi_offer_change_gain_B,
                             led_esi_index = lp$esi_index, net_federal_nominal_b = net))
    }
    if (!is.null(e$po)) {   # public-option lines (annual $B nominal): premium receipts, backstop; share of the nongroup market on the public plan
      pl <- po_ledger(S, F, e)
      extra <- c(extra, list(po_receipts_nominal_b = pl$receipts_B * ixy$I, po_backstop_nominal_b = pl$backstop_B * ixy$I, po_public_persons_m = pl$public_persons_m,
                             po_relative_risk = pl$relative_risk_public, po_converged = as.numeric(e$po$converged), po_silver_load_private = e$csr_load, po_silver_load_public = e$po$L_po,
                             po_q = e$po$q, po_pi = S$po$pi_rate))
    }
    if (fixp_on && !is.null(dv)) {
      ef <- eval_both_offers(S, F, prm_t, sch_p, bl$factors, variants, dv)
      tf <- proj_modeled(ef) + held[groups]
      extra <- c(extra, list(d_insured_fixprem = -(tf[["UN"]] - tot_b[["UN"]]), d_marketplace_fixprem = tf[["MKT"]] - tot_b[["MKT"]]))
    }
    rows(yr, label, tot, c(list(bench_factor = tier_factor(fac)[["S"]], bench_pct = 100 * (tier_factor(fac)[["S"]] / bl$factors[["S"]] - 1),
                                d_insured = -(tot[["UN"]] - tot_b[["UN"]]), d_marketplace = tot[["MKT"]] - tot_b[["MKT"]],
                                d_medicaid = tot[["MCD"]] - tot_b[["MCD"]], d_outside = tot[["OFF"]] - tot_b[["OFF"]],
                                d_employer = tot[["ESI"]] - tot_b[["ESI"]], R = e$R,
                                ptc_ownmkt_only_outlay_nominal_b = ptc * ixy$I, d_ptc_ownmkt_only_nominal_b = (ptc - ptc_b) * ixy$I), extra))
  }
  if ("perm_hh" %in% scen) {
    e <- timed("perm_hh", solve_premiums(S, F, prm_t, enh, R0, verbose = FALSE, b0 = b0))
    out <- rbind(out, pol("perm_hh", e, if (is.null(e$factors)) e$phi else e$factors))
    if (po_on) pair_e[["perm_hh"]] <- list(e = e, e_nd = e, sched = enh)   # no-option pairing of po_enh (Phase 3 reporting only)
  }
  need_eo <- any(c("perm_offers", "s3385_offers", "grid_low", "grid_mid") %in% scen) && (any(c("perm_offers", "grid_low", "grid_mid") %in% scen) || yr <= 2028)
  if (need_eo) {
    eoh <- timed("offer_setup", list(V0 = eo_setup(S, F, prm_t), h = eo_holders(inp$p, S, F, prm_t)))
    gain <- if (isTRUE(prm_t$offer_two_way)) timed("gain_universe", eo_gain_universe(S, F, inp$p, prm_t, ob$plans))
    run_eo <- function(response, sch_p, st = NULL) {   # st: last year's offer state (--persist)
      e <- eo_scenario(S, F, prm_t, cl, sch_p, R0, eo_kappa(prm_t, response),
                       V0 = eoh$V0, h = eoh$h, phi_base = bl$factors, b0 = b0, gain = gain,
                       verbose = "--trace-offers" %in% opts, P_prev = st$P_prev, P0_override = st$P0)
      fac <- if (is.null(e$factors)) e$phi else e$factors
      dv <- if (is.null(gain)) eo_drop_vectors(e$holders, S, F) else e$dv
      e_nd <- if (led_on || po_on) {
        if (is.null(gain)) ledger_fixed_offer_eval(S, F, prm_t, sch_p, fac, e, dv)
        else eval_both(S, F, prm_t, sch_p, fac)
      }
      list(e = e, fac = fac, dv = dv, e_nd = e_nd)
    }
    offer_runs <- intersect(c("perm_offers", "grid_low", "grid_mid", "s3385_offers"), scen)
    for (label in offer_runs) {
      temporary <- label == "s3385_offers"
      if (temporary && yr > 2028) next
      response <- if (temporary) "temp" else "perm"
      sch_p <- if (startsWith(label, "grid_")) grid_schedules()[[sub("^grid_", "", label)]] else enh
      run <- timed(label, run_eo(response, sch_p, offer_state[[label]]))
      e <- run$e
      if (persist_on) offer_state[[label]] <- list(P_prev = e$P_state, P0 = if (is.null(offer_state[[label]])) e$P0_state else offer_state[[label]]$P0)
      extra <- list(offers_lost_m = e$passes[.N, offers_lost_m],
                    kappa = if (temporary) prm_t$offer_kappa_temp else prm_t$offer_kappa)
      if (!is.null(gain)) extra$offers_gained_m <- e$passes[.N, gained_m]
      if (!is.null(prm_t$synthetic_firms_file)) {
        extra$kappa <- NULL
        ks <- eo_kappa(prm_t, response)
        extra <- c(extra, setNames(as.list(ks), paste0("kappa_", names(ks))))
      }
      out <- rbind(out, pol(label, e, run$fac, extra, dv = run$dv, sch_p = sch_p,
                            Sx = gain$S, Fx = gain$F, e_nd = run$e_nd))
      if (po_on && label == "perm_offers") pair_e[[label]] <- list(e = e, e_nd = run$e_nd, sched = sch_p)
    }
  }
  # ---- Public option (R/28_public_option.R): po / po_enh (current-law / enhanced credits), *_offers add the permanent offer response ----
  for (pn in intersect(c("po", "po_enh", "po_offers", "po_enh_offers"), scen)) {
    if (yr < po_start) next
    if (!isTRUE(prm$silver_load)) stop("po scenarios need silver_load.", call. = FALSE)
    cfg <- do.call(po_config, c(po_args, list(years_since = yr - po_start)))
    sch_p <- if (grepl("enh", pn)) enh else cl
    Sp <- po_attach_singles(S, cfg, b0$L); Fp <- po_attach_families(F, cfg, b0$L)
    Sr <- Sp; Fr <- Fp                  # the objects the evaluation ran on (the gain universe under offer_two_way), for the reporting rows below
    if (grepl("offers", pn)) {
      eoh <- timed("offer_setup", list(V0 = eo_setup(S, F, prm_t), h = eo_holders(inp$p, S, F, prm_t)))
      # Step 6 Wave 2: size-specific kappa and, under offer_two_way, the gain universe with the gainers' no-plan base (as score_policy()).
      poi <- timed("po_offer_inputs", proj_po_offer_inputs(Sp, Fp, inp$p, prm_t, ob$plans)); gain_po <- poi$gain
      e <- timed(pn, eo_scenario(Sp, Fp, prm_t, cl, sch_p, R0, poi$kappa, V0 = eoh$V0, h = eoh$h, phi_base = bl$factors, b0 = b0,
                                 base_state = list(S = S, F = F, V0 = eoh$V0), gain = gain_po))   # base WTP on the state WITHOUT the plan
      dv <- if (is.null(gain_po)) eo_drop_vectors(e$holders, Sp, Fp) else e$dv
      e_nd <- if (led_on) ledger_fixed_offer_eval(Sp, Fp, prm_t, sch_p, e$factors, e, dv) else NULL   # offers fixed on the plan's state before any gain (as score_policy)
      extra <- list(offers_lost_m = e$passes[.N, offers_lost_m])
      if (!is.null(gain_po)) extra$offers_gained_m <- e$passes[.N, gained_m]
      ks <- poi$kappa
      extra <- c(extra, if (length(ks) == 1L) list(kappa = ks) else setNames(as.list(ks), paste0("kappa_", names(ks))))
      if (!is.null(gain_po)) { Sr <- gain_po$S; Fr <- gain_po$F }
      out <- rbind(out, pol(pn, e, e$factors, extra, dv = dv, sch_p = sch_p, Sx = Sr, Fx = Fr, e_nd = e_nd))
      rm(gain_po, poi)
    } else {
      e <- timed(pn, solve_premiums(Sp, Fp, prm_t, sch_p, R0, verbose = FALSE, b0 = b0))
      e_nd <- e
      out <- rbind(out, pol(pn, e, e$factors, sch_p = sch_p, Sx = Sp, Fx = Fp))
    }
    if (led_on) {   # Phase 3 reporting rows (extra measures only): leakage, public enrollment, insured change by FPL and credit status, exclusion split vs the paired no-option state
      pk <- c(po = "baseline", po_offers = "baseline", po_enh = "perm_hh", po_enh_offers = "perm_offers")[[pn]]
      if (is.null(pair_e[[pk]])) prog("    %s: pairing %s not in the scenario list; reporting rows skipped", pn, pk) else {
        pe <- pair_e[[pk]]
        rp <- po_report(Sr, Fr, e, pe$e, e_nd, pe$e_nd)
        xs <- po_exclusion_split(Sr, Fr, e, pe$e, e_nd, pe$e_nd, yr, prm, ledger_mtr(Sr, Fr), income_index = ixy$I, esi_index = if (esi_path == "model") ixy$H)
        if (identical(opt("decomp"), as.character(yr)) && !grepl("offers", pn)) {   # PTC decomposition against the pairing (no-offer arm only; R/28 po_decompose)
          dc <- po_decompose(Sp, Fp, pe$e, e, sch_p, prm_t)
          out <- rbind(out, data.table(year = yr, mode = mode, scenario = pn, measure = c(paste0("po_decomp_fwd_", names(dc$forward)), paste0("po_decomp_rev_", names(dc$reverse)), "po_decomp_ptc_start", "po_decomp_ptc_end"),
                                       value = ixy$I * c(unname(dc$forward), unname(dc$reverse), dc$start, dc$end)))
        }
        out <- rbind(out, data.table(year = yr, mode = mode, scenario = pn, measure = c(names(rp), "po_excl_total_vs_pair_nominal_b", "po_excl_decline_vs_pair_nominal_b", "po_excl_drops_vs_pair_nominal_b", "po_excl_decline_employer_vs_pair_nominal_b"),
                                     value = c(unname(rp), unname(xs[c("total", "decline", "drops", "decline_employer")]))))
      }
    }
    prog("    %s: converged %s, public persons %.2fM, silver loads private %.3f public %.3f", pn, e$po$converged, po_ledger(Sr, Fr, e)$public_persons_m, e$csr_load, e$po$L_po)
  }
  fwrite(out, fn, append = file.exists(fn))
  sm <- dcast(out[measure %in% c("d_insured", "d_marketplace", "d_employer", "bench_pct")], scenario ~ measure, value.var = "value")
  prog("  year %d done in %.1f min; baseline UN %.2f MKT %.2f MCD %.2f ESI %.2f; bench factor %.4f", yr, (tick() - t_year) / 60,
       tot_b[["UN"]], tot_b[["MKT"]], tot_b[["MCD"]], tot_b[["ESI"]], bl$factors[["S"]])
  if (nrow(sm)) for (i in seq_len(nrow(sm))) prog("    %-13s insured %+.2f mkt %+.2f esi %+.2f bench %+.2f%%", sm$scenario[i],
                                                  sm$d_insured[i], sm$d_marketplace[i], sm$d_employer[i], sm$bench_pct[i])
  rm(ob, S, F, inp); gc(verbose = FALSE)
}
if (mode == "profile") print(unlist(timing))
prog("done; wrote %s", fn)
