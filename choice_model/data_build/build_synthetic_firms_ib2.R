#!/usr/bin/env Rscript
# =============================================================================
# choice_model/data_build/build_synthetic_firms_ib2.R
# Build sensitivity synthetic_firms_M_v6_ib2.rds by cloning synthetic_firms_M_v6.rds
# (bit-identical coworker matrix M, size_id, size, low_share, industry, weights)
# and swapping ONLY the MEPS-IC P0 margin table from I.A.2 to I.B.2
# (data/raw/meps_ic_2025_2026-12-09/offer_margins_ib2.csv), using the identical
# reliability-shrunk log-odds formula and [0.02, 0.98] clipping (no raking).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

src <- "data/processed/base_file/synthetic_firms_M_v6.rds"
out <- "data/processed/base_file/synthetic_firms_M_v6_ib2.rds"
margins_ib2 <- "data/raw/meps_ic_2025_2026-12-09/offer_margins_ib2.csv"

f0 <- readRDS(src)
w <- copy(f0$workers)
meps <- fread(margins_ib2)

meps_size <- c("lt10", "s10_24", "s25_99", "s100_999", "s1000p")
industry_labels <- c("Agric., fish., forest.", "Mining and manufacturing", "Construction",
                     "Mining and manufacturing", "Retail trade", "Utilities and transp.",
                     "Professional services", "Fin. svs. and real estate", "Professional services",
                     "Professional services", "Other services", "Other services")

offer <- meps[table == "I.B.2" & column %in% meps_size]
points <- offer[statistic == "estimate"]
errors <- offer[statistic == "se"]
stopifnot(nrow(points) > 0L, nrow(errors) > 0L)

pooled <- function(labels, cols) {
  key <- data.table(label = labels, column = cols)
  estimate <- points[key, on = .(label, column)]
  stderr <- errors[key, on = .(label, column)]
  base <- points[label == "United States"]$value[match(cols, points[label == "United States"]$column)] / 100
  v <- pmin(pmax(estimate$value / 100, 0.02), 0.98)
  missing <- is.na(v) | is.na(estimate$flag) | nzchar(estimate$flag) |
    is.na(stderr$value) | is.na(stderr$flag) | nzchar(stderr$flag)
  v[missing] <- base[missing]
  se_logit <- stderr$value / (100 * v * (1 - v))
  reliability <- ifelse(missing, 0, 1 / (1 + se_logit^2))
  pmin(pmax(plogis(qlogis(base) + reliability * (qlogis(v) - qlogis(base))), 0.02), 0.98)
}

p0_old <- copy(w$P0)
w[, P0 := pooled(industry_labels[industry], meps_size)]
low_label <- ifelse(w$low_share >= 0.5, "50% or more low-wage", "Less than 50% low-wage")
w[, P0 := plogis(qlogis(P0) + qlogis(pooled(low_label, meps_size)) -
                   qlogis(pooled(rep("United States", .N), meps_size)))]
w[private == FALSE, P0 := weighted.mean(offer, wgt), by = size]
w[, P0 := pmin(pmax(P0, 0.02), 0.98)]

stopifnot(all(is.finite(w$P0)), all(w$P0 >= 0.02 & w$P0 <= 0.98))
stopifnot(max(abs(w[private == FALSE, P0] - p0_old[w$private == FALSE])) < 1e-15)

f1 <- f0
f1$workers <- w
tmp <- tempfile("firms-ib2-", dirname(out), fileext = ".rds")
saveRDS(f1, tmp, compress = FALSE)
stopifnot(file.rename(tmp, out))

cat("Built", out, "\n")
w[, p0_ia2 := p0_old]
comp <- w[private == TRUE, .(
  n = .N,
  wgt_m = sum(wgt) / 1e6,
  ia2_mean_P0 = weighted.mean(p0_ia2, wgt),
  ib2_mean_P0 = weighted.mean(P0, wgt),
  diff_pp = 100 * (weighted.mean(P0, wgt) - weighted.mean(p0_ia2, wgt)),
  clip_hi_share = sum(wgt[P0 >= 0.979999]) / sum(wgt),
  clip_lo_share = sum(wgt[P0 <= 0.020001]) / sum(wgt)
), by = size]
print(comp)
