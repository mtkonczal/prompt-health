# =============================================================================
# acs_size_model_side.R
# MODEL SIDE ONLY (ACS size test, D34 follow-on). Reads no ACS file.
# Model analog of: change in the individual-coverage RATE among under-65 people at or above a cutoff of
# annual FPL, enhanced credits vs current law, CY2026, d72 (perm-offer enhanced score). To be compared with an
# age-standardized ACS change in the direct-purchase rate 2019 -> 2022.
# Setup, guards, tabulation `tab` and the delete-a-group JK are copied from acs_model_jk.R (same d72 calibrate,
# same offer-state mixing, same reproduction guards, same RNG: set.seed(20261207), half split drawn and unused,
# jkg = sample(rep(1:20, length.out = n_hh)), variance (G-1)/G * sum_g (theta_(-g) - theta)^2).
#
# DENOMINATOR P = ALL under-65 people (A_AGE <= 64), person weight, whatever their coverage, at fpl >= cutoff,
#   cutoffs 350/400/450 of ANNUAL FPL. Analog of ACS "all under-65 persons with POVPIP >= cutoff".
#   Evidence (see log): the choice model (singles `db` + family members `mem`) is INCOMPLETE. By design it holds
#   constant Medicare (disability/ESRD), military/VA/other, dependent ESI, Medicaid+ESI adults and
#   disability-Medicaid people (R/03_singles_data.R header), so they are not in db/mem. So option (a) is
#   incomplete and P is built from option (b), the base file asec2026_persons_v4.rds, as follows:
#     - person weight: base-file `wgt` (the model weight; verified identical to db$wgt / mem$wgt on matched pids);
#       it is the CBO-reweighted weight, not raw MARSUPWT/100, because that is what the numerator uses.
#     - FPL: pe_aca_magi_fpl_pct. For singles this IS db$fpl (verified identical). For family members the
#       model assigns the HIU HEAD's pe_aca_magi_fpl_pct (hb$fpl[mem$h]) to every member, so a small number of
#       members have a different own value. For people inside the model I use the MODEL fpl (same as the
#       numerator, so P and I use one classification); for people outside the model, the base-file own
#       pe_aca_magi_fpl_pct. P_basefile_ownfpl_m (all-own-FPL variant) is reported as a sensitivity.
#     - household id for the JK: base-file PH_SEQ; verified equal to tu_id %/% 100 on every modeled person, so
#       it is the same id as tab$hh. JK households = union of tab households and under-65 base-file households
#       (so n_hh differs from model_jk.csv, and the group assignment differs; a different statistic anyway).
# Statistics per cutoff, total and by 5-year age cell (a00_04 ... a60_64), full-sample value and JK SE:
#   P_m; I_base_m, I_scen_m, net_m (individual = mkt + off, millions); r_base = I_base/P, r_scen, d_rate_pp
#   (percentage points of population), prop_change = net/I_base; mkt_* same for marketplace only;
#   P_share (model age distribution of P, share of the total; total row = 1).
# Guard: net (I_scen - I_base) summed over cells in each of the 4 bands and all ages reproduces model_side.csv
#   net_people_m_* for A2_mkt_plus_offexchange and A2_marketplace_only at 350/400/450 to rel 1e-9.
# Output: results/aca_ptc_reconciliation/acs_test/model_size_side.csv
#   (cutoff, level, age, metric, value, se_jk, n_hh, G, seed). Level SEs use G/(G-1) reweighted leave-group-out sums. Conditional on fitted d72 parameters; a lower
#   bound on uncertainty (no CPS strata, weighting or parameter uncertainty).
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_size_model_side.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
ref_dir <- "results/aca_ptc_reconciliation"
side_csv <- "results/aca_ptc_reconciliation/acs_test/model_side.csv"
out_csv <- "results/aca_ptc_reconciliation/acs_test/model_size_side.csv"
SEED <- 20261207L; G <- 20L; CUTS <- c(350L, 400L, 450L)
model_files <- sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))
for (path in model_files) source(path)
REL <- 1e-9
guard <- function(name, a, e, rel = REL) if (!(is.finite(a) && abs(a - e) <= rel * abs(e))) stop(sprintf("Guard failed: %s actual %.15g expected %.15g", name, a, e), call. = FALSE)
guard_model <- function(expr) withCallingHandlers(expr, warning = function(w) {
  if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) stop(conditionMessage(w), call. = FALSE) })

