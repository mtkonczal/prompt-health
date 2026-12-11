# EXPLORATORY (D74): not preregistered; never used to change parameters. Stop rule: the 3.93M gap broken down by cause.
#
# Question: in the D80 Backcast 1 baseline (2025 base, no level alignment) the model's Marketplace (MKT) mass is 16.87M
# against 20.80M "labeled people the model counts" (PROJECT_STATE.md:16; docs/research/results/phase3_tier2_backcasts_2026-12-10.md:41).
# Definition of the 20.80M (memo line 41): under-65 people with cov_marketplace_adj == 1 (21.624M, weight wgt = MARSUPWT / 100,
# base_file/R/01_read_asec.R:64) minus the labeled people the model holds constant (0.82M; R/03_singles_data.R:115, R/07_family_data.R:18).
# This script recomputes that target from the objects the model uses and splits target - modeled MKT mass into pieces.
#
# Setup mirrors expiration() in 02_backcast_real_world.R (settings_2025(), calibrate_baseline(people, prm, schedules$enhanced),
# default locked config, no flags). The firewall and git checks of that script are not repeated; the config hash is.
# Read-only on the repository. Writes only <out_dir>/mkt_gap_2025.csv (and refuses any out_dir under results/).
#
# Person-level accounting. Every modeled person i (singles rows of S$d; family members of F$fam$mem; held-constant people are
# not in either) has weight w, label L = cov_marketplace_adj == 1, a model-observed state st (singles: S$d$obs; family
# members: the type their HIU's matched observed alternative gives them, via fm_observed_alt()), O = (st == MKT), and a
# predicted base-year MKT probability p. Gap = sum w * L - sum w * p. Each person is in exactly one piece:
#   (a) held constant and labeled MKT: not in the 20.80M by construction, so contributes 0 (shown as the bridge from 21.624M).
#   (b) L = 1, O = 0: label mass assigned to another observed state; split by state and by the person's own flags.
#   (c) L = 1, O = 1, observed alternative not in the choice set before the observed-choice forcing (eligibility or budget).
#   (d) L = 1, O = 1, in the choice set: the calibration residual (observed target vs predicted), by calibration cell.
#   (e) anything left over after (a)-(d), (f1) and (f2): the unexplained remainder (expected 0).
#   (f1) inflow: L = 0 but O = 1 (observed MKT without the label; singles off_dominance relabel, family alternatives).
#   (f2) inflow: L = 0, O = 0, predicted MKT mass anyway.
# Gross outflow = sum over L = 1 of w * (1 - p) = (b) + (c) + (d); inflow = -(f1) - (f2); outflow - inflow = gap.
#
# Usage: Rscript choice_model/validation_v2/04_explore_mkt_gap_2025.R OUT_DIR
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
if (length(args) != 1L) stop("Usage: Rscript choice_model/validation_v2/04_explore_mkt_gap_2025.R OUT_DIR")
out <- sub("/+$", "", args[1])
out_abs <- if (startsWith(out, "/")) out else file.path(getwd(), out)
results_abs <- file.path(getwd(), "results")
if (out_abs == results_abs || startsWith(out_abs, paste0(results_abs, "/"))) stop("OUT_DIR must not be under results/.")
out_file <- file.path(out, "mkt_gap_2025.csv")
if (file.exists(out_file)) stop("Refusing to overwrite ", out_file)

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

# Copied from 02_backcast_real_world.R (params_2025(), settings_2025()), default run: no Option A overrides.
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

prm <- settings_2025()
people <- readRDS(files_2025[["person"]])
bc <- calibrate_baseline(people, prm, schedules$enhanced)
S <- bc$S; F <- bc$F; e <- bc$base_eval
stopifnot(is.null(e$fk), is.null(F$k), is.null(F$force), is.na(prm$base_align_mkt_u65),
          all(fm_alts %in% colnames(e$fP)), all(paste0("m", metals) %in% colnames(e$sP)))
message("off_dominance = ", prm$off_dominance, "; regularize_shifters = ", prm$regularize_shifters,
        "; min_cell_n = ", prm$min_cell_n)

