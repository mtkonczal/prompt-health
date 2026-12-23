# choice_model/breadth/common.R: shared setup for the breadth-first draft runs (docs/breadth_plan.md). DRAFT scores, not for citing.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
BREADTH_CONFIG <- "choice_model/config/v0315_literature.R"
sch <- applicable_pct_schedules()

breadth_base <- function(...) {   # v0.3.15 lock plus policy switches that leave the baseline alone
  prm <- cm_params_from_config(BREADTH_CONFIG, ...)
  bf <- cm_base_file(normalizePath("."), prm$base_file)
  p <- readRDS(bf)
  bc <- calibrate_baseline(data.table::copy(p), prm, sch$current_law_2026); bc$p_file <- bf
  bc
}

# benchmark_pct is the change in the private second-lowest silver premium.
# One row per run from score_policy(): changes in millions of people and 2026 dollars. A person with employer coverage and Medicaid counts as employer.
breadth_row <- function(res, policy, version, offers, extra_federal_b = 0) {
  cv <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & band == "ALL" & convention == "esi_priority"]
  g <- function(k) { v <- cv[group == k, change]; if (length(v)) v else 0 }
  cy <- res$ledger$cy; line <- function(re) { i <- grep(re, cy$line); if (length(i)) as.numeric(cy$change_B[i[1]]) else 0 }
  data.table(policy, version, offers, insured = -g("UN"), employer = g("ESI"), medicaid = g("MCD"), marketplace = g("MKT"), other_nongroup = g("OFF"), new_plan = 0,
             benchmark_pct = as.numeric(res$premiums$bench_pct), credits_b = line("^PTC gross"), medicaid_b = as.numeric(res$ledger$medicaid$change_B),
             net_federal_b = line("^Net federal cost") + extra_federal_b, sum_check = sum(cv$change), offers_lost_m = if (is.null(res$offers$offers_lost_m)) 0 else res$offers$offers_lost_m,
             price_jump = isTRUE(res$premiums$prem_discontinuous),   # solved beside a small price jump, within tolerance
             converged = (is.null(res$offers$outer_converged) || isTRUE(res$offers$outer_converged)) && (is.null(res$eval$po$converged) || isTRUE(res$eval$po$converged)))
}
breadth_save <- function(rows, name) { fwrite(rows, sprintf("results/breadth/%s.csv", name)); print(rows[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 3) else x)]) }

# People on a public option (po_config()), in millions.
public_m <- function(e, S, F) if (is.null(e$po)) 0 else (sum(S$d$wgt * e$po$wpub) + sum(F$fam$hiu$W / F$fam$hiu$n_mod * e$po$fwpub * public_n(F, colnames(e$po$fwpub)))) / 1e6
# Members on the plan in each family alternative (nongroup members only).
public_n <- function(F, alts) { mem <- F$fam$mem; sapply(alts, function(a) { cv <- fm_member_cover(mem, a); ty <- fm_member_type(a, cv); c(rowsum(as.numeric(ty %in% c("MKT", "OFF")) * mem$wgt, mem$h, reorder = TRUE)) / (F$fam$hiu$W / F$fam$hiu$n_mod) }) }
