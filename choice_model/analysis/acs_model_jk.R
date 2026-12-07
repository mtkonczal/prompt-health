# =============================================================================
# acs_model_jk.R
# MODEL SIDE ONLY (ACS age-by-income test, D34; Reviewer2 ruling 7 and the dated implementation addendum in
# docs/research/decisions/aca_acs_age_test_decisions.md). Reads no ACS file.
# Reruns the committed d72 calibrate + permanent-offer enhanced score exactly as acs_model_side_offexchange.R
# (same code, same offer-state mixing, same reproduction guards at rel 1e-9), tabulates person weights on
# individual coverage (marketplace, off-exchange) by own age band, side (base = current law 2026, scen =
# enhanced) and ANNUAL FPL cutoff, now carrying a HOUSEHOLD id on every row, and computes delete-a-group
# jackknife SEs for every model value the ACS script uses.
# Household id: PH_SEQ = tu_id %/% 100, from db$tu_id (singles) and mem$tu_id (family members). This is the
#   derivation in trace_aca_ptc_terms.R (link: PH_SEQ = tu_id %/% 100; units[, PH_SEQ := tu_id %/% 100])
#   that state_contrast.R reads as units$PH_SEQ.
# JK exactly as state_contrast.R: hhid = sort(unique(PH_SEQ)); set.seed(20261207); half split drawn first
#   (unused, keeps the RNG stream identical); jkg = sample(rep(1:20, length.out = n_hh)); variance
#   (G-1)/G * sum_g (theta_(-g) - theta)^2, no reweighting (every statistic is a ratio); conditional on the
#   fitted d72 parameters. A lower bound: no CPS strata, weighting or parameter uncertainty.
# Statistics (kind / fpl_def / metric; values and SEs in model_jk.csv):
#   A1_mkt_plus_offexchange  scen  share_50_64_of_all_ages; share_a00_18 / a19_34 / a35_49 _of_all_ages (new)
#   A1_marketplace_only      scen  share_50_64_of_all_ages
#   A2_mkt_plus_offexchange  scen_minus_base  share_50_64_of_net_change; share_a00_18 / a19_34 / a35_49 _of_net_change
#   A2_marketplace_only      scen_minus_base  same
#   at ge350_annual, ge400_annual, ge450_annual.
# Guards: full-sample values reproduce every committed model_side.csv value that exists for them (the
#   50-64 shares, and the A2 band shares = band net change / total net change) to 1e-9.
# Output: results/aca_ptc_reconciliation/acs_test/model_jk.csv
#   (kind, fpl_def, metric, value, se_jk, n_hh, G, seed). Does not modify model_side.csv.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/acs_model_jk.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
ref_dir <- "results/aca_ptc_reconciliation"
side_csv <- "results/aca_ptc_reconciliation/acs_test/model_side.csv"
out_csv <- "results/aca_ptc_reconciliation/acs_test/model_jk.csv"
SEED <- 20261207L; G <- 20L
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
stopifnot("tu_id" %in% names(db))
single_people <- function(P, w) data.table(hh = db$tu_id %/% 100, age = db$A_AGE, fpl = db$fpl, mkt = rowSums(P[, mkt_s, drop = FALSE]) * db$wgt * w,
                                            off = rowSums(P[, off_s, drop = FALSE]) * db$wgt * w)
# Families: member x alternative type matrix (fixed across states; offers only change availability).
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
tab <- rbind(base_tab, scen_tab)
stopifnot(max(tab$age) <= 64)
tab[, age_band := fcase(age <= 18, "a00_18", age <= 34, "a19_34", age <= 49, "a35_49", default = "a50_64")]
# Self-check as in acs_model_side_offexchange.R: marketplace stock reproduces the trace totals.
mk_tot <- tab[, .(m = sum(mkt) / 1e6), by = side]
stopifnot(abs(mk_tot[side == "scen", m] - 21.2879285434303) < 1e-6, abs(mk_tot[side == "base", m] - 14.6278650260867) < 1e-6)