# ---- Aggregate target and modeled mass (independent of the person-level table below) ---------------------------
s <- S$d; mem <- F$fam$mem; hu <- F$fam$hiu
stopifnot(all(c("wgt", "cov_marketplace_adj") %in% names(s)), all(c("wgt", "cov_marketplace_adj") %in% names(mem)))
lab_total <- sum(people[A_AGE <= 64 & cov_marketplace_adj %in% 1, wgt]) / 1e6
hc_s <- S$sg$held_constant[A_AGE <= 64]; hc_f <- F$fam$held_constant[A_AGE <= 64]
held_lab <- c(single = sum(hc_s[cov_marketplace_adj %in% 1, wgt]), family = sum(hc_f[cov_marketplace_adj %in% 1, wgt])) / 1e6
target <- (sum(s$wgt[s$cov_marketplace_adj %in% 1]) + sum(mem$wgt[mem$cov_marketplace_adj %in% 1])) / 1e6
not_assigned <- lab_total - sum(held_lab) - target     # labeled under-65 people in neither singles nor families (expected 0)
# Modeled MKT mass exactly as market() in 02_backcast_real_world.R builds it.
mkt_s <- rowSums(e$sP[, paste0("m", metals)]) * s$wgt
mkt_f <- Reduce(`+`, lapply(metals, function(tier) {
  a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
  rowSums(F$tc$W$MKT[, a] * e$fP[, a])
}))
modeled <- (sum(mkt_s) + sum(mkt_f)) / 1e6
gap <- target - modeled
message(sprintf("Labeled under-65 MKT %.4fM; held-constant labeled %.4fM; target (labeled and modeled) %.4fM; modeled MKT %.5fM; gap %.4fM; labeled in neither unit %.2e",
                lab_total, sum(held_lab), target, modeled, gap, not_assigned))
ref <- fread("results/validation_v2/tier2_backcast_1_addendum1.csv")[case == "1_expiration" & metric == "marketplace", baseline]
if (length(ref) != 1L || abs(modeled - ref) > 1e-4)
  warning(sprintf("REPRODUCTION CHECK FAILED: modeled MKT %.5fM vs %.5fM in tier2_backcast_1_addendum1.csv.", modeled, ref), call. = FALSE)
if (abs(target - 20.80) > 0.02)   # the memo rounds the 0.82M held-constant mass
  warning(sprintf("Target %.4fM differs from the 20.80M quoted in the memo.", target), call. = FALSE)

# ---- Person-level table ---------------------------------------------------------------------------------------
# Singles. Observed state: S$d$obs (R/03_singles_data.R:153-159: ESI own coverage, then Medicaid, then Marketplace if
# lawfully present, else off-exchange; off_dominance relabels OFF to MKT at R/03_singles_data.R:165-170).
A_s <- cm_availability(s, prm, e$sp)                 # same call as p2_forced_counts(), R/16_scenario.R
forced_s <- attr(A_s, "forced_rows"); forced_ob_s <- attr(A_s, "forced_over_budget_rows")
key_s <- S$cal$cells$MKT
str_s <- cm_shifter_prior(s$wgt * (s$obs == "MKT"), key_s)$strength
single <- data.table(unit = "single", w = s$wgt, lab = s$cov_marketplace_adj %in% 1, st = s$obs,
                     p = rowSums(e$sP[, paste0("m", metals)]),
                     forced = forced_s, forced_reason = ifelse(forced_ob_s, "eligible_over_budget", "not_eligible"),
                     esi = s$cov_esi_adj %in% 1, mcd = s$cov_medicaid_adj %in% 1,
                     offm = s$cov_offmarket_adj %in% 1, lawful = s$lawful_present %in% TRUE,
                     cell = key_s, strength = unname(str_s[key_s]))

