# =============================================================================
# t7a_tables.R   (session 15b, task t7a). ANALYSIS ONLY. Reads the newest
# choice_model/output/s15_t7a_units_*.rds made by t7a_units.R and writes the
# tables in choice_model/output/s15_t7a_*.csv (printed too).
#   Rscript choice_model/analysis/t7a_tables.R
# Definitions (as in t2_cost_match.R): new_i = max(0, N_enh - N_base) marketplace
# persons per unit, enhanced state mixed over offer states with the solved drop
# probabilities; new credit dollars = D_enh * new / N_enh. Added here:
#  channel: dN = N_enh - N_base = (N_keep - N_base) [household switching, offer
#           kept] + (N_enh - N_keep) [employer offer loss];
#  origin : coverage types whose person count falls (UN, MCD, ESI, OFF), pro rata.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath("."); out_dir <- file.path(root, "choice_model/output")
fn <- tail(sort(list.files(out_dir, pattern = "^s15_t7a_units_.*[.]rds$", full.names = TRUE)), 1)
cat("units file:", basename(fn), "\n")
R <- readRDS(fn)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
types <- c("UN", "MCD", "ESI", "MKT", "OFF"); num <- c(types, "D", "PTCU", "BMK", "CL", "PR")
pre <- function(x, p, cols = num) { y <- copy(x[, ..cols]); setnames(y, paste0(p, cols)); y }

# ---- stack singles then families, mix offer states ----
sa <- R$singles_attr; fa <- R$fam_attr
agecols <- c("a0_17", "a18_34", "a35_49", "a50_64")
ai <- as.integer(cut(sa$age, c(-1, 17, 34, 49, 64), labels = 1:4)); ai[is.na(ai)] <- 4L
for (k in 1:4) set(sa, j = agecols[k], value = as.numeric(ai == k))
setnames(sa, "ds", "d_s")
mixS <- function(k, d, w) Map(function(a, b) (1 - w) * a + w * b, k, d)
sE <- as.data.table(mixS(R$s_keep[, ..num], R$s_drop[, ..num], sa$d_s))
wf <- list(`00` = (1 - fa$d1) * (1 - fa$d2), `10` = fa$d1 * (1 - fa$d2), `01` = (1 - fa$d1) * fa$d2, `11` = fa$d1 * fa$d2)
fE <- as.data.table(Reduce(`+`, lapply(names(wf), function(nm) as.matrix(R$f_state[[nm]][, ..num]) * wf[[nm]])))
dropw_s <- sa$d_s; dropw_f <- 1 - wf[["00"]]
attr_cols <- c("unit", "wgt", "fpl", "fpl_proj", "magi_proj", "income", "state", "obs", "age", "n_mod", "n_on", "has_offer", "esi_affordable",
               "reporter", "ptc_base_elig", "bench_own")
A <- rbind(cbind(sa[, ..attr_cols], sa[, ..agecols], dropw = dropw_s), cbind(fa[, ..attr_cols], fa[, ..agecols], dropw = dropw_f))
A[, (agecols) := lapply(.SD, as.numeric), .SDcols = agecols]
X <- cbind(A, pre(rbind(R$s_base, R$f_base, fill = TRUE), "b_"), pre(rbind(sE, fE), "e_"), pre(rbind(R$s_keep[, ..num], R$f_state[["00"]][, ..num]), "k_"))
X[, `:=`(elig_k = c(R$s_keep$ELIG, R$f_state[["00"]]$ELIG), elig_b = c(R$s_base$ELIG, R$f_base$ELIG))]
X[, band := cut(fpl_proj, c(-Inf, 100, 150, 200, 250, 300, 400, 500, 600, 750, Inf), right = FALSE,
                labels = c("<100", "100-149", "150-199", "200-249", "250-299", "300-399", "400-499", "500-599", "600-749", "750+"))]