p_raw <- readRDS(base_path); data.table::setDT(p_raw)
params <- cm_params("d72"); schedules <- applicable_pct_schedules()
base <- guard_model(calibrate_baseline(p_raw, params, schedules$current_law_2026))
score <- guard_model(score_policy(base, list(label = "acs_offexchange", sched_scen = schedules$enhanced, offers = list(mode = "perm")),
                                  include = c("state", "eval")))
rm(p_raw); invisible(gc())
ref <- fread(file.path(ref_dir, "totals.csv")); ptc <- score$ptc$full
guard("base_ptc_B", ptc$base_B, ref$base_ptc_B); guard("scen_ptc_B", ptc$scen_B, ref$scen_ptc_B)
guard("dPTC_B", ptc$change_B, ref$dPTC_B); guard("dPTC_B_vs_48.5505051706376", ptc$change_B, 48.5505051706376)
cat(sprintf("Reproduced: base %.10f reform %.10f change %.10f $B\n", ptc$base_B, ptc$scen_B, ptc$change_B))

prm <- base$prm; Sb <- base$S; Fb <- base$F; ss <- score$state; Ss <- ss$S; Fs <- ss$F
db <- Sb$d; ds <- Ss$d; hb <- Fb$fam$hiu; hs <- Fs$fam$hiu
stopifnot(is.null(Fb$k), is.null(Fs$k), identical(db$pid, ds$pid), identical(hb$hiu_id, hs$hiu_id), identical(Fb$fam$mem$pid, Fs$fam$mem$pid))
fb <- base$factors_base; fs <- score$premiums$factors_scen; sched_b <- base$sched_base; sched_s <- schedules$enhanced
dv <- score$offers$drop_vectors
if (is.null(dv)) dv <- list(ds = numeric(nrow(ds)), d1 = numeric(nrow(hs)), d2 = numeric(nrow(hs)))
base_absent_s <- ds$elig_esi & !db$elig_esi; base_absent_1 <- hs$offer1 & !hb$offer1; base_absent_2 <- hs$offer2 & !hb$offer2
stopifnot(!any(base_absent_s), !any(base_absent_1), !any(base_absent_2))   # base weight 1 in the undropped state
s_states <- list(list(drop = FALSE, data = ds, w1 = 1 - dv$ds), list(drop = TRUE, data = ss$V0$d0, w1 = dv$ds))
f_states <- list(list(drop = character(), fam = Fs$fam, w1 = (1 - dv$d1) * (1 - dv$d2)), list(drop = "1", fam = ss$V0$f01, w1 = dv$d1 * (1 - dv$d2)),
                 list(drop = "2", fam = ss$V0$f10, w1 = (1 - dv$d1) * dv$d2), list(drop = c("1", "2"), fam = ss$V0$f00, w1 = dv$d1 * dv$d2))
mkt_s <- paste0("m", c("B", "S", "G")); off_s <- paste0("o", c("B", "S", "G"))
fam_alts <- c(paste0("m", c("B", "S", "G")), paste0("SM1", c("B", "S", "G")), paste0("SM2", c("B", "S", "G")), off_s)

stopifnot("tu_id" %in% names(db))
single_people <- function(P, w) data.table(hh = db$tu_id %/% 100, age = db$A_AGE, fpl = db$fpl, mkt = rowSums(P[, mkt_s, drop = FALSE]) * db$wgt * w,
                                            off = rowSums(P[, off_s, drop = FALSE]) * db$wgt * w)
