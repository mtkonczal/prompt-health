# EXPLORATORY (not a reported score): public option sensitivity rows, singles + families, enhanced credits, 2026, d72, central otherwise.
# Rows: central (lambda 0.25), lambda 0.5, lambda 0.1, delta -600, delta +300, rho 0; plus the no-option reference. Columns: public enrollment (M persons),
# public share of nongroup persons (all, on-exchange), private silver factor and effective benchmark change vs base current law, insured change (any_source, vs
# base current law), net federal cost change ($B, vs base current law). Output: choice_model/output/po_sensitivity_exploratory.csv
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_sensitivity.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params(); root <- normalizePath("."); sch <- applicable_pct_schedules()
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, sch$current_law_2026)
run <- function(po = NULL) score_policy(bc, c(list(label = "x", sched_scen = sch$enhanced), if (!is.null(po)) list(po = po)), include = c("state", "eval"))
arms <- list(`no option` = NULL, `central (lambda 0.25)` = po_config(), `lambda 0.5` = po_config(lambda = 0.5), `lambda 0.1` = po_config(lambda = 0.1),
             `delta -600` = po_config(delta = -600), `delta +300` = po_config(delta = 300), `rho 0` = po_config(rho = 0))
rows <- rbindlist(lapply(names(arms), function(nm) {
  r <- run(arms[[nm]]); e <- r$eval; S <- r$state$S; F <- r$state$F; x <- e$po
  sw <- S$d$wgt; tc <- F$tc
  per <- function(Pf, Ps, cols_s, types) sum(sw * rowSums(Ps[, cols_s, drop = FALSE])) + sum(Reduce(`+`, lapply(types, function(t) Pf * tc$W[[t]])))
  mk <- c("mB", "mS", "mG"); ok <- c("oB", "oS", "oG")
  nong_on <- per(e$fP, e$sP, mk, "MKT"); nong_all <- per(e$fP, e$sP, c(mk, ok), c("MKT", "OFF"))
  pub_on <- if (is.null(x)) 0 else per(x$fwpub, x$wpub, mk, "MKT"); pub_all <- if (is.null(x)) 0 else per(x$fwpub, x$wpub, c(mk, ok), c("MKT", "OFF"))
  cv <- r$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "any_source" & band == "ALL" & group == "UN", change]
  eff <- if (is.null(x)) r$premiums$bench_pct else 100 * ((1 + r$premiums$bench_pct / 100) * weighted.mean(po_bench_ratio(x$bench_ratio, S$po$rows$rSmin, S$po$rows$avail, S$po, S$po$rows$exit), sw) - 1)
  data.table(arm = nm, public_enrollment_m = pub_all / 1e6, public_share_all = pub_all / nong_all, public_share_on_exchange = pub_on / nong_on,
             silver_factor_pct = r$premiums$bench_pct, effective_benchmark_pct = eff, insured_change_m = -cv, net_federal_B = r$ledger$net_change_B,
             converged = if (is.null(x)) NA else x$converged)
}))
print(rows[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 3) else z)])
fwrite(rows, "choice_model/output/po_sensitivity_exploratory.csv")
