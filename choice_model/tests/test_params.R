# =============================================================================
# test_params.R
# Fast unit tests for cm_params(), v0.2 configs (L and A), and override guards.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) {
  r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e))
  !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE))
}

# 1. Both v0.2 configs load cleanly. v0.2.1 (docs/v021_decisions.md V7): L has theta = 0, the BDS offer_temp_mult vector
#    and the refit beta; Calibration A is retired and left at its v0.2.0 values, so it differs from L in exactly those fields.
pL <- cm_params_from_config("choice_model/config/v02_literature.R")
pA <- cm_params_from_config("choice_model/config/v02_anchored_2026.R")

ok(identical(pL$utility_form, "2021") && isTRUE(pL$un_wealth) && pL$spend_scale == 1,
   "L config uses 2021 log utility, SCF wealth, spend_scale = 1")
ok(abs(pL$beta_single_2021 - 58.500831016448) < 1e-9 && abs(pL$beta_family_2021 - 58.500831016448) < 1e-9,
   "L config beta_2021 = 58.5008")
ok(pL$un_debt_theta_2021 == 0 && pL$un_debt_theta == 0, "L config theta = 0 (v0.2.1 fallback)")
ok(identical(pL$offer_temp_mult, c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309)),
   "L config offer_temp_mult = BDS m_s vector")
ok(abs(pA$beta_single_2021 - 25.0107547397275) < 1e-9 && abs(pA$beta_family_2021 - 25.0107547397275) < 1e-9,
   "A config beta_2021 = 25.0108")
v021_fields <- c("beta_single_2021", "beta_family_2021", "beta", "un_debt_theta_2021", "un_debt_theta", "offer_temp_mult")
ok(identical(pL[setdiff(names(pL), v021_fields)], pA[setdiff(names(pA), v021_fields)]),
   "retired A config matches L on every field except beta, theta and offer_temp_mult")

# 2. Policy modules default OFF in both L and A
ok(!isTRUE(pL$mbi_on) && identical(pL$po_employer_access, "none") && pL$pl119_71303_cost == 0 &&
   pL$pl119_71304_friction == 0 && is.na(pL$pl119_71302_repeal_from) && is.na(pL$ptc_bar_71301_from),
   "optional policy modules default OFF in L")

# 3. Override validation guards
ok(errs(cm_params(betta = 1), "unknown parameter name(s): betta"), "unknown override name errors")
ok(errs(cm_params(beta = 1, fam_mcd_keep = TRUE), "fam_mcd_keep"), "pruned field rejected")
ok(errs(cm_params(pov_scale = -1)), "negative pov_scale rejected")
ok(errs(cm_params(utility_form = "9999")), "invalid utility_form rejected")
m4 <- c(lt25 = 0.411, s25_99 = 0.371, s100_999 = 0.338, s1000p = 0.309)
ok(!errs(cm_params(offer_temp_mult = 0.4)), "scalar offer_temp_mult accepted")
ok(identical(cm_params(offer_temp_mult = m4)$offer_temp_mult, m4), "per-size offer_temp_mult accepted")
ok(errs(cm_params(offer_temp_mult = m4[c(4, 3, 2, 1)]), "in that order"), "reordered offer_temp_mult names rejected")
ok(errs(cm_params(offer_temp_mult = unname(m4)), "in that order"), "unnamed per-size offer_temp_mult rejected")
ok(errs(cm_params(offer_temp_mult = c(lt25 = 0.4, s25_99 = 0.4))), "wrong-length offer_temp_mult rejected")
ok(errs(cm_params(offer_temp_mult = -0.1)), "negative offer_temp_mult rejected")

# 4. Config override plumbing
pL_ov <- cm_params_from_config("choice_model/config/v02_literature.R", mbi_on = TRUE)
ok(isTRUE(pL_ov$mbi_on) && pL_ov$beta_single_2021 == pL$beta_single_2021,
   "cm_params_from_config applies explicit overrides without altering other fields")

# 5. Static guard: no active options(hisim.*) calls in choice_model/R
r_files <- list.files("choice_model/R", pattern = "[.]R$", full.names = TRUE)
opt_hits <- unlist(lapply(r_files, function(f) {
  ls <- sub("#.*$", "", readLines(f, warn = FALSE))
  grep("options\\s*\\(\\s*hisim", ls)
}))
ok(length(opt_hits) == 0L, "no active options(hisim.*) calls in choice_model/R")

cat("ALL PASS (test_params.R)\n")
