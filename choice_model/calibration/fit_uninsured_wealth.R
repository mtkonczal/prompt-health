# =============================================================================
# fit_uninsured_wealth.R: how the payment rule for uninsured people was fit. A record of where the settings come from: it doesn't run today, because it
# reads population file v4 and a table of MEPS targets (choice_model/output/meps_uninsured_oop_targets.csv) that were not kept.
# Fits what uninsured people PAY to MEPS-HC 2023-24, with CBO's 2021 payment cap that rises with income AND wealth (2021 deck slide 26):
#   paid(s) = min(kappa(fpl) * s, cap),  kappa(fpl) = min(1, k0 + k1 * fpl / 100)
#   cap     = c0 + c1 * y + c2 * liq
# y = disposable HIU income; liq = the HIU's imputed liquid assets (SCF 2022,
# base_file/run_wealth_impute.R). Spending s is base-file typical-plan
# spending, as in the original fit (the model divides kappa by spend_scale so
# payments are unchanged; the cap is in dollars and needs no rescaling).
#
# Fits, all on base file v4 (the original was on v2):
#   A  no cap (the current default structure, refit on v4)
#   B  cap = c0 + c1 y            (original structure; cap was not identified)
#   C  cap = c0 + c1 y + c2 liq   (all free)
#   D  cap = c0 + c1 y + liq      (c2 = 1: the household can pay its liquid assets)
#   E  cap = liq + c1 y, c0 = 0   (no lump allowance)
#   F  CBO literal: bills scaled only for charity, kappa = min(1, fpl/400)
#      (k0 = 0, k1 = 0.25 fixed), cap = c0 + c1 y + c2 liq free. Then the
#      cap, not kappa, must bring payments down to MEPS's level.
# Targets: mean and SD of paid OOP by income band, MEPS full-year uninsured
# adults 19-64, plus a
# share-above-$1,000 moment and p90 here for diagnostics only.
#
# Writes choice_model/output/uninsured_wealth_fit.csv and _moments.csv.
# Deterministic.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
tg <- fread("choice_model/output/meps_uninsured_oop_targets.csv")[group == "uninsured_fullyear" & band != "all"]
p <- readRDS("data/processed/base_file/asec2026_persons_v4.rds")
wl <- readRDS("data/processed/base_file/asec2026_hiu_wealth_v4.rds")
u <- p[A_AGE >= 19 & A_AGE <= 64 & uninsured_adj == 1]
u[wl, on = "hiu_id", `:=`(liq = i.liq, networth = i.networth)]
stopifnot(!anyNA(u$liq))
u[, fpl := pe_aca_magi_fpl_pct]
u[, band := fcase(fpl < 100, "lt100", fpl < 125, "100_125", fpl < 200, "125_200", fpl < 400, "200_400", default = "ge400")]
P <- as.matrix(u[, paste0("hs_prob_", 1:16), with = FALSE]); S <- as.matrix(u[, paste0("hs_spend_", 1:16), with = FALSE])
y <- pmax(u$pe_disposable_income_hiu, 0); w <- u$wgt; liq <- pmax(u$liq, 0)
cat(sprintf("Fit population (v4): %.1fM uninsured adults 19-64 (%d records); mean typical-plan spending $%.0f; median liquid assets $%.0f\n",
            sum(w) / 1e6, nrow(u), weighted.mean(rowSums(P * S), w), median(rep(liq, 1))))