mem <- Fs$fam$mem
stopifnot("tu_id" %in% names(mem))
mtype <- sapply(fam_alts, function(a) fm_member_type(a, fm_member_cover(mem, a)))
family_people <- function(P, w) {
  Pm <- P[mem$h, fam_alts, drop = FALSE] * w[mem$h]
  data.table(hh = mem$tu_id %/% 100, age = mem$A_AGE, fpl = hb$fpl[mem$h], mkt = rowSums(Pm * (mtype == "MKT")) * mem$wgt, off = rowSums(Pm * (mtype == "OFF")) * mem$wgt)
}
base_tab <- rbind(single_people(eo_s_eval(Sb, db, prm, sched_b, fb, FALSE, need_L = FALSE)$P, 1),
                  family_people(eo_f_eval(Fb, Fb$fam, prm, sched_b, fb, character(), need_L = FALSE)$P, rep(1, nrow(hb))))[, side := "base"]
scen_tab <- rbind(
  rbindlist(lapply(s_states, function(st) single_people(eo_s_eval(Ss, st$data, prm, sched_s, fs, st$drop, need_L = FALSE)$P, st$w1))),
  rbindlist(lapply(f_states, function(st) family_people(eo_f_eval(Fs, st$fam, prm, sched_s, fs, st$drop, need_L = FALSE)$P, st$w1))))[, side := "scen"]
# Sensitivity (Reviewer2 ruling 10, must-fix 5): scen tabulated in the UNDROPPED offer state only (singles ds with
# weight 1; families Fs$fam, drop = character(), weight 1), i.e. drop weights set to 0. Primary above is unchanged.
scen_nd_tab <- rbind(single_people(eo_s_eval(Ss, ds, prm, sched_s, fs, FALSE, need_L = FALSE)$P, 1),
                     family_people(eo_f_eval(Fs, Fs$fam, prm, sched_s, fs, character(), need_L = FALSE)$P, rep(1, nrow(hs))))[, side := "scen_nd"]
tab <- rbind(base_tab, scen_tab, scen_nd_tab)
stopifnot(max(tab$age) <= 64)
mk_tot <- tab[side %in% c("base", "scen"), .(m = sum(mkt) / 1e6), by = side]
stopifnot(abs(mk_tot[side == "scen", m] - 21.2879285434303) < 1e-6, abs(mk_tot[side == "base", m] - 14.6278650260867) < 1e-6)

# ---- age cells ----------------------------------------------------------------------------------------
CELLS <- c("a00_04", "a05_09", "a10_14", "a15_18", "a19_24", "a25_29", "a30_34", "a35_39", "a40_44", "a45_49", "a50_54", "a55_59", "a60_64")
cell_of <- function(a) CELLS[findInterval(a, c(0, 5, 10, 15, 19, 25, 30, 35, 40, 45, 50, 55, 60))]
BAND_OF <- c(a00_04 = "a00_18", a05_09 = "a00_18", a10_14 = "a00_18", a15_18 = "a00_18", a19_24 = "a19_34", a25_29 = "a19_34", a30_34 = "a19_34",
             a35_39 = "a35_49", a40_44 = "a35_49", a45_49 = "a35_49", a50_54 = "a50_64", a55_59 = "a50_64", a60_64 = "a50_64")
BANDS <- c("a00_18", "a19_34", "a35_49", "a50_64")
tab[, cell := cell_of(age)]

# ---- denominator: ALL under-65 people (option b, hybrid FPL), with checks against the model (option a) ------
pp <- readRDS(base_path)[, c("pid", "PH_SEQ", "A_AGE", "wgt", "pe_aca_magi_fpl_pct")]; data.table::setDT(pp)
stopifnot(!anyNA(pp$A_AGE), anyDuplicated(pp$pid) == 0L)
pp <- pp[A_AGE <= 64]
modp <- rbind(data.table(pid = db$pid, hh = db$tu_id %/% 100, age = db$A_AGE, fpl_m = db$fpl, wgt_m = db$wgt, src = "single"),
              data.table(pid = mem$pid, hh = mem$tu_id %/% 100, age = mem$A_AGE, fpl_m = hb$fpl[mem$h], wgt_m = mem$wgt, src = "family"))
