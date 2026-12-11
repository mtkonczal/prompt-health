# =============================================================================
# acs_model_side_v02.R
# MODEL SIDE ONLY, v0.2 (ACS age-by-income test ported from v0.1.10, D34 wave 2). Reads no ACS file.
# Protocol (binding): docs/research/preregistrations/validation_scorecard_wave2_acs_age_decisions.md, commit 0b769d0.
# Replaces the model-rerun sections of choice_model/analysis/acs_model_side_offexchange.R (model_side rows) and
# choice_model/analysis/acs_model_jk.R (jackknife) with the wave 1 v0.2 person table
# choice_model/output/d34_v02/person_level_2026.csv (06_d34_person_level_2026.R; locked v0.2 config, 2026 v6 areas
# base, current law = base, enhanced = scen, offers fixed). Masses are person weight x probability (persons).
# The table must have the registered SHA-256 and reconcile to market_totals.csv at 1e-9 before anything is tabulated.
# Individual coverage = marketplace (mkt) + off-exchange (off), by own age band and ANNUAL FPL, as in v0.1.10.
# Rows with missing fpl are excluded at the cutoffs, as in v0.1.10 (their count and weight are reported).
# Writes (v0.1.10 schema, fresh files; no v0.1.10 descriptive kinds):
#   results/validation_v2/d34_v02/acs/model_side.csv   (kind, fpl_def, side, metric, value, units_rds_md5)
#   results/validation_v2/d34_v02/acs/model_jk.csv     (kind, fpl_def, metric, value, se_jk, n_hh, G, seed)
# The jackknife block is copied verbatim from acs_model_jk.R (lines 93-152); only the table build differs, tagged # PORT:.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/d34_v02/acs_model_side_v02.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
person_csv <- "choice_model/output/d34_v02/person_level_2026.csv"   # PORT: replaces the model rerun
totals_csv <- "choice_model/output/d34_v02/market_totals.csv"   # PORT:
PERSON_SHA <- "056f92b023abbb95c38698c3ab16feafea11ffa573192d87eb55db6a1effc539"   # PORT: registered at 0b769d0
out_dir <- "results/validation_v2/d34_v02/acs"   # PORT:
side_csv <- file.path(out_dir, "model_side.csv")   # PORT:
out_csv <- file.path(out_dir, "model_jk.csv")   # PORT:
SEED <- 20261207L; G <- 20L
REL <- 1e-9
guard <- function(name, a, e) if (!(is.finite(a) && abs(a - e) <= REL * abs(e))) stop(sprintf("Guard failed: %s actual %.15g expected %.15g", name, a, e), call. = FALSE)

# ---- guards on the input table (before anything is tabulated) -----------------------------------------
sha_out <- system2("shasum", c("-a", "256", person_csv), stdout = TRUE)   # PORT:
if (!identical(strsplit(sha_out[1], "[[:space:]]+")[[1]][1], PERSON_SHA))   # PORT: stop if the wave 1 table changed
  stop("person_level_2026.csv SHA-256 differs from the registered 056f92b0...c539; rerun 06 and add a dated addendum", call. = FALSE)   # PORT:
