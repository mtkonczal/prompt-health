# =============================================================================
# p4_t2b_anchors.R   (NewPath Phase 4, T2b). ANALYSIS ONLY, nothing is refit (D28).
# Expectations were committed first: choice_model/output/p4_t2b_expectations.md.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t2b_anchors.R <flat|size_mean|size_bins>
#
# Session 14 config (config/s14.R) with esi_contrib_mode = <mode>; everything else unchanged.
# Reports: (1) the contribution and firewall counts the mode produces (mean worker and employer dollars, share of offers affordable);
# (2) R0; (3) the Session 14 anchors: 60437 permanent enhanced credits (kappa = prm$offer_kappa) and S.3385 temporary
# (kappa = prm$offer_kappa_temp): insured, employer, marketplace, Medicaid, outside, premiums, offers lost.
# Writes choice_model/output/p4_t2b_anchors_<mode>_<date>.csv.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(trailingOnly = TRUE); mode <- if (length(args)) args[1] else stop("give the mode: flat, size_mean or size_bins")
mix <- Sys.getenv("HISIM_OFFER_MIX", "own_cell")   # Phase 4 T2c: own_cell | firm_avg | size_state
mixtag <- paste0(if (mix == "own_cell") "" else paste0("_mix_", mix), if (identical(Sys.getenv("HISIM_OFFER_TWO_WAY"), "1")) paste0("_twoway", if (Sys.getenv("HISIM_OFFER_GAIN_SCALE", "1") != "1") paste0("_scale", Sys.getenv("HISIM_OFFER_GAIN_SCALE")) else "", if (Sys.getenv("HISIM_OFFER_GAIN_DW", "holders") != "holders") paste0("_dw_", Sys.getenv("HISIM_OFFER_GAIN_DW")) else "") else "")
pt <- length(args) >= 2 && args[2] == "pt"   # Phase 4 T2a: optional second argument "pt" = esi_passthrough TRUE
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), esi_contrib_mode = mode, esi_passthrough = pt, esi_passthrough_reporters = !(length(args) >= 3 && args[3] == "norep"), offer_mix = mix, offer_two_way = identical(Sys.getenv("HISIM_OFFER_TWO_WAY"), "1"), offer_gain_scale = as.numeric(Sys.getenv("HISIM_OFFER_GAIN_SCALE", "1")), offer_gain_dw = Sys.getenv("HISIM_OFFER_GAIN_DW", "holders")); sch <- applicable_pct_schedules()
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
stamp <- format(Sys.time(), "%Y-%m-%d"); t0 <- Sys.time()
p <- readRDS(cm_base_file_from_env(root)); plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
if (pt) {   # T2a: reviewer item 3 (decisions log): Medicaid-eligible holders whose projected FPL crosses 138% after the wage gain (eligibility is NOT recomputed)
  d <- S$d; w <- cm_esi_pt_singles_w(d, prm); pls <- poverty_line(d$tax_unit_size, d$GESTFIPS, prm$pov_scale, prm$pov_guideline_year)
  cs <- d$elig_mcd %in% TRUE & w > 0 & d$fpl_proj < 138 & d$fpl_proj + 100 * w / pls >= 138
  hu0 <- F$fam$hiu; dw <- cm_esi_pt_hiu_w(F$fam, prm, 1) + cm_esi_pt_hiu_w(F$fam, prm, 2); plf <- poverty_line(hu0$tax_unit_size, hu0$GESTFIPS, prm$pov_scale, prm$pov_guideline_year)
  cf <- hu0$n_pub > 0 & dw > 0 & hu0$fpl_proj < 138 & hu0$fpl_proj + 100 * dw / plf >= 138
  mm <- F$fam$mem; exp_ad <- if (all(c("pe_medicaid_eligible", "pe_medicaid_category") %in% names(mm))) mm$pe_medicaid_eligible %in% TRUE & mm$pe_medicaid_category %in% "ADULT" else rep(NA, nrow(mm))
  cat(sprintf("T2a Medicaid-crossing check (eligibility NOT recomputed; reviewer threshold about 50,000): singles %.0f weighted persons; family HIUs with a public-coverage member that cross 138%%: %.0f expansion-adult members (all members %.0f)\n",
              sum(d$wgt[cs]), sum(mm$wgt[cf[mm$h] & exp_ad %in% TRUE]), sum(hu0$W[cf])))
  rp <- sum(d$wgt[w > 0 & d$ptc_reporter %in% TRUE]) + sum(hu0$W[dw > 0 & hu0$ptc_reporter %in% TRUE])
  cat(sprintf("T2a: weighted persons with w > 0 and ptc_reporter TRUE (reviewer: should be tiny): %.0f\n", rp))
}
say("mode %s: setup and base done (%.1f min); R0 %.4f", mode, as.numeric(difftime(Sys.time(), t0, units = "mins")), b$R)

# ---- (1) contributions and firewall -----------------------------------------------------------------------------------------
d <- S$d; hu <- F$fam$hiu
wm <- function(x, w) sum(x * w) / sum(w)
hs <- d[elig_esi == TRUE]
fw <- list(
  singles_offer_holders_M = sum(hs$wgt) / 1e6,
  singles_mean_ee = wm(if (cm_esi_is_flat(prm)) rep(prm$esi_ee_contrib_single, nrow(hs)) else hs$esi_ee_s, hs$wgt),
  singles_affordable_pct = 100 * wm(hs$affordable_esi, hs$wgt),
  singles_ptc_base_elig_with_offer_pct = 100 * wm(hs$ptc_base_elig, hs$wgt))