X[, lt400 := fpl_proj < 400]
X[, band_ann := cut(fpl, c(-Inf, 100, 150, 200, 250, 300, 400, 500, 600, 750, Inf), right = FALSE, labels = levels(band))]
X[, grp5 := cut(fpl_proj, c(-Inf, 400, 500, 600, 750, Inf), right = FALSE, labels = c("<400", "400-499", "500-599", "600-749", "750+"))]

# ---- entrants ----
X[, dN := e_MKT - b_MKT]
X[, `:=`(new = pmax(0, dN), share = ifelse(e_MKT > 0, pmin(pmax(0, dN) / e_MKT, 1), 0))]
X[, `:=`(new_D = e_D * share, new_PTCU = e_PTCU * share, new_BMK = e_BMK * share, new_CL = e_CL * share, new_PR = e_PR * share)]
X[, `:=`(sw_frac = ifelse(dN > 0, (k_MKT - b_MKT) / dN, 0), off_frac = ifelse(dN > 0, (e_MKT - k_MKT) / dN, 0))]
X[, new_sw := new * sw_frac]; X[, new_off := new * off_frac]
chk <- X[, .(new_M = sum(new) / 1e6, lt400_M = sum(new[lt400]) / 1e6, newcost_B = sum(new_D) / 1e9, base_B = sum(b_D) / 1e9, enh_B = sum(e_D) / 1e9,
             base_mkt_M = sum(b_MKT) / 1e6, enh_mkt_M = sum(e_MKT) / 1e6)]
cat("\n== Check against t2 model path (6.61M new, 4.49M < 400, $43.3B new cost, base $100.4B, enhanced $150.2B, 14.56M / 21.17M) ==\n"); print(chk, digits = 4)

# origin: decreases of other types (pro rata); separately for the switching (keep - base) and offer (enh - keep) parts
dec <- function(a, b) pmax(0, a - b)  # decrease of type from a to b
for (g in c("UN", "MCD", "ESI", "OFF")) {
  X[, (paste0("ds_", g)) := dec(get(paste0("b_", g)), get(paste0("k_", g)))]
  X[, (paste0("do_", g)) := dec(get(paste0("k_", g)), get(paste0("e_", g)))]
}
X[, `:=`(ds_tot = ds_UN + ds_MCD + ds_ESI + ds_OFF, do_tot = do_UN + do_MCD + do_ESI + do_OFF)]
for (g in c("UN", "MCD", "ESI", "OFF")) {
  X[, (paste0("or_sw_", g)) := ifelse(ds_tot > 0, new_sw * get(paste0("ds_", g)) / ds_tot, 0)]
  X[, (paste0("or_off_", g)) := ifelse(do_tot > 0, new_off * get(paste0("do_", g)) / do_tot, 0)]
  X[, (paste0("or_", g)) := get(paste0("or_sw_", g)) + get(paste0("or_off_", g))]
}
# (entrants whose sw_frac is negative or above one are rare; the sums below are reported with the residual)

M <- function(v) sum(v) / 1e6
tab <- function(by, label) {
  r <- X[, .(entrants_M = M(new), pct = NA_real_, switch_M = M(new_sw), offerloss_M = M(new_off), avg_credit_2026 = sum(new_D) / sum(new)), by = by]
  r[, pct := round(100 * entrants_M / sum(entrants_M), 1)]; r[, cut := label]; r[]
}
cat("\n== 1a. Entrants by FPL band (projected FPL), CBO: <400 3.4, 400-499 1.4, 500-599 1.0, 600-749 0.7, 750+ 0.4 (6.9) ==\n")
t1 <- tab("grp5", "grp5")[order(grp5)]; print(t1, digits = 3); fwrite(t1, file.path(out_dir, sprintf("s15_t7a_entrants_by_band_%s.csv", stamp)))

