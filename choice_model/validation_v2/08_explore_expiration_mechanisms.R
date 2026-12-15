# EXPLORATORY (D74): not preregistered; never used to change parameters. Locked config, no model code edited.
# Question: why does the locked v0.2 model lose 26.5% of the individual market when the enhanced credits expire,
# against about 18% observed (paid) and about 5% (sign-ups)? Diagnostics 1-4 of the "Current question" tab:
#   1. Premium feedback (C1): the same expiration with gross premiums frozen at their 2025 level (factor 1) vs re-solved.
#   2. First stage and response by FPL band (A1, C2): net silver premium change per enrollee and the modeled
#      percent change per $10/month, for singles and families, next to 2025->2026 OEP selections by band.
#   3. Who exits (A2, D4): singles' exits by baseline Marketplace probability, expected spending, age and incumbent
#      tier, with destinations; families' exits and destinations by band.
#   4. Money-metric values (B2, B4): for subsidy-eligible singles, the dollar amount that makes each Marketplace metal
#      as good as being uninsured, structural (no shifters) and with the calibrated shifters, at enhanced and
#      statutory premiums; and the marginal index per $100 of premium.
# Stop rule: closed once the five tables below are written and each of C1, A1, C2, A2, D4, B2, B4 is marked ruled in,
# ruled out or unresolved, with the number, in the results memo. No new diagnostic follows from this script without
# a stated question and stop rule.
#
# Base: settings_2025() as in 02_backcast_real_world.R (copied via 07), with Addendum 1 (2024 poverty guideline).
# Baseline = schedules$enhanced; scenario = schedules$current_law_2026. Read-only on the repository except outputs.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/08_explore_expiration_mechanisms.R [--overwrite]
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
overwrite <- "--overwrite" %in% args
stopifnot(all(args %in% "--overwrite"))
t_start <- Sys.time()

raw_dir <- "choice_model/output/expiration_mechanisms"
cur_dir <- "results/validation_v2/exploratory"
cur_files <- file.path(cur_dir, paste0("expiration_mechanisms_", c("feedback", "by_fpl", "exits_singles", "exits_families", "money_metric"), ".csv"))
raw_files <- file.path(raw_dir, c("singles_person_level.csv", "families_hiu_level.csv"))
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
                metal_shares = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv",
                oep_gradient = "results/validation_v2/exploratory/fpl_gradient_2025_2026.csv")
stopifnot(all(file.exists(files_2025)))

# Copied from 07_explore_base_composition.R (itself copied from 02_backcast_real_world.R), unchanged.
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
# Right-closed bands as in 05_explore_fpl_gradient.R, so rows line up with its OEP columns.
band_of <- function(f) fcase(f < 100, "lt100", f <= 150, "100_150", f <= 200, "150_200", f <= 250, "200_250",
                             f <= 300, "250_300", f <= 400, "300_400", f <= 500, "400_500", default = "gt500")
band_order <- c("lt100", "100_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500", "all")

# ---- Runs -------------------------------------------------------------------------------------
prm <- settings_2025()
stopifnot(is.null(prm$beta_age_knots))   # v0.2.5: money metrics below divide by the scalar beta; not valid with beta(age)
people <- readRDS(files_2025[["person"]])
bc <- calibrate_baseline(people, prm, schedules$enhanced)
rm(people); invisible(gc())
S <- bc$S; F <- bc$F; base <- bc$base_eval
cat("Solving statutory premiums (as Backcast 1)\n")
solved <- solve_premiums(S, F, prm, schedules$current_law_2026, bc$R0, verbose = FALSE, base = base, b0 = bc$b0)
cat("Evaluating statutory schedule at base gross premiums (factor 1, no feedback)\n")
frozen <- eval_both(S, F, prm, schedules$current_law_2026, 1)
runs <- list(base = base, solved = solved, frozen = frozen)

