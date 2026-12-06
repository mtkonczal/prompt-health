# =============================================================================
# 3b_crosswalk_CBO_CPS_incomes.R   (translates CBO's 3b_crosswalk_CBO_CPS_incomes.do)
#
# Diagnostic only (creates nothing used to form tax units). Splits every CPS
# income item into its source-code bins, totals them with person weights
# ($ millions), and cross-tabulates CBO income categories (rows) against CPS
# income items (columns). Also checks that every dollar of (adjusted) PTOTVAL
# lands in exactly one CBO category.
#
# Weighted totals: Stata's `collapse (sum) * [pw = pwt_mln]` returns
# sum(x * w), i.e. dollars x millions of persons / 10^6 ... = $ millions.
# Cells are rounded with Stata's round(x, 1).
# =============================================================================

CROSSWALK_COLS <- c("wsal_val", "semp_val", "frse_val", "trdint_val", "div_val", "rnt_val", "ann_val",
                    "dbtn_val", "oi_val", "pnsn_val", "srvs_val", "dsab_val", "ss_val", "uc_val", "vet_val",
                    "wc_val", "ssi_val", "fin_val", "csp_val", "ed_val", "paw_val", "rint_val")
CROSSWALK_ROWS <- c("wage", "selfemp", "frse_val", "interest", "dividends", "est_trust", "rental",
                    "annuity", "distrbns", "retirement", "SS", "UC", "VET", "WC", "SSI", "other",
                    "pvt_tfrs", "edn_assist", "pga", "retrmnt_intrst_buildup")