cat("\n== 1b. By unit type x band group (M entrants; and % under 400 within type) ==\n")
t <- X[, .(entrants_M = M(new)), by = .(unit, grp5)]; t <- dcast(t, unit ~ grp5, value.var = "entrants_M"); t[, tot := rowSums(.SD), .SDcols = -1]; t[, pct_lt400 := round(100 * `<400` / tot, 1)]
print(t, digits = 3); fwrite(t, file.path(out_dir, sprintf("s15_t7a_by_unit_%s.csv", stamp)))

cat("\n== 1c. By channel: switching (offer kept) vs employer offer loss ==\n")
t <- X[, .(sw = M(new_sw), off = M(new_off)), by = grp5][order(grp5)]; t[, off_share_pct := round(100 * off / (sw + off), 1)]
t <- rbind(t, data.table(grp5 = "ALL", sw = sum(t$sw), off = sum(t$off), off_share_pct = round(100 * sum(t$off) / (sum(t$sw) + sum(t$off)), 1)), fill = TRUE)
print(t, digits = 3); fwrite(t, file.path(out_dir, sprintf("s15_t7a_by_channel_%s.csv", stamp)))

cat("\n== 1d. By origin (coverage type before; M entrants; pro rata over the types whose persons fall) ==\n")
t <- X[, .(UN = M(or_UN), MCD = M(or_MCD), ESI_switch = M(or_sw_ESI), ESI_offerloss = M(or_off_ESI), OFF = M(or_OFF), total = M(new),
           other_off_origin = M(or_off_UN + or_off_MCD + or_off_OFF)), by = grp5][order(grp5)]
t <- rbind(t, cbind(grp5 = "ALL", t[, lapply(.SD, sum), .SDcols = -1]))
t[, `:=`(pct_UN = round(100 * UN / total, 1), pct_ESI = round(100 * (ESI_switch + ESI_offerloss) / total, 1), pct_OFF = round(100 * OFF / total, 1), pct_MCD = round(100 * MCD / total, 1))]
print(t, digits = 3); fwrite(t, file.path(out_dir, sprintf("s15_t7a_by_origin_%s.csv", stamp)))

cat("\n== 1e. By age (entrant persons; singles by own age, families by on-plan members' age shares) ==\n")
ag <- X[, .(a0_17 = sum(new * a0_17), a18_34 = sum(new * a18_34), a35_49 = sum(new * a35_49), a50_64 = sum(new * a50_64)), by = grp5][order(grp5)]
ag[, (agecols) := lapply(.SD, function(v) v / 1e6), .SDcols = agecols]; ag[, tot := a0_17 + a18_34 + a35_49 + a50_64]; ag[, `:=`(pct_50_64 = round(100 * a50_64 / tot, 1), pct_u35 = round(100 * (a0_17 + a18_34) / tot, 1))]
print(ag, digits = 3)
agb <- X[, .(a0_17 = sum(b_MKT * a0_17), a18_34 = sum(b_MKT * a18_34), a35_49 = sum(b_MKT * a35_49), a50_64 = sum(b_MKT * a50_64)), by = grp5][order(grp5)]
agb[, (agecols) := lapply(.SD, function(v) v / 1e6), .SDcols = agecols]; agb[, tot := a0_17 + a18_34 + a35_49 + a50_64]; agb[, `:=`(pct_50_64 = round(100 * a50_64 / tot, 1))]
cat("-- base-year marketplace enrollees' age mix for reference --\n"); print(agb, digits = 3)
fwrite(ag, file.path(out_dir, sprintf("s15_t7a_by_age_%s.csv", stamp)))

cat("\n== 1f. Projected vs annual FPL: share of entrants whose annual-income FPL band differs from the projected one ==\n")
t <- X[, .(M = M(new)), by = .(proj = band, annual = band_ann)]
cat(sprintf("entrants with projected FPL band != annual FPL band: %.1f%% (reporters %.1f%% of entrants)\n", 100 * sum(t[proj != annual, M]) / sum(t$M), 100 * M(X[reporter == TRUE, new]) / M(X$new)))
t5 <- X[, .(M = M(new)), by = .(proj = grp5, annual5 = cut(fpl, c(-Inf, 400, 500, 600, 750, Inf), right = FALSE, labels = levels(grp5)))]
print(dcast(t5, proj ~ annual5, value.var = "M"), digits = 3)
cat("-- entrants under 400% projected: share with annual FPL >= 400 / reporters --\n")
print(X[lt400 == TRUE, .(M = M(new), annual_ge400_pct = round(100 * sum(new[fpl >= 400]) / sum(new), 1), reporter_pct = round(100 * sum(new[reporter == TRUE]) / sum(new), 1))])