stopifnot(anyDuplicated(modp$pid) == 0L, all(modp$pid %in% pp$pid))
chk <- merge(pp, modp, by = "pid")
stopifnot(nrow(chk) == nrow(modp), isTRUE(all.equal(chk$wgt, chk$wgt_m, tolerance = 1e-12)), all(chk$PH_SEQ == chk$hh), all(chk$A_AGE == chk$age),
          all(chk[src == "single", pe_aca_magi_fpl_pct] == chk[src == "single", fpl_m]))
n_fam_fpl_diff <- chk[src == "family", sum(abs(pe_aca_magi_fpl_pct - fpl_m) > 1e-9, na.rm = TRUE)]
cat(sprintf("Denominator checks: %d modeled people (all under 65, all in base file); weight, PH_SEQ == tu_id%%/%%100, age identical; singles fpl identical; %d family members have own pe_aca_magi_fpl_pct != HIU-head fpl used by the model\n",
            nrow(chk), n_fam_fpl_diff))
cat(sprintf("Under-65 base file: %.3f M; modeled %.3f M; outside the choice model %.3f M (%d people)\n",
            sum(pp$wgt) / 1e6, sum(chk$wgt) / 1e6, pp[!pid %in% modp$pid, sum(wgt)] / 1e6, pp[!pid %in% modp$pid, .N]))
out_of_model <- pp[!pid %in% modp$pid]
stopifnot(!anyNA(pp$pe_aca_magi_fpl_pct))
pop <- rbind(modp[, .(hh, age, fpl = fpl_m, wgt = wgt_m, in_model = TRUE)],
             out_of_model[, .(hh = PH_SEQ, age = A_AGE, fpl = pe_aca_magi_fpl_pct, wgt, in_model = FALSE)])
pop[, cell := cell_of(age)]
for (th in CUTS) cat(sprintf("  fpl >= %d: P_all %.3f M | in model %.3f M | outside model %.3f M | pure base-file own-FPL P %.3f M\n", th,
  pop[fpl >= th, sum(wgt)] / 1e6, pop[fpl >= th & in_model, sum(wgt)] / 1e6, pop[fpl >= th & !in_model, sum(wgt)] / 1e6, pp[pe_aca_magi_fpl_pct >= th, sum(wgt)] / 1e6))
stopifnot(!anyNA(tab$hh), !anyNA(pop$hh), all(tab$hh %in% pop$hh))

# ---- JK groups over all households (tab and under-65 base-file households) -----------------------------
hhid <- sort(unique(pop$hh)); n_hh <- length(hhid)
set.seed(SEED)
half <- sample(rep(c("A", "B"), length.out = n_hh))     # unused; keeps the RNG stream identical to state_contrast.R
jkg <- sample(rep(seq_len(G), length.out = n_hh))
# Quantities by JK group x cutoff x cell: P, base/scen individual (ind) and marketplace (mkt). Leave-one-group-out
# sums are the full sum minus the group sum (identical to filtering households).
agg <- rbindlist(lapply(CUTS, function(th) {
  a <- pop[!is.na(fpl) & fpl >= th, .(P = sum(wgt)), by = .(hh, cell)]
  t <- tab[!is.na(fpl) & fpl >= th]
  b <- t[side == "base", .(Ib = sum(mkt + off), Mb = sum(mkt)), by = .(hh, cell)]
  s <- t[side == "scen", .(Is = sum(mkt + off), Ms = sum(mkt)), by = .(hh, cell)]
  n <- t[side == "scen_nd", .(Isn = sum(mkt + off), Msn = sum(mkt)), by = .(hh, cell)]
  x <- Reduce(function(u, v) merge(u, v, by = c("hh", "cell"), all = TRUE), list(a, b, s, n))
  for (cl in c("P", "Ib", "Mb", "Is", "Ms", "Isn", "Msn")) set(x, which(is.na(x[[cl]])), cl, 0)
  x[, `:=`(cut = th, jk = jkg[match(hh, hhid)])]
}))
stopifnot(!anyNA(agg$jk))
QS <- c("P", "Ib", "Mb", "Is", "Ms", "Isn", "Msn")
grp <- agg[, lapply(.SD, sum), keyby = .(cut, jk, cell), .SDcols = QS]
grid <- CJ(cut = CUTS, jk = seq_len(G), cell = CELLS)
grp <- merge(grid, grp, by = c("cut", "jk", "cell"), all.x = TRUE)
for (cl in QS) set(grp, which(is.na(grp[[cl]])), cl, 0)