hf <- hu[offer1 == TRUE | offer2 == TRUE]
fw <- c(fw, list(
  family_hius_with_offer_M_persons = sum(hf$W) / 1e6,
  family_affordable_pct = 100 * wm(hf$affordable_family, hf$W),
  family_ptc_base_elig_with_offer_pct = 100 * wm(hf$ptc_base_elig, hf$W)))
if (!cm_esi_is_flat(prm)) {
  chk <- max(abs(c(hs$esi_tot_s - hs$esi_ee_s - hs$esi_er_s, hu$esi_tot_f1 - hu$esi_ee_f1 - hu$esi_er_f1, hu$esi_tot_f2 - hu$esi_ee_f2 - hu$esi_er_f2)))
  stopifnot(chk < 1e-6)
  fw <- c(fw, list(singles_mean_er = wm(hs$esi_er_s, hs$wgt), singles_mean_tot = wm(hs$esi_tot_s, hs$wgt),
                   family_offer1_mean_ee_famtier = wm(hu$esi_ee_f1[hu$offer1], hu$W[hu$offer1]),
                   family_offer1_mean_er_famtier = wm(hu$esi_er_f1[hu$offer1], hu$W[hu$offer1])))
}
fw <- as.data.table(fw); print(round(t(fw), 3)); say("firewall counts done")

# ---- (2)-(3) anchors ---------------------------------------------------------------------------------------------------------
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
gain <- if (isTRUE(prm$offer_two_way)) { say("building the full-offer universe (T2d)..."); { g0 <- eo_gain_universe(S, F, p, prm, plans); g0$base <- list(S = g0$S, F = g0$F, V0 = g0$V0, nh = g0$nh); g0 } } else NULL
# T2c (reviewer C3): weighted share of holders whose base offer rate P0 sits at the 0.02 or 0.98 clamp
cat(sprintf("offer_mix %s: holders with P0 clamped: at 0.02 %.1f%%, at 0.98 %.1f%% (weighted)\n", mix, 100 * sum(h$wgt[h$P0 <= 0.02 + 1e-12]) / sum(h$wgt), 100 * sum(h$wgt[h$P0 >= 0.98 - 1e-12]) / sum(h$wgt)))
# T2c: how many holders sit at each pooling level of offer_mix, and the number of cells (a fallback share above about 25% would mean the cell-size rule does the work)
cdepth <- lengths(strsplit(h$cell, "|", fixed = TRUE)); cdepth[h$cell == "all"] <- 0L
cat(sprintf("offer_mix %s: %d cells over %d holders (%.1fM workers); weighted holder share by number of cell keys: %s\n", mix, uniqueN(h$cell), nrow(h), sum(h$wgt) / 1e6,
            paste(sprintf("%d keys %.1f%%", sort(unique(cdepth), decreasing = TRUE), sapply(sort(unique(cdepth), decreasing = TRUE), function(k) 100 * sum(h$wgt[cdepth == k]) / sum(h$wgt))), collapse = ", ")))
tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])   # millions
run_kappa <- function(label, kappa) {
  t2 <- Sys.time()
  e <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, kappa, V0 = V0, h = h, passes = 2, base = b, gain = gain)
  out <- data.table(mode = mode, passthrough = pt, offer_mix = mix, scenario = label, R0 = b$R, kappa = kappa, premium_pct = 100 * (e$phi - 1),
                    employer = tot(e, "ESI") - tot(b, "ESI"), marketplace = tot(e, "MKT") - tot(b, "MKT"),
                    medicaid = tot(e, "MCD") - tot(b, "MCD"), outside = tot(e, "OFF") - tot(b, "OFF"),
                    insured = -(tot(e, "UN") - tot(b, "UN")), offers_lost_m = e$passes[.N, offers_lost_m], gained_m = if ("gained_m" %in% names(e$passes)) e$passes[.N, gained_m] else 0, two_way = isTRUE(prm$offer_two_way),
                    holders_m = e$passes[.N, holders_m], mean_dW = e$passes[.N, mean_dW],
                    seconds = as.numeric(difftime(Sys.time(), t2, units = "secs")))
  say("%s kappa %.3g: employer %+.2fM, marketplace %+.2fM, Medicaid %+.2fM, outside %+.2fM, insured %+.2fM, premiums %+.2f%%, offers lost %.3fM, gained %.3fM",
      label, kappa, out$employer, out$marketplace, out$medicaid, out$outside, out$insured, out$premium_pct, out$offers_lost_m, out$gained_m)
  out
}
res <- rbindlist(list(run_kappa("60437_permanent", prm$offer_kappa), run_kappa("S3385_temporary", prm$offer_kappa_temp)))
res <- cbind(res, fw[rep(1, nrow(res))])
print(res)
fwrite(res, file.path(root, sprintf("choice_model/output/p4_t2b_anchors_%s%s%s_%s.csv", mode, if (pt) (if (length(args) >= 3 && args[3] == "norep") "_pt_norep" else "_pt") else "", mixtag, stamp)))
say("done in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