cat("\n== 1g. Where the pools are: base-year (current law) modeled persons by projected FPL group and base coverage ==\n")
pool <- X[, .(UN = M(b_UN), MCD = M(b_MCD), ESI = M(b_ESI), MKT = M(b_MKT), OFF = M(b_OFF)), by = grp5][order(grp5)]
pool[, tot := UN + MCD + ESI + MKT + OFF]; print(pool, digits = 3); fwrite(pool, file.path(out_dir, sprintf("s15_t7a_pool_base_%s.csv", stamp)))
cat("\n-- Entrants / base persons not on the marketplace, by group and base coverage (take-up rates, %) --\n")
tk <- X[, .(UN = 100 * sum(or_UN) / sum(b_UN), ESI = 100 * sum(or_ESI) / sum(b_ESI), OFF = 100 * sum(or_OFF) / sum(b_OFF), MCD = 100 * sum(or_MCD) / sum(b_MCD)), by = grp5][order(grp5)]
print(tk, digits = 3)

cat("\n== 1h. Above 400% FPL: who can get an enhanced credit at all? Non-marketplace persons (base UN+ESI+OFF+MCD) by group ==\n")
nm <- X[, .(nonmkt_M = M(b_UN + b_ESI + b_OFF + b_MCD),
            with_offer_M = M((b_UN + b_ESI + b_OFF + b_MCD)[has_offer == TRUE]),
            offer_affordable_firewall_M = M((b_UN + b_ESI + b_OFF + b_MCD)[has_offer == TRUE & esi_affordable == TRUE]),
            no_offer_M = M((b_UN + b_ESI + b_OFF + b_MCD)[has_offer == FALSE]),
            no_offer_credit_pos_M = M((b_UN + b_OFF + b_MCD)[has_offer == FALSE & elig_k > 0]),
            uninsured_or_outside_M = M(b_UN + b_OFF),
            uninsured_or_outside_credit_pos_M = M((b_UN + b_OFF)[elig_k > 0]),
            ESI_M = M(b_ESI), ESI_credit_pos_nodrop_M = M(b_ESI[elig_k > 0])), by = grp5][order(grp5)]
print(nm, digits = 3); fwrite(nm, file.path(out_dir, sprintf("s15_t7a_eligible_pool_%s.csv", stamp)))
cat("\n-- Offer losses by group: holders (persons in units with an offer) and mean unit drop probability, offers lost (unit-prob x persons) --\n")
ol <- X[has_offer == TRUE, .(units_persons_M = M(b_UN + b_ESI + b_OFF + b_MCD + b_MKT), mean_drop = sum(dropw * (b_UN + b_ESI + b_OFF + b_MCD + b_MKT)) / sum(b_UN + b_ESI + b_OFF + b_MCD + b_MKT),
        ESI_persons_M = M(b_ESI), ESI_lost_M = M(pmax(0, b_ESI - e_ESI)), offerloss_entrants_M = M(new_off)), by = grp5][order(grp5)]
print(ol, digits = 3)

# ---- Credit sizes ----
cat("\n== 2. Credit size of entrants by band (2026 dollars per person-year; model path) ==\n")
cr <- X[new > 0, .(entrants_M = M(new), avg_credit = sum(new_D) / sum(new), avg_credit_uncapped = sum(new_PTCU) / sum(new), bench_pp = sum(new_BMK) / sum(new),
                   contrib_pp = (sum(new_BMK) - sum(new_PTCU)) / sum(new), mean_age_proxy = sum(new * (a0_17 * 9 + a18_34 * 26 + a35_49 * 42 + a50_64 * 57)) / sum(new),
                   pct_50_64 = 100 * sum(new * a50_64) / sum(new), pct_single_units = 100 * sum(new[unit == "single"]) / sum(new),
                   mean_fpl_proj = sum(new * fpl_proj) / sum(new)), by = band][order(band)]
