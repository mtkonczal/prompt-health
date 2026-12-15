# v0.2.5 step 0 (docs/prereg_v025_age_beta.md): diagnostics at the locked v0.2.4 L config. Report only; nothing is fit.
#   0a. Tebaldi (2025) Table 3 row 3 on Tebaldi's universe: Marketplace members 26-64, benchmark PTC > 0, 138-400% FPL,
#       HIU with no dependent (hiu_member_type 3), all seven bins, at $120 nominal and $165.555 (2026 CPI-U equivalent of
#       2014-17 dollars). Also the as-run five-bin estimand (control against the locked fit) and the 100-138% group.
#       Baseline take-up q = P(MKT) / P(MKT + OFF + UN) by bin on the same universe (Tebaldi Fig. 2a comparator).
#   0b. Shifter-cell audit for age bands cut at Tebaldi's edges: observed counts per FPL x age cell by calibration group,
#       cells under min_cell_n, and the share of 138-400% Marketplace-observed weight in thin cells.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/16_v025_step0.R OUTPUT_DIR
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_household.R")

args <- commandArgs(TRUE)
stopifnot(length(args) == 1L)
out <- args[1]
stopifnot(!dir.exists(out))
dir.create(out, recursive = TRUE)

prm <- cm_params_from_config(Sys.getenv("V025_START_CONFIG", "choice_model/config/v02_literature.R"))   # v0.2.4 L
stopifnot(prm$beta_single_2021 == 58.500831016448, prm$un_debt_theta_2021 == 0, is.null(prm$beta_age_knots))
people <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(people, prm)
sched <- applicable_pct_schedules()$current_law_2026
t0 <- Sys.time()
S <- setup_singles(people, prm, sched, plans)
F <- setup_families(people, prm, sched, plans)
base <- eval_both(S, F, prm, sched, 1)
message(sprintf("Base set up in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins"))))

# Control: the as-run five-bin moments must reproduce the locked v0.2.1 refit values.
locked <- fread("results/validation_v2/v021_refit/tier1_elasticities.csv")
locked <- setNames(locked$value, locked$moment)
ctl <- tier1_household_moments(S, F, prm, sched, base)
ctl_diff <- max(abs(ctl[names(ctl) %in% names(locked)] - locked[names(ctl)[names(ctl) %in% names(locked)]]))
message(sprintf("Control vs locked refit: max abs difference %.3g", ctl_diff))
stopifnot(ctl_diff < 1e-6)

tb <- data.table(start = c(26, 32, 38, 44, 50, 56, 62), end = c(31, 37, 43, 49, 55, 61, 64),
                 target = c(-7.434, -6.822, -6.552, -5.690, -4.860, -3.832, -3.137),
                 se = c(0.203, 0.224, 0.215, 0.136, 0.108, 0.097, 0.078))
tb[, bin := paste(start, end, sep = "_")]
cpi_2014_17 <- mean(c(236.736, 237.017, 240.007, 245.120))
shock_cpi <- 120 * 330.724 / cpi_2014_17

s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
stopifnot(!is.unsorted(m$h), "hiu_member_type" %in% names(m))
sA <- cm_availability(s, prm, base$sp)
fA <- fm_availability(F$fam, prm, base$fp)
fA[fm_force_index(F, nrow(fA))] <- TRUE
if (isTRUE(prm$off_dominance)) fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
fA <- fm_pub_dominance(fA, F, prm)
has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
hc <- F$fam$held_constant   # W12: dependents held constant also exclude the HIU
if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]

universe <- function(fpl_lo, fpl_hi) {
  in_fpl <- function(x) is.finite(x) & x >= fpl_lo & x <= fpl_hi
  list(s = in_fpl(s$fpl_proj) & base$sp$ptc > 0,
       f = in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h])   # W12: member credit-eligible
}
U_tb <- universe(138, 400)
U_lo <- universe(100, 137.9999)
U_all <- list(s = rep(TRUE, nrow(s)), f = rep(TRUE, nrow(m)))

