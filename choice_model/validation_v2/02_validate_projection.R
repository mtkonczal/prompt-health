# Structural exit check for the statutory baseline and two-way offer path.
library(data.table)
setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
out <- fread(args[1L])
scenarios <- c("baseline", "perm_offers")
years <- 2027:2036
stopifnot(setequal(out$year, years), setequal(out$scenario, scenarios),
          all(out$mode == "drift"), !anyDuplicated(out, by = c("year", "scenario", "measure")))

coverage <- paste0("level_", c("ESI", "MCD", "MKT", "OFF", "UN"))
core <- c(coverage, "bench_factor", "ptc_full_outlay_nominal_b")
offer <- c("offers_lost_m", "offers_gained_m", "d_insured")
wide <- dcast(out[measure %in% c(core, offer)], year + scenario ~ measure, value.var = "value")
stopifnot(nrow(wide) == length(years) * length(scenarios),
          all(core %in% names(wide)), all(offer %in% names(wide)),
          all(is.finite(as.matrix(wide[, ..core]))),
          all(wide$bench_factor > 0), all(wide$ptc_full_outlay_nominal_b >= 0))

baseline <- wide[scenario == "baseline"][order(year)]
offers <- wide[scenario == "perm_offers"][order(year)]
stopifnot(identical(baseline$year, offers$year),
          all(is.finite(as.matrix(offers[, ..offer]))),
          all(offers$offers_lost_m >= 0), all(offers$offers_gained_m >= 0),
          any(offers$offers_lost_m > 0), any(offers$offers_gained_m > 0))

population_error <- max(abs(rowSums(baseline[, ..coverage]) - rowSums(offers[, ..coverage])))
insured_error <- max(abs(offers$d_insured - (baseline$level_UN - offers$level_UN)))
stopifnot(population_error < 1e-7, insured_error < 1e-9)
cat(sprintf("PASS: %d baseline and offer years. Maximum population difference %.5g people.\n",
            length(years), population_error * 1e6))
