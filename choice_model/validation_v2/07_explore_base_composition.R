# EXPLORATORY (D74): not preregistered; never used to change parameters.
# Stop rule: (1) the 400%+ FPL share of the baseline Marketplace stock traced through five stages (person file, labeled and
# modeled, model-observed, modeled mass) against OEP, with the excess over OEP attributed to stage steps; (2) every labeled-Marketplace
# FAMILY member assigned Medicaid, uninsured or ESI classified into one mutually exclusive rule, with weighted mass and n;
# (3) baseline state, expansion, platform and age mix rows for the labeled and modeled stocks against OEP. Closed once the
# tables below are written; no verdicts here.
#
# Two bases, run sequentially in one process:
#   2025: settings_2025()/params_2025() copied from 04_explore_mkt_gap_2025.R, calibrate on schedules$enhanced.
#   2026: as in 06_d34_person_level_2026.R (cm_params_from_config(config), asec2026_persons_v6_areas.rds), calibrate on
#         schedules$current_law_2026. Only the baseline (base_eval) is used; no premium solve, no scenario arm.
# Read-only on the repository except the outputs below. Nothing in base_file/ is sourced or edited.
#
# Conventions.
#  - Weights: person weight wgt (MARSUPWT / 100). Model mass for the Marketplace stock = w * p (p = baseline MKT probability).
#  - FPL bands: band_of() as in 05_explore_fpl_gradient.R (right-closed). "400+" means fpl > 400, i.e. bands 400_500 + gt500.
#    OEP shares are over the eight known bands (FPL_OTHR excluded); the model has no unknown band.
#  - OEP FPL bands use FPL_100_150 (not the overlapping FPL_100_138), as in 05.
#  - OEP state, expansion, platform and age mixes use the six under-65 age columns (Age_0_17 ... Age_55_64) so the OEP
#    universe is under 65 like the model's; Age_GE65 is excluded. Suppressed cells ("*", "NR") count as 0 in state rows.
#
# Outputs (refuses to overwrite any existing output unless --overwrite is given):
#   choice_model/output/base_composition/   raw tables (person level, family trace, HIU detail, full stage and mix tables)
#   results/validation_v2/exploratory/base_composition_{fpl_stages,excess_attribution,family_trace,mix,singles_xtab}.csv
#
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/07_explore_base_composition.R [--overwrite]
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
overwrite <- "--overwrite" %in% args
stopifnot(all(args %in% "--overwrite"))
t_start <- Sys.time()

raw_dir <- "choice_model/output/base_composition"
cur_dir <- "results/validation_v2/exploratory"
cur_files <- file.path(cur_dir, paste0("base_composition_", c("fpl_stages", "excess_attribution", "family_trace", "mix", "singles_xtab"), ".csv"))
raw_files <- file.path(raw_dir, c(paste0(c("person_level_", "family_trace_", "hiu_trace_"), rep(c("2025", "2026"), each = 3), ".csv"),
                                  "stage_tables_full.csv", "mix_tables_full.csv", "trace_rule_by_obs_alt.csv", "oep_summary.csv"))
existing <- c(cur_files, raw_files)[file.exists(c(cur_files, raw_files))]
if (length(existing) && !overwrite) stop("Refusing to overwrite: ", paste(existing, collapse = ", "), ". Use --overwrite.")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(cur_dir, recursive = TRUE, showWarnings = FALSE)

