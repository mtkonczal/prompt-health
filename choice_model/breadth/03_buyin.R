# choice_model/breadth/03_buyin.R: Medicare at 50 Act, S. 5700 (docs/specs/medicare_buyin.md). DRAFT.
# Left out: the bill's cost-sharing help for low incomes, so too few low-income people join.
# Ages 50 to 64, traditional Medicare benefits (main) or with supplemental coverage; no one eligible for Medicaid. People 50 to 54 use the
# spending mix of people 55 to 64.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/breadth/03_buyin.R
source("choice_model/breadth/common.R")
bc <- breadth_base()
run <- function(version, design, md) {
  t0 <- proc.time()[["elapsed"]]
  prm <- cm_params_from_config(BREADTH_CONFIG, mbi_on = TRUE, mbi_min_age = 50L, mbi_design = design, mbi_bar_medicaid = TRUE)
  B <- mbi_setup(bc, prm, sch$current_law_2026, root = ".", offers = md)
  ref <- mbi_reference(B); sol <- mbi_solve(B, ref = ref); led <- mbi_ledger(B, sol, ref)
  dc <- led$coverage$change_total; g <- function(k) if (k %in% names(dc)) as.numeric(dc[[k]]) else 0
  r <- data.table(policy = "Medicare buy-in, 50 to 64", version, offers = if (md == "none") "fixed" else "respond", insured = -g("UN"), employer = g("ESI"), medicaid = g("MCD"),
                  marketplace = g("MKT"), other_nongroup = g("OFF"), new_plan = g("MBI"), benchmark_pct = 100 * (sol$factors[["S"]] / ref$factors[["S"]] - 1),
                  credits_b = as.numeric(led$ptc$change_B), medicaid_b = as.numeric(led$medicaid_change_B), net_federal_b = as.numeric(led$net_federal_B), sum_check = sum(dc),
                  offers_lost_m = if (is.null(sol$offers$passes)) 0 else as.numeric(tail(sol$offers$passes$offers_lost_m, 1)), converged = isTRUE(sol$outer$converged) && !isTRUE(sol$outer$unraveled),
                  premium = as.numeric(led$mbi$premium), eligible_m = B$eligible_m, pool_balance_b = as.numeric(led$mbi$net_federal_B))
  cat(sprintf("%s, offers %s: %.0fs\n", version, md, proc.time()[["elapsed"]] - t0)); r
}
breadth_save(rbindlist(list(run("traditional Medicare", "ffs_bare", "none"), run("traditional Medicare", "ffs_bare", "perm"), run("with supplemental", "ffs_medigap", "perm"))), "buyin")