# Families. The model-observed state of a member is its type under the HIU's matched observed alternative
# (fm_observed_alt(), R/09_family_calibrate.R:34-60; member types R/08_family_utility.R:63-67). Member MKT probability
# sums the HIU's alternative probabilities over alternatives that put the member on a Marketplace plan.
alt_obs <- fm_alts[F$oa$idx][mem$h]
st_f <- rep(NA_character_, nrow(mem)); p_f <- numeric(nrow(mem))
for (a in fm_alts) {
  ty <- fm_member_type(a, fm_member_cover(mem, a))
  i <- alt_obs == a
  st_f[i] <- ty[i]
  p_f <- p_f + (ty == "MKT") * e$fP[mem$h, a]
}
fa <- fm_availability(F$fam, prm, e$fp)               # same as p2_forced_counts(); observed alternative forced available afterward
ix <- fm_force_index(F, nrow(fa))
forced_h <- !fa[ix]
prem_free <- e$fp; prem_free$C[] <- 0                 # eligibility only, as in setup_families()
elig_h <- fm_availability(F$fam, prm, prem_free)[ix]
key_h <- F$cal$cells$MKT
stopifnot(length(key_h) == nrow(hu))
str_h <- cm_shifter_prior(F$tc$W$MKT[ix], key_h)$strength
fam <- data.table(unit = "family", w = mem$wgt, lab = mem$cov_marketplace_adj %in% 1, st = st_f, p = p_f,
                  forced = forced_h[mem$h], forced_reason = ifelse(elig_h[mem$h], "eligible_over_budget", "not_eligible"),
                  esi = mem$cov_esi_adj %in% 1, mcd = mem$cov_medicaid_adj %in% 1,
                  offm = mem$cov_offmarket_adj %in% 1, lawful = mem$lawful_present %in% TRUE,
                  cell = key_h[mem$h], strength = unname(str_h[key_h])[mem$h])
pp <- rbind(single, fam)
stopifnot(!anyNA(pp$st), all(is.finite(pp$w)), all(is.finite(pp$p)), !anyNA(pp$forced))
pp[, O := st == "MKT"]
# Cross-check: the person-level MKT mass equals the market() mass.
stopifnot(abs(sum(pp$w * pp$p) / 1e6 - modeled) < 1e-6)

pp[, piece := fcase(lab & !O, "b", lab & O & forced, "c", lab & O & !forced, "d", !lab & O, "f1", !lab & !O, "f2",
                    default = "e")]
pp[, reason := fcase(esi, "reports_ESI", mcd, "reports_MCD", !lawful, "not_lawfully_present", default = "other")]
pp[, cell_status := fcase(grepl("|", cell, fixed = TRUE), "full", cell == "all", "pooled_to_all", default = "pooled_to_band")]
pp[, `:=`(d1 = fcase(piece == "b", paste0("obs=", st), piece == "c", forced_reason, piece == "d", cell,
                     piece == "f1", paste0("reports_offmkt=", offm), piece == "f2", paste0("obs=", st), default = ""),
          d2 = fcase(piece == "b", reason, piece == "d", cell_status, default = ""))]

gap_rows <- pp[, .(label_m = sum(w * lab) / 1e6, model_obs_mkt_m = sum(w * O) / 1e6, pred_mkt_m = sum(w * p) / 1e6,
                   n_rows = .N, reg_strength = if (piece[1] == "d") strength[1] else NA_real_),
               by = .(piece, unit, detail1 = d1, detail2 = d2)]
gap_rows[, `:=`(role = "gap", gap_contrib_m = label_m - pred_mkt_m)]
gap_rows[piece == "d", cell_status := detail2]

a_row <- data.table(role = "gap", piece = "a", unit = c("single", "family"), detail1 = "held_constant_labeled_MKT",
                    detail2 = "excluded_from_target", label_m = unname(held_lab), model_obs_mkt_m = 0, pred_mkt_m = 0,
                    n_rows = c(hc_s[cov_marketplace_adj %in% 1, .N], hc_f[cov_marketplace_adj %in% 1, .N]),
                    gap_contrib_m = 0)
pieces_m <- sum(gap_rows$gap_contrib_m)
e_row <- data.table(role = "gap", piece = "e", unit = "all", detail1 = "unexplained_remainder", detail2 = "",
                    label_m = NA_real_, model_obs_mkt_m = NA_real_, pred_mkt_m = NA_real_, n_rows = 0L,
                    gap_contrib_m = gap - pieces_m)

# ---- Identity: gross outflow minus inflow ---------------------------------------------------------------------
outflow <- pp[lab == TRUE, sum(w * (1 - p))] / 1e6
inflow <- pp[lab == FALSE, sum(w * p)] / 1e6
stopifnot(abs(outflow - inflow - gap) < 1e-6)

