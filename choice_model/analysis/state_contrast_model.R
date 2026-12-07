# =============================================================================
# state_contrast_model.R
# MODEL SIDE ONLY, feasibility for a state-level paid-enrollment contrast (D34; Reviewer2
# ruling 3, section 3). Reads the trace unit file; reads no CMS file.
#
# Per state (GESTFIPS of the insurance unit): on-exchange under-65 people under the enhanced
# (scen) and current-law (base) CY2026 schedules, all and positive-credit; proportional change
# from enhanced to current law (base / scen - 1); 400%+ (projected income) share of the enhanced
# stock; CPS sample sizes (unweighted insurance units and persons in units with a positive
# enhanced marketplace probability, which is nearly all modeled units under the logit; all modeled
# units/persons; and the expected unweighted persons enrolled, sum of probability x covered members).
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/state_contrast_model.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
units_rds <- "choice_model/output/trace_aca_ptc_terms_units.rds"
out_dir <- "results/aca_ptc_reconciliation/state_contrast"
tr <- readRDS(units_rds)
units <- tr$units; rows <- tr$rows
fips_abb <- data.table(GESTFIPS = c(1L, 2L, 4L, 5L, 6L, 8L, 9L, 10L, 11L, 12L, 13L, 15L, 16L, 17L, 18L, 19L, 20L, 21L, 22L, 23L, 24L, 25L, 26L,
                                    27L, 28L, 29L, 30L, 31L, 32L, 33L, 34L, 35L, 36L, 37L, 38L, 39L, 40L, 41L, 42L, 44L, 45L, 46L, 47L, 48L,
                                    49L, 50L, 51L, 53L, 54L, 55L, 56L),
                       state = c("AL", "AK", "AZ", "AR", "CA", "CO", "CT", "DE", "DC", "FL", "GA", "HI", "ID", "IL", "IN", "IA", "KS", "KY",
                                 "LA", "ME", "MD", "MA", "MI", "MN", "MS", "MO", "MT", "NE", "NV", "NH", "NJ", "NM", "NY", "NC", "ND", "OH",
                                 "OK", "OR", "PA", "RI", "SC", "SD", "TN", "TX", "UT", "VT", "VA", "WA", "WV", "WI", "WY"))
stopifnot(nrow(fips_abb) == 51L)

r <- rows[, .(type, u, base = p0 * pw0, scen = p1 * pw1, base_pos = p0 * pw0 * (C0 > 0), scen_pos = p1 * pw1 * (C1 > 0), p1, p0, n_mkt)]
r[units, on = c("type", "u"), `:=`(GESTFIPS = i.GESTFIPS, ge400 = !is.na(i.fpl_proj) & i.fpl_proj >= 400)]
st <- r[, .(base_m = sum(base) / 1e6, scen_m = sum(scen) / 1e6, base_pos_m = sum(base_pos) / 1e6, scen_pos_m = sum(scen_pos) / 1e6,
            scen_ge400_m = sum(scen * ge400) / 1e6,
            # Expected UNWEIGHTED CPS persons enrolled (probability x covered members): the effective sample of each side.
            exp_cps_persons_scen = sum(p1 * n_mkt), exp_cps_persons_base = sum(p0 * n_mkt),
            exp_cps_persons_scen_ge400 = sum(p1 * n_mkt * ge400)), keyby = GESTFIPS]
st[, `:=`(change_all = base_m / scen_m - 1, change_pos = base_pos_m / scen_pos_m - 1, share_ge400_scen = scen_ge400_m / scen_m)]
mk_units <- unique(r[p1 > 0, .(type, u)])
mk_units[units, on = c("type", "u"), `:=`(GESTFIPS = i.GESTFIPS, n_mod = i.n_mod)]
smp <- mk_units[, .(n_units_mkt = .N, n_persons_mkt = sum(n_mod)), keyby = GESTFIPS]
all_u <- units[, .(n_units_all = .N, n_persons_all = sum(n_mod)), keyby = GESTFIPS]
out <- Reduce(function(a, b) merge(a, b, by = "GESTFIPS", all = TRUE), list(fips_abb, st, smp, all_u))
stopifnot(nrow(out) == 51L, !anyNA(out$scen_m))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(out[, units_rds_md5 := unname(tools::md5sum(units_rds))], file.path(out_dir, "model_by_state.csv"))
q <- function(x) round(quantile(x, c(0, 0.1, 0.25, 0.5, 0.75, 0.9, 1)), 4)
cat("change_all quantiles:\n"); print(q(out$change_all))
cat("change_pos quantiles:\n"); print(q(out$change_pos))
cat("share_ge400_scen quantiles:\n"); print(q(out$share_ge400_scen))
cat("national: change_all", round(sum(out$base_m) / sum(out$scen_m) - 1, 4), " change_pos", round(sum(out$base_pos_m) / sum(out$scen_pos_m) - 1, 4), "\n")
cat("smallest samples (expected unweighted CPS persons enrolled under enhanced):\n")
print(out[order(exp_cps_persons_scen)][1:10, .(state, exp_cps_persons_scen = round(exp_cps_persons_scen, 1), exp_cps_persons_base = round(exp_cps_persons_base, 1),
                                               exp_cps_persons_scen_ge400 = round(exp_cps_persons_scen_ge400, 1), n_units_mkt, n_units_all, scen_m = round(scen_m, 3), change_all = round(change_all, 3))])
cat("expected CPS persons enrolled (scen) quantiles:\n"); print(round(quantile(out$exp_cps_persons_scen, c(0, 0.1, 0.25, 0.5)), 1))
cat("weighted correlation (by scen_m) of change_all with share_ge400_scen:", round(cov.wt(cbind(out$change_all, out$share_ge400_scen), wt = out$scen_m, cor = TRUE)$cor[1, 2], 3), "\n")
