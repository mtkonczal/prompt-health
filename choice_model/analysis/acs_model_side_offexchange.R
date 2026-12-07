# =============================================================================
# acs_model_side_offexchange.R
# MODEL SIDE ONLY (ACS age-by-income test prep, D34; Conductor authorization 2026-12-07).
# Reruns the committed d72 calibrate + permanent-offer enhanced score exactly as
# choice_model/analysis/trace_aca_ptc_terms.R does, stops unless the committed totals reproduce
# (rel 1e-9), then tabulates person weights on individual coverage = marketplace (m*, SM* marketplace
# members) PLUS off-exchange (oB/oS/oG) alternatives, by own age band and ANNUAL FPL (pe_aca_magi_fpl_pct),
# under both schedules (base = current law 2026, scen = enhanced), with offer-state mixing as in the trace.
# Appends labeled rows to results/aca_ptc_reconciliation/acs_test/model_side.csv. Reads no ACS file.
# Members: singles = the person; families = members whose coverage type under the alternative is MKT or
# OFF (fm_member_cover / fm_member_type), weighted by member weight.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_model_side_offexchange.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
ref_dir <- "results/aca_ptc_reconciliation"
out_csv <- "results/aca_ptc_reconciliation/acs_test/model_side.csv"
model_files <- sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))
for (path in model_files) source(path)
REL <- 1e-9
guard <- function(name, a, e) if (!(is.finite(a) && abs(a - e) <= REL * abs(e))) stop(sprintf("Guard failed: %s actual %.15g expected %.15g", name, a, e), call. = FALSE)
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

# Singles: people by coverage (mkt / off), one row per person.
single_people <- function(P, w) data.table(age = db$A_AGE, fpl = db$fpl, mkt = rowSums(P[, mkt_s, drop = FALSE]) * db$wgt * w,
                                            off = rowSums(P[, off_s, drop = FALSE]) * db$wgt * w)
# Families: member x alternative type matrix (fixed across states; offers only change availability).
mem <- Fs$fam$mem
mtype <- sapply(fam_alts, function(a) fm_member_type(a, fm_member_cover(mem, a)))
family_people <- function(P, w) {
  Pm <- P[mem$h, fam_alts, drop = FALSE] * w[mem$h]
  data.table(age = mem$A_AGE, fpl = hb$fpl[mem$h], mkt = rowSums(Pm * (mtype == "MKT")) * mem$wgt, off = rowSums(Pm * (mtype == "OFF")) * mem$wgt)
}
base_tab <- rbind(single_people(eo_s_eval(Sb, db, prm, sched_b, fb, FALSE, need_L = FALSE)$P, 1),
                  family_people(eo_f_eval(Fb, Fb$fam, prm, sched_b, fb, character(), need_L = FALSE)$P, rep(1, nrow(hb))))[, side := "base"]
scen_tab <- rbind(
  rbindlist(lapply(s_states, function(st) single_people(eo_s_eval(Ss, st$data, prm, sched_s, fs, st$drop, need_L = FALSE)$P, st$w1))),
  rbindlist(lapply(f_states, function(st) family_people(eo_f_eval(Fs, st$fam, prm, sched_s, fs, st$drop, need_L = FALSE)$P, st$w1))))[, side := "scen"]
tab <- rbind(base_tab, scen_tab)
stopifnot(max(tab$age) <= 64)
tab[, age_band := fcase(age <= 18, "a00_18", age <= 34, "a19_34", age <= 49, "a35_49", default = "a50_64")]

# Self-check: marketplace-only stock reproduces the trace's committed coverage totals (21.288M scen, 14.628M base).
mk_tot <- tab[, .(m = sum(mkt) / 1e6), by = side]
stopifnot(abs(mk_tot[side == "scen", m] - 21.2879285434303) < 1e-6, abs(mk_tot[side == "base", m] - 14.6278650260867) < 1e-6)

rows <- rbindlist(lapply(c(350, 400, 450), function(th) {
  x <- tab[!is.na(fpl) & fpl >= th, .(ind = sum(mkt + off), mkt = sum(mkt), off = sum(off)), keyby = .(side, age_band)]
  w <- dcast(x, age_band ~ side, value.var = c("ind", "mkt", "off"), fill = 0)
  w[, net := ind_scen - ind_base]
  lab <- paste0("ge", th, "_annual")
  rbind(
    data.table(kind = "A1_mkt_plus_offexchange", fpl_def = lab, side = "scen", metric = "share_50_64_of_all_ages", value = w[age_band == "a50_64", ind_scen] / w[, sum(ind_scen)]),
    data.table(kind = "A1_mkt_plus_offexchange", fpl_def = lab, side = "scen", metric = "people_m_all_ages", value = w[, sum(ind_scen)] / 1e6),
    data.table(kind = "A1_mkt_plus_offexchange", fpl_def = lab, side = "base", metric = "share_50_64_of_all_ages", value = w[age_band == "a50_64", ind_base] / w[, sum(ind_base)]),
    data.table(kind = "A1_mkt_plus_offexchange", fpl_def = lab, side = "base", metric = "people_m_all_ages", value = w[, sum(ind_base)] / 1e6),
    data.table(kind = "A1_offexchange_component", fpl_def = lab, side = c("scen", "base"), metric = "offexchange_people_m", value = c(w[, sum(off_scen)], w[, sum(off_base)]) / 1e6),
    data.table(kind = "A2_mkt_plus_offexchange", fpl_def = lab, side = "scen_minus_base", metric = paste0("net_people_m_", w$age_band), value = w$net / 1e6),
    data.table(kind = "A2_mkt_plus_offexchange", fpl_def = lab, side = "scen_minus_base", metric = "net_people_m_all_ages", value = w[, sum(net)] / 1e6),
    data.table(kind = "A2_mkt_plus_offexchange", fpl_def = lab, side = "scen_minus_base", metric = "share_50_64_of_net_change", value = w[age_band == "a50_64", net] / w[, sum(net)]),
    data.table(kind = "A2_offexchange_component", fpl_def = lab, side = "scen_minus_base", metric = paste0("net_off_people_m_", w$age_band), value = (w$off_scen - w$off_base) / 1e6))
}))
rows[, units_rds_md5 := paste0("rerun d72 (guards pass); v4 md5 ", unname(tools::md5sum(base_path)))]
old <- fread(out_csv)
old <- old[!grepl("_mkt_plus_offexchange$|_offexchange_component$", kind)]
fwrite(rbind(old, rows, fill = TRUE), out_csv)
print(rows[, .(kind, fpl_def, side, metric, value = round(value, 4))], nrows = 200)
