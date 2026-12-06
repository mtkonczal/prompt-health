# =============================================================================
# projection_report.R
# Tables for the projection years (session 12): baseline path vs CBO's
# February 2026 baseline (under 65, changes since 2026), and S. 3385 and the
# permanent extension by year vs CBO's published paths.
#
#   Rscript choice_model/analysis/projection_report.R <projection csv> [<projection csv> ...]
# Reads the long CSVs written by run_projection.R (any mix of modes and
# years); writes choice_model/output/projection_report_*.csv and prints
# markdown tables.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
source(file.path(root, "choice_model/R/13_projection.R"))
files <- commandArgs(trailingOnly = TRUE)
stopifnot(length(files) >= 1)
x <- unique(rbindlist(lapply(files, fread)), by = c("year", "mode", "scenario", "measure"))
# NewPath Phase 1: the headline credit outlay is the COMPLETE one (ptc_full_*, proj_ptc_full()). Older files carry only the
# own-marketplace-alternatives figure under ptc_outlay_nominal_b / d_ptc_nominal_b (excludes SM1/SM2 and offer-dropped states).
x[measure == "ptc_outlay_nominal_b", measure := "ptc_ownmkt_only_outlay_nominal_b"]
x[measure == "d_ptc_nominal_b", measure := "d_ptc_ownmkt_only_nominal_b"]
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
md <- function(d, digits = 2) {
  d <- copy(d)
  num <- names(d)[vapply(d, is.numeric, TRUE)]
  d[, (num) := lapply(.SD, function(z) formatC(z, format = "f", digits = digits)), .SDcols = num]
  cat(paste0("| ", paste(names(d), collapse = " | "), " |\n|", paste(rep("---", ncol(d)), collapse = "|"), "|\n"))
  for (i in seq_len(nrow(d))) cat(paste0("| ", paste(unlist(d[i]), collapse = " | "), " |\n"))
  cat("\n")
}

# ---- 1. Baseline path vs CBO (changes since 2026, under 65, millions) ----------------------------
cbo <- proj_cbo_baseline(file.path(root, "targets/coverage_targets_long.csv"))
cl <- melt(cbo, id.vars = "year", variable.name = "group", value.name = "cbo")
cl[, cbo_d := cbo - cbo[year == 2026], by = group]
bl <- x[scenario == "baseline" & grepl("^level_", measure), .(year, mode, group = sub("level_", "", measure), model = value)]
bl[, model_d := model - model[year == 2026], by = .(mode, group)]
v <- merge(bl, cl, by = c("year", "group"))
v[, gap_d := model_d - cbo_d]
fwrite(v, file.path(root, sprintf("choice_model/output/projection_report_baseline_%s.csv", stamp)))
for (m in unique(v$mode)) {
  cat(sprintf("\n### Baseline, mode %s: change since 2026, model vs CBO (under 65, millions)\n\n", m))
  w <- dcast(v[mode == m], year ~ group, value.var = c("model_d", "cbo_d"))
  setcolorder(w, c("year", as.vector(t(outer(c("model_d_", "cbo_d_"), c("UN", "MCD", "MKT", "ESI", "OFF"), paste0)))))
  md(w)
}
ex <- x[scenario == "baseline" & measure %in% c("bench_factor", "R", "ptc_full_outlay_nominal_b", "ptc_ownmkt_only_outlay_nominal_b", "pop_u65", "align_MCD", "align_MKT",
                                                  "idx_r", "idx_k", "idx_a")]
ew <- dcast(ex, mode + year ~ measure, value.var = "value")
pop <- proj_pop_ratios(root)$u65
ew <- merge(ew, pop, by = "year", all.x = TRUE)
cat("\n### Baseline extras (premium factor relative to 2026 premiums x r_t; PTC outlays nominal $B; ptc_full = complete outlay, ptc_ownmkt_only = own-marketplace alternatives only)\n\n"); md(ew, 3)

# ---- 2. Policy paths vs CBO --------------------------------------------------------------------
cbo_s3385 <- data.table(year = 2026:2029, cbo_insured = c(0.4, 3.0, 4.0, 1.1), cbo_bench_pct = c(0, -5.7, -9.0, -3.3))
cbo_perm <- data.table(year = 2026:2035, cbo_insured = c(2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8))   # 61734 Table 2
pm <- c("d_insured", "d_marketplace", "d_medicaid", "d_outside", "d_employer", "bench_pct", "d_ptc_full_nominal_b", "d_ptc_ownmkt_only_nominal_b", "offers_lost_m")
pp <- dcast(x[scenario != "baseline" & measure %in% pm], mode + scenario + year ~ measure, value.var = "value")
for (cc in setdiff(pm, names(pp))) pp[, (cc) := NA_real_]   # older files lack the ptc_full columns
fwrite(pp, file.path(root, sprintf("choice_model/output/projection_report_policies_%s.csv", stamp)))
for (m in unique(pp$mode)) {
  s <- merge(pp[mode == m & scenario == "s3385_offers", !c("mode", "scenario")], cbo_s3385, by = "year", all = TRUE)
  if (nrow(s[!is.na(d_insured)])) {
    s[year >= 2029 & is.na(d_insured), `:=`(d_insured = 0, bench_pct = 0)]
    cat(sprintf("\n### S. 3385 (temporary kappa), mode %s, vs CBO\n\n", m)); md(s[, .(year, d_insured, cbo_insured, bench_pct, cbo_bench_pct, d_marketplace, d_medicaid, d_outside, d_employer, d_ptc_full_nominal_b, d_ptc_ownmkt_only_nominal_b)])
  }
  for (sc in c("perm_offers", "perm_hh")) {
    q <- merge(pp[mode == m & scenario == sc, !c("mode", "scenario")], cbo_perm, by = "year", all.x = TRUE)
    if (!nrow(q)) next
    cat(sprintf("\n### Permanent extension (%s), mode %s, vs CBO 61734\n\n", sc, m))
    md(q[, .(year, d_insured, cbo_insured, bench_pct, d_marketplace, d_medicaid, d_outside, d_employer, d_ptc_full_nominal_b, d_ptc_ownmkt_only_nominal_b)])
    cat(sprintf("Average 2026-2035: insured %+.2f (CBO %+.2f); benchmark %+.2f%% (CBO 61734 -7.6%%); 2027-2035: %+.2f%% (CBO about -8.2%%)\n",
                q[year <= 2035, mean(d_insured)], mean(cbo_perm$cbo_insured), q[year <= 2035, mean(bench_pct)], q[year %in% 2027:2035, mean(bench_pct)]))
  }
}
cat("\nWrote choice_model/output/projection_report_*_", stamp, ".csv\n", sep = "")
