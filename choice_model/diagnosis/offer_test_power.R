# choice_model/diagnosis/offer_test_power.R: could MEPS-IC show whether the 2021 credits cut employer offers by what the model says?
# Uses offer rates from 2012-2019 ONLY. No outcome from 2020 on is read here. Plan and stopping rule: docs/evidence/offer_test_plan.md.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/offer_test_power.R
source("choice_model/policies/common.R"); suppressPackageStartupMessages(library(fixest))
OUT <- "results/diagnosis"
sizes <- c("lt25", "s25_99", "s100_999", "s1000p")

# 1. Predicted change by state and firm size: enhanced credits against current law, full long-run response, 2026 data.
#    Prediction for the 2021 change is approximated by the 2026 one; only its spread across states matters for power.
#    Saved, so reruns of the power check take seconds; delete the file to rebuild it.
pred_file <- file.path(OUT, "offer_test_predictions.csv")
if (!file.exists(pred_file)) {
  bc <- policy_base()
  res <- score_policy(bc, list(label = "enhanced credits", sched_scen = sch$enhanced, offers = list(mode = "perm")), include = c("state", "eval"))
  p1 <- res$offers$P_state$h; p0 <- res$offers$P0_state$h
  firms <- readRDS(bc$prm$synthetic_firms_file); h <- eo_firm_rates(copy(bc$holders), firms); k <- paste(h$src, h$pid, sep = "|"); stopifnot(setequal(k, names(p1)))
  h[, d := pmax(0, 1 - unname(p1[k]) / unname(p0[k]))]
  cat(sprintf("lost offers %.2fM of %.1fM\n", h[, sum(wgt * d) / 1e6], h[, sum(wgt) / 1e6]))
  # MEPS-IC covers private employers, so keep private wage workers (class of worker 4, 5) whose employers can respond.
  x <- h[PEIO1COW %in% 4:5 & !eo_freeze_mask(h, firms, bc$prm), .(loss = weighted.mean(d, wgt), se_loss = sqrt(sum(wgt^2 * (d - weighted.mean(d, wgt))^2)) / sum(wgt), n = .N), by = .(fips = as.integer(GESTFIPS), size = firm_size)]
  fwrite(x, pred_file)
}
x <- fread(pred_file)

# 2. Offer rates, 2012-2019: percent of private workers at establishments that offer. Under 25 combines two published groups by employment.
m <- fread("data/raw/meps_ic_hist_2026-12-19/meps_ic_series2_state_2012_2019.csv")[state != "United States" & table %in% c("II.B.1", "II.B.2") & year <= 2019]
w <- dcast(m, year + state + column ~ paste0(ifelse(table == "II.B.1", "emp", "rate"), "_", statistic), value.var = "value", fun.aggregate = function(v) as.numeric(v)[1])
small <- w[column %in% c("lt10", "s10_24"), .(column = "lt25", rate_estimate = weighted.mean(rate_estimate, emp_estimate),
  rate_se = sqrt(sum((emp_estimate / sum(emp_estimate) * rate_se)^2)), emp_estimate = sum(emp_estimate)), by = .(year, state)]
w <- rbind(w[column %in% sizes, .(year, state, column, rate_estimate, rate_se, emp_estimate)], small[, .(year, state, column, rate_estimate, rate_se, emp_estimate)])
st <- sort(c(state.name, "District of Columbia")); w[, fips := unname(p3_state_fips())[match(state, st)]]   # both are in state-name order
stopifnot(length(st) == 51L, !anyNA(w$fips), w[state == "Texas", all(fips == 48)], w[state == "Wyoming", all(fips == 56)])

# 3. Same design as the real test, run on two pre-credit windows: average of 2017-2019 less average of 2013-2015.
avg <- function(y) w[year %in% y, .(rate = mean(rate_estimate), v = sum(rate_se^2) / .N^2, emp = mean(emp_estimate)), by = .(fips, size = column)]
d <- merge(avg(2013:2015), avg(2017:2019), by = c("fips", "size"), suffixes = c("_0", "_1"))
d <- merge(d, x, by = c("fips", "size"))
# The predicted loss is scaled by the 2012 offer rate, a year in neither window. Scaling by the later window's rate would put the same sampling
# error in the prediction and the outcome.
d <- merge(d, avg(2012)[, .(fips, size, rate_2012 = rate, v_2012 = v)], by = c("fips", "size"))
d[, `:=`(dy = rate_1 - rate_0, vy = v_0 + v_1, pred = -rate_2012 * loss, pred_se = sqrt((rate_2012 * se_loss)^2 + v_2012 * loss^2))]
cat("dropped, published standard error of zero:", d[vy <= 0, .N], "\n"); d <- d[vy > 0]
fwrite(d, file.path(OUT, "offer_test_cells.csv"))
print(d[, .(cells = .N, mean_pred = weighted.mean(pred, emp_1), sd_pred = sd(pred), noise_in_pred = sqrt(mean(pred_se^2)), sd_placebo = sd(dy), sampling_se = sqrt(mean(vy))), by = size], digits = 3)

# Sampling variance alone would give near-infinite weight to large-firm cells at about 100% offering, so add the variance across states beyond it.
d[, vt := vy + max(0, var(dy) - mean(vy)), by = size]
r_w <- cm_params()$gradual_employer_rate                         # yearly persistence
realized <- mean(1 - r_w^(2:5))                                  # average share of the full response reached in 2022-2025, first year 2021
fit <- function(name, dat, f, fx) {
  b <- feols(f, dat, weights = ~ I(1 / vt), cluster = ~ fips); se <- se(b)[["pred"]]
  # Noise in the prediction (small state samples) biases the slope toward zero by about this factor. It treats workers as independent,
  # so it understates the noise: the second agent's split-half check on firms under 25 gave 0.28.
  rx <- resid(feols(fx, dat, weights = ~ I(1 / vt))); rel <- max(0, 1 - weighted.mean(dat$pred_se^2, 1 / dat$vt) / weighted.mean(rx^2, 1 / dat$vt))
  pw <- function(b1) pnorm(abs(b1) / se - 1.96) + pnorm(-abs(b1) / se - 1.96)
  data.table(design = name, n = nobs(b), placebo_slope = coef(b)[["pred"]], se = se, reliability = rel, smallest_detectable = 2.8 * se,
             power_full = pw(1), power_full_after_noise = pw(rel), power_gradual = pw(realized), power_gradual_after_noise = pw(realized * rel))
}
pw <- rbind(fit("all sizes, size effects", d, dy ~ pred | size, pred ~ 1 | size), fit("all sizes, state and size effects", d, dy ~ pred | size + fips, pred ~ 1 | size + fips),
            fit("under 25 workers", d[size == "lt25"], dy ~ pred, pred ~ 1), fit("under 100 workers", d[size %in% sizes[1:2]], dy ~ pred | size, pred ~ 1 | size))
cat(sprintf("share of full response reached on average 2022-2025: %.3f\n", realized)); print(pw, digits = 3)
fwrite(pw, file.path(OUT, "offer_test_power.csv"))