member_mkt <- vapply(tier1_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
bins_w <- function(age, w, keep) vapply(seq_len(nrow(tb)), function(i) w * keep * (age >= tb$start[i] & age <= tb$end[i]),
                                        numeric(length(age)))

run_shock <- function(U, price) {
  sw <- bins_w(s$A_AGE, s$wgt, U$s)
  fw0 <- bins_w(m$A_AGE, m$wgt, U$f)
  fw <- lapply(seq_along(tier1_market_f), function(j) rowsum(fw0 * member_mkt[, j], m$h, reorder = FALSE))
  s_charge <- base$sp$C * 0; f_charge <- base$fp$C * 0
  s_charge[, tier1_market_s] <- price
  f_charge[, tier1_market_f] <- price * rowsum(member_mkt * 1, m$h, reorder = FALSE)   # per covered Marketplace member
  pol <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
  enrolled <- function(e) colSums(sw * rowSums(e$sP[, tier1_market_s, drop = FALSE])) +
    Reduce(`+`, lapply(seq_along(tier1_market_f), function(j) colSums(fw[[j]] * e$fP[, tier1_market_f[j]])))
  b0 <- enrolled(base); b1 <- enrolled(pol)
  data.table(bin = tb$bin, base_enrollment = b0, change_percent = 100 * (b1 / b0 - 1))
}

# Baseline take-up q on the universe: Marketplace / (Marketplace + off-exchange + uninsured), weighted persons.
takeup <- function(U) {
  pm <- rowSums(base$sP[, tier1_market_s, drop = FALSE]); po <- rowSums(base$sP[, c("oB", "oS", "oG"), drop = FALSE])
  pu <- base$sP[, "UN"]
  fcov <- function(code, alts) Reduce(`+`, lapply(alts, function(a) base$fP[m$h, a] * (fm_member_cover(m, a) == code)))
  fm_ <- fcov("F", tier1_market_f); fo <- fcov("F", c("oB", "oS", "oG")); fu <- fcov("U", fm_alts)
  sw <- bins_w(s$A_AGE, s$wgt, U$s); fw <- bins_w(m$A_AGE, m$wgt, U$f)
  num <- colSums(sw * pm) + colSums(fw * fm_)
  den <- colSums(sw * (pm + po + pu)) + colSums(fw * (fm_ + fo + fu))
  data.table(bin = tb$bin, q = num / den, potential_buyers = den)
}

res <- rbindlist(list(
  cbind(variant = "all_members_120", run_shock(U_all, 120)),
  cbind(variant = "tebaldi_universe_120", run_shock(U_tb, 120)),
  cbind(variant = "tebaldi_universe_cpi", run_shock(U_tb, shock_cpi)),
  cbind(variant = "fpl_100_138_cpi", run_shock(U_lo, shock_cpi))))
res <- merge(res, tb[, .(bin, target, se)], by = "bin", sort = FALSE)
res[, `:=`(gap_pp = change_percent - target, z = (change_percent - target) / se)]
q <- takeup(U_tb)
fwrite(res, file.path(out, "step0a_tebaldi_estimand.csv"))
fwrite(q, file.path(out, "step0a_takeup.csv"))
young <- c("26_31", "32_37"); old <- c("56_61", "62_64")
ratio <- res[, .(young_old_ratio = weighted.mean(change_percent[bin %in% young], base_enrollment[bin %in% young]) /
                   weighted.mean(change_percent[bin %in% old], base_enrollment[bin %in% old])), by = variant]
fwrite(ratio, file.path(out, "step0a_ratio.csv"))
print(dcast(res, bin ~ variant, value.var = "change_percent")); print(ratio); print(q)

# ---- 0b: shifter cells at Tebaldi's edges -----------------------------------------------------------------------------
tb_band <- function(a) data.table::fcase(a <= 25, "a_le25", a <= 31, "a_26_31", a <= 37, "a_32_37", a <= 43, "a_38_43",
                                         a <= 49, "a_44_49", a <= 55, "a_50_55", a <= 61, "a_56_61", default = "a_62p")
cells <- list()
s_new <- paste(s$fpl_band, tb_band(s$A_AGE), sep = "|")
for (g in cm_cal_groups(s, isTRUE(prm$regularize_shifters))) {
  cols <- cm_cal_cols(s, g)
  ok <- cm_cal_obs(s, g) & rowSums(sA[, cols, drop = FALSE]) > 0 & cm_cal_rows(s, g)
  cells[[length(cells) + 1L]] <- data.table(unit = "single", group = g, cell = s_new, obs = ok, w = s$wgt * ok,
                                            fpl = s$fpl_proj)[, .(n = sum(obs), w = sum(w),
                                                                  w_138_400 = sum(w[fpl >= 138 & fpl <= 400])), by = .(unit, group, cell)]
}
f_new <- paste(h$fpl_band, tb_band(h$head_age), sep = "|")
types <- setdiff(fm_types, "UN")
if (isTRUE(prm$regularize_shifters)) types <- c(setdiff(types, "MCD"), "MCD_elig", "MCD_rep")
for (t in types) {
  eligible <- m$medicaid_chip_elig_rules %in% TRUE
  obs <- switch(t, MCD_elig = m$obs_type == "MCD" & eligible, MCD_rep = m$obs_type == "MCD" & !eligible, m$obs_type == t)
  cells[[length(cells) + 1L]] <- data.table(unit = "family", group = t, cell = f_new[m$h], obs = obs, w = m$wgt * obs,
                                            fpl = h$fpl_proj[m$h])[, .(n = sum(obs), w = sum(w),
                                                                       w_138_400 = sum(w[fpl >= 138 & fpl <= 400])), by = .(unit, group, cell)]
}
cells <- rbindlist(cells)
cells[, thin := n < prm$min_cell_n]
fwrite(cells, file.path(out, "step0b_cells.csv"))
summ <- cells[, .(cells = .N, thin_cells = sum(thin), w_share_thin = sum(w[thin]) / sum(w),
                  w138_400_share_thin = sum(w_138_400[thin]) / max(sum(w_138_400), 1e-12)), by = .(unit, group)]
fwrite(summ, file.path(out, "step0b_summary.csv"))
print(summ)
mkt <- summ[group == "MKT"]
message(sprintf("Stop rule 0b: 138-400%% MKT-observed weight in thin cells: %s",
                paste(sprintf("%s %.3f", mkt$unit, mkt$w138_400_share_thin), collapse = ", ")))
message(sprintf("Done in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins"))))
