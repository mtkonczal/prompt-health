source("choice_model/R/08_family_utility.R")
source("choice_model/R/09_family_calibrate.R")
source("choice_model/R/13_projection.R")

types <- setdiff(fm_types, "UN")
counts <- setNames(lapply(types, function(type) matrix(0, 2, length(fm_alts), dimnames = list(NULL, fm_alts))), types)
counts$MKT[, "mS"] <- c(2, 3)
counts$ESI[, "ECD1"] <- c(1, 2)
dual_count <- 0 * counts$ESI
dual_count[, "ECD1"] <- 1
delta <- setNames(lapply(types, function(type) c(a = 10, b = 20)), types)
cells <- setNames(lapply(types, function(type) c("a", "b")), types)
tau <- c(B = 5, S = 10, G = 15)
constant <- c(MCD = 3, ESI = -4, MKT = 40)

for (dual in list(NULL, list(dtype = "mcd", g = c(a = 0, b = 5), cells = c("a", "b")))) {
  rebuild <- function(cal) fm_apply_shifters(counts, cal$delta, cells, tau, dual = fm_dual_arg(cal, dual_count))
  cal <- list(delta = delta, dual = dual)
  cal$shift <- rebuild(cal)
  S <- list(cal0 = list(delta = delta))
  F <- list(cal0 = cal, tc = list(N = counts, ND = dual_count))
  aligned <- proj_align(S, F, constant)
  stopifnot(max(abs(aligned$F$cal$shift - rebuild(aligned$F$cal))) < 1e-12)
  stopifnot(identical(aligned$F$cal$delta$MKT, delta$MKT + 40))
  stopifnot(identical(aligned$S$cal$delta$MKT, delta$MKT + 40))
  stopifnot(identical(proj_align(aligned$S, aligned$F, c(MKT = 0))$F$cal, cal))
}
cat("PASS: family projection alignment survives shifter rebuild and resets to the base state\n")
