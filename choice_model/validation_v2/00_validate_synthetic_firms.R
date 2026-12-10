# Registered CBO Working Paper 2021-15 Figures 6–8 comparisons.
library(data.table)
setDTthreads(1)
source("choice_model/R/11_employer_offers.R")
args <- commandArgs(TRUE)
f <- if (length(args)) args[1] else "data/processed/base_file/synthetic_firms_M_v6.rds"
x <- readRDS(f)
w <- copy(x$workers)
M <- x$M
stopifnot(inherits(M, "dgCMatrix"), all(dim(M) == nrow(w)),
          max(abs(Matrix::rowSums(M) - 1)) < 1e-12, all(Matrix::diag(M) == 0))
# CBO's trait tables use coworker averages. Undo the wage-percentile
# weights for these summaries and retain those weights for WTP compression.
U <- M %*% Matrix::Diagonal(x = 1 / w$wtp_weight)
U <- Matrix::Diagonal(x = 1 / Matrix::rowSums(U)) %*% U
avg <- function(z, ww) weighted.mean(z, ww)
sdw <- function(z, ww) sqrt(avg((z - avg(z, ww))^2, ww))
w[, `:=`(age_group = cut(age, c(18, 29, 54, 64)), wage_group = cut(percentile, 0:3 / 3),
         old_size = fcase(NOEMP %in% 1:3, "lt100", NOEMP %in% 4:5, "100_999",
                          NOEMP == 6, "1000p", default = "unknown"),
         old_wage_band = cut(earnings, c(0, 30000, 70000, Inf), right = FALSE))]
traits <- list(age = w$age, wage = w$earnings, married = w$marital > 0L, spouse = w$marital == 2L)
w[, (names(traits)) := lapply(traits, identity)]
for (v in names(traits)) {
  w[, (paste0("cow_", v)) := as.numeric(U %*% traits[[v]])]
  w[, (paste0("old_", v)) := avg(get(v), wgt), by = .(old_size, old_wage_band, industry, expansion)]
}
cat("Weighted worker and coworker marginals\n")
print(w[, lapply(.SD, avg, ww = wgt), .SDcols = c(names(traits), paste0("cow_", names(traits)))])
size_fit <- w[private == TRUE, .(workers = sum(wgt)), by = size]
size_fit[, share := workers / sum(workers)]
size_fit[, target := x$size_target[size]]
print(size_fit)
age <- w[, .(cow_age = avg(cow_age, wgt), old_age = avg(old_age, wgt)), by = age_group][order(age_group)]
age_sd <- w[, .(cow_sd = sdw(cow_age, wgt), old_sd = sdw(old_age, wgt)), by = size]
cat("Figure 6. Coworker age\n")
print(age); print(age_sd)
wage <- w[, .(cow_wage = avg(cow_wage, wgt), old_wage = avg(old_wage, wgt),
              cow_sd = sdw(cow_wage, wgt), old_sd = sdw(old_wage, wgt)), by = wage_group][order(wage_group)]
cat("Figure 7. Coworker wages in nominal 2025 dollars\n")
print(wage)
other_tercile <- 1 - Reduce(`+`, lapply(levels(w$wage_group), function(g) {
  (w$wage_group == g) * as.numeric(U %*% (w$wage_group == g))
}))
cat(sprintf("Coworker share outside anchor wage tercile %.3f\n", avg(other_tercile, w$wgt)))
marital <- w[, .(cow_married = avg(cow_married, wgt), old_married = avg(old_married, wgt),
                 cow_spouse = avg(cow_spouse, wgt), old_spouse = avg(old_spouse, wgt)),
             by = marital][order(marital)]
cat("Figure 8. Coworker marriage and spouse offer\n")
print(marital)

w[, shock := -1000 * (expansion == "nonexp" & fpl >= 100 & fpl < 138)]
w[, cow_shock := eo_firm_changes(x, pid, shock)]
small <- w[size == "lt25" & shock < 0]
drop_tail <- small[, avg(cow_shock <= -500, wgt)]
compression <- w[, sdw(cow_shock, wgt) / sdw(shock, wgt)]
cat(sprintf("Exploratory WTP compression %.3f and small-firm tail %.3f\n", compression, drop_tail))
gates <- c(size_margin = max(abs(size_fit$share - size_fit$target)) < 0.002,
           age_sorting = age$cow_age[2L] > age$cow_age[1L],
           small_firm_age_dispersion = age_sd[size == "lt25", cow_sd] > max(age_sd[size %in% c("s100_999", "s1000p"), cow_sd]),
           wage_sorting = all(diff(wage$cow_wage) > 0),
           wage_dispersion = wage$cow_sd[3L] > wage$cow_sd[1L],
           marital_sorting = min(marital$cow_married[2:3]) > marital$cow_married[1L],
           spouse_offer_sorting = marital$cow_spouse[3L] > marital$cow_spouse[2L],
           compression = compression < 1,
           small_firm_tail = drop_tail >= 0.01)
print(gates)
stopifnot(all(gates))