# Metrics from a table of sums by (cut, cell); returns long rows for each cell and the total.
metrics <- function(s, add_total = TRUE) {   # s: data.table cut, cell, QS sums
  tot <- s[, c(list(cell = "total"), lapply(.SD, sum)), by = cut, .SDcols = QS]
  z <- if (add_total) rbind(s[, c("cut", "cell", QS), with = FALSE], tot[, c("cut", "cell", QS), with = FALSE]) else s[, c("cut", "cell", QS), with = FALSE]
  z[, Ptot := sum(P[cell != "total"]), by = cut]
  z[, `:=`(P_m = P / 1e6, I_base_m = Ib / 1e6, I_scen_m = Is / 1e6, net_m = (Is - Ib) / 1e6,
           r_base = Ib / P, r_scen = Is / P, d_rate_pp = 100 * (Is - Ib) / P, prop_change = (Is - Ib) / Ib,
           mkt_base_m = Mb / 1e6, mkt_scen_m = Ms / 1e6, mkt_net_m = (Ms - Mb) / 1e6,
           mkt_r_base = Mb / P, mkt_r_scen = Ms / P, mkt_d_rate_pp = 100 * (Ms - Mb) / P, mkt_prop_change = (Ms - Mb) / Mb,
           P_share = P / Ptot,
           nodrop_I_scen_m = Isn / 1e6, nodrop_net_m = (Isn - Ib) / 1e6, nodrop_r_scen = Isn / P, nodrop_d_rate_pp = 100 * (Isn - Ib) / P,
           nodrop_prop_change = (Isn - Ib) / Ib, nodrop_mkt_scen_m = Msn / 1e6, nodrop_mkt_net_m = (Msn - Mb) / 1e6,
           nodrop_mkt_r_scen = Msn / P, nodrop_mkt_d_rate_pp = 100 * (Msn - Mb) / P, nodrop_mkt_prop_change = (Msn - Mb) / Mb)]
  melt(z[, !c(QS, "Ptot"), with = FALSE], id.vars = c("cut", "cell"), variable.name = "metric", value.name = "value", variable.factor = FALSE)
}
full_s <- grp[, lapply(.SD, sum), by = .(cut, cell), .SDcols = QS]
band_sum <- function(s) { b <- copy(s); b[, cell := paste0("band_", BAND_OF[cell])]; b[, lapply(.SD, sum), by = .(cut, cell), .SDcols = QS] }
full <- rbind(metrics(full_s), metrics(band_sum(full_s), add_total = FALSE))
tot_all <- full_s[, lapply(.SD, sum), by = cut, .SDcols = QS]
th_g <- rbindlist(lapply(seq_len(G), function(g) {
  lo <- merge(full_s, grp[jk == g, c("cut", "cell", QS), with = FALSE], by = c("cut", "cell"), suffixes = c("", "_g"))
  # Leave-group-out sums are scaled by G/(G-1) so LEVEL statistics (P_m, I_*_m, net_m) are on the full-sample scale;
  # every ratio (rates, d_rate, prop_change, shares) is unchanged by the scaling.
  for (cl in QS) set(lo, j = cl, value = (lo[[cl]] - lo[[paste0(cl, "_g")]]) * G / (G - 1))
  lo <- lo[, c("cut", "cell", QS), with = FALSE]
  rbind(metrics(lo), metrics(band_sum(lo), add_total = FALSE))[, g := g]
}))
th_g[full, on = c("cut", "cell", "metric"), full := i.value]
v_jk <- th_g[, .(se_jk = sqrt((G - 1) / G * sum((value - full)^2))), by = .(cut, cell, metric)]
res <- full[v_jk, on = c("cut", "cell", "metric")]
stopifnot(all(is.finite(res$value)), all(is.finite(res$se_jk)))
res[, `:=`(level = fifelse(cell == "total", "total", fifelse(startsWith(cell, "band_"), "band", "cell")), age = fifelse(cell == "total", "all_under65", cell), n_hh = n_hh, G = G, seed = SEED)]

