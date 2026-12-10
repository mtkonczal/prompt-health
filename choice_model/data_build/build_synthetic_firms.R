# Build the worker-level coworker matrix from public CPS and employer tables.
library(data.table)
setDTthreads(1)
source("choice_model/R/11_employer_offers.R")
args <- commandArgs(TRUE)
base <- if (length(args)) args[1] else "data/processed/base_file/asec2026_persons_v6.rds"
out <- if (length(args) >= 2L) args[2] else "data/processed/base_file/synthetic_firms_M_v6.rds"
raw <- "data/raw/census_asec/asec2026_2026-11-24/csv/pppub26.csv"
margins <- "data/raw/meps_ic_2025_2026-12-09/offer_margins.csv"
susb <- "data/raw/susb_2022_2026-12-09/enterprise_sizes.txt"
set.seed(20261209)

p <- readRDS(base)
x <- fread(raw, select = c("PH_SEQ", "A_LINENO", "LJCW", "ERN_VAL", "WEMIND"))
stopifnot(!anyDuplicated(x, by = c("PH_SEQ", "A_LINENO")))
p[x, on = .(PH_SEQ, A_LINENO), `:=`(LJCW = i.LJCW, earnings = i.ERN_VAL, industry = i.WEMIND)]
sp <- p[, .(PH_SEQ, A_LINENO, spouse_offer = NOW_OWNGRP == 1 | ESICOULD == 1)]
p[sp, on = .(PH_SEQ, A_SPOUSE = A_LINENO), spouse_offer := i.spouse_offer]
w <- p[A_AGE %between% c(19L, 64L) & LJCW %in% 1:4 & earnings >= 5000 & wgt > 0,
       .(pid, age = A_AGE, earnings, wgt, NOEMP, industry, GESTFIPS,
         private = LJCW == 1L, fpl = pe_aca_magi_fpl_pct,
         hourly = earnings / pmax(HRSWK * WKSWORK, 1),
         offer = NOW_OWNGRP == 1 | ESICOULD == 1,
         marital = fcase(A_MARITL %in% 1:3 & spouse_offer %in% TRUE, 2L,
                         A_MARITL %in% 1:3, 1L, default = 0L))]
rm(p, x, sp)
setorder(w, pid)
stopifnot(!anyDuplicated(w$pid), !anyNA(w$offer))
w[, expansion := eo_sgrp(GESTFIPS)]

# CPS NOEMP already counts all locations. Map the brackets by weighted rank
# into the mean of the SUSB and MEPS-IC private employment-share distributions.
size_names <- c("lt25", "s25_99", "s100_999", "s1000p")
meps <- fread(margins)
census <- fread(susb, select = c("STATE", "NAICS", "ENTRSIZE", "EMPL"))[STATE == 0 & NAICS == "--"]
bins <- list(2:6, 7:12, 13:19, c(31L, 22:25))
susb_n <- vapply(bins, function(b) sum(census[ENTRSIZE %in% b, EMPL]), 0)
stopifnot(sum(susb_n) == census[ENTRSIZE == 1L, EMPL])
meps_size <- c("lt10", "s10_24", size_names[-1])
m0 <- meps[table == "I.B.1" & statistic == "estimate" & label == "United States"]
m0 <- m0$value[match(meps_size, m0$column)]
meps_n <- c(sum(m0[1:2]), m0[-(1:2)])
stopifnot(all(is.finite(meps_n)), all(meps_n > 0))
size_target <- (susb_n / sum(susb_n) + meps_n / sum(meps_n)) / 2
size_cps <- c(1L, 1L, 2L, 3L, 3L, 4L)
w[, size_id := size_cps[NOEMP]]
ord <- w[private == TRUE, order(NOEMP, runif(.N))]
idx <- which(w$private)[ord]
mass <- w$wgt[idx]
w[idx, size_id := findInterval((cumsum(mass) - mass / 2) / sum(mass), cumsum(size_target)) + 1L]
w[is.na(size_id), size_id := sample.int(4L, .N, replace = TRUE, prob = size_target)]
w[, size := size_names[size_id]]

# Bayes posterior over low/mixed/high types. Component means are fixed on a
# common wage-rank scale. High-wage anchors get greater across-firm variation.
setorder(w, earnings, pid)
w[, percentile := (cumsum(wgt) - wgt / 2) / sum(wgt)]
w[, wtp_weight := (1 + percentile) / 3]
type_mean <- c(0.20, 0.50, 0.80)
w[, type := vapply(percentile, function(q) {
  posterior <- dnorm(q, type_mean, c(0.16, 0.25, 0.20))
  sample.int(3L, 1L, prob = posterior)
}, 1L)]
setorder(w, pid)

