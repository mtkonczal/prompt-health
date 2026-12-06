# =============================================================================
# t6_credit_check.R (copy of premium_coverage_check.R with env overrides)
# Does the premium gap matter for coverage? (session 9, 2026-11-26)
#
# Every configuration so far gives a benchmark premium response to enhanced
# credits of about -3% to -5.6%, against CBO's -7.6% (61734, 10-year average)
# to -9.0% (S. 3385, 2028). This script forces the nongroup premium factor to
# CBO's values and reports coverage and premium-tax-credit (PTC) outlays at
# each, holding the model's behavior fixed. If coverage barely moves, the gap
# is mainly a cost (PTC) question, not a coverage question.
#
# Scenarios (enhanced credits vs the current-law base at factor 1):
#   phi = 1 (static), the model's own solved phi, and forced phi = 0.924,
#   0.918, 0.910 (CBO -7.6%, -8.2%, -9.0%). With one premium factor all
#   tiers scale alike. With silver-only CSR loading (prm$silver_load) the
#   solved loop prices tiers separately; forced scenarios then scale the
#   solved tier factors so the benchmark (silver) hits the target, keeping
#   the tiers' relative prices (fixed 2026-11-26: the first version applied
#   one factor to every tier, which made bronze and gold too cheap).
# Household-only, and with the employer offer response (kappa 1.879e-4;
# offer drops recomputed at each phi).
# PTC outlays: sum over marketplace choices of min(credit, plan premium),
# singles and families' own marketplace alternatives (the worker-ESI plus
# family-marketplace alternatives are left out: small, and their credit is
# not returned separately). Annual, billions, base-year 2026 dollars.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/premium_coverage_check.R
# CM_R_DIR (optional): a copy of choice_model/R to source (e.g. a git archive
# of a commit while other sessions edit the working tree).
# Writes choice_model/output/premium_coverage_check_<stamp>.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
rdir <- Sys.getenv("CM_R_DIR", file.path(root, "choice_model/R"))
for (f in sort(list.files(rdir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
prm <- cm_params_from_env(); sch <- applicable_pct_schedules()
# t6 copy: beta, theta and the permanent offer kappa from the environment (as fit_offers.R); output tagged s15_t6.
if (nzchar(Sys.getenv("HISIM_FIT_BETA"))) prm$beta <- as.numeric(Sys.getenv("HISIM_FIT_BETA"))
if (nzchar(Sys.getenv("HISIM_FIT_THETA"))) prm$un_debt_theta <- as.numeric(Sys.getenv("HISIM_FIT_THETA"))
if (nzchar(Sys.getenv("HISIM_OFFER_KAPPA"))) prm$offer_kappa <- as.numeric(Sys.getenv("HISIM_OFFER_KAPPA"))
cat(sprintf("Code: %s; utility %s; beta %.2e, theta %.3f, spend_scale %.4f; silver_load %s\n", rdir, prm$utility_form,
            prm$beta, prm$un_debt_theta, prm$spend_scale, isTRUE(prm$silver_load)))
p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)

tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
ptc_outlay <- function(e) {
  mk <- c(B = "mB", S = "mS", G = "mG")
  s <- sum(S$d$wgt * rowSums(sapply(names(mk), function(t) e$sP[, mk[[t]]] * pmin(e$sp$ptc, e$sp$gross[, t]))))
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  fv <- tier_factor(e$fac_used)
  g_on <- sweep(e$fp$gross1[, c("mB", "mS", "mG")], 2, fv[c("B", "S", "G")], "*")   # gross at the scenario factors
  f <- sum(fw * rowSums(sapply(1:3, function(j) e$fP[, mk[[j]]] * pmin(e$fp$ptc, g_on[, j]))))
  (s + f) / 1e9
}
# Factor(s) for a benchmark change: one number, or the solved tier factors scaled to it.
fac_for <- function(lp, phi_b) if (is.null(lp$factors)) phi_b else lp$factors * (phi_b / lp$factors[["S"]])
row <- function(e, label, phi, fac = phi) {
  e$phi_used <- phi; e$fac_used <- fac
  data.table(scenario = label, premium_pct = 100 * (phi - 1),
             insured = -(tot(e, "UN") - tot(b, "UN")), marketplace = tot(e, "MKT") - tot(b, "MKT"),
             employer = tot(e, "ESI") - tot(b, "ESI"), medicaid = tot(e, "MCD") - tot(b, "MCD"),
             outside = tot(e, "OFF") - tot(b, "OFF"), ptc_outlay_b = ptc_outlay(e))
}
b$phi_used <- 1; b$fac_used <- 1
base_ptc <- ptc_outlay(b)

# ---- Household only ----
lp <- solve_premiums(S, F, prm, sch$enhanced, b$R, verbose = FALSE, base = b)
phis <- c(static = 1, model = lp$phi, cbo_61734 = 0.924, cbo_steady = 0.918, cbo_s3385 = 0.910)
hh <- rbindlist(lapply(names(phis), function(k) {
  fac <- if (k == "static") 1 else fac_for(lp, phis[[k]])
  row(eval_both(S, F, prm, sch$enhanced, fac), k, phis[[k]], fac)
}))
hh[, offers := "off"]

# ---- With the employer offer response (drops recomputed at each phi) ----
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
wb <- eo_wtp(S, F, V0, prm, sch$current_law_2026, 1)
pick <- function(w) { out <- numeric(nrow(h)); for (s in c("s", "f1", "f2")) out[h$src == s] <- w[[s]][h[src == s, row]]; out }
eo <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, prm$offer_kappa, V0 = V0, h = h, base = b)
phis_o <- c(static = 1, model = eo$phi, cbo_61734 = 0.924, cbo_steady = 0.918, cbo_s3385 = 0.910)
of <- rbindlist(lapply(names(phis_o), function(k) {
  fac <- if (k == "static") 1 else fac_for(eo, phis_o[[k]])
  ws <- eo_wtp(S, F, V0, prm, sch$enhanced, fac)
  dv <- eo_drop_vectors(eo_drop_probs(h, pick(ws) - pick(wb), prm$offer_kappa), S, F)
  row(eval_both_offers(S, F, prm, sch$enhanced, fac, V0, dv), k, phis_o[[k]], fac)
}))
of[, offers := "on"]

out <- rbind(hh, of)
out[, ptc_change_b := ptc_outlay_b - base_ptc]
num <- setdiff(names(out), c("scenario", "offers"))
out[, (num) := lapply(.SD, round, 2), .SDcols = num]
cat(sprintf("\nBase-year PTC outlay (current law, modeled pool): $%.1fB\n", base_ptc))
options(width = 200); print(out[, c("offers", "scenario", num), with = FALSE])
fn <- file.path(root, sprintf("choice_model/output/s15_t6_credit_check_%s%s.csv", stamp, Sys.getenv("HISIM_PROGRESS_TAG")))
fwrite(out, fn); cat("Wrote", fn, "\n")