# ---- Singles: person-level mass by coverage, first stage, spending -------------------------------
d <- S$d
s_alts <- colnames(base$sP)
s_group <- function(a) fcase(a %in% c("mB", "mS", "mG"), "MKT", a %in% c("oB", "oS", "oG"), "OFF", default = a)
s_mass <- function(e) {
  g <- s_group(colnames(e$sP))
  out <- sapply(c("UN", "MCD", "ESI", "MKT", "OFF"), function(k) d$wgt * rowSums(e$sP[, g == k, drop = FALSE]))
  out
}
sing <- data.table(pid = d$pid, wgt = d$wgt, age = d$A_AGE, fpl_proj = d$fpl_proj, income = d$income,
                   elig_ptc = base$sp$elig_ptc, csr = base$sp$csr,
                   exp_spend = rowSums(S$sg$P * S$sg$S),
                   silver_net_base = base$sp$C[, "mS"], silver_net_solved = solved$sp$C[, "mS"],
                   silver_net_frozen = frozen$sp$C[, "mS"], bronze_net_base = base$sp$C[, "mB"],
                   bronze_net_solved = solved$sp$C[, "mB"])
for (r in names(runs)) {
  m <- s_mass(runs[[r]])
  for (k in colnames(m)) set(sing, j = paste0(tolower(k), "_", r), value = m[, k])
}
for (t in metals) {
  set(sing, j = paste0("m", t, "_base"), value = d$wgt * base$sP[, paste0("m", t)])
  set(sing, j = paste0("m", t, "_solved"), value = d$wgt * solved$sP[, paste0("m", t)])
}
sing[, band := band_of(fpl_proj)]
sing[, p_mkt_base := fifelse(wgt > 0, mkt_base / wgt, 0)]

# ---- Families: HIU-level Marketplace mass and first stage; member-level destinations ------------
h <- F$fam$hiu; mem <- F$fam$mem
mkt_alts <- unlist(lapply(metals, function(t) c(paste0("m", t), paste0("SM", 1:2, t))))
f_mkt <- function(e) rowSums(F$tc$W$MKT[, mkt_alts] * e$fP[, mkt_alts])
fam <- data.table(h = seq_len(nrow(h)), fpl_proj = h$fpl_proj, n_mod = h$n_mod,
                  silver_net_base = base$fp$C[, "mS"], silver_net_solved = solved$fp$C[, "mS"],
                  silver_net_frozen = frozen$fp$C[, "mS"],
                  mkt_base = f_mkt(base), mkt_solved = f_mkt(solved), mkt_frozen = f_mkt(frozen))
fam[, band := band_of(fpl_proj)]
kinds <- c("UN", "MCD", "ESI", "MKT", "OFF")
fam_kind_mass <- function(e) {
  m <- matrix(0, nrow(mem), length(kinds), dimnames = list(NULL, kinds))
  for (a in fm_alts) {
    kind <- fm_member_type(a, fm_member_cover(mem, a))
    pr <- mem$wgt * e$fP[mem$h, a]
    for (k in kinds) m[, k] <- m[, k] + pr * (kind == k)
  }
  m
}
fm_list <- lapply(runs, fam_kind_mass)
famm <- data.table(h = mem$h, wgt = mem$wgt, fpl_proj = h$fpl_proj[mem$h])
for (r in names(runs)) for (k in kinds) set(famm, j = paste0(tolower(k), "_", r), value = fm_list[[r]][, k])
famm[, band := band_of(fpl_proj)]
# The member-level Marketplace mass must equal the HIU-level mass used by market() in 02.
stopifnot(isTRUE(all.equal(sum(famm$mkt_base), sum(fam$mkt_base), tolerance = 1e-8)))

# ---- 1. Feedback: solved vs frozen ------------------------------------------------------------
tot <- function(r) c(marketplace = (sum(sing[[paste0("mkt_", r)]]) + sum(famm[[paste0("mkt_", r)]])) / 1e6,
                     individual_market = (sum(sing[[paste0("mkt_", r)]]) + sum(sing[[paste0("off_", r)]]) +
                                          sum(famm[[paste0("mkt_", r)]]) + sum(famm[[paste0("off_", r)]])) / 1e6,
                     uninsured = (sum(sing[[paste0("un_", r)]]) + sum(famm[[paste0("un_", r)]])) / 1e6)