# Offer- and size-specific sampling pools. Within each pool, use survey
# weights and softer kernels for age, wages and marital sorting.
w[, group := paste(private, size, industry, expansion, offer, sep = "|")]
w[, backup := paste(private, size, expansion, offer, sep = "|")]
groups <- split(seq_len(nrow(w)), w$group)
backup <- split(seq_len(nrow(w)), w$backup)
potential_n <- c(8L, 24L, 48L, 72L)
peers <- vector("list", nrow(w))
for (i in seq_len(nrow(w))) {
  pool <- groups[[w$group[i]]]
  if (length(pool) < 80L) pool <- backup[[w$backup[i]]]
  pool <- pool[pool != i]
  if (!length(pool)) stop("Empty donor pool for worker ", w$pid[i])
  age_weight <- exp(-abs(w$age[i] - w$age[pool]) / 17)
  wage_weight <- 0.20 + dnorm(w$percentile[pool], type_mean[w$type[i]], 0.25)
  marital_weight <- ifelse(w$marital[pool] == w$marital[i], 2.1,
                           ifelse(w$marital[pool] > 0 & w$marital[i] > 0, 1.3, 1))
  peers[[i]] <- pool[sample.int(length(pool), potential_n[w$size_id[i]], replace = TRUE,
                               prob = w$wgt[pool] * age_weight * wage_weight * marital_weight)]
}
i <- rep(seq_len(nrow(w)), lengths(peers))
j <- unlist(peers, use.names = FALSE)
M <- Matrix::sparseMatrix(i = i, j = j, x = w$wtp_weight[j], dims = rep(nrow(w), 2))
M <- methods::as(Matrix::Diagonal(x = 1 / Matrix::rowSums(M)) %*% M, "CsparseMatrix")
# Form MEPS-15 (2025), question 8d uses less than $18/hour.
# The wage-percentile weights belong in WTP, not in the headcount share.
low <- w$hourly < 18
low_share <- (tabulate(i[low[j]], nbins = nrow(w)) + low) / (lengths(peers) + 1L)
w[, low_share := low_share]

# Series I identifies size × industry and size × low-wage share separately.
# Apply the low-wage log-odds contrast to the industry-size baseline. Pool
# unreliable cells to the corresponding size mean. Keep public workers on
# their own CPS-weighted margins because MEPS-IC Series I is private only.
industry_labels <- c("Agric., fish., forest.", "Mining and manufacturing", "Construction",
                     "Mining and manufacturing", "Retail trade", "Utilities and transp.",
                     "Professional services", "Fin. svs. and real estate", "Professional services",
                     "Professional services", "Other services", "Other services")
offer <- meps[table == "I.A.2" & column %in% meps_size]
points <- offer[statistic == "estimate"]
errors <- offer[statistic == "se"]
pooled <- function(labels, cols) {
  key <- data.table(label = labels, column = cols)
  estimate <- points[key, on = .(label, column)]
  stderr <- errors[key, on = .(label, column)]
  base <- points[label == "United States"]$value[match(cols, points[label == "United States"]$column)] / 100
  v <- pmin(pmax(estimate$value / 100, 0.02), 0.98)
  missing <- is.na(v) | is.na(estimate$flag) | nzchar(estimate$flag) |
    is.na(stderr$value) | is.na(stderr$flag) | nzchar(stderr$flag)
  v[missing] <- base[missing]
  # Shrink toward the national size margin with a one-logit-unit prior.
  # Use the delta method to express the published SE in log odds.
  se_logit <- stderr$value / (100 * v * (1 - v))
  reliability <- ifelse(missing, 0, 1 / (1 + se_logit^2))
  pmin(pmax(plogis(qlogis(base) + reliability * (qlogis(v) - qlogis(base))), 0.02), 0.98)
}
w[, meps_size := fifelse(size == "lt25", fifelse(NOEMP == 1L, "lt10", "s10_24", na = "s10_24"), size)]
w[, P0 := pooled(industry_labels[industry], meps_size)]
low_label <- ifelse(w$low_share >= 0.5, "50% or more low-wage", "Less than 50% low-wage")
w[, P0 := plogis(qlogis(P0) + qlogis(pooled(low_label, meps_size)) -
                   qlogis(pooled(rep("United States", .N), meps_size)))]
w[private == FALSE, P0 := weighted.mean(offer, wgt), by = size]
w[, P0 := pmin(pmax(P0, 0.02), 0.98)]
stopifnot(all(is.finite(w$P0)), inherits(M, "dgCMatrix"), max(abs(Matrix::rowSums(M) - 1)) < 1e-12)

tmp <- tempfile("firms-", dirname(out), fileext = ".rds")
saveRDS(list(workers = w, M = M, version = 1L, size_target = setNames(size_target, size_names)),
        tmp, compress = FALSE)
stopifnot(file.rename(tmp, out))
cat(sprintf("Built %d synthetic firms with %d nonzero coworker links at %s\n", nrow(w), length(M@x), out))