# scaling: CBO table 3 is nominal, 2025-2034 average. Benchmark premium grows with H, income (and applicable-percentage contributions) with I.
H <- 1.21248685014703; I <- 1.16268355018536       # mean over 2026-2034, proj_indices(), as in t2 (s15_t2 summary csv scale_H, scale_I)
cr[, `:=`(credit_scaled_H = avg_credit * H, credit_scaled_HI = (bench_pp * H - contrib_pp * I) * avg_credit / pmax(avg_credit_uncapped, 1e-9))]
cb <- data.table(band = factor(c("400-499", "500-599", "600-749", "750+"), levels = levels(X$band)), cbo_M = c(1.4, 1.0, 0.7, 0.4), cbo_avg = c(4190, 2980, 2560, 2030))
cr <- merge(cr, cb, by = "band", all.x = TRUE); cr <- cr[order(band)]
print(cr, digits = 4); fwrite(cr, file.path(out_dir, sprintf("s15_t7a_credit_by_band_%s.csv", stamp)))
g5 <- X[new > 0, .(entrants_M = M(new), avg_credit = sum(new_D) / sum(new), bench_pp = sum(new_BMK) / sum(new), contrib_pp = (sum(new_BMK) - sum(new_PTCU)) / sum(new)), by = grp5][order(grp5)]
g5[, credit_scaled_HI := (bench_pp * H - contrib_pp * I)]
cat("\n-- groups --\n"); print(g5, digits = 4)
ge <- X[new > 0 & fpl_proj >= 400]
cat(sprintf("\nAbove 400%%: model entrants %.2fM, avg credit 2026$ %.0f, scaled by H %.0f, benchmark pp %.0f, contribution pp %.0f; CBO 3.5M, avg $%.0f nominal (count-weighted band averages)\n",
            M(ge$new), sum(ge$new_D) / sum(ge$new), sum(ge$new_D) / sum(ge$new) * H, sum(ge$new_BMK) / sum(ge$new), (sum(ge$new_BMK) - sum(ge$new_PTCU)) / sum(ge$new), (1.4 * 4190 + 1.0 * 2980 + 0.7 * 2560 + 0.4 * 2030) / 3.5))
# distribution of credit per person above 400%: by entrant age group (singles only, own age)
cat("\n-- Singles above 400%: credit per entrant by own age group (2026$) --\n")
sg <- X[unit == "single" & new > 0 & fpl_proj >= 400]
sg[, agegrp := cut(age, c(-1, 29, 39, 49, 59, 64), labels = c("<30", "30-39", "40-49", "50-59", "60-64"))]
print(sg[, .(entrants_M = M(new), pct = 100 * sum(new) / sum(sg$new), avg_credit = sum(new_D) / sum(new), bench_pp = sum(new_BMK) / sum(new), contrib_pp = (sum(new_BMK) - sum(new_PTCU)) / sum(new),
             pct_zero_credit = 100 * sum(new[new_D <= 0]) / sum(new)), by = agegrp][order(agegrp)], digits = 4)
cat("\n-- Families above 400%: entrant persons and credit by unit size (n_mod members) --\n")
fm <- X[unit == "family" & new > 0 & fpl_proj >= 400]
print(fm[, .(entrants_M = M(new), avg_credit = sum(new_D) / sum(new), bench_pp = sum(new_BMK) / sum(new), contrib_pp = (sum(new_BMK) - sum(new_PTCU)) / sum(new)), by = .(size = pmin(n_mod, 5))][order(size)], digits = 4)
cat("\n-- Above 400%: all enhanced marketplace enrollees (not only entrants), credit and benchmark per person --\n")
al <- X[e_MKT > 0, .(enh_mkt_M = M(e_MKT), avg_credit = sum(e_D) / sum(e_MKT), bench_pp = sum(e_BMK) / sum(e_MKT), contrib_pp = (sum(e_BMK) - sum(e_PTCU)) / sum(e_MKT)), by = grp5][order(grp5)]
print(al, digits = 4)

