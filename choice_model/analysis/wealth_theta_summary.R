# =============================================================================
# wealth_theta_summary.R
# Session 10 (2026-11-26): collect the fit_joint.R runs of the wealth-based
# uninsured cost (HISIM_UN_WEALTH=1) and compare each theta(w) profile with
# the flat-theta line at the same base loss ratio R0. Reads the renamed
# outputs choice_model/output/fit_joint_*_s10w_<tag>.csv; no model runs.
#
# Runs (all base file v4, spend_scale 1/1.1253, enhanced credits, premium loop):
#   default   switch off, P2 (beta 6.5e-4, theta 0.08)
#   flat      switch on, theta flat in wealth (cap and refit kappa only)
#   c<cut>_l<low>   theta x low below net worth cut, theta above (P2 beta)
#   m<cut>_l0, p<cut>_l0   same profiles with beta raised to restore coverage
#
#   Rscript choice_model/analysis/wealth_theta_summary.R
# Writes choice_model/output/wealth_theta_summary.csv.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
fs <- Sys.glob("choice_model/output/fit_joint_*_s10w_*.csv")
x <- rbindlist(lapply(fs, function(f) cbind(tag = sub(".*_s10w_(.*)[.]csv$", "\\1", f), fread(f))), fill = TRUE)
x <- x[ok == TRUE]
x[, profile := fcase(tag == "default", "default (switch off)", tag == "flat", "flat theta(w), cap on",
                     default = sub("^[cmp](10k|100k)_l(.*)$", "step at $\\1, low-wealth theta x 0.\\2", tag))]
x[, profile := sub("x 0.0$", "x 0", sub("x 0.25$", "x 0.25", profile))]
x[, insured := -uninsured_change]
# Flat line: premium change as a linear function of R0 (two flat points).
fl <- x[tag == "flat"][order(R0)]
slope <- diff(fl$premium_pct) / diff(fl$R0); icpt <- fl$premium_pct[1] - slope * fl$R0[1]
x[, flat_at_R0 := icpt + slope * R0]
x[, gain_vs_flat_pp := premium_pct - flat_at_R0]
cat(sprintf("Flat line: premiums %+.2f%% %+.1f per unit of R0 (%.2f points per 0.01 of R0)\n", icpt, slope, slope / 100))
setorder(x, tag, beta, theta)
print(x[, .(tag, beta, theta, R0 = round(R0, 3), premium_pct = round(premium_pct, 2), flat_at_R0 = round(flat_at_R0, 2),
            gain_vs_flat_pp = round(gain_vs_flat_pp, 2), insured = round(insured, 2), marketplace = round(marketplace_change, 2),
            esi = round(esi_change, 2))])
# Each (profile, beta): interpolate linearly between the two theta points that
# bracket R0 = 1.035; where no pair brackets it (R0 saturates), report the point
# with the highest R0 instead.
r0t <- 1.035
iv <- x[, {
  o <- order(theta); r <- R0[o]; th <- theta[o]; pr <- premium_pct[o]; ins <- insured[o]
  k <- which((head(r, -1) <= r0t & tail(r, -1) >= r0t) | (head(r, -1) >= r0t & tail(r, -1) <= r0t))
  if (length(k)) { k <- k[1]; a <- (r0t - r[k]) / (r[k + 1] - r[k])
    .(R0_at = r0t, theta_at = th[k] + a * (th[k + 1] - th[k]), premium_at = pr[k] + a * (pr[k + 1] - pr[k]),
      insured_at = ins[k] + a * (ins[k + 1] - ins[k]), note = "interpolated to R0 1.035")
  } else { j <- which.max(r); .(R0_at = r[j], theta_at = th[j], premium_at = pr[j], insured_at = ins[j],
                                  note = "R0 1.035 not reached: highest-R0 point") }
}, by = .(profile, beta)]
iv[, flat_at := icpt + slope * R0_at][, gain_pp := premium_at - flat_at]
cat(sprintf("\nEach profile at R0 = %.3f (insurers' 1.03-1.04), or its highest R0; flat = flat-theta line at the same R0, P2 beta:\n", r0t))
print(iv, digits = 3)
fwrite(x, "choice_model/output/wealth_theta_summary.csv")
fwrite(iv, "choice_model/output/wealth_theta_summary_R0_1035.csv")