# ---- household-level sums, jackknife ------------------------------------------------------------------
# Households are all model households in the tabulation (not only marketplace units as in state_contrast.R),
# so group membership differs from that script even with the same seed; the JK design is the same.
stopifnot(!anyNA(tab$hh))
hhid <- sort(unique(tab$hh)); n_hh <- length(hhid)
set.seed(SEED)
half <- sample(rep(c("A", "B"), length.out = n_hh))     # unused; keeps the RNG stream identical to state_contrast.R
jkg <- sample(rep(seq_len(G), length.out = n_hh))
hsum <- rbindlist(lapply(c(350L, 400L, 450L), function(th)
  tab[!is.na(fpl) & fpl >= th, .(ind = sum(mkt + off), mkt = sum(mkt)), by = .(hh, side, age_band)][, cut := th]))
hsum[, jk := jkg[match(hh, hhid)]]
BANDS <- c("a00_18", "a19_34", "a35_49", "a50_64")
metric_name <- function(b, denom) if (b == "a50_64") paste0("share_50_64_of_", denom) else paste0("share_", b, "_of_", denom)

stats <- function(x) {
  rbindlist(lapply(c(350L, 400L, 450L), function(th) {
    y <- x[cut == th]
    lab <- paste0("ge", th, "_annual")
    agg <- y[, .(ind = sum(ind), mkt = sum(mkt)), keyby = .(side, age_band)]
    g <- function(sd, col) { v <- setNames(numeric(4), BANDS); a <- agg[side == sd]; v[a$age_band] <- a[[col]]; v }
    out <- list()
    for (nm in c("ind", "mkt")) {
      scen <- g("scen", nm); net <- scen - g("base", nm)
      a1 <- if (nm == "ind") "A1_mkt_plus_offexchange" else "A1_marketplace_only"
      a2 <- if (nm == "ind") "A2_mkt_plus_offexchange" else "A2_marketplace_only"
      for (b in BANDS) {
        out[[length(out) + 1L]] <- data.table(kind = a1, fpl_def = lab, metric = metric_name(b, "all_ages"), value = scen[[b]] / sum(scen))
        out[[length(out) + 1L]] <- data.table(kind = a2, fpl_def = lab, metric = metric_name(b, "net_change"), value = net[[b]] / sum(net))
      }
    }
    rbindlist(out)
  }))
}
full <- stats(hsum)
th_g <- rbindlist(lapply(seq_len(G), function(g) stats(hsum[jk != g])[, g := g]))
th_g[full, on = c("kind", "fpl_def", "metric"), full := i.value]
v_jk <- th_g[, .(se_jk = sqrt((G - 1) / G * sum((value - full)^2))), by = .(kind, fpl_def, metric)]
res <- full[v_jk, on = c("kind", "fpl_def", "metric")]
res[, `:=`(n_hh = n_hh, G = G, seed = SEED)]

# ---- reproduction guard against committed model_side.csv ----------------------------------------------
side <- fread(side_csv)
# Base subsetting: data.table ".." prefixes are not valid in i, and the table shares a name with its "side" column.
sv <- function(k, f, sd, m) { d <- as.data.frame(side); v <- d$value[d$kind == k & d$fpl_def == f & d$side == sd & d$metric == m]; stopifnot(length(v) == 1L); v }
n_checked <- 0L
for (r in seq_len(nrow(res))) {
  k <- res$kind[r]; f <- res$fpl_def[r]; m <- res$metric[r]
  ref <- NA_real_
  if (m %in% c("share_50_64_of_all_ages", "share_50_64_of_net_change")) {
    ref <- sv(k, f, if (grepl("net_change", m)) "scen_minus_base" else "scen", m)
  } else if (grepl("^A2_", k) && grepl("net_change$", m)) {
    b <- sub("^share_(a[0-9_]+)_of_net_change$", "\\1", m)
    ref <- sv(k, f, "scen_minus_base", paste0("net_people_m_", b)) / sv(k, f, "scen_minus_base", "net_people_m_all_ages")
  }
  if (!is.na(ref)) { guard(paste(k, f, m), res$value[r], ref); n_checked <- n_checked + 1L }
}
cat(sprintf("Reproduction guards passed on %d committed model_side.csv values (rel 1e-9). n_hh = %d, G = %d\n", n_checked, n_hh, G))
stopifnot(all(is.finite(res$se_jk)), all(res$se_jk > 0))
fwrite(res[, .(kind, fpl_def, metric, value, se_jk, n_hh, G, seed)], out_csv)
print(res[fpl_def == "ge400_annual", .(kind, metric, value = round(value, 4), se_jk = round(se_jk, 4))], nrows = 100)
