# =============================================================================
# fit_uninsured_rule.R
# Fit the uninsured out-of-pocket rule (CBO 2021 deck, slides 25-26) to what
# full-year uninsured adults actually pay in MEPS-HC 2023-24.
#
#   billed(s) = kappa(fpl) * s,  kappa(fpl) = min(1, k0 + k1 * fpl / 100)   [charity care]
#   paid(s)   = min(billed(s), cap(y)),  cap(y) = c0 + c1 * y               [OOP cap rising with income]
#   debt(s)   = billed(s) - paid(s)                                         [costed at theta in utility]
#
# s is the person's imputed typical-private-plan spending (16 states); y is
# disposable HIU income. Wealth is not on our file, so the cap uses income only.
#
# Fit population: CPS ASEC 2026 adults 19-64 observed uninsured (adjusted
# coverage), all HIU types. Targets: mean and standard deviation of paid OOP
# by income band, from choice_model/output/meps_uninsured_oop_targets.csv
# (run choice_model/analysis/meps_uninsured_oop.R first). Band concepts differ
# slightly: CPS uses tax-unit ACA MAGI; MEPS uses family income (POVCAT).
# theta is not identified by these data (MEPS sees payments, not debt).
#
#   Rscript choice_model/analysis/fit_uninsured_rule.R
# Writes choice_model/output/uninsured_rule_fit.csv. Deterministic.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
tg <- fread("choice_model/output/meps_uninsured_oop_targets.csv")[group == "uninsured_fullyear" & band != "all"]
p <- readRDS("data/processed/base_file/asec2026_persons_v2.rds")
u <- p[A_AGE >= 19 & A_AGE <= 64 & cov_esi_adj == 0 & cov_medicaid_adj == 0 & cov_marketplace_adj == 0 &
         cov_offmarket_adj == 0 & cov_medicare_adj == 0 & cov_other_adj == 0]
u[, fpl := pe_aca_magi_fpl_pct]
u[, band := fcase(fpl < 100, "lt100", fpl < 125, "100_125", fpl < 200, "125_200", fpl < 400, "200_400", default = "ge400")]
P <- as.matrix(u[, paste0("hs_prob_", 1:16), with = FALSE]); S <- as.matrix(u[, paste0("hs_spend_", 1:16), with = FALSE])
y <- pmax(u$pe_disposable_income_hiu, 0); w <- u$wgt
cat(sprintf("Fit population: %.1fM uninsured adults 19-64 (%d records); mean typical-plan spending $%.0f (2026)\n",
            sum(w) / 1e6, nrow(u), weighted.mean(rowSums(P * S), w)))

model_moments <- function(th) {
  kap <- pmin(1, th[1] + th[2] * pmax(u$fpl, 0) / 100)
  cap <- th[3] + th[4] * y
  paid <- pmin(kap * S, cap)                   # kap, cap recycle down rows
  e1 <- rowSums(P * paid); e2 <- rowSums(P * paid^2)
  dt <- data.table(band = u$band, w, e1, e2)
  dt[, .(mean_oop = sum(w * e1) / sum(w), sd_oop = sqrt(sum(w * e2) / sum(w) - (sum(w * e1) / sum(w))^2),
         pop_m = sum(w) / 1e6), by = band]
}
# Parameters on unconstrained scales: k0, k1 >= 0 via exp; c0, c1 >= 0 via exp.
to_th <- function(z) c(exp(z[1]), exp(z[2]), exp(z[3]), exp(z[4]))
loss <- function(z) {
  m <- merge(model_moments(to_th(z)), tg[, .(band, t_mean = mean_oop, t_sd = sd_oop)], by = "band")
  sum(m$pop_m / sum(m$pop_m) * ((m$mean_oop / m$t_mean - 1)^2 + (m$sd_oop / m$t_sd - 1)^2))
}
starts <- list(log(c(0.05, 0.01, 10000, 0.05)), log(c(0.10, 0.02, 5000, 0.20)), log(c(0.03, 0.005, 20000, 0.01)))
fits <- lapply(starts, function(z0) optim(z0, loss, method = "Nelder-Mead", control = list(maxit = 4000, reltol = 1e-10)))
best <- fits[[which.min(sapply(fits, `[[`, "value"))]]
th <- to_th(best$par)
cat(sprintf("Best loss %.5f (starts: %s)\n", best$value, paste(round(sapply(fits, `[[`, "value"), 5), collapse = ", ")))
cat(sprintf("kappa = min(1, %.4f + %.5f * fpl/100); cap = %.0f + %.4f * income\n", th[1], th[2], th[3], th[4]))
fit_tab <- merge(model_moments(th), tg[, .(band, meps_mean = mean_oop, meps_sd = sd_oop, meps_p99 = p99_oop)], by = "band")
setcolorder(fit_tab, c("band", "pop_m"))
print(fit_tab[order(match(band, c("lt100", "100_125", "125_200", "200_400", "ge400")))], digits = 4)

# Old rule (0.5 * s capped at max(1000, 0.2 * y)) for comparison.
old <- pmin(0.5 * S, pmax(1000, 0.2 * y))
cat(sprintf("Old rule: mean paid OOP $%.0f vs MEPS $%.0f (all bands)\n",
            sum(w * rowSums(P * old)) / sum(w), fread("choice_model/output/meps_uninsured_oop_targets.csv")[group == "uninsured_fullyear" & band == "all", mean_oop]))
fwrite(cbind(data.table(k0 = th[1], k1 = th[2], c0 = th[3], c1 = th[4], loss = best$value), fit_date = as.character(Sys.Date())),
       "choice_model/output/uninsured_rule_fit.csv")
fwrite(fit_tab, "choice_model/output/uninsured_rule_fit_moments.csv")
