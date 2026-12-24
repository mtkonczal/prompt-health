# test_settings.R: settings.R, the two employer responses, and cm_params() refusing bad values.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_settings.R
source("choice_model/tests/helpers.R")
p <- cm_params(); g <- cm_params(employer_response = "gradual")

# ---- The employer response sets two things together ----
ok(is.null(p$offer_persistence_r) && all(p$offer_temp_mult < 1), "full response: no yearly rate, and temporary policies get a partial response")
ok(identical(g$offer_persistence_r, cm_gradual_rate()) && all(g$offer_temp_mult == 1), "gradual response: the yearly rate and a multiplier of 1 together")
same <- setdiff(names(p), c("employer_response", "offer_persistence_r", "offer_temp_mult"))
ok(all(vapply(same, function(n) identical(p[[n]], g[[n]]), NA)), "gradual response changes nothing else")
ok(errs(cm_params(offer_persistence_r = 0.9), "employer_response"), "the yearly rate can't be set by itself")
ok(errs(cm_params(employer_response = "gradual", offer_temp_mult = 0.4), "always 1"), "a partial temporary response can't be combined with gradual adjustment")
ok(errs(cm_params(employer_response = "slow"), "full"), "an unknown employer response is refused")
r <- c(lt25 = 0.87, s25_99 = 0.89, s100_999 = 0.92, s1000p = 0.94); rate <- function(x) cm_params(employer_response = "gradual", gradual_employer_rate = x)
ok(identical(rate(r)$offer_persistence_r, r) && identical(rate(0)$offer_persistence_r, 0), "yearly rates may differ by firm size, and may be 0")
ok(errs(cm_params(gradual_employer_rate = -1)) && errs(cm_params(gradual_employer_rate = unname(r)), "names"), "a bad yearly rate is refused even when employers respond fully")
ok(errs(rate(-0.01)) && errs(rate(1)) && errs(rate(r[1:2])) && errs(rate(stats::setNames(r, letters[1:4]))), "rates outside [0, 1), or for the wrong sizes, are refused")

# ---- Policies are off, and nothing is hidden ----
ok(!p$mbi_on && is.null(p$mandate) && identical(p$po_employer_access, "none") && p$pl119_71303_cost == 0 && p$pl119_71304_friction == 0 &&
   is.na(p$pl119_71302_repeal_from) && is.na(p$ptc_bar_71301_from), "optional policies and switches are off")
pop <- c(p$base_file, p$wealth_file, p$synthetic_firms_file); have <- file.exists(pop)
if (!any(have)) cat("skipped: the population files aren't here yet (Rscript get_data.R small)\n") else ok(length(pop) == 3L && all(have), "the population files named in settings.R exist")
code <- unlist(lapply(list.files("choice_model/R", "[.]R$", full.names = TRUE), function(f) sub("#.*$", "", readLines(f, warn = FALSE))))
ok(!any(grepl("options\\s*\\(\\s*hisim|Sys[.]getenv", code)), "the engine reads no environment variables or global options")
ok(!any(grepl("system2?\\([^)]*git", code)), "the engine doesn't call git")

# ---- Changing a setting ----
q <- cm_params(mbi_on = TRUE); ok(isTRUE(q$mbi_on) && identical(q[setdiff(names(q), "mbi_on")], p[setdiff(names(p), "mbi_on")]), "a change moves only the setting named")
ok(errs(cm_params(betta = 1), "unknown parameter name") && errs(cm_params(0.3), "named") && errs(cm_params(beta = 1, beta = 2), "duplicated"), "unknown, unnamed and repeated names are refused")
m <- c(lt25 = 0.4, s25_99 = 0.4, s100_999 = 0.3, s1000p = 0.3)
ok(identical(cm_params(offer_temp_mult = m)$offer_temp_mult, m) && errs(cm_params(offer_temp_mult = m[4:1]), "in that order") && errs(cm_params(offer_temp_mult = unname(m))) &&
   errs(cm_params(offer_temp_mult = m[1:2])) && errs(cm_params(offer_temp_mult = -0.1)), "offer_temp_mult needs the four firm sizes, in order")
ok(identical(cm_params(offer_unmatched_priv_impute = FALSE)$offer_unmatched_priv_impute, "none") && identical(cm_params(offer_unmatched_priv_impute = TRUE)$offer_unmatched_priv_impute, "dw_and_p0"),
   "offer_unmatched_priv_impute accepts TRUE and FALSE")
bad <- list(pov_scale = -1, cov_stable_sum = NA, prem_root_tol = 0, prem_inner_tol = Inf, po_fast_cache = "yes", po_warm_start = NA, offer_cycle_diag = 1,
            offer_nonworker_freeze = NA, offer_selfemp_freeze = "other", offer_unmatched_priv_impute = "bad", offer_outer_tol = 0, offer_outer_maxit = 2.5, ledger_oasdi_cap_prorate = NA,
            ledger_holder2_mtr = NA, mbi_stable_sum = NA, fam_split_dedupe = NA, prem_solver = "newton", budget_frac_hi = "a", budget_frac_hi = 0.5, esi_contrib_mode = "bogus",
            esi_prem_growth_2026 = 0, offer_mix = "bogus", fam_ecd_damp = 1.5, ptc_bar_71301_from = 2025, pl119_71302_repeal_from = 2020L)
taken <- names(bad)[!vapply(seq_along(bad), function(i) errs(do.call(cm_params, bad[i])), NA)]
ok(length(taken) == 0L, paste("bad values are refused", if (length(taken)) paste("- accepted:", paste(taken, collapse = ", "))))

# ---- Employer response of a single policy ----
y5 <- policy_employers(p, "year5")
ok(near(y5$offer_persistence_r, p$gradual_employer_rate^5) && all(y5$offer_temp_mult == 1) && identical(policy_employers(p, "full"), p), "year5 leaves r^5 of the old offer and sets the multiplier to 1; full changes nothing")
ok(errs(run_policy(list(prm = p), "credits_temporary", "year5"), "end after 3 years") && errs(policy_base(employer_response = "gradual"), "year1") && errs(run_policy(list(prm = p), "medicare"), "Unknown policy"),
   "a policy can't be scored after it ends, and mistakes get a clear message")