# ---- Memo rows ------------------------------------------------------------------------------------------------
mk_memo <- function(piece, detail1, detail2 = "", unit = "all", ...) {
  data.table(role = "memo", piece = piece, unit = unit, detail1 = detail1, detail2 = detail2, ...)
}
memo <- rbindlist(list(
  mk_memo("m_bridge", "labeled_under65_MKT_persons_file", label_m = lab_total),
  mk_memo("m_bridge", "less_held_constant_labeled", label_m = -sum(held_lab)),
  mk_memo("m_bridge", "less_labeled_in_neither_unit", label_m = -not_assigned),
  mk_memo("m_bridge", "target_labeled_and_modeled", label_m = target),
  mk_memo("m_bridge", "modeled_MKT_mass", pred_mkt_m = modeled),
  mk_memo("m_bridge", "net_gap", gap_contrib_m = gap),
  mk_memo("m_flow", "gross_outflow_labeled_x_(1-p)", gap_contrib_m = outflow),
  mk_memo("m_flow", "inflow_unlabeled_x_p", gap_contrib_m = inflow),
  mk_memo("m_flow", "outflow_minus_inflow", gap_contrib_m = outflow - inflow)), fill = TRUE)
# Reviewer's claim: labeled-MKT people who also report ESI or Medicaid, held versus modeled (label mass, millions).
xt <- rbindlist(list(
  data.table(unit = "single", status = "held", w = hc_s$wgt, lab = hc_s$cov_marketplace_adj %in% 1,
             esi = hc_s$cov_esi_adj %in% 1, mcd = hc_s$cov_medicaid_adj %in% 1),
  data.table(unit = "family", status = "held", w = hc_f$wgt, lab = hc_f$cov_marketplace_adj %in% 1,
             esi = hc_f$cov_esi_adj %in% 1, mcd = hc_f$cov_medicaid_adj %in% 1),
  pp[, .(unit, status = "modeled", w, lab, esi, mcd)]))[lab == TRUE]
xt_rows <- xt[, .(label_m = sum(w) / 1e6, n_rows = .N), by = .(unit, detail1 = status, detail2 = paste0("esi=", esi, " mcd=", mcd))]
xt_rows[, `:=`(role = "memo", piece = "m_xtab_labeled")]
xt_any <- rbindlist(list(
  xt[esi == TRUE, .(label_m = sum(w) / 1e6, n_rows = .N, detail2 = "any_cov_esi_adj==1")],
  xt[mcd == TRUE, .(label_m = sum(w) / 1e6, n_rows = .N, detail2 = "any_cov_medicaid_adj==1")]))
xt_any[, `:=`(role = "memo", piece = "m_xtab_labeled", unit = "all", detail1 = "held_plus_modeled")]
# Calibration fit by cell for ALL modeled people (target = model-observed MKT mass; includes unlabeled people).
cell_rows <- pp[, .(label_m = sum(w * lab) / 1e6, model_obs_mkt_m = sum(w * O) / 1e6, pred_mkt_m = sum(w * p) / 1e6,
                    n_rows = .N, reg_strength = strength[1], cell_status = cell_status[1]), by = .(unit, detail1 = cell)]
cell_rows[, `:=`(role = "memo", piece = "m_calib_cell", detail2 = "target=model_obs_mkt vs pred, all modeled",
                 gap_contrib_m = model_obs_mkt_m - pred_mkt_m)]
tab <- rbindlist(list(a_row, gap_rows, e_row, memo, xt_rows, xt_any, cell_rows), fill = TRUE)
tab[, piece := factor(piece, c("a", "b", "c", "d", "e", "f1", "f2", "m_bridge", "m_flow", "m_xtab_labeled", "m_calib_cell"))]
setorder(tab, piece, unit, detail1, detail2)
setcolorder(tab, c("role", "piece", "unit", "detail1", "detail2", "label_m", "model_obs_mkt_m", "pred_mkt_m",
                   "gap_contrib_m", "n_rows", "reg_strength", "cell_status"))

# ---- Assertion: the pieces sum to the net gap ------------------------------------------------------------------
sum_pieces <- tab[role == "gap" & piece != "e", sum(gap_contrib_m)]
message(sprintf("Sum of pieces (a)-(d), (f1), (f2) = %.6fM; net gap = %.6fM; remainder (e) = %.2e", sum_pieces, gap, gap - sum_pieces))
stopifnot(abs(sum_pieces - gap) < 1e-6)

options(width = 220)
print(tab, nrows = Inf, digits = 4)
tot <- tab[role == "gap", .(gap_contrib_m = sum(gap_contrib_m, na.rm = TRUE)), by = piece]
message("Gap by piece (millions): ", paste0(tot$piece, "=", sprintf("%.4f", tot$gap_contrib_m), collapse = "; "))
if (!dir.exists(out)) dir.create(out, recursive = TRUE)
fwrite(tab, out_file)
message("Wrote ", out_file)