# ---- 3. Implications for cost and premium ----
cat("\n== 3a. Cost counterfactuals: band counts x credit per person (annual 2026$ B; CBO converted as t2: /9 years, /1.212) ==\n")
cbo_new_M <- c(`<400` = 3.4, `400-499` = 1.4, `500-599` = 1.0, `600-749` = 0.7, `750+` = 0.4)
cbo_cost_dec <- c(`<400` = 255.4, `400-499` = 58.1, `500-599` = 29.0, `600-749` = 17.1, `750+` = 8.9)
m <- X[, .(mod_M = M(new), mod_cost_B = sum(new_D) / 1e9), by = grp5][order(grp5)]
cbo_avg5 <- c(`<400` = 7510, `400-499` = 4190, `500-599` = 2980, `600-749` = 2560, `750+` = 2030)
# CBO annual cost = Table 3 count x average credit (nominal); deflated by H (t2 convention). NB 255.4 = 3.4 x 7510 x 10: the decade totals are 10 years of that, not 9.
m[, `:=`(cbo_M = cbo_new_M[as.character(grp5)], cbo_pp_2026 = cbo_avg5[as.character(grp5)] / H)]
m[, cbo_cost_B := cbo_M * cbo_pp_2026 / 1e3]
m[, mod_pp := mod_cost_B * 1e9 / (mod_M * 1e6)]
m[, `:=`(cost_cbo_counts_model_pp_B = cbo_M * 1e6 * mod_pp / 1e9, cost_model_counts_cbo_pp_B = mod_M * 1e6 * cbo_pp_2026 / 1e9)]
tot <- m[, lapply(.SD, sum), .SDcols = c("mod_M", "mod_cost_B", "cbo_M", "cbo_cost_B", "cost_cbo_counts_model_pp_B", "cost_model_counts_cbo_pp_B")]
print(m, digits = 4); print(tot, digits = 4)
cat(sprintf("Cost miss (new enrollees) %.1f B: of which <400: %.1f; >=400: %.1f. Counterfactual with CBO counts at model credits: %.1f B (miss %.1f); model counts at CBO credits: %.1f (miss %.1f)\n",
            tot$mod_cost_B - tot$cbo_cost_B, m[grp5 == "<400", mod_cost_B - cbo_cost_B], m[grp5 != "<400", sum(mod_cost_B - cbo_cost_B)],
            tot$cost_cbo_counts_model_pp_B, tot$cost_cbo_counts_model_pp_B - tot$cbo_cost_B, tot$cost_model_counts_cbo_pp_B, tot$cost_model_counts_cbo_pp_B - tot$cbo_cost_B))
fwrite(m, file.path(out_dir, sprintf("s15_t7a_cost_counterfactual_%s.csv", stamp)))