config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
stopifnot(file.exists(config), file.exists(hash_file),
          system2("shasum", c("-a", "256", "-c", hash_file), stdout = FALSE) == 0L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

input <- "choice_model/output/phase3-inputs"
schedules <- applicable_pct_schedules()
metals <- c("B", "S", "G")
files_2025 <- c(person = "data/processed/base_file/asec2025_persons_v6.rds",
                wealth = file.path(input, "wealth_2025.rds"),
                tiers = file.path(input, "exchange_py2025_state_tiers.csv"),
                designs = file.path(input, "exchange_py2025_designs.csv"),
                metal_shares = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv")
stopifnot(all(file.exists(files_2025)))

# Ten states without the ACA Medicaid expansion; copied from base_file/R/11_marketplace_adjust.R:81 (read only, not sourced).
mkt_nonexp_fips <- c(AL = 1L, FL = 12L, GA = 13L, KS = 20L, MS = 28L, SC = 45L, TN = 47L, TX = 48L, WI = 55L, WY = 56L)

# Copied from 04_explore_mkt_gap_2025.R (params_2025(), settings_2025()), itself copied from 02_backcast_real_world.R.
params_2025 <- function() {
  do.call(cm_params_from_config, list(config, real_plans = FALSE, wealth_file = files_2025[["wealth"]],
                                      affordability_pct = 9.02, esi_prem_growth_2026 = 1,
                                      base_align_mkt_u65 = NA_real_, pov_guideline_year = 2024L))
}
settings_2025 <- function() {
  p <- params_2025()
  prices <- fread(files_2025[["tiers"]])
  designs <- fread(files_2025[["designs"]])
  stopifnot(nrow(prices) == 51L, !anyDuplicated(prices$GESTFIPS),
            all(is.finite(prices$ratio_B)), all(is.finite(prices$ratio_G)),
            setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1 <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  oep <- fread(files_2025[["metal_shares"]])
  counts <- oep[State_Abrvtn %in% names(p3_state_fips()) & Enrlmt_Stus == "All" & Metal_Lvl %in% metals,
                .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  stopifnot(all(is.finite(shares)), all(shares > 0))
  p$tier_share_target <- shares / sum(shares)
  p
}

# ---- OEP comparators --------------------------------------------------------------------------------------------------
num <- function(x) suppressWarnings(as.numeric(gsub("[,*$% ]", "", x)))
band_levels <- c("lt100", "100_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500")
oep_band_cols <- c(lt100 = "FPL_LT100", `100_150` = "FPL_100_150", `150_200` = "FPL_150_200", `200_250` = "FPL_200_250",
                   `250_300` = "FPL_250_300", `300_400` = "FPL_300_400", `400_500` = "FPL_400_500", gt500 = "FPL_GT500")
age_cols <- c(`0_17` = "Age_0_17", `18_25` = "Age_18_25", `26_34` = "Age_26_34", `35_44` = "Age_35_44", `45_54` = "Age_45_54", `55_64` = "Age_55_64")
band_of <- function(f) fcase(f < 100, "lt100", f <= 150, "100_150", f <= 200, "150_200", f <= 250, "200_250",
                             f <= 300, "250_300", f <= 400, "300_400", f <= 500, "400_500", default = "gt500")
age_band_of <- function(a) fcase(a <= 17, "0_17", a <= 25, "18_25", a <= 34, "26_34", a <= 44, "35_44", a <= 54, "45_54", default = "55_64")
fips2abb <- setNames(names(p3_state_fips()), p3_state_fips())
stopifnot(length(fips2abb) == 51L)

read_oep <- function(y) {
  f <- sprintf("data/raw/cms_oep_%d_2026-11-25/unzipped/%d OEP State-Level Public Use File.csv", y, y)
  d <- fread(f, colClasses = "character", header = TRUE, check.names = TRUE, fill = TRUE)
  stopifnot(grepl("State_Abrvtn", names(d)[1]))
  setnames(d, 1L, "State_Abrvtn")                      # first column name carries a byte-order mark
  nat <- d[Pltfrm == "All"]
  stopifnot(nrow(nat) == 1L)
  known <- vapply(oep_band_cols, function(b) num(nat[[b]]), 0)
  other <- num(nat$FPL_OTHR)
  stopifnot(isTRUE(all.equal(sum(known) + other, num(nat$Cnsmr))))    # the nine non-overlapping bands reproduce Cnsmr
  ages <- vapply(age_cols, function(b) num(nat[[b]]), 0)
  st <- d[State_Abrvtn %in% c(state.abb, "DC")]
  stopifnot(nrow(st) == 51L, !anyDuplicated(st$State_Abrvtn), all(st$Pltfrm %in% c("HC.gov", "SBE")))
  supp <- sum(is.na(num(unlist(st[, c("Cnsmr", unname(age_cols)), with = FALSE]))))
  s <- data.table(abb = st$State_Abrvtn, pltfrm = st$Pltfrm, cnsmr = num(st$Cnsmr))
  for (nm in names(age_cols)) s[, (paste0("a", nm)) := num(st[[age_cols[[nm]]]])]
  s[, (c("cnsmr", paste0("a", names(age_cols)))) := lapply(.SD, function(v) fifelse(is.na(v), 0, v)), .SDcols = c("cnsmr", paste0("a", names(age_cols)))]
  s[, u65 := rowSums(.SD), .SDcols = paste0("a", names(age_cols))]
  s[, nonexp := abb %in% names(mkt_nonexp_fips)]
  list(year = y, known = known, other = other, ages = ages, st = s, suppressed_cells = supp, cnsmr_nat = num(nat$Cnsmr))
}
oep <- setNames(lapply(c(2025L, 2026L), read_oep), c("2025", "2026"))
oep_sum <- rbindlist(lapply(oep, function(o) {
  s <- o$st
  data.table(oep_year = o$year, nat_cnsmr_m = o$cnsmr_nat / 1e6, nat_known_fpl_m = sum(o$known) / 1e6, nat_fpl_other_m = o$other / 1e6,
             nat_u65_ages_m = sum(o$ages) / 1e6, state_sum_u65_m = sum(s$u65) / 1e6, state_sum_cnsmr_m = sum(s$cnsmr) / 1e6,
             suppressed_state_cells = o$suppressed_cells,
             nonexp_share_u65 = s[nonexp == TRUE, sum(u65)] / sum(s$u65), nonexp_share_cnsmr = s[nonexp == TRUE, sum(cnsmr)] / sum(s$cnsmr),
             hcgov_share_u65 = s[pltfrm == "HC.gov", sum(u65)] / sum(s$u65), n_hcgov_states = s[pltfrm == "HC.gov", .N], n_sbe_states = s[pltfrm == "SBE", .N],
             fpl_400plus_share_known = sum(o$known[c("400_500", "gt500")]) / sum(o$known))
}))
plat_change <- merge(oep[["2025"]]$st[, .(abb, p2025 = pltfrm)], oep[["2026"]]$st[, .(abb, p2026 = pltfrm)], by = "abb")[p2025 != p2026]
message("OEP platform values: ", paste(sort(unique(c(oep[["2025"]]$st$pltfrm, oep[["2026"]]$st$pltfrm))), collapse = ", "),
        " (no state-based-on-federal-platform category in either file). States changing platform 2025 -> 2026: ",
        if (nrow(plat_change)) paste0(plat_change$abb, " (", plat_change$p2025, " -> ", plat_change$p2026, ")", collapse = "; ") else "none")
options(width = 220)
print(oep_sum, digits = 5)
cms_py2024 <- fread("results/validation_v2/d34_v02/stock_endpoints.csv")[year == 2024 & endpoint == "P1", cms_point]   # 7.3%; scorecard P1
stopifnot(length(cms_py2024) == 1L, abs(cms_py2024 - 0.073) < 0.001)

# ---- Table builders ---------------------------------------------------------------------------------------------------
stage_tab <- function(base, stage, concept, x, w) {
  stopifnot(all(is.finite(x)), all(is.finite(w)))
  b <- factor(band_of(x), band_levels)
  m <- vapply(split(w, b), sum, 0) / 1e6
  tot <- sum(m)
  rbind(data.table(band = names(m), mass_m = unname(m), share = if (tot > 0) unname(m) / tot else NA_real_),
        data.table(band = c("400plus", "all"), mass_m = c(sum(w[x > 400]) / 1e6, tot),       # 400+ is fpl > 400, consistent with band_of()
                   share = c(if (tot > 0) sum(w[x > 400]) / 1e6 / tot else NA_real_, 1)))[, `:=`(base = base, stage = stage, fpl_concept = concept, kind = "model")]
}
oep_stage_rows <- function(base, o) {
  v <- o$known
  rbind(data.table(band = names(v), mass_m = unname(v) / 1e6, share = unname(v) / sum(v)),
        data.table(band = c("unknown", "400plus", "all_known"), mass_m = c(o$other, sum(v[c("400_500", "gt500")]), sum(v)) / 1e6,
                   share = c(NA, sum(v[c("400_500", "gt500")]) / sum(v), 1)))[, `:=`(base = base, stage = paste0("OEP_", o$year), fpl_concept = "oep_reported", kind = "comparator")]
}
cat_share <- function(cat, w, lv) {
  m <- vapply(split(w, factor(cat, lv)), sum, 0)
  m / sum(m)
}

# ---- One base ---------------------------------------------------------------------------------------------------------
run_base <- function(tag, people, prm, sched, check_fn) {
  t0 <- Sys.time()
  stopifnot(!anyDuplicated(people$pid))
  bc <- calibrate_baseline(people, prm, sched)
  S <- bc$S; F <- bc$F; e <- bc$base_eval
  stopifnot(is.null(e$fk), is.null(F$k), is.null(F$force), all(fm_alts %in% colnames(e$fP)), all(paste0("m", metals) %in% colnames(e$sP)))
  s <- S$d; mem <- F$fam$mem; hu <- F$fam$hiu
  message(sprintf("[%s] calibrated in %.0fs; singles rows %d, family members %d, HIUs %d", tag, as.numeric(difftime(Sys.time(), t0, units = "secs")), nrow(s), nrow(mem), nrow(hu)))

  # Modeled MKT mass exactly as market() in 02_backcast_real_world.R / 06_d34_person_level_2026.R builds it.
  mkt_s <- rowSums(e$sP[, paste0("m", metals)]) * s$wgt
  mkt_f <- Reduce(`+`, lapply(metals, function(tier) { a <- c(paste0("m", tier), paste0("SM", 1:2, tier)); rowSums(F$tc$W$MKT[, a] * e$fP[, a]) }))
  modeled <- (sum(mkt_s) + sum(mkt_f)) / 1e6
  lab_total <- sum(people[A_AGE <= 64 & cov_marketplace_adj %in% 1, wgt]) / 1e6
  hc_s <- S$sg$held_constant[A_AGE <= 64]; hc_f <- F$fam$held_constant[A_AGE <= 64]
  held_lab <- (sum(hc_s[cov_marketplace_adj %in% 1, wgt]) + sum(hc_f[cov_marketplace_adj %in% 1, wgt])) / 1e6
  target <- (sum(s$wgt[s$cov_marketplace_adj %in% 1]) + sum(mem$wgt[mem$cov_marketplace_adj %in% 1])) / 1e6
  message(sprintf("[%s] labeled under-65 MKT %.5fM; held-constant labeled %.5fM; labeled and modeled %.5fM; modeled MKT %.5fM", tag, lab_total, held_lab, target, modeled))
  check_fn(lab_total, modeled, target)

  # ---- Person-level table (modeled people only) ---------------------------------------------------------------------
  single <- data.table(unit = "single", pid = s$pid, h = NA_integer_, w = s$wgt, lab = s$cov_marketplace_adj %in% 1, st = s$obs,
                       p = rowSums(e$sP[, paste0("m", metals)]), GESTFIPS = s$GESTFIPS, age = s$A_AGE, fpl = s$fpl, fpl_proj = s$fpl_proj,
                       pub = s$elig_mcd %in% TRUE, lawful = s$elig_mkt %in% TRUE, obs_type = s$obs,
                       cov_esi_adj = s$cov_esi_adj, cov_medicaid_adj = s$cov_medicaid_adj, rules = s$medicaid_chip_elig_rules)
  alt_obs <- fm_alts[F$oa$idx][mem$h]
  st_f <- rep(NA_character_, nrow(mem)); p_f <- numeric(nrow(mem))
  cover_ty <- matrix(NA_character_, nrow(mem), length(fm_alts), dimnames = list(NULL, fm_alts))
  for (a in fm_alts) {
    ty <- fm_member_type(a, fm_member_cover(mem, a))
    cover_ty[, a] <- ty
    i <- alt_obs == a
    st_f[i] <- ty[i]
    p_f <- p_f + (ty == "MKT") * e$fP[mem$h, a]
  }
  fam <- data.table(unit = "family", pid = mem$pid, h = mem$h, w = mem$wgt, lab = mem$cov_marketplace_adj %in% 1, st = st_f, p = p_f,
                    GESTFIPS = hu$GESTFIPS[mem$h], age = mem$A_AGE, fpl = hu$fpl[mem$h], fpl_proj = hu$fpl_proj[mem$h],
                    pub = mem$pub, lawful = mem$lawful, obs_type = mem$obs_type,
                    cov_esi_adj = mem$cov_esi_adj, cov_medicaid_adj = mem$cov_medicaid_adj, rules = mem$medicaid_chip_elig_rules)
  pp <- rbind(single, fam)
  stopifnot(!anyNA(pp$st), all(is.finite(pp$w)), all(is.finite(pp$p)), all(is.finite(pp$fpl)), all(is.finite(pp$fpl_proj)), !anyDuplicated(pp$pid))
  mass_check <- sum(pp$w * pp$p) / 1e6
  stopifnot(abs(mass_check - modeled) < 1e-6)
  message(sprintf("[%s] person-level MKT mass %.6fM equals market() mass %.6fM (diff %.2e)", tag, mass_check, modeled, mass_check - modeled))
  # Person-file FPL for the same people (stage S1p) and the labeled under-65 universe (stage S0).
  ix <- match(pp$pid, people$pid); stopifnot(!anyNA(ix))
  pp[, `:=`(fpl_file = people$pe_aca_magi_fpl_pct[ix],
            fpl_proj_file = fifelse(!is.na(people$fpl_proj_mkt[ix]), people$fpl_proj_mkt[ix], people$pe_aca_magi_fpl_pct[ix]))]
  u <- people[A_AGE <= 64 & cov_marketplace_adj %in% 1]
  miss_proj <- sum(u$wgt[is.na(u$fpl_proj_mkt)]) / sum(u$wgt)
  message(sprintf("[%s] S0: weighted share with missing fpl_proj_mkt = %.4f (falls back to annual pe_aca_magi_fpl_pct)", tag, miss_proj))
  u[, `:=`(fpl_a = pe_aca_magi_fpl_pct, fpl_p = fifelse(!is.na(fpl_proj_mkt), fpl_proj_mkt, pe_aca_magi_fpl_pct))]
  stopifnot(all(is.finite(u$fpl_a)), all(is.finite(u$fpl_p)))

  # ---- TASK 1: FPL stages -------------------------------------------------------------------------------------------
  both <- function(stage, w, a, p_) rbind(stage_tab(tag, stage, "annual", a, w), stage_tab(tag, stage, "projected", p_, w))
  stg <- rbindlist(list(
    both("S0", u$wgt, u$fpl_a, u$fpl_p),
    both("S1p", pp[lab == TRUE, w], pp[lab == TRUE, fpl_file], pp[lab == TRUE, fpl_proj_file]),     # extra: S1 people with person-file FPL
    both("S1", pp[lab == TRUE, w], pp[lab == TRUE, fpl], pp[lab == TRUE, fpl_proj]),
    both("S2", pp[lab == TRUE & st == "MKT", w], pp[lab == TRUE & st == "MKT", fpl], pp[lab == TRUE & st == "MKT", fpl_proj]),
    both("S2b", pp[st == "MKT", w], pp[st == "MKT", fpl], pp[st == "MKT", fpl_proj]),
    both("S3", pp$w * pp$p, pp$fpl, pp$fpl_proj),
    both("S3_labeled", pp[lab == TRUE, w * p], pp[lab == TRUE, fpl], pp[lab == TRUE, fpl_proj]),
    both("S3_unlabeled", pp[lab == FALSE, w * p], pp[lab == FALSE, fpl], pp[lab == FALSE, fpl_proj])))
  stg_oep <- rbindlist(lapply(oep, function(o) oep_stage_rows(tag, o)))
  stg_cms <- data.table(base = tag, stage = "CMS_PY2024", fpl_concept = "cms_reported", band = "400plus", mass_m = NA_real_, share = cms_py2024, kind = "comparator")
  stg_all <- rbind(stg, stg_oep, stg_cms, use.names = TRUE)
  setcolorder(stg_all, c("base", "stage", "fpl_concept", "band", "mass_m", "share", "kind"))

  ref_year <- if (tag == "2025") "2025" else "2026"
  oep_ref <- unname(sum(oep[[ref_year]]$known[c("400_500", "gt500")]) / sum(oep[[ref_year]]$known))
  attr_rows <- rbindlist(lapply(c("annual", "projected"), function(cc) {
    g <- function(st_) stg[stage == st_ & fpl_concept == cc & band == "400plus", share]
    S0 <- g("S0"); S1p <- g("S1p"); S1 <- g("S1"); S2 <- g("S2"); S3 <- g("S3")
    steps <- c(S0_minus_OEP = S0 - oep_ref, S1_minus_S0 = S1 - S0, S2_minus_S1 = S2 - S1, S3_minus_S2 = S3 - S2)
    rbind(data.table(step = c("OEP_400plus_share", "CMS_PY2024_400plus_share", "S0_400plus_share", "S1_400plus_share", "S2_400plus_share", "S3_400plus_share"),
                     value_pp = 100 * c(oep_ref, cms_py2024, S0, S1, S2, S3), kind = "level"),
          data.table(step = c(names(steps), "TOTAL_S3_minus_OEP", "check_sum_of_steps_minus_total",
                              "extra_S1p_minus_S0 (drop held-constant, person-file FPL)", "extra_S1_minus_S1p (person-file FPL to model FPL, same people)",
                              "S3_minus_CMS_PY2024"),
                     value_pp = 100 * c(steps, S3 - oep_ref, sum(steps) - (S3 - oep_ref), S1p - S0, S1 - S1p, S3 - cms_py2024), kind = "pp_step"))[, fpl_concept := cc]
  }))
  attr_rows[, `:=`(base = tag, oep_reference = paste0("OEP_", ref_year))]
  setcolorder(attr_rows, c("base", "fpl_concept", "oep_reference", "kind", "step", "value_pp"))
  stopifnot(attr_rows[grepl("^check_sum", step), all(abs(value_pp) < 1e-9)])

  # ---- TASK 3: mix rows ---------------------------------------------------------------------------------------------
  st_levels <- sort(unname(fips2abb))
  mix_one <- function(stage, st_abb, age, w, mass_m) {
    plat_map <- setNames(oep[[ref_year]]$st$pltfrm, oep[[ref_year]]$st$abb)
    stopifnot(!anyNA(st_abb))
    o <- oep[[ref_year]]; o25 <- oep[["2025"]]
    pick <- function(dim, cats, share, osh, osh25) data.table(base = tag, dimension = dim, category = cats, stage = stage, share = unname(share),
                                                             oep_share = unname(osh), oep_share_2025 = unname(osh25), stage_mass_m = mass_m)
    sS <- cat_share(st_abb, w, st_levels); oS <- setNames(o$st$u65 / sum(o$st$u65), o$st$abb)[st_levels]; oS25 <- setNames(o25$st$u65 / sum(o25$st$u65), o25$st$abb)[st_levels]
    ne <- function(x) fifelse(x %in% names(mkt_nonexp_fips), "nonexp", "exp")
    sE <- cat_share(ne(st_abb), w, c("exp", "nonexp"))
    oE <- c(exp = o$st[nonexp == FALSE, sum(u65)], nonexp = o$st[nonexp == TRUE, sum(u65)]) / sum(o$st$u65)
    oE25 <- c(exp = o25$st[nonexp == FALSE, sum(u65)], nonexp = o25$st[nonexp == TRUE, sum(u65)]) / sum(o25$st$u65)
    sP <- cat_share(unname(plat_map[st_abb]), w, c("HC.gov", "SBE"))
    pl <- function(oo) c(`HC.gov` = oo$st[pltfrm == "HC.gov", sum(u65)], SBE = oo$st[pltfrm == "SBE", sum(u65)]) / sum(oo$st$u65)
    sA <- cat_share(age_band_of(age), w, names(age_cols))
    oA <- o$ages / sum(o$ages); oA25 <- o25$ages / sum(o25$ages)
    dev <- sS - oS; dev25 <- sS - oS25
    summ <- data.table(base = tag, dimension = "state_summary",
                       category = c("L1_sum_abs_dev_vs_oep_year", "L1_sum_abs_dev_vs_oep_2025", "max_abs_dev_vs_oep_year", "max_abs_dev_vs_oep_2025"),
                       stage = stage, share = c(sum(abs(dev)), sum(abs(dev25)), max(abs(dev)), max(abs(dev25))), oep_share = NA_real_, oep_share_2025 = NA_real_, stage_mass_m = mass_m)
    summ[category == "max_abs_dev_vs_oep_year", category := paste0(category, "[", names(which.max(abs(dev))), "]")]
    summ[category == "max_abs_dev_vs_oep_2025", category := paste0(category, "[", names(which.max(abs(dev25))), "]")]
    rbind(pick("state", st_levels, sS, oS, oS25), summ,
          pick("expansion", c("exp", "nonexp"), sE, oE, oE25),
          pick("platform", c("HC.gov", "SBE"), sP, pl(o), pl(o25)),
          pick("age_u65", names(age_cols), sA, oA, oA25))
  }
  mix <- rbind(mix_one("S0", unname(fips2abb[as.character(u$GESTFIPS)]), u$A_AGE, u$wgt, sum(u$wgt) / 1e6),
               mix_one("S3", unname(fips2abb[as.character(pp$GESTFIPS)]), pp$age, pp$w * pp$p, sum(pp$w * pp$p) / 1e6))
  # Cross-check the file's own state-group tag against the GESTFIPS-based expansion split for S0.
  grp_file <- u[, sum(wgt[mkt_state_group == "nonexp"]) / sum(wgt)]
  grp_fips <- mix[stage == "S0" & dimension == "expansion" & category == "nonexp", share]
  message(sprintf("[%s] S0 non-expansion share: GESTFIPS list %.4f vs file mkt_state_group %.4f", tag, grp_fips, grp_file))
  oep_mix <- rbindlist(lapply(c(ref_year, "2025"), function(y) {
    o <- oep[[y]]; sc <- o$st[, .(nonexp_u65 = sum(u65[nonexp]) / sum(u65), nonexp_all = sum(cnsmr[nonexp]) / sum(cnsmr))]
    data.table(base = tag, dimension = c("expansion", "expansion_allages_cnsmr"), category = "nonexp", stage = paste0("OEP_", y),
               share = c(sc$nonexp_u65, sc$nonexp_all), oep_share = c(sc$nonexp_u65, sc$nonexp_all), oep_share_2025 = NA_real_, stage_mass_m = NA_real_)
  }))
  mix <- rbind(mix, unique(oep_mix))

  # ---- TASK 2: family trace -----------------------------------------------------------------------------------------
  score_raw <- sapply(fm_alts, function(a) c(rowsum(mem$wgt * (cover_ty[, a] == mem$obs_type), mem$h, reorder = TRUE)))
  stopifnot(nrow(score_raw) == nrow(hu), identical(colnames(score_raw), fm_alts))
  od <- if (isTRUE(prm$fam_ecd_shifter)) fm_obs_dual(mem) else NULL
  elig_with <- function(pf) { pf$C[] <- 0; fm_availability(F$fam, prm, pf) }      # eligibility only, as in setup_families() (10_premium_loop.R:89-91)
  cands <- list(F_prem0 = F$prem0, e_fp = e$fp)
  mism <- vapply(cands, function(pf) { Ael <- elig_with(pf); sum(fm_observed_alt(F$fam, Ael, Ael, obs_dual = od)$idx != F$oa$idx) }, 0)
  message(sprintf("[%s] A_elig reproduces F$oa$idx? mismatched HIUs: %s (fam_ecd_shifter = %s)", tag, paste(names(mism), mism, collapse = ", "), isTRUE(prm$fam_ecd_shifter)))
  use <- names(which.min(mism))[1]
  A_elig <- elig_with(cands[[use]])
  stopifnot(mism[[use]] == 0)     # the trace is only meaningful if the HIU-level choice is reproduced exactly
  obs_idx <- F$oa$idx
  mkt_alts <- fm_alts[substr(fm_alts, 1, 1) == "m" | substr(fm_alts, 1, 2) == "SM"]
  n_h <- nrow(hu)
  best_over <- function(cols, elig_only) {
    sc <- score_raw[, cols, drop = FALSE]
    if (elig_only) sc[!A_elig[, cols, drop = FALSE]] <- -Inf
    apply(sc, 1, max)
  }
  score_obs_h <- score_raw[cbind(seq_len(n_h), obs_idx)]
  max_elig_h <- { sc <- score_raw; sc[!A_elig] <- -Inf; apply(sc, 1, max) }
  stopifnot(all(abs(max_elig_h - score_obs_h) < 1e-9))                   # obs alt attains the eligible maximum
  n_tied_h <- rowSums(A_elig & abs(score_raw - score_obs_h) < 1e-9)      # eligible alternatives tied at the max (including the chosen one)
  comp <- sapply(fm_types, function(t) c(rowsum(as.numeric(mem$obs_type == t), mem$h, reorder = TRUE)))
  colnames(comp) <- paste0("n_", fm_types)
  hiu_dt <- data.table(h = seq_len(n_h), obs_alt = fm_alts[obs_idx], hu_obs = hu$obs, n_mod = hu$n_mod, n_pub = hu$n_pub, n_on = hu$n_on, n_off = hu$n_off,
                       offer1 = hu$offer1, comp, score_obs = score_obs_h, best_mkt_alt_score_elig = best_over(mkt_alts, TRUE),
                       best_mkt_alt_score_any = best_over(mkt_alts, FALSE), mkt_alts_eligible_any = rowSums(A_elig[, mkt_alts, drop = FALSE]) > 0,
                       n_alts_tied_at_max = n_tied_h)
  # Member-level: which alternatives would put THIS member on MKT; are any eligible; best score among those.
  M_mkt <- cover_ty == "MKT"
  cand <- M_mkt & A_elig[mem$h, , drop = FALSE]
  SC <- score_raw[mem$h, , drop = FALSE]; SCc <- SC; SCc[!cand] <- -Inf
  best_mkt_member <- apply(SCc, 1, max)
  alt_str <- function(mat) vapply(seq_len(nrow(mat)), function(i) paste(fm_alts[mat[i, ]], collapse = "|"), "")
  fam_lab <- seq_len(nrow(mem))[fam$lab & fam$st != "MKT"]
  tr <- cbind(fam[fam_lab, .(pid, h, w, assigned_state = st, obs_type, pub, lawful, on_plan = mem$on_plan[fam_lab], cov_esi_adj, cov_medicaid_adj,
                              medicaid_chip_elig_rules = rules, kid_u19 = age < 19, age)],
              hiu_dt[fam$h[fam_lab], !"h"])
  tr[, `:=`(member_mkt_alts_any = alt_str(M_mkt[fam_lab, , drop = FALSE]), member_mkt_alts_eligible = alt_str(cand[fam_lab, , drop = FALSE]),
            best_mkt_member_score_elig = best_mkt_member[fam_lab], has_mkt_alt_any = rowSums(M_mkt[fam_lab, , drop = FALSE]) > 0,
            has_mkt_alt_elig = rowSums(cand[fam_lab, , drop = FALSE]) > 0)]
  tr[, tie_with_mkt_alt := has_mkt_alt_elig & abs(best_mkt_member_score_elig - score_obs) < 1e-9]
  # Does any eligible alternative give this member a type that matches the member's own observed type?
  tr[, obs_type_matchable := vapply(seq_along(fam_lab), function(k) any(cover_ty[fam_lab[k], ] == obs_type[k] & A_elig[h[k], ]), TRUE)]
  first_mkt <- apply(cand[fam_lab, , drop = FALSE], 1, function(r) if (any(r)) which(r)[1] else NA_integer_)   # earliest eligible alt that types the member MKT
  tr[, tie_earlier_alt_won := tie_with_mkt_alt & match(obs_alt, fm_alts) < first_mkt]
  # Mutually exclusive rules, evaluated in this order.
  tr[, rule := fcase(obs_type %in% c("ESI", "MCD"), "R1_reports_ESI_or_MCD",
                     pub, "R2_public_eligible",
                     !lawful, "R3_not_lawfully_present",
                     has_mkt_alt_elig & score_obs > best_mkt_member_score_elig + 1e-9, "R4a_mixed_HIU_won_outright",
                     has_mkt_alt_elig & tie_with_mkt_alt, "R4b_mixed_HIU_tie_to_earlier_alt",
                     !has_mkt_alt_elig, "R5_no_eligible_mkt_alt",
                     default = "R6_residual")]
  tr[, r5_reason := fifelse(rule == "R5_no_eligible_mkt_alt",
                            fifelse(n_on == 0, "n_on == 0 (no on_plan member)", fifelse(has_mkt_alt_any, "mkt alts exist for member but A_elig FALSE (n_on > 0)", "no alt types member as MKT")), "")]
  tr[, `:=`(base = tag)]
  mech <- data.table(rule = c("R1_reports_ESI_or_MCD", "R2_public_eligible", "R3_not_lawfully_present", "R4a_mixed_HIU_won_outright", "R4b_mixed_HIU_tie_to_earlier_alt", "R5_no_eligible_mkt_alt", "R6_residual"),
    mechanism = c("Member's own obs_type is ESI or MCD (priority employer > Medicaid > Marketplace), so the MKT label is overridden at the member level; the HIU's best-matching alternative then gives them ESI/MCD/UN.",
                  "Member is public-eligible: on_plan = lawful & !pub is FALSE so a labeled MKT member gets obs_type OFF; every marketplace and off-exchange alternative gives pub members cover M (MCD), so no alternative can match OFF or put them on MKT.",
                  "Member not lawfully present: on_plan FALSE so obs_type OFF; mB/mS/mG and SM* give cover U (UN); only oB/oS/oG give F (OFF) and match obs_type, and those are unavailable when off_dominance and ptc > 0 and n_on == n_off.",
                  "Member could be MKT under an eligible marketplace alternative, but the HIU's type-weight score is strictly higher for a non-marketplace alternative because other members' observed types outweigh this member (mixed household).",
                  "As R4a but the best marketplace alternative ties the chosen alternative on score; max.col(ties.method = 'first') picks the earlier alternative in fm_alts (UN, PUB, EF*, S*, SPO* all precede mB).",
                  "No alternative that types the member as MKT is eligible for the HIU in A_elig (premiums zeroed), so the observed-alternative search cannot choose it.",
                  "Residual: none of R1-R5 applies (should be empty)."),
    evidence = c("choice_model/R/07_family_data.R:122 (obs_type priority); choice_model/R/09_family_calibrate.R:35-40 (score by weight, ties.method first)",
                 "choice_model/R/07_family_data.R:42 (pub = medicaid_chip_elig_hisim), :53 (on_plan = lawful & !pub), :122; choice_model/R/08_family_utility.R:57-59 (pub -> M), :63-67 (M -> MCD)",
                 "choice_model/R/07_family_data.R:42,:53,:122; choice_model/R/08_family_utility.R:57 (mB lawful FALSE -> U), :58 (oB -> F), :277 (off_dominance); compare choice_model/R/03_singles_data.R:153-158",
                 "choice_model/R/09_family_calibrate.R:35-40; choice_model/R/08_family_utility.R:255-267 (A_elig), choice_model/R/10_premium_loop.R:89-91",
                 "choice_model/R/09_family_calibrate.R:40 (max.col ties.method = 'first'); choice_model/R/08_family_utility.R:38-39 (fm_alts order)",
                 "choice_model/R/08_family_utility.R:264-267 (mB/SM availability n_on, n_on_x*), :268 (budget test, inactive with C zeroed), :277",
                 "none"))
  trace_tab <- tr[, .(mass_m = sum(w) / 1e6, n = .N, n_hius = uniqueN(h)), by = .(assigned_state, rule)][mech, on = "rule", nomatch = NULL]
  trace_tab[, base := tag]
  setorder(trace_tab, assigned_state, rule)
  trace_tab <- trace_tab[, .(base, assigned_state, rule, mass_m, n, n_hius, mechanism, evidence)]
  rule_alt <- tr[, .(mass_m = sum(w) / 1e6, n = .N), by = .(base, assigned_state, rule, obs_alt)][order(assigned_state, rule, -mass_m)]

  # Singles and family cross-tab of labeled MKT by pub / lawful / observed type.
  xs <- pp[lab == TRUE, .(mass_m = sum(w) / 1e6, n = .N, obs_state_MKT_m = sum(w * (st == "MKT")) / 1e6, model_mkt_mass_m = sum(w * p) / 1e6),
           by = .(unit, pub, lawful, obs_type)][order(unit, -pub, -lawful, obs_type)][, base := tag]
  setcolorder(xs, "base")

  summary_tab <- data.table(base = tag, item = c("labeled_u65_m", "held_constant_labeled_m", "labeled_and_modeled_m", "modeled_mkt_m", "A_elig_source",
                                                   "hius", "family_members_modeled", "labeled_family_nonMKT_members_traced", "S0_missing_fpl_proj_mkt_share", "mism_idx"),
                            value = c(lab_total, held_lab, target, modeled, use, n_h, nrow(mem), nrow(tr), miss_proj, mism[[use]]))
  fwrite(pp, file.path(raw_dir, sprintf("person_level_%s.csv", tag)))
  fwrite(tr, file.path(raw_dir, sprintf("family_trace_%s.csv", tag)))
  fwrite(hiu_dt, file.path(raw_dir, sprintf("hiu_trace_%s.csv", tag)))
  message(sprintf("[%s] done in %.0fs", tag, as.numeric(difftime(Sys.time(), t0, units = "secs"))))
  list(stg = stg_all, attr = attr_rows, mix = mix, trace = trace_tab, xs = xs, rule_alt = rule_alt, summary = summary_tab, tr_check = tr[, .(mass_m = sum(w) / 1e6, n = .N), by = assigned_state])
}

# ---- 2025 base --------------------------------------------------------------------------------------------------------
ref_2025 <- fread("results/validation_v2/tier2_backcast_1_addendum1.csv")[case == "1_expiration" & metric == "marketplace", baseline]
stopifnot(length(ref_2025) == 1L)
check_2025 <- function(lab_total, modeled, target) {
  stopifnot(abs(lab_total - 21.624) < 1e-3)                               # labeled under-65 MKT in the person file
  stopifnot(abs(modeled - ref_2025) < 1e-4)                               # tier2_backcast_1_addendum1.csv, 1_expiration marketplace baseline
  if (abs(target - 20.80) > 0.02) warning(sprintf("Target %.4fM differs from 20.80M.", target), call. = FALSE)
  message(sprintf("[2025] REPRODUCTION OK: labeled %.5fM vs 21.624M; modeled %.6fM vs %.6fM (addendum1); target %.4fM vs ~20.80M", lab_total, modeled, ref_2025, target))
}
prm25 <- settings_2025()
stopifnot(is.na(prm25$base_align_mkt_u65))
people25 <- readRDS(files_2025[["person"]])
res25 <- run_base("2025", people25, prm25, schedules$enhanced, check_2025)
rm(people25, prm25); invisible(gc())

# ---- 2026 base --------------------------------------------------------------------------------------------------------
prm26 <- cm_params_from_config(config)
message("2026 base file: ", prm26$base_file)
people26 <- readRDS(cm_base_file(file = prm26$base_file))
stopifnot(all(people26$pid %/% 100L == people26$PH_SEQ))
mt <- "choice_model/output/d34_v02/market_totals.csv"
ref_2026_csv <- if (file.exists(mt)) fread(mt)[arm == "base_current_law", marketplace] else NA_real_
check_2026 <- function(lab_total, modeled, target) {
  stopifnot(abs(modeled - 14.634) < 1e-3)
  message(sprintf("[2026] REPRODUCTION OK: modeled %.6fM vs 14.634M (market_totals.csv base_current_law: %s); labeled %.5fM; target %.4fM", modeled,
                  if (is.na(ref_2026_csv)) "file absent" else sprintf("%.6fM", ref_2026_csv), lab_total, target))
}
res26 <- run_base("2026", people26, prm26, schedules$current_law_2026, check_2026)
rm(people26, prm26); invisible(gc())

# ---- Write and print --------------------------------------------------------------------------------------------------
stg <- rbind(res25$stg, res26$stg); att <- rbind(res25$attr, res26$attr); mixt <- rbind(res25$mix, res26$mix)
trace <- rbind(res25$trace, res26$trace); xs <- rbind(res25$xs, res26$xs)
fwrite(stg, file.path(raw_dir, "stage_tables_full.csv")); fwrite(mixt, file.path(raw_dir, "mix_tables_full.csv"))
fwrite(rbind(res25$rule_alt, res26$rule_alt), file.path(raw_dir, "trace_rule_by_obs_alt.csv"))
fwrite(oep_sum, file.path(raw_dir, "oep_summary.csv"))
fwrite(stg, cur_files[1]); fwrite(att, cur_files[2]); fwrite(trace, cur_files[3])
fwrite(mixt, cur_files[4]); fwrite(xs, cur_files[5])

cat("\n=== Reproduction and summary ===\n"); print(rbind(res25$summary, res26$summary), nrows = Inf)
cat("\n=== Task 1: 400+ share by stage ===\n")
print(dcast(stg[band == "400plus" & kind == "model"], base + stage ~ fpl_concept, value.var = c("share", "mass_m")), digits = 4)
cat("\nComparators: OEP 400+ (known bands) and CMS PY2024:\n"); print(stg[kind == "comparator" & band == "400plus", .(base, stage, share)][!duplicated(stage)], digits = 4)
cat("\n=== Attribution (pp) ===\n"); print(att[kind == "pp_step", .(base, fpl_concept, step, value_pp)], nrows = Inf, digits = 4)
cat("\n=== Band distribution (share), projected ===\n")
print(dcast(stg[fpl_concept %in% c("projected", "oep_reported") & band %in% band_levels & stage %in% c("S0", "S1", "S2", "S2b", "S3", "OEP_2025", "OEP_2026") & base == "2025"],
            band ~ stage, value.var = "share")[match(band_levels, band)], digits = 3)
print(dcast(stg[fpl_concept %in% c("projected", "oep_reported") & band %in% band_levels & stage %in% c("S0", "S1", "S2", "S2b", "S3", "OEP_2025", "OEP_2026") & base == "2026"],
            band ~ stage, value.var = "share")[match(band_levels, band)], digits = 3)
cat("\n=== Task 2: family trace ===\n"); print(trace[, .(base, assigned_state, rule, mass_m, n, n_hius)], nrows = Inf, digits = 4)
cat("\nTotals by assigned state (labeled family members not observed MKT):\n"); print(rbind(cbind(base = "2025", res25$tr_check), cbind(base = "2026", res26$tr_check)), digits = 4)
cat("\n=== Labeled MKT by unit x pub x lawful x obs ===\n"); print(xs, nrows = Inf, digits = 4)
cat("\n=== Task 3: mix (non-state rows) ===\n")
print(mixt[dimension != "state"], nrows = Inf, digits = 4)
cat("\nTop 8 state deviations (S0 and S3 vs OEP of the base year), by base:\n")
for (b in c("2025", "2026")) for (stg_ in c("S0", "S3")) {
  d <- mixt[base == b & dimension == "state" & stage == stg_][, dev_pp := 100 * (share - oep_share)][order(-abs(dev_pp))][1:8, .(base, stage, category, share = round(100 * share, 2), oep = round(100 * oep_share, 2), dev_pp = round(dev_pp, 2))]
  print(d)
}
message(sprintf("Total runtime %.0f seconds. Wrote %s and %s", as.numeric(difftime(Sys.time(), t_start, units = "secs")), cur_dir, raw_dir))
