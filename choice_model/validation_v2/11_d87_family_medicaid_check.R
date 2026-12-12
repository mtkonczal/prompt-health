# D87 TEST (design docs/research/designs/d86_family_medicaid_fix_design.md, "The test", items 4-5). Not a new diagnostic:
# it measures the D86 closing criterion and the Backcast 1 side-by-side for one flag setting. Changes no parameter.
# Criterion (D88, amending D86): eligible members' uninsured mass within families gated by Change 2 rises by no more than 0.01M.
# Reported beside it, the superseded D86 measure: on the 2025 base, Backcast 1 setup (enhanced -> 2026 statutory schedule, premiums re-solved), the net change in
# expected family Medicaid/CHIP mass among members flagged medicaid_chip_elig_hisim (all ages), scenario minus base, is no
# smaller than -0.05M. Reported beside it: rules-eligible members, the same members' uninsured and other mass, by age < 19.
# Setup copied from 08_explore_expiration_mechanisms.R (params_2025, settings_2025), unchanged except the flag override.
# Usage (one setting per process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/11_d87_family_medicaid_check.R --tie2=0
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/11_d87_family_medicaid_check.R --tie2=1
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/11_d87_family_medicaid_check.R --tie2=1 --pubdom=1
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
tie2 <- sub("^--tie2=", "", grep("^--tie2=[01]$", args, value = TRUE))
pubdom <- sub("^--pubdom=", "", grep("^--pubdom=[01]$", args, value = TRUE))
if (!length(pubdom)) pubdom <- "0"
stopifnot(length(tie2) == 1L, length(pubdom) == 1L)
tag <- paste0("tie2_", tie2, if (pubdom == "1") "_pubdom_1" else "")
out_dir <- "choice_model/output/d87_check"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
t_start <- Sys.time()

