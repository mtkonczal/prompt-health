# =============================================================================
# 19_displaced_income.R   (NewPath Phase 4, T3a; decisions choice_model/output/p4_t3a_decisions.md, design p4_design.md section 4 T3a incl. [R5])
# Projected income for DISPLACED Medicaid enrollees at 50-100% FPL, as a labeled scenario option (default "none": nothing here runs). A displaced
# enrollee (Medicaid/CHIP-eligible in the base, not in the scenario) has no CMS projected income (fpl_proj_mkt NA), so fpl_proj = annual FPL < 100 and the
# premium credit is zero. Two non-invented rules ([R5]); setting fpl_proj to max(fpl, 100%) is NOT done:
#   "cps_runrate"  FULL-YEAR RUN-RATE (an upper-direction imputation for seasonal or intermittent workers, not a floor): part-year workers' annualized run-rate earnings PEARNVAL x 52 / WKSWORK for WKSWORK 1 to 51; the tax unit's uplift
#                  (sum over members, never negative) is added to its income: projected FPL = FPL + 100 x uplift / poverty line.
#   "donor_map"    UPPER BOUND (the donors are marketplace ENROLLEES whose fpl_proj_mkt is a quantile map of annual FPL onto the CMS enrollee distribution, nearly all at or
#                  above 100%): for displaced EMPLOYED persons, ONE draw per tax unit (fixed seed) from the weighted distribution of fpl_proj_mkt among donors in NON-expansion states
#                  (eo_sgrp), employed, in the same annual FPL band.
# Applied in the scenario person file after the elig_modifier, to displaced persons whose annual FPL is in [band[1], band[2]) and whose fpl_proj_mkt is NA.
# The person gets fpl_proj_mkt (so project_ptc_income() reads it) and mkt_sub_adj = FALSE (NOT a credit "reporter"; NA would make ptc_reporter NA).
# Returns the table (modified in place) with attribute "t3a": counts for the runner and the tests.
# =============================================================================
cm_displaced_income <- function(p, base_hisim, rule, prm, band = c(50, 100), seed = 20261129L) {
  if (identical(rule, "none")) return(p)
  if (!rule %in% c("cps_runrate", "donor_map")) stop("displaced_income must be none, cps_runrate or donor_map.", call. = FALSE)
  if (length(band) != 2 || !all(is.finite(band)) || band[1] >= band[2]) stop("displaced_band must be c(lo, hi) with lo < hi.", call. = FALSE)
  if (!all(c("fpl_proj_mkt", "mkt_sub_adj", "PEARNVAL", "WKSWORK", "WSAL_VAL", "taxunit_ID", "PH_SEQ", "tax_unit_size", "GESTFIPS", "pe_aca_magi_fpl_pct") %in% names(p)))
    stop("cm_displaced_income: the person file lacks required columns.", call. = FALSE)
  fpl <- p$pe_aca_magi_fpl_pct
  disp <- base_hisim %in% TRUE & !(p$medicaid_chip_elig_hisim %in% TRUE) & is.na(p$fpl_proj_mkt)
  tuk <- paste(p$PH_SEQ, p$taxunit_ID)   # taxunit_ID alone repeats across households (14 values); (PH_SEQ, taxunit_ID) is the tax unit (verified in the tests)
  # Precedence guard (reviewer C2): a tax unit or HIU in which ANYONE already has a real (CMS) projected income keeps it; build_families() takes the first non-NA member's value.
  has_real <- tuk %in% tuk[!is.na(p$fpl_proj_mkt)] | p$hiu_id %in% p$hiu_id[!is.na(p$fpl_proj_mkt)]
  inband0 <- disp & fpl >= band[1] & fpl < band[2]
  inband <- inband0 & !has_real
  employed <- (p$PEARNVAL > 0) | (p$WSAL_VAL > 0)
  employed[is.na(employed)] <- FALSE
  new <- rep(NA_real_, nrow(p))
  if (rule == "cps_runrate") {
    part <- p$PEARNVAL > 0 & p$WKSWORK >= 1 & p$WKSWORK <= 51; part[is.na(part)] <- FALSE
    upl <- ifelse(part, p$PEARNVAL * 52 / p$WKSWORK - p$PEARNVAL, 0)
    s <- rowsum(upl, tuk); upl_tu <- s[match(tuk, rownames(s)), 1]
    pl <- poverty_line(p$tax_unit_size, p$GESTFIPS, prm$pov_scale, prm$pov_guideline_year)
    ok <- inband & upl_tu > 0
    new[ok] <- fpl[ok] + 100 * upl_tu[ok] / pl[ok]
  } else {
    donor <- !is.na(p$fpl_proj_mkt) & eo_sgrp(p$GESTFIPS) == "nonexp" & employed & fpl >= band[1] & fpl < band[2]
    # ONE draw per tax unit (projected income is a unit attribute), given to every displaced in-band member of units with at least one employed displaced in-band member
    ukeys <- unique(tuk[inband & employed])
    dw <- p$wgt[donor]; dv <- p$fpl_proj_mkt[donor]
    dstat <- list(n_donor_rows = sum(donor), donor_share_ge100 = if (any(donor)) sum(dw[dv >= 100]) / sum(dw) else NA_real_, donor_kish_n = if (any(donor)) sum(dw)^2 / sum(dw^2) else NA_real_)
    if (any(donor) && length(ukeys)) {
      old <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
      set.seed(as.integer(seed))
      draw <- dv[sample.int(length(dv), length(ukeys), replace = TRUE, prob = dw)]
      if (is.null(old)) rm(".Random.seed", envir = globalenv()) else assign(".Random.seed", old, envir = globalenv())
      rec <- inband & tuk %in% ukeys
      new[rec] <- draw[match(tuk[rec], ukeys)]
    }
  }
  ix <- which(!is.na(new))
  data.table::set(p, i = ix, j = "fpl_proj_mkt", value = new[ix]); data.table::set(p, i = ix, j = "mkt_sub_adj", value = FALSE)
  attr(p, "t3a") <- c(if (rule == "donor_map") dstat, list(rule = rule, band = band, n_displaced_band0 = sum(inband0), n_skipped_real_income = sum(inband0 & has_real), n_displaced_band = sum(inband), w_displaced_band_m = sum(p$wgt[inband]) / 1e6,
                         n_imputed = length(ix), w_imputed_m = sum(p$wgt[ix]) / 1e6, w_imputed_ge100_m = sum(p$wgt[ix][new[ix] >= 100]) / 1e6,
                         mean_fpl_imputed = if (length(ix)) stats::weighted.mean(new[ix], p$wgt[ix]) else NA_real_, rows = ix))
  p
}