T0 <- tot("base")
feedback <- rbindlist(lapply(c("solved", "frozen"), function(r) {
  T1 <- tot(r)
  data.table(run = r, metric = names(T1), base_m = T0, scenario_m = T1, pct_change = 100 * (T1 / T0 - 1))
}))
phi_info <- data.table(run = "solved", silver_factor = solved$phi,
                       phi_std = if (is.null(solved$phi_std)) NA_real_ else solved$phi_std,
                       silver_load = if (is.null(solved$L)) NA_real_ else solved$L)
feedback <- merge(feedback, phi_info, by = "run", all.x = TRUE)
print(feedback)
# Guard: the solved run must reproduce the graded Backcast 1 individual-market change (-26.5%, Addendum 1).
im <- feedback[run == "solved" & metric == "individual_market", pct_change]
if (abs(im - (-26.5)) > 0.1) warning(sprintf("Solved individual-market change %.2f%% differs from the graded -26.5%%.", im))

# ---- 2. First stage and response by FPL band -------------------------------------------------
fs_rows <- function(x, unit, w0, n0, n1, n2, m1, m2, bands) {
  # x: table; w0: baseline Marketplace mass column; n0/n1/n2 net silver base/solved/frozen; m1/m2 scenario mass.
  rbindlist(lapply(bands, function(b) {
    y <- if (b == "all") x else x[band == b]
    w <- y[[w0]]
    if (sum(w) <= 0) return(NULL)
    fs_solved <- sum(w * (y[[n1]] - y[[n0]])) / sum(w) / 12
    fs_frozen <- sum(w * (y[[n2]] - y[[n0]])) / sum(w) / 12
    pct_solved <- 100 * (sum(y[[m1]]) / sum(w) - 1)
    pct_frozen <- 100 * (sum(y[[m2]]) / sum(w) - 1)
    data.table(band = b, unit, base_mkt_m = sum(w) / 1e6,
               silver_net_base_month = sum(w * y[[n0]]) / sum(w) / 12,
               first_stage_month_solved = fs_solved, first_stage_month_frozen = fs_frozen,
               pct_mkt_solved = pct_solved, pct_mkt_frozen = pct_frozen,
               pct_per_10_solved = if (fs_solved > 1) -pct_solved / (fs_solved / 10) else NA_real_,
               pct_per_10_frozen = if (fs_frozen > 1) -pct_frozen / (fs_frozen / 10) else NA_real_)
  }))
}
by_fpl <- rbind(
  fs_rows(sing, "singles", "mkt_base", "silver_net_base", "silver_net_solved", "silver_net_frozen", "mkt_solved", "mkt_frozen", band_order),
  fs_rows(fam, "families", "mkt_base", "silver_net_base", "silver_net_solved", "silver_net_frozen", "mkt_solved", "mkt_frozen", band_order))
# Pooled persons (singles + family members) for the percent change only; dollars are not poolable across units.
pooled <- rbindlist(lapply(band_order, function(b) {
  ys <- if (b == "all") sing else sing[band == b]; yf <- if (b == "all") famm else famm[band == b]
  w <- sum(ys$mkt_base) + sum(yf$mkt_base)
  data.table(band = b, unit = "all_persons", base_mkt_m = w / 1e6,
             pct_mkt_solved = 100 * ((sum(ys$mkt_solved) + sum(yf$mkt_solved)) / w - 1),
             pct_mkt_frozen = 100 * ((sum(ys$mkt_frozen) + sum(yf$mkt_frozen)) / w - 1))
}))
by_fpl <- rbind(by_fpl, pooled, fill = TRUE)
oep <- fread(files_2025[["oep_gradient"]])[, .(band = fifelse(band == "all_known", "all", band), oep_pct)]
by_fpl <- merge(by_fpl, oep, by = "band", all.x = TRUE)
by_fpl <- by_fpl[order(match(unit, c("singles", "families", "all_persons")), match(band, band_order))]
print(by_fpl[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 2) else v)])

