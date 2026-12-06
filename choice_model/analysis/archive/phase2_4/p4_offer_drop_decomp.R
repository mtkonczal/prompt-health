# =============================================================================
# p4_offer_drop_decomp.R   (NewPath Phase 4, task 1). ANALYSIS ONLY: no model code is changed.
# Who loses employer offers under the permanent enhanced credits (perm_offers, base year 2026), and
# who are the above-400% FPL marketplace entrants? Expectations were committed first:
# choice_model/output/p4_offer_diag_expectations.md. Results: choice_model/output/p4_offer_diag_report.md.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_offer_drop_decomp.R
#
# Setup: Session 14 config (cm_params_from_config, no environment variables), current law 2026 as the
# base, enhanced credits as the scenario, kappa = prm$offer_kappa (permanent), the model's solved premium
# path, two WTP passes (as run_projection.R and t7a). Same entrant definition as t7a/t2:
#   new_i  = max(0, N_enh - N_base) marketplace persons of unit i, enhanced state mixed over offer states;
#   channel: switching = (N_keep - N_base) with the offer kept, offer loss = (N_enh - N_keep);
#   origin : coverage types whose person count falls, pro rata (UN, MCD, ESI, OFF).
# Bands: annual FPL (pe_aca_magi_fpl_pct, i.e. annual MAGI) <138, 138-200, 200-250, 250-400, 400-600, 600+;
# the 2.12M "above 400%" entrant count uses PROJECTED FPL (the income used for credits), as in t7a, and is
# reported against both income concepts. Writes choice_model/output/p4_offer_drop_*.csv and prints every table.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
out_dir <- file.path(root, "choice_model/output")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
# Phase 4 T2b: optional first argument = esi_contrib_mode (flat | size_mean | size_bins). No argument = the original run (flat, original file names).
args <- commandArgs(trailingOnly = TRUE); mode <- if (length(args)) args[1] else "flat"
mix <- Sys.getenv("HISIM_OFFER_MIX", "own_cell")   # Phase 4 T2c: own_cell | firm_avg | size_state
mixtag <- if (mix == "own_cell") "" else paste0("_mix_", mix)
pt <- length(args) >= 2 && args[2] == "pt"   # Phase 4 T2a: optional second argument "pt" = esi_passthrough TRUE
ftag <- if (length(args)) paste0("_t2b_", mode, if (pt) (if (length(args) >= 3 && args[3] == "norep") "_pt_norep" else "_pt") else "", mixtag) else ""
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), esi_contrib_mode = mode, esi_passthrough = pt, esi_passthrough_reporters = !(length(args) >= 3 && args[3] == "norep"), offer_mix = mix); sch <- applicable_pct_schedules()
prog <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
stamp <- format(Sys.time(), "%Y-%m-%d")
t0 <- Sys.time()
p <- readRDS(cm_base_file(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
prog("setup done (%.1f min); R0 %.4f, base marketplace %.2fM", as.numeric(difftime(Sys.time(), t0, units = "mins")), b$R,
     sum(b$s_enr[group == "MKT", predicted]) + sum(b$f_enr[group == "MKT", predicted]))   # enrollment is already in millions
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
e <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, prm$offer_kappa, V0 = V0, h = h, base = b)
fac <- e$factors
prog("scenario solved: benchmark factor %.4f, offers lost %.3fM (kappa %.3g)", e$phi, e$passes[.N, offers_lost_m], prm$offer_kappa)
hd <- e$holders; dv <- eo_drop_vectors(hd, S, F)
dS <- S$d; hu <- F$fam$hiu; mem <- F$fam$mem

# ---- helpers ----------------------------------------------------------------------------------------
band_fpl <- function(x) cut(x, c(-Inf, 138, 200, 250, 400, 600, Inf), right = FALSE, labels = c("<138", "138-200", "200-250", "250-400", "400-600", "600+"))
band_age <- function(a) cut(a, c(-Inf, 34, 49, Inf), labels = c("<=34", "35-49", "50-64"))
M <- function(v) sum(v) / 1e6
shares <- function(DT, by, w, labels = by) {   # weighted totals (M) and shares of the column total, by a single variable
  r <- DT[, .(M = M(get(w))), by = by]; setnames(r, by, "group"); r[, pct := round(100 * M / sum(M), 1)]; r[]
}
write_tab <- function(x, nm) { fwrite(x, file.path(out_dir, sprintf("p4_offer_drop%s_%s_%s.csv", ftag, nm, stamp))); x }
show <- function(title, x) { cat("\n== ", title, " ==\n", sep = ""); print(x, digits = 3); invisible(x) }

# ============================================================================================
# (a) The offer-losers: holders (workers with an offer), weighted by persons; loss = wgt x drop probability
# ============================================================================================
H <- copy(hd)
H[, tier := ifelse(src == "s", "single", "family")]
H[, `:=`(fpl = ifelse(src == "s", dS$fpl[row], hu$fpl[row]), fpl_proj = ifelse(src == "s", dS$fpl_proj[row], hu$fpl_proj[row]),
         magi_proj = ifelse(src == "s", dS$magi_proj[row], hu$magi_proj[row]), age = p$A_AGE[match(pid, p$pid)])]
H[, `:=`(band = band_fpl(fpl), band_proj = band_fpl(fpl_proj), ageb = band_age(age), lost = wgt * d)]
H[, above400 := fpl >= 400]
cat(sprintf("\nHolders %.2fM workers; offers lost %.3fM (mean drop probability %.2f%%)\n", M(H$wgt), M(H$lost), 100 * sum(H$lost) / sum(H$wgt)))
dim_tab <- function(by, label) {
  r <- H[, .(holders_M = M(wgt), lost_M = M(lost), drop_pct = 100 * sum(lost) / sum(wgt)), by = by]
  setnames(r, by, "group"); r[, `:=`(pct_holders = round(100 * holders_M / sum(holders_M), 1), pct_lost = round(100 * lost_M / sum(lost_M), 1), dimension = label)]
  setcolorder(r, c("dimension", "group")); r[order(group)]
}
A <- rbindlist(list(dim_tab("band", "annual FPL band"), dim_tab("band_proj", "projected FPL band"), dim_tab("size", "firm size"),
                    dim_tab("ageb", "age band"), dim_tab("tier", "single vs family"), dim_tab("wage", "wage band"), dim_tab("sgrp", "state group")), use.names = TRUE)
A[, group := as.character(group)]
show("(a) Offer-losers by dimension (holders, lost workers, drop rate, shares)", A); write_tab(A, "losers_by_dimension")
A2 <- H[, .(holders_M = M(wgt), lost_M = M(lost), drop_pct = 100 * sum(lost) / sum(wgt)), by = .(band, size)][order(band, size)]
A2[, band := as.character(band)]; show("(a) Offer-losers by annual FPL band x firm size", A2); write_tab(A2, "losers_band_x_size")
A3 <- H[, .(holders_M = M(wgt), lost_M = M(lost), drop_pct = 100 * sum(lost) / sum(wgt)), by = .(band, tier)][order(band, tier)]
A3[, band := as.character(band)]; show("(a) Offer-losers by annual FPL band x single/family", A3); write_tab(A3, "losers_band_x_tier")
A4 <- H[, .(P0 = sum(wgt * P0) / sum(wgt), dWbar = sum(wgt * dWbar) / sum(wgt), P1 = sum(wgt * P1) / sum(wgt)), by = band][order(band)]
A4[, band := as.character(band)]; show("(a) Cell offer rate P0, cell WTP change dWbar ($/yr per worker) and P1, by annual FPL band", A4); write_tab(A4, "losers_cell_wtp")

# ============================================================================================
# (b) The entrants: per-unit tables by offer state (t7a pipeline), then the entrant definition
# ============================================================================================
mk <- c("mB", "mS", "mG"); of <- c("oB", "oS", "oG"); ng <- c(mk, of); tn <- c("B", "S", "G")
types <- c("UN", "MCD", "ESI", "MKT", "OFF")
s_out <- function(ev, dd, fc) {
  P <- ev$P; sp <- ev$sp; w <- dd$wgt
  data.table(UN = w * P[, "UN"], MCD = w * P[, "MCD"], ESI = w * P[, "ESI"], MKT = w * rowSums(P[, mk]), OFF = w * rowSums(P[, of]))
}
tcnt <- lapply(setNames(fm_alts, fm_alts), function(al) {
  ty <- fm_member_type(al, fm_member_cover(mem, al))
  sapply(types, function(t) c(rowsum(mem$wgt * (ty == t), mem$h, reorder = TRUE)))
})
f_out <- function(ev) {
  P <- ev$P
  ty <- sapply(types, function(t) Reduce(`+`, lapply(fm_alts, function(al) P[, al] * tcnt[[al]][, t])))
  data.table(UN = ty[, "UN"], MCD = ty[, "MCD"], ESI = ty[, "ESI"], MKT = ty[, "MKT"], OFF = ty[, "OFF"])
}
ek <- eo_s_eval(S, S$d, prm, sch$enhanced, fac, FALSE); ed <- eo_s_eval(S, V0$d0, prm, sch$enhanced, fac, TRUE)
sb <- s_out(eo_s_eval(S, S$d, prm, sch$current_law_2026, 1, FALSE), S$d); sk <- s_out(ek, S$d); sd <- s_out(ed, V0$d0)
fb <- f_out(eo_f_eval(F, F$fam, prm, sch$current_law_2026, 1, character(0)))
fs <- list(list(f = F$fam, k = character(0), nm = "00"), list(f = V0$f01, k = "1", nm = "10"), list(f = V0$f10, k = "2", nm = "01"), list(f = V0$f00, k = c("1", "2"), nm = "11"))
fev <- lapply(fs, function(st) eo_f_eval(F, st$f, prm, sch$enhanced, fac, st$k)); names(fev) <- sapply(fs, `[[`, "nm")
fst <- lapply(fev, f_out)
prog("entrant states done")
mixS <- function(k, dr, w) Map(function(a, b) (1 - w) * a + w * b, k, dr)
sE <- as.data.table(mixS(sk, sd, dv$ds))
wf <- list(`00` = (1 - dv$d1) * (1 - dv$d2), `10` = dv$d1 * (1 - dv$d2), `01` = (1 - dv$d1) * dv$d2, `11` = dv$d1 * dv$d2)
fE <- as.data.table(Reduce(`+`, lapply(names(wf), function(nm) as.matrix(fst[[nm]]) * wf[[nm]])))

# unit attributes (singles then families)
size_of <- function(pid) eo_size(p$NOEMP[match(pid, p$pid)])
sa <- data.table(unit = "single", wgt = dS$wgt, fpl = dS$fpl, fpl_proj = dS$fpl_proj, age = dS$A_AGE, has_offer = dS$elig_esi,
                 size = ifelse(dS$elig_esi, size_of(dS$pid), "no_offer"))
fa <- data.table(unit = "family", wgt = hu$W, fpl = hu$fpl, fpl_proj = hu$fpl_proj, age = hu$head_age, has_offer = hu$offer1 | hu$offer2,
                 size = ifelse(hu$offer1, size_of(hu$pid1), ifelse(hu$offer2, size_of(hu$pid2), "no_offer")))
X <- cbind(rbind(sa, fa), setNames(rbind(sb, fb), paste0("b_", types)), setNames(rbind(sE, fE), paste0("e_", types)),
           setNames(rbind(sk, fst[["00"]]), paste0("k_", types)))
X[, `:=`(band = band_fpl(fpl), band_proj = band_fpl(fpl_proj), ageb = band_age(age), above400p = fpl_proj >= 400)]
X[, dN := e_MKT - b_MKT]; X[, new := pmax(0, dN)]
X[, `:=`(sw_frac = ifelse(dN > 0, (k_MKT - b_MKT) / dN, 0), off_frac = ifelse(dN > 0, (e_MKT - k_MKT) / dN, 0))]
X[, `:=`(new_sw = new * sw_frac, new_off = new * off_frac)]
dec <- function(a, bb) pmax(0, a - bb)
for (g in c("UN", "MCD", "ESI", "OFF")) {
  X[, (paste0("ds_", g)) := dec(get(paste0("b_", g)), get(paste0("k_", g)))]
  X[, (paste0("do_", g)) := dec(get(paste0("k_", g)), get(paste0("e_", g)))]
}
X[, `:=`(ds_tot = ds_UN + ds_MCD + ds_ESI + ds_OFF, do_tot = do_UN + do_MCD + do_ESI + do_OFF)]
for (g in c("UN", "MCD", "ESI", "OFF")) X[, (paste0("or_sw_", g)) := ifelse(ds_tot > 0, new_sw * get(paste0("ds_", g)) / ds_tot, 0)]
for (g in c("UN", "MCD", "ESI", "OFF")) X[, (paste0("or_off_", g)) := ifelse(do_tot > 0, new_off * get(paste0("do_", g)) / do_tot, 0)]
# Source of each entrant, as asked: dropped offer, uninsured, outside marketplace, held ESI (offer kept), Medicaid
X[, `:=`(src_dropped = new_off, src_uninsured = or_sw_UN, src_outside = or_sw_OFF, src_heldESI = or_sw_ESI, src_medicaid = or_sw_MCD)]
X[, src_resid := new - (src_dropped + src_uninsured + src_outside + src_heldESI + src_medicaid)]
chk <- X[, .(new_M = M(new), above400_proj_M = M(new[above400p]), above400_annual_M = M(new[fpl >= 400]), offerloss_M = M(new_off),
             base_mkt_M = M(b_MKT), enh_mkt_M = M(e_MKT))]
show("Check vs t7a (6.61M new, 2.11M above 400% projected FPL, 14.56M -> 21.17M marketplace)", chk)
srcs <- c("src_dropped", "src_uninsured", "src_outside", "src_heldESI", "src_medicaid", "src_resid")
ent_tab <- function(Y, by, label) {
  r <- Y[, c(list(entrants_M = M(new)), lapply(.SD, M)), by = by, .SDcols = srcs]
  setnames(r, by, "group"); r[, group := as.character(group)]
  r[, `:=`(pct_entrants = round(100 * entrants_M / sum(entrants_M), 1), dimension = label)]; setcolorder(r, c("dimension", "group")); r[order(group)]
}
Y <- X[above400p == TRUE]
B <- rbindlist(list(ent_tab(Y[, grp := "all above 400% (projected)"], "grp", "total"), ent_tab(Y, "band", "annual FPL band"), ent_tab(Y, "band_proj", "projected FPL band"),
                    ent_tab(Y, "size", "firm size of holder (no_offer = unit has no offer)"), ent_tab(Y, "ageb", "age band (head)"), ent_tab(Y, "unit", "single vs family")), use.names = TRUE)
show("(b) Above-400% (projected FPL) entrants: by dimension and source (M persons)", B); write_tab(B, "entrants_above400")
B2 <- ent_tab(X[, grp := "all entrants"], "grp", "total"); B3 <- ent_tab(X, "band_proj", "projected FPL band")
show("(b) For reference, all entrants by source and projected FPL band", rbind(B2, B3)); write_tab(rbind(B2, B3), "entrants_all")
B4 <- Y[, .(entrants_M = M(new)), by = .(proj = as.character(band_proj), annual = as.character(band))]
B4 <- dcast(B4, proj ~ annual, value.var = "entrants_M", fill = 0); show("(b) Above-400% (projected) entrants, projected band x annual band (M)", B4); write_tab(B4, "entrants_proj_by_annual")

# ============================================================================================
# (c) Holders with offers above 400% FPL: firewall, required contribution vs worker ESI contribution
# ============================================================================================
# unit-level quantities per holder: current-law-kept state (offer kept) and no-offer state under the enhanced schedule
pk_s <- ek$sp$ptc; p0_s <- cm_premiums(V0$d0, prm, sch$enhanced, factor = fac)$ptc
pk_f <- fev[["00"]]$fp$ptc; p0_f <- fev[["11"]]$fp$ptc
cl_pct <- function(fp) applicable_pct(fp, sch$enhanced)
H[, `:=`(ptc_keep = ifelse(src == "s", pk_s[row], pk_f[row]), ptc_drop = ifelse(src == "s", p0_s[row], p0_f[row]),
         affordable = ifelse(src == "s", dS$affordable_esi[row], hu$affordable_family[row]),
         reporter = ifelse(src == "s", dS$ptc_reporter[row], hu$ptc_reporter[row]),
         esi_contrib = if (cm_esi_is_flat(prm)) ifelse(src == "s", prm$esi_ee_contrib_single, ifelse(hu$n_mod[row] >= 2, prm$esi_ee_contrib_family, prm$esi_ee_contrib_single))
                       else ifelse(src == "s", dS$esi_ee_s[row],   # T2b: the offer holder's own firm-size contribution
                                   ifelse(src == "f1", ifelse(hu$n_mod[row] >= 2, hu$esi_ee_f1[row], hu$esi_ee_s1[row]),
                                          ifelse(hu$n_mod[row] >= 2, hu$esi_ee_f2[row], hu$esi_ee_s2[row]))))]
H[, req := cl_pct(fpl_proj) / 100 * pmax(magi_proj, 0)]     # enhanced required household contribution (NA above the schedule: none here)
H[, ratio := req / esi_contrib]
H[, grp400 := ifelse(fpl_proj >= 400, "projected FPL 400+", "projected FPL <400")]
C <- H[, .(holders_M = M(wgt), affordable_pct = 100 * sum(wgt * affordable) / sum(wgt), barred_pct = 100 * sum(wgt * (ptc_keep == 0)) / sum(wgt),
           reporter_pct = 100 * sum(wgt * reporter) / sum(wgt), credit_if_dropped_pct = 100 * sum(wgt * (ptc_drop > 0)) / sum(wgt),
           mean_credit_if_dropped_pos = sum(wgt * ptc_drop * (ptc_drop > 0)) / sum(wgt * (ptc_drop > 0)),
           mean_req = sum(wgt * req) / sum(wgt), mean_esi_contrib = sum(wgt * esi_contrib) / sum(wgt),
           median_ratio = { o <- order(ratio); r <- ratio[o]; w <- wgt[o]; r[which(cumsum(w) >= sum(w) / 2)[1]] },
           ratio_p10 = { o <- order(ratio); r <- ratio[o]; w <- wgt[o]; r[which(cumsum(w) >= 0.1 * sum(w))[1]] },
           mean_drop_pct = 100 * sum(lost) / sum(wgt)), by = .(grp400, tier)][order(grp400, tier)]
show("(c) Holders by projected FPL group and tier: firewall, required vs ESI contribution, credit if dropped, drop rate", C); write_tab(C, "firewall_above400")
C2 <- H[fpl_proj >= 400, .(holders_M = M(wgt), barred_pct = 100 * sum(wgt * (ptc_keep == 0)) / sum(wgt), credit_if_dropped_pct = 100 * sum(wgt * (ptc_drop > 0)) / sum(wgt),
                          mean_credit_if_dropped_pos = sum(wgt * ptc_drop * (ptc_drop > 0)) / sum(wgt * (ptc_drop > 0)),
                          drop_pct_with_credit = 100 * sum(lost * (ptc_drop > 0)) / sum(wgt * (ptc_drop > 0)),
                          drop_pct_without_credit = 100 * sum(lost * (ptc_drop == 0)) / sum(wgt * (ptc_drop == 0)),
                          lost_M = M(lost), lost_M_with_credit = M(lost * (ptc_drop > 0))), by = .(band_proj)][order(band_proj)]
C2[, band_proj := as.character(band_proj)]; show("(c) 400%+ holders by projected FPL band: barred share, credit if dropped, drop rate with and without credit", C2); write_tab(C2, "firewall_above400_by_band")
C3 <- H[fpl_proj >= 400, .(holders_M = M(wgt), lost_M = M(lost)), by = .(ageb, credit_if_dropped = ptc_drop > 0)][order(ageb, credit_if_dropped)]
C3[, ageb := as.character(ageb)]; show("(c) 400%+ holders: age band x positive credit if offer dropped", C3); write_tab(C3, "firewall_above400_age")
# ============================================================================================
# (d) Why do ESI holders above 400% enter with the offer KEPT (src_heldESI), given the firewall bars every credit?
# Hypothesis: the lower premium path (solved benchmark factor) moves some unsubsidized ESI holders. Test: keep-state
# marketplace and ESI changes in above-400 units at (i) enhanced schedule + solved factors (the scenario) versus
# (ii) CURRENT-LAW schedule + the same solved factors (premium change only, no credit change).
# ============================================================================================
skc <- s_out(eo_s_eval(S, S$d, prm, sch$current_law_2026, fac, FALSE), S$d)
fkc <- f_out(eo_f_eval(F, F$fam, prm, sch$current_law_2026, fac, character(0)))
KC <- rbind(skc, fkc)
Z <- data.table(above400p = X$above400p, unit = X$unit, b_MKT = X$b_MKT, b_ESI = X$b_ESI, k_MKT = X$k_MKT, k_ESI = X$k_ESI, c_MKT = KC$MKT, c_ESI = KC$ESI)
D <- Z[above400p == TRUE, .(
  keep_enhanced_up_MKT_M = M(pmax(0, k_MKT - b_MKT)), keep_enhanced_down_ESI_M = M(pmax(0, b_ESI - k_ESI)),
  premium_only_up_MKT_M = M(pmax(0, c_MKT - b_MKT)), premium_only_down_ESI_M = M(pmax(0, b_ESI - c_ESI)),
  net_dMKT_enhanced_M = M(k_MKT - b_MKT), net_dMKT_premium_only_M = M(c_MKT - b_MKT)), by = unit]
show("(d) Above-400% (projected) units, offer kept: marketplace and ESI changes, enhanced schedule vs premium path alone", D); write_tab(D, "heldESI_premium_path")
saveRDS(list(H = H, X = X, phi = e$phi, factors = fac, offers_lost_m = e$passes[.N, offers_lost_m]),
        file.path(out_dir, sprintf("p4_offer_drop%s_units_%s.rds", ftag, stamp)))
prog("done; total %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