cat("\n== 3b. Entrant risk (session 8 idea): claims / factor-1 premium of the enhanced marketplace enrollees in entrants' units ==\n")
R0 <- R$R0
rk <- X[new > 0, .(entrants_M = M(new), entrant_claims_over_prem = sum(new_CL) / sum(new_PR), unit_enh_ratio = sum(e_CL[e_MKT > 0 & new > 0] * 0 + new_CL) / sum(new_PR)), by = grp5][order(grp5)]
rk[, unit_enh_ratio := NULL]
rk[, excess_claims_B := NA_real_]
rk2 <- X[new > 0, .(excess_claims_B = (sum(new_CL) - R0 * sum(new_PR)) / 1e9, entrant_prem_B = sum(new_PR) / 1e9), by = grp5][order(grp5)]
rk <- merge(rk[, !"excess_claims_B"], rk2, by = "grp5")
G1 <- sum(X$e_PR)  # scenario nongroup premiums at factor 1
cat(sprintf("R0 (base pool claims / premiums) = %.4f; base pool ratio from this table = %.4f; scenario premiums at factor 1 = $%.1fB\n", R0, sum(X$b_CL) / sum(X$b_PR), G1 / 1e9))
rk[, first_order_phi_pp := 100 * excess_claims_B * 1e9 / (R0 * G1)]
print(rk, digits = 4)
cat(sprintf("First-order sum of entrants' contribution to the benchmark change (pp): %.2f. Whole-pool solved change: %.2f%% (factor %.4f; includes incumbents' tier shifts, CSR, offer states)\n",
            sum(rk$first_order_phi_pp), 100 * (R$factors[["S"]] - 1), R$factors[["S"]]))
fwrite(rk, file.path(out_dir, sprintf("s15_t7a_entrant_risk_%s.csv", stamp)))
# counterfactual: entrants reweighted band by band to CBO's counts (credits and risk per entrant unchanged)
sc <- cbo_new_M * 1e6 / (X[, sum(new), by = grp5][order(grp5)]$V1[match(names(cbo_new_M), as.character(X[, sum(new), by = grp5][order(grp5)]$grp5))])
names(sc) <- names(cbo_new_M)
X[, scl := sc[as.character(grp5)]]
cat("\nBand scale factors (CBO / model entrants):\n"); print(round(sc, 3))
cf <- X[, .(cost_B = sum(new_D * scl) / 1e9, entrants_M = M(new * scl), excess_claims_B = (sum(new_CL * scl) - R0 * sum(new_PR * scl)) / 1e9)]
cf[, first_order_phi_pp := 100 * excess_claims_B * 1e9 / (R0 * G1)]
cat("-- With CBO's band counts (model credit and risk per entrant in each band; G1 held) --\n"); print(cf, digits = 4)
cat("-- Model as is --\n"); print(X[, .(cost_B = sum(new_D) / 1e9, entrants_M = M(new), excess_claims_B = (sum(new_CL) - R0 * sum(new_PR)) / 1e9)], digits = 4)
# who are the below-400 extras by origin and unit (compared with a CBO-like reallocation is not identified; report composition only)
cat("\n== 1i. Where do people who lose employer coverage go? Units whose ESI persons fall (base to enhanced), person changes by group ==\n")
X[, dESI := e_ESI - b_ESI]
t <- X[dESI < 0, .(ESI_lost_M = M(-dESI), to_MKT = M(pmax(0, e_MKT - b_MKT)), to_UN = M(e_UN - b_UN), to_MCD = M(e_MCD - b_MCD), to_OFF = M(e_OFF - b_OFF)), by = grp5][order(grp5)]
t[, mkt_share_pct := round(100 * to_MKT / ESI_lost_M, 1)]; print(t, digits = 3)
cat(sprintf("All units: ESI persons lost %.2fM; net change UN %.2f, MCD %.2f, MKT %.2f, OFF %.2f, ESI %.2f (M)\n", M(X$b_ESI - X$e_ESI), M(X$e_UN - X$b_UN), M(X$e_MCD - X$b_MCD), M(X$e_MKT - X$b_MKT), M(X$e_OFF - X$b_OFF), M(X$e_ESI - X$b_ESI)))
cat("\nDone.\n")
saveRDS(X[, .(unit, wgt, fpl, fpl_proj, state, age, n_mod, has_offer, esi_affordable, reporter, new, new_sw, new_off, new_D, new_BMK, new_PTCU, new_CL, new_PR, b_MKT, e_MKT, b_UN, b_ESI, b_OFF, b_MCD, elig_k)],
        file.path(out_dir, sprintf("s15_t7a_entrant_units_%s.rds", stamp)))