config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
stopifnot(system2("shasum", c("-a", "256", "-c", hash_file), stdout = FALSE) == 0L)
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
params_2025 <- function() {
  do.call(cm_params_from_config, list(config, real_plans = FALSE, wealth_file = files_2025[["wealth"]],
                                      affordability_pct = 9.02, esi_prem_growth_2026 = 1,
                                      base_align_mkt_u65 = NA_real_, pov_guideline_year = 2024L,
                                      fam_obs_tie2 = tie2 == "1", fam_pub_dominance = pubdom == "1"))
}
settings_2025 <- function() {
  p <- params_2025()
  prices <- fread(files_2025[["tiers"]]); designs <- fread(files_2025[["designs"]])
  stopifnot(nrow(prices) == 51L, setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1 <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  oep <- fread(files_2025[["metal_shares"]])
  counts <- oep[State_Abrvtn %in% names(p3_state_fips()) & Enrlmt_Stus == "All" & Metal_Lvl %in% metals,
                .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  p$tier_share_target <- shares / sum(shares)
  p
}

prm <- settings_2025()
stopifnot(identical(prm$fam_obs_tie2, tie2 == "1"), identical(prm$fam_pub_dominance, pubdom == "1"))
people <- readRDS(files_2025[["person"]])
bc <- calibrate_baseline(people, prm, schedules$enhanced)
rm(people); invisible(gc())
S <- bc$S; F <- bc$F; base <- bc$base_eval
solved <- solve_premiums(S, F, prm, schedules$current_law_2026, bc$R0, verbose = FALSE, base = base, b0 = bc$b0)

# ---- Member-level expected mass by coverage type (as 08) ------------------------------------------
mem <- F$fam$mem
kinds <- c("UN", "MCD", "ESI", "MKT", "OFF")
kind_mass <- function(P) {
  m <- matrix(0, nrow(mem), length(kinds), dimnames = list(NULL, kinds))
  for (a in fm_alts) {
    kind <- fm_member_type(a, fm_member_cover(mem, a))
    pr <- mem$wgt * P[mem$h, a]
    for (k in kinds) m[, k] <- m[, k] + pr * (kind == k)
  }
  m
}
mb <- kind_mass(base$fP); ms <- kind_mass(solved$fP)
grp <- data.table(pub = mem$pub, rules = mem$medicaid_chip_elig_rules %in% TRUE, kid = mem$A_AGE < 19)
summ <- function(sel, label) {
  rbindlist(lapply(c("all", "under19", "19plus"), function(a) {
    s <- sel & switch(a, all = TRUE, under19 = grp$kid, `19plus` = !grp$kid)
    data.table(setting = tag, population = label, age = a, type = kinds,
               base_m = colSums(mb[s, , drop = FALSE]) / 1e6, scenario_m = colSums(ms[s, , drop = FALSE]) / 1e6)
  }))
}
pubmass <- rbind(summ(grp$pub, "elig_hisim"), summ(grp$rules, "elig_rules"))
pubmass[, change_m := scenario_m - base_m]

# Change for public-eligible members by alternative group (where the moves run; net, not transitions).
alt_group <- function(a) fcase(a == "UN", "UN", a == "PUB", "PUB", a %in% c("S1", "S2", "S12"), "S",
                               a %in% c("SPO1", "SPO2", "SPO12"), "SPO", substr(a, 1, 2) == "SM", "SM",
                               substr(a, 1, 1) == "m", "MKT", substr(a, 1, 1) == "o", "OFF", default = "EF_EPO_ECD")
pw <- rowsum(mem$wgt * mem$pub, mem$h, reorder = TRUE)[, 1]
by_alt <- rbindlist(lapply(fm_alts, function(a) data.table(alt = a, group = alt_group(a),
  base_m = sum(pw * base$fP[, a]) / 1e6, scenario_m = sum(pw * solved$fP[, a]) / 1e6)))
by_alt <- by_alt[, .(base_m = sum(base_m), scenario_m = sum(scenario_m)), by = group][, change_m := scenario_m - base_m][]
by_alt[, setting := tag]

# Public-eligible members' change by their HIU's OBSERVED alternative group and Change 2 gate (where the residual sits).
obs_m <- fm_alts[F$oa$idx][mem$h]
gated_h <- if (is.null(F$pubdom_m)) rep(FALSE, nrow(F$fam$hiu)) else c(rowsum(as.numeric(F$pubdom_m & mem$pub), mem$h, reorder = TRUE)) > 0
by_obs <- data.table(obs_group = alt_group(obs_m), gated = gated_h[mem$h], kid = grp$kid, pub = grp$pub,
                     mcd_b = mb[, "MCD"], mcd_s = ms[, "MCD"], un_b = mb[, "UN"], un_s = ms[, "UN"], esi_b = mb[, "ESI"], esi_s = ms[, "ESI"])
by_obs <- by_obs[pub == TRUE, .(persons_m = sum(mcd_b + un_b + esi_b) / 1e6, d_mcd_m = sum(mcd_s - mcd_b) / 1e6,
                                d_un_m = sum(un_s - un_b) / 1e6, d_esi_m = sum(esi_s - esi_b) / 1e6), keyby = .(obs_group, gated, kid)]
by_obs[, setting := tag]

# ---- Backcast 1 side by side (as 08's tot(), singles + families) -----------------------------------
s_group <- function(a) fcase(a %in% c("mB", "mS", "mG"), "MKT", a %in% c("oB", "oS", "oG"), "OFF", default = a)
s_mass <- function(e) { g <- s_group(colnames(e$sP)); sapply(kinds, function(k) sum(S$d$wgt * rowSums(e$sP[, g == k, drop = FALSE]))) }
tot <- function(e, fm) {
  sm <- s_mass(e); f <- colSums(fm)
  c(marketplace = sm[["MKT"]] + f[["MKT"]], individual_market = sm[["MKT"]] + sm[["OFF"]] + f[["MKT"]] + f[["OFF"]],
    uninsured = sm[["UN"]] + f[["UN"]], medicaid = sm[["MCD"]] + f[["MCD"]], family_marketplace = f[["MKT"]],
    family_uninsured = f[["UN"]], family_medicaid = f[["MCD"]]) / 1e6
}
T0 <- tot(base, mb); T1 <- tot(solved, ms)
bk <- data.table(setting = tag, metric = names(T0), base_m = T0, scenario_m = T1, pct_change = 100 * (T1 / T0 - 1))
# Marketplace above 400% FPL (projected income), as graded.
hp <- F$fam$hiu$fpl_proj[mem$h] > 400; sp400 <- S$d$fpl_proj > 400
mk <- function(e, fm) (sum(S$d$wgt[sp400] * rowSums(e$sP[sp400, c("mB", "mS", "mG"), drop = FALSE])) + sum(fm[hp, "MKT"])) / 1e6
bk <- rbind(bk, data.table(setting = tag, metric = "marketplace_gt400", base_m = mk(base, mb), scenario_m = mk(solved, ms),
                           pct_change = 100 * (mk(solved, ms) / mk(base, mb) - 1)))

# ---- Base targets under the observed alternatives, and calibration ------------------------------------
obs <- fm_alts[F$oa$idx]
tg <- data.table(setting = tag, type = kinds,
                 target_m = sapply(kinds, function(k) sum(F$tc$W[[k]][cbind(seq_along(obs), F$oa$idx)])) / 1e6)
cal <- data.table(setting = tag, fam_iterations = F$cal$iterations, matched_share = F$oa$matched_share,
                  hiu_obs_UN = sum(F$fam$hiu$W[obs == "UN"]) / 1e6, hiu_obs_PUB = sum(F$fam$hiu$W[obs == "PUB"]) / 1e6,
                  silver_factor = solved$phi, runtime_min = as.numeric(difftime(Sys.time(), t_start, units = "mins")))

saveRDS(data.table(hiu_id = F$fam$hiu$hiu_id, W = F$fam$hiu$W, obs = obs), file.path(out_dir, paste0("obs_alt_", tag, ".rds")))
fwrite(by_obs, file.path(out_dir, paste0("pub_by_obs_", tag, ".csv")))
fwrite(pubmass, file.path(out_dir, paste0("pub_mass_", tag, ".csv")))
fwrite(by_alt, file.path(out_dir, paste0("pub_by_alt_", tag, ".csv")))
fwrite(bk, file.path(out_dir, paste0("backcast1_", tag, ".csv")))
fwrite(tg, file.path(out_dir, paste0("targets_", tag, ".csv")))
fwrite(cal, file.path(out_dir, paste0("calibration_", tag, ".csv")))
crit <- pubmass[population == "elig_hisim" & age == "all" & type == "MCD", change_m]
gated_un <- by_obs[gated == TRUE, sum(d_un_m)]   # by_obs is public-eligible members only
cat(sprintf("[%s] D88 criterion: eligible members' uninsured change within gated families = %+.4fM (met if <= 0.010M): %s\n",
            tag, gated_un, if (gated_un <= 0.01) "MET" else "NOT MET"))
cat(sprintf("[%s] reported: change in eligible members' family Medicaid/CHIP mass = %+.3fM (the superseded D86 bar was -0.050M)\n", tag, crit))
print(pubmass[population == "elig_hisim"], digits = 4)
print(by_obs[abs(d_mcd_m) > 0.001 | abs(d_un_m) > 0.001], digits = 3); print(by_alt, digits = 4); print(bk, digits = 4); print(tg, digits = 4); print(cal, digits = 4)