model_moments <- function(th) {
  kap <- pmin(1, th[["k0"]] + th[["k1"]] * pmax(u$fpl, 0) / 100)
  cap <- th[["c0"]] + th[["c1"]] * y + th[["c2"]] * liq
  paid <- pmin(kap * S, cap)
  e1 <- rowSums(P * paid); e2 <- rowSums(P * paid^2)
  dt <- data.table(band = u$band, w, e1, e2, g1k = rowSums(P * (paid > 1000)))
  dt[, .(mean_oop = sum(w * e1) / sum(w), sd_oop = sqrt(sum(w * e2) / sum(w) - (sum(w * e1) / sum(w))^2),
         share_gt1000 = sum(w * g1k) / sum(w), pop_m = sum(w) / 1e6), by = band]
}
loss_of <- function(th) {
  m <- merge(model_moments(th), tg[, .(band, t_mean = mean_oop, t_sd = sd_oop)], by = "band")
  sum(m$pop_m / sum(m$pop_m) * ((m$mean_oop / m$t_mean - 1)^2 + (m$sd_oop / m$t_sd - 1)^2))
}
# Each spec: which parameters are free (on the log scale), fixed values for the rest.
specs <- list(
  A = list(free = c("k0", "k1"), fixed = c(c0 = Inf, c1 = 0, c2 = 0)),
  B = list(free = c("k0", "k1", "c0", "c1"), fixed = c(c2 = 0)),
  C = list(free = c("k0", "k1", "c0", "c1", "c2"), fixed = c()),
  D = list(free = c("k0", "k1", "c0", "c1"), fixed = c(c2 = 1)),
  E = list(free = c("k0", "k1", "c1"), fixed = c(c0 = 0, c2 = 1)),
  F = list(free = c("c0", "c1", "c2"), fixed = c(k0 = 0, k1 = 0.25)))
start_sets <- list(c(k0 = 0.05, k1 = 0.01, c0 = 2000, c1 = 0.05, c2 = 0.5),
                   c(k0 = 0.15, k1 = 0.03, c0 = 500, c1 = 0.02, c2 = 1),
                   c(k0 = 0.04, k1 = 0.005, c0 = 20000, c1 = 0.1, c2 = 0.1),
                   c(k0 = 0.30, k1 = 0.05, c0 = 200, c1 = 0.01, c2 = 2))
fit_spec <- function(sp) {
  th_of <- function(z) { th <- c(k0 = 0, k1 = 0, c0 = 0, c1 = 0, c2 = 0); th[sp$free] <- exp(z); th[names(sp$fixed)] <- sp$fixed; th }
  fits <- lapply(start_sets, function(s0) optim(log(s0[sp$free]), function(z) loss_of(th_of(z)), method = "Nelder-Mead",
                                                 control = list(maxit = 3000, reltol = 1e-10)))
  b <- fits[[which.min(sapply(fits, `[[`, "value"))]]
  list(th = th_of(b$par), loss = b$value, starts = sapply(fits, `[[`, "value"))
}
res <- lapply(specs, fit_spec)
tab <- rbindlist(lapply(names(res), function(k) as.data.table(c(list(spec = k, loss = res[[k]]$loss), as.list(res[[k]]$th)))))
cat("\nFits (loss = population-weighted squared % misses of mean and SD by band):\n"); print(tab, digits = 4)
for (k in names(res)) cat(sprintf("  %s starts: %s\n", k, paste(round(res[[k]]$starts, 5), collapse = ", ")))

mom <- rbindlist(lapply(names(res), function(k) cbind(spec = k, model_moments(res[[k]]$th))))
mom <- merge(mom, tg[, .(band, meps_mean = mean_oop, meps_sd = sd_oop, meps_share_gt1000 = share_oop_gt1000)], by = "band")
setorder(mom, spec, band)
cat("\nMoments by band:\n"); print(mom, digits = 3)

# How often the cap binds and how it varies with liquid assets (per person-state, probability-weighted).
binds <- rbindlist(lapply(c("C", "D", "E", "F"), function(k) {
  th <- res[[k]]$th
  kap <- pmin(1, th[["k0"]] + th[["k1"]] * pmax(u$fpl, 0) / 100); cap <- th[["c0"]] + th[["c1"]] * y + th[["c2"]] * liq
  b <- rowSums(P * (kap * S > cap))
  data.table(spec = k, share_binding = sum(w * b) / sum(w), cap_p25 = quantile(cap, .25), cap_p50 = quantile(cap, .5),
             cap_p75 = quantile(cap, .75), kappa_mean = weighted.mean(kap, w))
}))
cat("\nCap diagnostics (unweighted cap quantiles across records):\n"); print(binds, digits = 3)
fwrite(cbind(tab, fit_date = as.character(Sys.Date()), base_file = "v4"), "choice_model/output/uninsured_wealth_fit.csv")
fwrite(mom, "choice_model/output/uninsured_wealth_fit_moments.csv")