# ---- 3. Who exits ----------------------------------------------------------------------------
sub <- sing[mkt_base > 0]
q <- function(x, w, k) { o <- order(x); cw <- cumsum(w[o]) / sum(w); b <- integer(length(x)); b[o] <- pmin(k, floor(cw * k - 1e-9) + 1L); b }
sub[, `:=`(p_bin = cut(p_mkt_base, c(0, 0.25, 0.5, 0.75, 0.9, 1.0000001), right = FALSE,
                       labels = c("p<0.25", "0.25-0.5", "0.5-0.75", "0.75-0.9", "0.9+")),
           spend_quintile = paste0("Q", q(exp_spend, mkt_base, 5L)),
           age_band = fcase(age < 35, "19-34", age < 50, "35-49", default = "50-64"))]
exit_tab <- function(by) {
  out <- sub[, .(base_mkt_m = sum(mkt_base) / 1e6,
                 exit_m = (sum(mkt_base) - sum(mkt_solved)) / 1e6,
                 to_un_m = (sum(un_solved) - sum(un_base)) / 1e6,
                 to_off_m = (sum(off_solved) - sum(off_base)) / 1e6,
                 to_esi_m = (sum(esi_solved) - sum(esi_base)) / 1e6,
                 to_mcd_m = (sum(mcd_solved) - sum(mcd_base)) / 1e6,
                 median_fpl = matrixStats_wmedian(fpl_proj, mkt_base),
                 first_stage_month = sum(mkt_base * (silver_net_solved - silver_net_base)) / sum(mkt_base) / 12),
             by = by]
  setnames(out, by, "group")
  out[, `:=`(dimension = by, pct_exit = 100 * exit_m / base_mkt_m, share_of_exits = 100 * exit_m / sum(exit_m))]
  setcolorder(out, c("dimension", "group"))
  out[order(group)]
}
# Incumbent tier: baseline Marketplace mass by metal against the solved mass, tier by tier (within-Marketplace switching nets in).
tier_tab <- rbindlist(lapply(metals, function(t) data.table(
  dimension = "tier_net_change", group = t, base_mkt_m = sum(sub[[paste0("m", t, "_base")]]) / 1e6,
  exit_m = (sum(sub[[paste0("m", t, "_base")]]) - sum(sub[[paste0("m", t, "_solved")]])) / 1e6)))
tier_tab[, pct_exit := 100 * exit_m / base_mkt_m]
exits_singles <- rbind(exit_tab("p_bin"), exit_tab("spend_quintile"), exit_tab("age_band"), exit_tab("band"), tier_tab, fill = TRUE)
print(exits_singles[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)])
exits_families <- famm[, .(base_mkt_m = sum(mkt_base) / 1e6, exit_m = (sum(mkt_base) - sum(mkt_solved)) / 1e6,
                           to_un_m = (sum(un_solved) - sum(un_base)) / 1e6, to_off_m = (sum(off_solved) - sum(off_base)) / 1e6,
                           to_esi_m = (sum(esi_solved) - sum(esi_base)) / 1e6, to_mcd_m = (sum(mcd_solved) - sum(mcd_base)) / 1e6),
                       by = band][order(match(band, band_order))]
exits_families <- rbind(exits_families, exits_families[, c(list(band = "all"), lapply(.SD, sum)), .SDcols = -"band"])
exits_families[, pct_exit := 100 * exit_m / base_mkt_m]
print(exits_families[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)])