crosswalk_incomes <- function(d, cfg) {
  # ---- Step 0: verify CPS aggregates and recompute pothval -------------------
  st_assert(d$dbtn_val == d$dst_val1 + d$dst_val2, "3b: dbtn_val == dst_val1 + dst_val2")
  st_assert(d$dsab_val == d$dis_val1 + d$dis_val2, "3b: dsab_val == dis_val1 + dis_val2")
  st_assert(d$pnsn_val == d$pen_val1 + d$pen_val2, "3b: pnsn_val == pen_val1 + pen_val2")
  st_assert(d$int_val == d$rint_val1 + d$rint_val2 + d$trdint_val, "3b: int_val == rint + trdint")

  calc_pothval <- with(d, ann_val + div_val + trdint_val + dbtn_val + dsab_val + fin_val +
                         oi_val + pnsn_val + rnt_val + uc_val + csp_val + vet_val + wc_val +
                         ssi_val + ss_val + srvs_val + rint_val1 + rint_val2 + ed_val + paw_val)
  diff_pothval <- calc_pothval - d$pothval
  # CBO hard-codes two records with rounding error in pothval. The third
  # (tax year 2025, h_seq 41295: pothval = 1 with no components) is OUR
  # addition for the 2026 survey, which CBO has not run; same $1 kind of error.
  ignore_obs <- (cfg$year == 2022 & d$h_seq == 66541) | (cfg$year == 2024 & d$h_seq == 5042) |
                (cfg$year == 2025 & d$h_seq == 41295)
  if (any(diff_pothval != 0)) {
    diag_msg("  3b: pothval differs from its components for h_seq %s", paste(unique(d$h_seq[diff_pothval != 0]), collapse = ", "))
  }
  st_assert(diff_pothval[!ignore_obs] == 0, "3b: recomputed pothval == pothval")

  # Target: ptotval with the unedited survivor total replaced by its two components.
  adj_ptotval <- d$ptotval - d$srvs_val + d$sur_val1 + d$sur_val2
  total_adj_ptotval <- sum(adj_ptotval * d$pwt_mln)

  # ---- Step 1: split raw CPS items into narrow source bins --------------------
  w <- d$pwt_mln
  items <- list()
  for (x in 0:4)  items[[sprintf("s%d_ern_val", x)]]  <- d$ern_val * (d$ern_srce == x)
  for (x in 0:20) items[[sprintf("s%d_oi_val", x)]]   <- d$oi_val * (d$oi_off == x)
  for (x in 0:10) items[[sprintf("s%d_srvs_val", x)]] <- d$sur_val1 * (d$sur_sc1 == x) + d$sur_val2 * (d$sur_sc2 == x)
  for (x in 0:10) items[[sprintf("s%d_dsab_val", x)]] <- d$dis_val1 * (d$dis_sc1 == x) + d$dis_val2 * (d$dis_sc2 == x)
  for (x in 0:8)  items[[sprintf("s%d_pnsn_val", x)]] <- d$pen_val1 * (d$pen_sc1 == x) + d$pen_val2 * (d$pen_sc2 == x)
  for (x in 0:3)  items[[sprintf("s%d_paw_val", x)]]  <- d$paw_val * (d$paw_typ == x)
  for (v in c("ws_val", "frm_val", "se_val", "trdint_val", "div_val", "rnt_val", "ann_val", "dbtn_val",
              "vet_val", "ss_val", "ssi_val", "wc_val", "uc_val", "fin_val", "csp_val", "ed_val", "cap_val")) {
    items[[v]] <- d[[v]]
  }
  items[["rint_val"]]     <- d$rint_val1 + d$rint_val2
  items[["dbtn_yng_val"]] <- d$dst_val1_yng + d$dst_val2_yng   # distributions to persons 57 and younger

  # collapse (sum) [pw = pwt_mln] -> national totals in $ millions, long format
  long <- data.table::data.table(inctype = names(items),
                                 inc_mln = vapply(items, function(v) sum(v * w), numeric(1)))

  # ---- Step 2: narrow item -> CPS published aggregate ------------------------
  long[, CPS := inctype]
  long[inctype %in% c("s1_ern_val", "ws_val"), CPS := "wsal_val"]
  long[inctype %in% c("s2_ern_val", "se_val"), CPS := "semp_val"]
  long[inctype %in% c("s3_ern_val", "frm_val"), CPS := "frse_val"]
  long[grepl("^s[0-9]+_oi_val$", inctype),   CPS := "oi_val"]
  long[grepl("^s[0-9]+_srvs_val$", inctype), CPS := "srvs_val"]
  long[grepl("^s[0-9]+_dsab_val$", inctype), CPS := "dsab_val"]
  long[grepl("^s[0-9]+_pnsn_val$", inctype), CPS := "pnsn_val"]
  long[grepl("^s[0-9]+_paw_val$", inctype),  CPS := "paw_val"]

  # ---- Step 3: narrow item -> CBO category (same order of replaces as CBO) ---
  long[, CBO := ""]
  m <- function(types, cat) long[inctype %in% types, CBO := cat]
  m(c("s1_ern_val", "s4_ern_val", "ws_val", "s15_oi_val", "s16_oi_val"), "wage")
  m(c("s2_ern_val", "s3_ern_val", "se_val", "frm_val", "s17_oi_val", "s18_oi_val"), "selfemp")
  m(c("trdint_val", "s5_oi_val"), "interest")
  m(c("div_val", "s6_oi_val"), "dividends")
  m(c("rnt_val", "s7_oi_val"), "rental")
  m(c("s8_oi_val", "s8_srvs_val"), "est_trust")
  m(c("ann_val", "s13_oi_val", "s9_srvs_val"), "annuity")
  m("dbtn_val", "distrbns")
  m(c("s0_pnsn_val", "s1_pnsn_val", "s2_pnsn_val", "s8_pnsn_val"), "pvt_retrmnt")
  m(c("s1_srvs_val", "s10_srvs_val", "s2_dsab_val", "s2_oi_val"), "pvt_retrmnt")
  m(c("s3_pnsn_val", "s2_srvs_val", "s3_dsab_val"), "fed_retrmnt")
  m(c("s6_pnsn_val", "s3_srvs_val", "s4_dsab_val"), "miltry_retrmnt")
  m(c("s4_pnsn_val", "s5_pnsn_val", "s4_srvs_val", "s5_dsab_val"), "stateloc_retrmnt")
  m(c("s7_pnsn_val", "s5_srvs_val", "s6_dsab_val"), "RR_retrmnt")
  m(c("ss_val", "s1_oi_val"), "SS")
  m("ssi_val", "SSI")
  m("wc_val", "WC")
  m(c("s1_dsab_val", "s7_dsab_val", "s8_dsab_val", "s9_dsab_val", "s10_dsab_val"), "WC")
  m(c("s6_srvs_val", "s7_srvs_val", "s9_oi_val", "s10_oi_val"), "WC")
  m("uc_val", "UC")
  m(c("s11_oi_val", "s12_oi_val", "s9_dsab_val"), "UC")   # s9_dsab_val ends in UC (later replace wins)
  m("vet_val", "VET")
  m(c("csp_val", "fin_val", "s20_oi_val"), "pvt_tfrs")
  m(c("s1_paw_val", "s3_oi_val"), "pga")
  m(c("s2_paw_val", "s0_paw_val", "s4_oi_val"), "pga")
  m("s3_paw_val", "pga")
  m("ed_val", "edn_assist")
  m(c("s14_oi_val", "s19_oi_val"), "other")
  m("rint_val", "retrmnt_intrst_buildup")
  m("dbtn_yng_val", "early_dstrbn")
  m("cap_val", "capital_gains")

  long <- long[inc_mln != 0]
  st_assert(long$CBO != "", "3b: every nonzero CPS income item maps to a CBO category")

  # ---- Step 4: cross-tab --------------------------------------------------------
  long[grepl("retrmnt", CBO) & CBO != "retrmnt_intrst_buildup", CBO := "retirement"]
  cell <- long[, list(inc_mln = sum(inc_mln)), by = list(CBO, CPS)]
  cell <- cell[!CBO %in% c("capital_gains", "early_dstrbn")]
  cell <- cell[!CPS %in% c("cap_val", "dbtn_yng_val")]
  wide <- data.table::dcast(cell, CBO ~ CPS, value.var = "inc_mln")
  extra <- setdiff(names(wide), c("CBO", CROSSWALK_COLS))
  if (length(extra) > 0) diag_msg("  3b: NOTE extra crosswalk columns (nonzero unexpected items): %s", paste(extra, collapse = ", "))
  for (v in setdiff(CROSSWALK_COLS, names(wide))) data.table::set(wide, j = v, value = NA_real_)
  wide[, seq := match(CBO, CROSSWALK_ROWS)]
  data.table::setorder(wide, seq, na.last = TRUE)
  data.table::setcolorder(wide, c("seq", "CBO", CROSSWALK_COLS, extra))
  data.table::setnames(wide, "CBO", "CBO_x_CPS")

  # ---- Step 5: all assigned income sums to adjusted ptotval -----------------
  total_assigned <- sum(as.matrix(wide[, c(CROSSWALK_COLS, extra), with = FALSE]), na.rm = TRUE)
  diag_msg("  3b: weighted adj. ptotval = %.1f, assigned in crosswalk = %.1f ($ millions)",
           total_adj_ptotval, total_assigned)
  st_assert(abs(total_adj_ptotval - total_assigned) <= 1, "3b: crosswalk total == adjusted ptotval total")

  out <- data.table::copy(wide)
  for (v in CROSSWALK_COLS) data.table::set(out, j = v, value = st_round(out[[v]], 1))
  out[, seq := NULL]
  out[]
}