# ---- reproduction guard against committed model_side.csv ------------------------------------------------
side <- fread(side_csv)
sv <- function(k, f, m) { d <- as.data.frame(side); v <- d$value[d$kind == k & d$fpl_def == f & d$side == "scen_minus_base" & d$metric == m]; stopifnot(length(v) == 1L); v }
n_g <- 0L
for (th in CUTS) for (kd in c("A2_mkt_plus_offexchange", "A2_marketplace_only")) {
  nm <- if (kd == "A2_mkt_plus_offexchange") "net_m" else "mkt_net_m"
  r <- res[cut == th & metric == nm]
  guard(paste(kd, th, "all_ages"), r[cell == "total", value], sv(kd, paste0("ge", th, "_annual"), "net_people_m_all_ages")); n_g <- n_g + 1L
  for (b in BANDS) {
    guard(paste(kd, th, b), sum(r[BAND_OF[cell] %in% b, value], na.rm = TRUE), sv(kd, paste0("ge", th, "_annual"), paste0("net_people_m_", b))); n_g <- n_g + 1L
  }
}
cat(sprintf("Reproduction guards passed on %d committed model_side.csv net_people_m values (rel 1e-9). n_hh = %d, G = %d\n", n_g, n_hh, G))
guard("primary d_rate_pp at 400 (committed value)", res[cut == 400 & cell == "total" & metric == "d_rate_pp", value], 2.22194961708543, 1e-12)
fwrite(res[, .(cutoff = cut, level, age, metric, value, se_jk, n_hh, G, seed)], out_csv)

show <- function(th, mets) print(res[cut == th & level == "total" & metric %in% mets, .(metric, value = signif(value, 6), se_jk = signif(se_jk, 4))], nrows = 100)
for (th in CUTS) { cat(sprintf("\n==== fpl >= %d, under 65, total ====\n", th))
  show(th, c("P_m", "I_base_m", "I_scen_m", "net_m", "r_base", "r_scen", "d_rate_pp", "prop_change", "mkt_base_m", "mkt_scen_m", "mkt_net_m", "mkt_r_base", "mkt_r_scen", "mkt_d_rate_pp", "mkt_prop_change")) }
cat("\n==== nodrop sensitivity, 400, total ====\n")
show(400, c("nodrop_I_scen_m", "nodrop_net_m", "nodrop_r_scen", "nodrop_d_rate_pp", "nodrop_prop_change", "nodrop_mkt_net_m", "nodrop_mkt_d_rate_pp"))
cat("\n==== 50-64 band d_rate_pp (net in cells over P in cells), 400 ====\n")
print(res[cut == 400 & age == "band_a50_64" & metric %in% c("d_rate_pp", "nodrop_d_rate_pp", "mkt_d_rate_pp", "nodrop_mkt_d_rate_pp"), .(metric, value, se_jk)])
cat("\n==== P age distribution at 400, 4 bands (share of under-65 P) ====\n")
r4 <- res[cut == 400 & metric == "P_share" & level == "cell"]
print(data.table(band = BANDS, share = sapply(BANDS, function(b) sum(r4[BAND_OF[cell] == b, value]))))
cat("\n==== by cell at 400: P_share, d_rate_pp, net_m ====\n")
print(dcast(res[cut == 400 & level == "cell" & metric %in% c("P_share", "d_rate_pp", "net_m")], cell ~ metric, value.var = "value")[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)])