# ---- 4. Money-metric values, singles ----------------------------------------------------------
# V_a(x) = beta * E ln(max(Y - C_a - x - O_a(s), floor)): x is an extra annual charge on alternative a. The value of a
# over uninsured is the x that sets V_a(x) + shift_a = V_UN + shift_UN (with shifters) or V_a(x) = V_UN (structural).
# x > 0: a beats uninsured by x dollars a year. Bisection on [-1e5, Y]; V_a is decreasing in x.
beta <- prm$beta_single_2021; flo <- prm$log_cons_floor
Sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
money <- function(e, rows) {
  costs <- cm_log_costs(d, prm, e$sp, S$mom)
  P <- S$mom$P[rows, , drop = FALSE]; Y <- d$income[rows]
  Va <- function(a, x) beta * rowSums(P * log(pmax(Y - e$sp$C[rows, a] - x - costs[[a]][rows, , drop = FALSE], flo)))
  vun <- Va("UN", 0)
  solve_x <- function(a, target) {
    lo <- rep(-1e5, length(rows)); hi <- pmax(Y, 1)
    for (i in 1:60) { mid <- (lo + hi) / 2; up <- Va(a, mid) > target; lo[up] <- mid[up]; hi[!up] <- mid[!up] }
    x <- (lo + hi) / 2
    x[Va(a, hi) > target] <- NA_real_   # still better than uninsured after losing all income: censored
    x
  }
  out <- list()
  for (a in c("mB", "mS", "mG")) {
    out[[paste0(a, "_struct")]] <- solve_x(a, vun)
    out[[paste0(a, "_shift")]] <- solve_x(a, vun + Sh[rows, "UN"] - Sh[rows, a])
  }
  # Marginal index per $100 of silver premium: beta * E[1 / consumption] * 100 (zero where the floor binds).
  cons <- Y - e$sp$C[rows, "mS"] - costs[["mS"]][rows, , drop = FALSE]
  out$mi_per_100 <- 100 * beta * rowSums(P * ifelse(cons > flo, 1 / cons, 0))
  as.data.table(out)
}
rows <- which(sing$elig_ptc & d$elig_mkt & sing$mkt_base > 0)
mm <- rbind(cbind(state = "enhanced", sing[rows, .(pid, band, wgt, mkt_base, csr)], money(base, rows)),
            cbind(state = "statutory_solved", sing[rows, .(pid, band, wgt, mkt_base, csr)], money(solved, rows)))
wmed <- function(x, w) { ok <- is.finite(x); if (!any(ok)) NA_real_ else matrixStats_wmedian(x[ok], w[ok]) }
money_metric <- rbindlist(lapply(c(setdiff(band_order, "all"), "all"), function(b) {
  y <- if (b == "all") mm else mm[band == b]
  y[, .(band = b, base_mkt_m = sum(mkt_base) / 1e6 / 2,
        bronze_struct_med = wmed(mB_struct, mkt_base), silver_struct_med = wmed(mS_struct, mkt_base),
        gold_struct_med = wmed(mG_struct, mkt_base),
        bronze_shift_med = wmed(mB_shift, mkt_base), silver_shift_med = wmed(mS_shift, mkt_base),
        gold_shift_med = wmed(mG_shift, mkt_base),
        share_bronze_struct_below_un = 100 * sum(mkt_base * (mB_struct < 0), na.rm = TRUE) / sum(mkt_base),
        share_silver_struct_below_un = 100 * sum(mkt_base * (mS_struct < 0), na.rm = TRUE) / sum(mkt_base),
        share_bronze_below_silver_struct = 100 * sum(mkt_base * (mB_struct < mS_struct), na.rm = TRUE) / sum(mkt_base),
        censored_share = 100 * sum(mkt_base * is.na(mS_struct)) / sum(mkt_base),
        mi_per_100_med = wmed(mi_per_100, mkt_base)), by = state]
}))
money_metric <- money_metric[order(state, match(band, band_order))]
print(money_metric[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 2) else v)])

# ---- Write ------------------------------------------------------------------------------------
fwrite(feedback, cur_files[1]); fwrite(by_fpl, cur_files[2]); fwrite(exits_singles, cur_files[3])
fwrite(exits_families, cur_files[4]); fwrite(money_metric, cur_files[5])
fwrite(sing, raw_files[1]); fwrite(fam, raw_files[2])
cat(sprintf("Done in %.1f min\n", as.numeric(difftime(Sys.time(), t_start, units = "mins"))))
