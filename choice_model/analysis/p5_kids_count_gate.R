# P5 kids COUNT GATE: describe() of p5_kids_all() under the default arm and the lpr_bar = "keep" arm. Counts only; no score_policy, no coverage outcome.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_kids_count_gate.R
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
cat("person file:", bf, "\n"); p <- readRDS(bf)
arms <- list(default_override = p5_kids_all(), lpr_bar_keep = p5_kids_all(lpr_bar = "keep"))
out <- lapply(arms, function(m) p3_switch_describe(m, p))
for (nm in names(out)) { cat("\n==================== ARM:", nm, "====================\n"); d <- out[[nm]]
  for (k in setdiff(names(d), c("by_state_band", "by_state_m", "note"))) { cat(k, ": "); print(d[[k]]) }
  cat("by_state_m (persons, millions), descending:\n"); print(round(sort(d$by_state_m, decreasing = TRUE), 3))
  cat("by_state_band (persons_m), top 30 by size:\n"); sb <- d$by_state_band; print(utils::head(sb[order(-sb$persons_m), ], 30), row.names = FALSE)
  cat("note:", d$note, "\n") }

# ---- Addendum (counts only): finer FPL bands and the below-200% newly eligible, per arm. Computed here from pe_aca_magi_fpl_pct; p2_band is unchanged.
wm <- function(x, w) sum(w[x]) / 1e6
extra <- list()
for (nm in names(arms)) {
  po <- arms[[nm]](data.table::copy(p))
  flip <- (po$medicaid_chip_elig_hisim %in% TRUE) & !(p$medicaid_chip_elig_hisim %in% TRUE)
  stopifnot(sum(flip) == out[[nm]]$affected_rows)                      # same set as describe()
  w <- p$wgt; fpl <- p$pe_aca_magi_fpl_pct; hc <- p5_held_constant(p)
  cat("\n==================== ADDENDUM, ARM:", nm, "====================\n")
  # (1) finer bands for newly eligible children (NA FPL is its own row; nothing is dropped)
  br <- c(-Inf, 200, 250, 300, 400, 600, Inf); lab <- c("<200", "200-250", "250-300", "300-400", "400-600", "600+")
  fb <- as.character(cut(fpl, br, labels = lab, right = FALSE)); fb[is.na(fb)] <- "NA_fpl"
  fine <- data.frame(band = c(lab, "NA_fpl"))
  fine$rows <- vapply(fine$band, function(b) sum(flip & fb == b), numeric(1))
  fine$persons_m <- vapply(fine$band, function(b) wm(flip & fb == b, w), numeric(1))
  fine$held_constant_m <- vapply(fine$band, function(b) wm(flip & fb == b & hc, w), numeric(1))
  fine <- rbind(fine, data.frame(band = "TOTAL", rows = sum(fine$rows), persons_m = sum(fine$persons_m), held_constant_m = sum(fine$held_constant_m)))
  cat("newly eligible children by FPL band (pe_aca_magi_fpl_pct, annual MAGI; lower bound closed):\n"); print(fine, row.names = FALSE)
  if ("pe_medicaid_income_level" %in% names(p)) {
    ml <- p$pe_medicaid_income_level
    mbr <- c(-Inf, 1.38, 2, 2.5, 3, 4, 6, Inf); mlab <- c("<=1.38", "1.38-2", "2-2.5", "2.5-3", "3-4", "4-6", ">6")
    mb2 <- as.character(cut(ml, mbr, labels = mlab, right = TRUE)); mb2[is.na(mb2)] <- "NA_level"
    mfine <- data.frame(band = c(mlab, "NA_level"))
    mfine$rows <- vapply(mfine$band, function(b) sum(flip & mb2 == b), numeric(1))
    mfine$persons_m <- vapply(mfine$band, function(b) wm(flip & mb2 == b, w), numeric(1))
    cat("\nSAME newly eligible children by pe_medicaid_income_level (ratio to FPL; compare with the ACA-band table above):\n"); print(mfine, row.names = FALSE)
    cat("\ncross: ACA band (rows) x Medicaid-income band (columns), persons_m:\n"); print(round(tapply(w[flip] / 1e6, list(ACA = fb[flip], MCDinc = mb2[flip]), sum), 3))
    extra[[nm]]$medicaid_income_bands <- mfine
  } else cat("\npe_medicaid_income_level: not found in the person table\n")
  # (2) why were the below-200% newly eligible rules-ineligible? marginal tables on state, immigration status, medicaid category, age
  lo <- flip & !is.na(fpl) & fpl < 200
  cat("\nLABEL: the below-200% group is UNEXPLAINED; likely income-unit mismatch (tax-unit ACA MAGI vs Medicaid household income) until the tables below show otherwise.\n")
  cat(sprintf("\nnewly eligible below 200%% FPL: %d rows, %.3fM persons (%.3fM of them held constant)\n", sum(lo), wm(lo, w), wm(lo & hc, w)))
  tab <- function(key, label) {
    k <- as.character(key[lo]); k[is.na(k)] <- "NA"
    x <- data.frame(k = names(tapply(w[lo], k, sum)), rows = as.numeric(tapply(rep(1, sum(lo)), k, sum)), persons_m = as.numeric(tapply(w[lo], k, sum)) / 1e6)
    x <- x[order(-x$persons_m), ]; names(x)[1] <- label; cat("\nby", label, ":\n"); print(utils::head(x, 25), row.names = FALSE); invisible(x)
  }
  if (any(lo)) {
    st_name <- names(p3_state_fips())[match(p$GESTFIPS, p3_state_fips())]
    tab(st_name, "state")
    tab(p$pe_immigration_status, "pe_immigration_status")
    if ("pe_medicaid_category" %in% names(p)) tab(p$pe_medicaid_category, "pe_medicaid_category") else cat("\npe_medicaid_category: not found in the person table\n")
    if ("pe_medicaid_eligible" %in% names(p)) tab(p$pe_medicaid_eligible, "pe_medicaid_eligible") else cat("\npe_medicaid_eligible: not found in the person table\n")
    tab(cut(p$A_AGE, c(-Inf, 5, 17, Inf), labels = c("0-5", "6-17", "18")), "age_band (0-5 / 6-17 / 18)")
    if ("tax_unit_role" %in% names(p)) tab(p$tax_unit_role, "tax_unit_role") else cat("\ntax_unit_role: not found in the person table\n")
    if ("pe_medicaid_income_level" %in% names(p)) {
      ml <- p$pe_medicaid_income_level                                  # ratio to FPL (1.38 = 138%), PolicyEngine Medicaid household income
      mb <- cut(ml, c(-Inf, 1.38, 2.0, Inf), labels = c("<=1.38", "1.38-2.0", ">2.0"), right = TRUE)
      tab(mb, "pe_medicaid_income_level (vs 1.38 / 2.0)")
      tab(cut(ml, c(-Inf, 0.5, 1, 1.38, 2, Inf), labels = c("<0.5", "0.5-1", "1-1.38", "1.38-2", ">2"), right = TRUE), "pe_medicaid_income_level, finer")
      tab(paste("ACA<200 &", as.character(mb)), "ACA band x Medicaid-income band (all rows here have ACA FPL < 200)")
    } else cat("\npe_medicaid_income_level: not found in the person table\n")
    cat("\nstate Medicaid/CHIP income limit by state: not found as a column in the person table (not tabulated)\n")
    tab(p$A_AGE, "single_year_age")
    tab(paste(p$pe_immigration_status, if ("pe_medicaid_category" %in% names(p)) p$pe_medicaid_category else "NA_cat", sep = " | "), "status | category")
  }
  extra[[nm]] <- c(extra[[nm]], list(fine_bands = fine, n_below200_rows = sum(lo), below200_m = wm(lo, w)))
}
out$addendum <- extra
saveRDS(out, "choice_model/output/p5_kids_count_gate_2026-11-29.rds")
