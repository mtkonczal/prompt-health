# =============================================================================
# p2_print_deltas.R   (NewPath Phase 2)
# Prints the CALIBRATED shifters (dollars, in the utility's units) of the base calibration by cell, for singles and families,
# for the groups MKT, OFF, ESI, MCD, plus the tier offsets tau and the family segment intercepts. Reads nothing but the
# base calibration; runs NO scenario and computes NO policy outcome. Each row carries the cell's observed target (weighted
# persons) and the unweighted number of observed choosers of that type in the cell (what the min_cell_n pooling rule counts),
# and whether the cell key is a full income x age cell, an income band, or "all" (pooled).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p2_print_deltas.R [config_path]
# Writes choice_model/output/p2_deltas.csv.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
a <- commandArgs(trailingOnly = TRUE)
prm <- if (length(a)) cm_params_from_config(a[1]) else cm_params()
sch <- applicable_pct_schedules()
p <- readRDS(cm_base_file(root))
bc <- calibrate_baseline(p, prm, sch$current_law_2026)
S <- bc$S; F <- bc$F
kind <- function(k) data.table::fcase(k == "all", "all", grepl("[|]", k), "income_x_age", default = "income_band")
rows <- list()
for (g in c("MKT", "OFF", "ESI", "MCD")) {
  cells <- S$cal$cells[[g]]; dl <- S$cal$delta[[g]]
  n_obs <- c(tapply(S$d$obs == g, cells, sum)); n_never <- c(tapply(S$d$obs == g & !S$d$elig_mcd, cells, sum))
  rows[[length(rows) + 1]] <- data.table(model = "singles", type = g, cell = names(dl), cell_kind = kind(names(dl)), delta = unname(dl),
                                         target_persons = unname(S$cal$targets[[g]][names(dl)]), n_observed = unname(n_obs[names(dl)]), n_observed_never_medicaid_eligible = unname(n_never[names(dl)]))
  cells <- F$cal$cells[[g]]; dl <- F$cal$delta[[g]]; hu <- F$fam$hiu; mem <- F$fam$mem
  n_obs <- c(tapply(mem$obs_type == g, cells[mem$h], sum)); n_never <- c(tapply(mem$obs_type == g & hu$n_pub[mem$h] == 0, cells[mem$h], sum))
  rows[[length(rows) + 1]] <- data.table(model = "families", type = g, cell = names(dl), cell_kind = kind(names(dl)), delta = unname(dl),
                                         target_persons = unname(F$cal$targets[[g]][names(dl)]), n_observed = unname(n_obs[names(dl)]), n_observed_never_medicaid_eligible = unname(n_never[names(dl)]))
}
out <- rbindlist(rows)
tau <- rbind(data.table(model = "singles", type = "tau", cell = names(S$cal$tau), cell_kind = "tier", delta = unname(S$cal$tau)),
             data.table(model = "families", type = "tau", cell = names(F$cal$tau), cell_kind = "tier", delta = unname(F$cal$tau)), fill = TRUE)
out <- rbind(out, tau, fill = TRUE)
if (!is.null(F$cal$segment)) out <- rbind(out, data.table(model = "families", type = paste0("segment_", names(F$cal$segment$d)), cell = "exposed", cell_kind = "segment", delta = unname(unlist(F$cal$segment$d))), fill = TRUE)
fwrite(out, file.path(root, "choice_model/output/p2_deltas.csv"))
print(out[type %in% c("MKT", "OFF", "ESI", "MCD"), .(model, type, cell, cell_kind, delta = round(delta), n_observed, n_never = n_observed_never_medicaid_eligible)], nrows = 300)
cat("tau:\n"); print(tau)
cat("Wrote choice_model/output/p2_deltas.csv\n")