pl <- fread(person_csv)   # PORT:
mt <- fread(totals_csv)   # PORT:
# Both arms: Marketplace and individual market (Marketplace + off-exchange) totals, millions of people.
guard("marketplace base", pl[, sum(mkt_base)] / 1e6, mt[arm == "base_current_law", marketplace])   # PORT:
guard("individual_market base", pl[, sum(mkt_base + off_base)] / 1e6, mt[arm == "base_current_law", individual_market])   # PORT:
guard("marketplace scen", pl[, sum(mkt_scen)] / 1e6, mt[arm == "scen_enhanced", marketplace])   # PORT:
guard("individual_market scen", pl[, sum(mkt_scen + off_scen)] / 1e6, mt[arm == "scen_enhanced", individual_market])   # PORT:
stopifnot(!anyNA(pl[, .(PH_SEQ, age, wgt, mkt_base, off_base, mkt_scen, off_scen)]))   # PORT: no missing household id, age, weight or mass
if (pl[, max(age)] >= 65) stop("person table has a modeled person aged 65 or older", call. = FALSE)   # PORT: v0.1.10 did stopifnot(max(age) <= 64)
na_fpl <- pl[is.na(fpl)]   # PORT: excluded at the cutoffs, as in v0.1.10; reported, not dropped from the household set
cat(sprintf("Rows with NA fpl: %d of %d; person weight %.4fM; base individual-market mass %.4fM; scen %.4fM (excluded at all cutoffs)\n",   # PORT:
            nrow(na_fpl), nrow(pl), na_fpl[, sum(wgt)] / 1e6, na_fpl[, sum(mkt_base + off_base)] / 1e6, na_fpl[, sum(mkt_scen + off_scen)] / 1e6))   # PORT:

# ---- person-level tabulation (one row per modeled person and side) ------------------------------------
# PORT: build tab from the wide person table; base = current law, scen = enhanced.
tab <- rbind(pl[, .(hh = PH_SEQ, age = age, fpl = fpl, mkt = mkt_base, off = off_base, side = "base")],   # PORT:
             pl[, .(hh = PH_SEQ, age = age, fpl = fpl, mkt = mkt_scen, off = off_scen, side = "scen")])   # PORT:
tab[, age_band := fcase(age <= 18, "a00_18", age <= 34, "a19_34", age <= 49, "a35_49", default = "a50_64")]
rm(pl, na_fpl); invisible(gc())   # PORT:

# ---- model_side.csv rows ------------------------------------------------------------------------------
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
# PORT: marketplace-only rows in the same schema, from the mkt column alone (A1 scen only; A2 net), as in v0.1.10's model_side.csv.
rows_mkt <- rbindlist(lapply(c(350, 400, 450), function(th) {   # PORT:
  x <- tab[!is.na(fpl) & fpl >= th, .(mkt = sum(mkt)), keyby = .(side, age_band)]   # PORT:
  w <- dcast(x, age_band ~ side, value.var = "mkt", fill = 0)   # PORT: columns base, scen
  w[, net := scen - base]   # PORT:
  lab <- paste0("ge", th, "_annual")   # PORT:
  rbind(   # PORT:
    data.table(kind = "A1_marketplace_only", fpl_def = lab, side = "scen", metric = "share_50_64_of_all_ages", value = w[age_band == "a50_64", scen] / w[, sum(scen)]),   # PORT:
    data.table(kind = "A1_marketplace_only", fpl_def = lab, side = "scen", metric = "people_m_all_ages", value = w[, sum(scen)] / 1e6),   # PORT:
    data.table(kind = "A2_marketplace_only", fpl_def = lab, side = "scen_minus_base", metric = paste0("net_people_m_", w$age_band), value = w$net / 1e6),   # PORT:
    data.table(kind = "A2_marketplace_only", fpl_def = lab, side = "scen_minus_base", metric = "net_people_m_all_ages", value = w[, sum(net)] / 1e6),   # PORT:
    data.table(kind = "A2_marketplace_only", fpl_def = lab, side = "scen_minus_base", metric = "share_50_64_of_net_change", value = w[age_band == "a50_64", net] / w[, sum(net)]))   # PORT:
}))   # PORT:
rows <- rbind(rows, rows_mkt)   # PORT:
rows[, units_rds_md5 := paste0("v0.2 wave1 person table sha256 ", PERSON_SHA, "; config 9ce8923c...d079")]   # PORT: provenance string (config hash abbreviated)
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)   # PORT:
fwrite(rows, side_csv)   # PORT: fresh file; the jackknife guard below reads it

# ---- jackknife (acs_model_jk.R lines 93-152, verbatim) -------------------------------------------------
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
print(rows[fpl_def == "ge400_annual", .(kind, fpl_def, side, metric, value = round(value, 4))], nrows = 200)   # PORT: model_side 400% rows
