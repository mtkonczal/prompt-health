# =============================================================================
# test_params.R   (NewPath Phase 1, task 2)
# Unit tests for the explicit configuration constructor cm_params(preset, ...):
#   1. defaults equal the pre-refactor no-environment values, field by field, against an in-tree reference copy of
#      choice_model/R (default: choice_model/tests/reference/aa74f84/R, the v0.9 anchor; or pass a directory as the first argument);
#   2. overrides work and are validated (unknown, unnamed, duplicated and bad-valued names error);
#   3. the environment is NOT read by cm_params(); the legacy shim cm_params_from_env() reproduces the reference's
#      environment behavior field by field;
#   4. pov_scale and prem_scale plumb through (poverty_line_2025(), person_benchmark(), build_singles(), proj_inputs());
#   5. static guards: no Sys.getenv in choice_model/R/ outside the legacy shim, no options(hisim.*), and no script
#      masks readRDS() or source().
# Run from the project root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_params.R [<ref_R_dir>]
# Needs the person file (data/processed/base_file/asec2026_persons_v4.rds) for part 4; that part is skipped, loudly,
# if the file is absent.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
near <- function(a, b, tol = 1e-9) isTRUE(all(abs(a - b) < tol))
errs <- function(expr, pattern = NULL) {
  r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e))
  !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE))
}

# ---- Reference code (the old constructor, which reads the environment) ------------------------------------
a <- commandArgs(trailingOnly = TRUE)
ref_dir <- if (length(a)) a[1] else file.path(root, "choice_model/tests/reference/aa74f84/R")
if (!dir.exists(ref_dir)) stop("Reference directory not found: ", ref_dir, " (pass <ref_R_dir> explicitly).", call. = FALSE)
ref <- new.env()
for (f in sort(list.files(ref_dir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) sys.source(f, envir = ref)
hisim_vars <- function() grep("^HISIM_", names(Sys.getenv()), value = TRUE)
clear_env <- function() { v <- hisim_vars(); if (length(v)) Sys.unsetenv(v); invisible(v) }
clear_env()
with_env <- function(env, code) {   # sets HISIM_* for `code`, then unsets them
  do.call(Sys.setenv, as.list(env)); on.exit(Sys.unsetenv(names(env))); force(code)
}
new_fields <- c("fam_obs_tie2", "fam_pub_dominance", "pov_scale", "pov_guideline_year", "prem_scale", "proj_parts", "emp_reweight", "esi_share_g", "plan_data_dir", "wealth_file", "beta_single_2021", "beta_family_2021", "synthetic_firms_file", "offer_kappa_size", "offer_temp_mult", "regularize_shifters",
                "esi_contrib_mode", "esi_prem_growth_2026", "esi_contrib_seed",
                "esi_passthrough", "esi_passthrough_fica", "esi_passthrough_oasdi_cap", "esi_passthrough_reporters", "offer_mix", "offer_two_way", "offer_gain_scale", "offer_gain_dw",
                "fam_ecd_shifter", "fam_ecd_damp", "fam_ecd_cells", "fam_ecd_epo", "fam_ecd_dtype", "fam_ecd_newton", "sg_par", "sg_par_p", "sg_par_oop", "sg_par_cells", "sg_mcd_oop_1925",
                "ledger_age_19_25_ratio", "ledger_dual_cost_share", "esi_decline_passthrough", "ledger_state_fmap", "ledger_bhp_1332", "base_file", "ledger_esi_budget_split", "ledger_chip_reading", "new_mcd_decay_fpl0", "new_mcd_decay_rate",
                "esi_ee1_tier", "esi_ee1_contrib_ratio", "esi_ee1_prem_ratio", "ecd_cal_mode", "ecd_target_dual_m", "ecd_penalty",
                "mbi_on", "mbi_min_age", "mbi_design", "mbi_pool", "mbi_ptc_elig", "mbi_ptc_peg", "mbi_cobra_retiree", "mbi_cobra_mult", "mbi_retiree_share",
                "mbi_price_ratio", "mbi_source_prices", "mbi_admin", "mbi_wrap_load", "mbi_ma_moop", "mbi_ma_util", "mbi_cost_share", "mbi_delta", "mbi_lambda",
                "tau_norm", "fam_tau_scale", "base_align_mkt_u65", "ptc_bar_71301_from",   # Phase 4-5 / MediKids Phase A-B: default OFF, so the model is unchanged
                "mbi_cost_65p", "pl119_71303_cost", "pl119_71304_friction", "po_employer_access", "po_inertia_y1",   # Step 6 Wave 0: default OFF
                "pl119_71302_repeal_from")   # Step 6 Wave 2: default OFF
pruned_fields <- c("fam_mcd_keep", "beta_2021")
same_fields <- function(new, old, label) {
  common <- setdiff(names(old), pruned_fields)
  miss <- setdiff(common, names(new)); extra <- setdiff(names(new), c(names(old), new_fields))
  bad <- common[!vapply(common, function(n) n %in% names(new) && identical(new[[n]], old[[n]]), NA)]
  ok(!length(miss) && !length(extra) && !length(bad),
     sprintf("%s: all %d reference fields identical (missing: %s; unexpected extra: %s; differing: %s)", label, length(common),
             paste(miss, collapse = ",") %||% "", paste(extra, collapse = ",") %||% "", paste(bad, collapse = ",") %||% ""))
}
`%||%` <- function(a, b) if (is.null(a) || !nzchar(a)) "none" else a

# ---- 1. Defaults equal the old no-environment values ---------------------------------------------------------
same_fields(cm_params("s14"), ref$cm_params(), "preset s14 (frozen since D72) vs reference with no HISIM_* set")
same_fields(cm_params(preset = "p2"), with_env(c(HISIM_DEFAULTS = "p2"), ref$cm_params()), "preset p2 vs reference with HISIM_DEFAULTS=p2")
pd <- cm_params("s14")   # D72: s14 is the frozen pre-D72 preset; the default is d72 (anchors below)
ok(pd$pov_scale == 1 && pd$prem_scale == 1 && identical(pd$proj_parts, c("pop", "price", "income")) && isFALSE(pd$emp_reweight) &&
     pd$esi_share_g == 0, "new fields default to the neutral values (pov_scale 1, prem_scale 1, all projection parts, no reweight, share growth 0)")
ok(!"fam_mcd_keep" %in% names(pd), "fam_mcd_keep (HISIM_FAM_MCDKEEP) is pruned")
ok(pd$beta == 1.05e-3 && pd$un_debt_theta == 0.030 && pd$offer_kappa == 2.45e-4 && pd$offer_kappa_temp == 9.75e-5 &&
     identical(pd$spend_scale, 1 / 1.1253), "s14 anchors: beta 1.05e-3, theta 0.030, kappa 2.45e-4 / 9.75e-5, spend_scale 1/1.1253")
pdd <- cm_params()
ok(identical(cm_params(preset = "d72"), pdd), "preset d72 is the default (D72)")
ok(pdd$beta == 8.29521875056407e-4 && pdd$un_debt_theta == 0.0255193037350682 && pdd$offer_kappa == 1.69457338866767e-4 &&
     pdd$offer_kappa_temp == 6.74371042428972e-5 && identical(pdd$fam_tau_scale, "member") && identical(pdd$tau_norm, "S") &&
     identical(pdd$spend_scale, 1 / 1.1253), "d72 anchors: beta 8.2952e-4, theta 0.025519, kappa 1.6946e-4 / 6.7437e-5, fam_tau_scale member (D72 refit)")
d72_only <- c("beta", "un_debt_theta", "offer_kappa", "offer_kappa_temp", "fam_tau_scale", "fam_obs_tie2", "fam_pub_dominance")
ok(identical(pdd[setdiff(names(pdd), d72_only)], pd[setdiff(names(pd), d72_only)]), "d72 differs from s14 only in beta, theta, kappa, kappa_temp, fam_tau_scale, fam_obs_tie2, fam_pub_dominance (D87)")
ok(isTRUE(pdd$fam_obs_tie2) && isFALSE(pd$fam_obs_tie2) && isFALSE(cm_params("p2")$fam_obs_tie2) && isFALSE(cm_params("p4s14")$fam_obs_tie2) && isTRUE(cm_params("p4")$fam_obs_tie2), "D87 fam_obs_tie2: TRUE in d72 and p4, FALSE in s14, p4s14, p2")
ok(isTRUE(pdd$fam_pub_dominance) && isFALSE(pd$fam_pub_dominance) && isFALSE(cm_params("p2")$fam_pub_dominance) && isFALSE(cm_params("p4s14")$fam_pub_dominance) && isTRUE(cm_params("p4")$fam_pub_dominance), "D87 fam_pub_dominance: TRUE in d72 and p4, FALSE in s14, p4s14, p2")
ok(identical(pd$fam_tau_scale, "hiu") && identical(cm_params("p2")$fam_tau_scale, "hiu"), "s14 and p2 keep fam_tau_scale \"hiu\"")
pp4s <- cm_params("p4s14")
ok(identical(pp4s[setdiff(names(pp4s), c("offer_mix", "offer_two_way", "esi_passthrough", "esi_passthrough_oasdi_cap", "ledger_esi_budget_split"))],
             pd[setdiff(names(pd), c("offer_mix", "offer_two_way", "esi_passthrough", "esi_passthrough_oasdi_cap", "ledger_esi_budget_split"))]) &&
     identical(pp4s$fam_tau_scale, "hiu") && isTRUE(pp4s$offer_two_way), "p4s14 (frozen pre-D72 p4) = s14 + the Phase 4 employer switches")
pp4 <- cm_params("p4")
ok(isTRUE(pp4$esi_passthrough) && isTRUE(pp4$esi_passthrough_oasdi_cap) && identical(pp4$offer_mix, "firm_avg") &&
     isTRUE(pp4$offer_two_way) && isTRUE(pp4$ledger_esi_budget_split) && identical(pp4$esi_contrib_mode, "flat") &&
     pp4$beta == pdd$beta && pp4$un_debt_theta == pdd$un_debt_theta && pp4$offer_kappa == pdd$offer_kappa &&
     pp4$offer_kappa_temp == pdd$offer_kappa_temp && identical(pp4$fam_tau_scale, "member") &&
     identical(pp4[setdiff(names(pp4), c("offer_mix", "offer_two_way", "esi_passthrough", "esi_passthrough_oasdi_cap", "ledger_esi_budget_split"))],
               pdd[setdiff(names(pdd), c("offer_mix", "offer_two_way", "esi_passthrough", "esi_passthrough_oasdi_cap", "ledger_esi_budget_split"))]),
   "preset p4 = d72 + T2a+OASDI cap, T2c firm_avg, T2d two-way, and budget split, keeping flat T2b (D72)")

# ---- 2. Overrides work and are validated -----------------------------------------------------------------------
po <- cm_params(beta = 2e-3, un_debt_theta = 0.05, esi_plan = list(D = 1, c1 = 0.5, M = 2), generosity = TRUE, gen_csr_idf = c(1, 1, 1), fam_segment_types = "ESI")
ok(po$beta == 2e-3 && po$un_debt_theta == 0.05 && identical(po$esi_plan, list(D = 1, c1 = 0.5, M = 2)) && po$generosity &&
     identical(po$gen_csr_idf, c(1, 1, 1)) && identical(po$fam_segment_types, "ESI"), "overrides replace the named fields (scalars, lists, vectors)")
ok(identical(po$offer_kappa, pdd$offer_kappa) && identical(po$tier_ded, pdd$tier_ded), "fields not overridden are unchanged (default d72)")
ok(errs(cm_params(betta = 1), "unknown parameter name(s): betta"), "an unknown name is an error (typo guard)")
ok(errs(cm_params(beta = 1, fam_mcd_keep = TRUE), "fam_mcd_keep"), "the pruned field fam_mcd_keep is rejected as unknown")
ok(errs(cm_params(1)), "an unnamed override is an error")
ok(errs(cm_params(beta = 1, beta = 2), "duplicated"), "a duplicated override is an error")
ok(errs(cm_params(preset = "s11")), "an unknown preset is an error")
ok(errs(cm_params(prem_scale = 0)) && errs(cm_params(prem_scale = c(1, 2))) && errs(cm_params(pov_scale = -1)), "prem_scale and pov_scale must be positive scalars")
ok(errs(cm_params(pov_guideline_year = 2026)) && errs(cm_params(pov_guideline_year = c(2024, 2025))) && cm_params(pov_guideline_year = 2024)$pov_guideline_year == 2024 &&
     cm_params()$pov_guideline_year == 2025, "pov_guideline_year must be 2024 or 2025 and defaults to 2025")
ok(errs(cm_params(proj_parts = c("pop", "wages"))), "proj_parts is validated")
ok(is.na(pdd$mbi_cost_65p) && pdd$pl119_71303_cost == 0 && pdd$pl119_71304_friction == 0 && identical(pdd$po_employer_access, "none") && pdd$po_inertia_y1 == 1 &&
     errs(cm_params(mbi_pool = "merged_65p"), "needs mbi_cost_65p") && identical(cm_params(mbi_pool = "merged_65p", mbi_cost_65p = 15000)$mbi_pool, "merged_65p") && cm_params(mbi_cost_65p = 15000)$mbi_cost_65p == 15000 &&
     errs(cm_params(po_employer_access = "large")) && errs(cm_params(po_inertia_y1 = 0)) && errs(cm_params(pl119_71303_cost = -1)),
   "Step 6 Wave 0 fields: neutral defaults; merged_65p needs mbi_cost_65p (G3); bad values rejected")
ok(errs(cm_params(real_plans = "all"), "real_plans"), "real_plans accepts TRUE, FALSE, prices or designs only")
pr0 <- cm_params(real_plans = FALSE); ok(isFALSE(pr0$real_plans) && is.null(pr0$tier_ratio_state), "real_plans = FALSE: no state tier ratios, representative designs")
prp <- cm_params(real_plans = "prices")
ok(isTRUE(prp$real_plans) && identical(prp$real_plan_parts, "prices") && !is.null(prp$tier_ratio_state) && identical(prp$tier_ded, pr0$tier_ded),
   "real_plans = \"prices\": state tier ratios only, designs stay representative")
prd <- cm_params(real_plans = "designs")
ok(identical(prd$real_plan_parts, "designs") && is.null(prd$tier_ratio_state) && identical(prd$tier_ded, pd$tier_ded), "real_plans = \"designs\": CMS designs only")
ok(errs(cm_params(plan_data_dir = "no/such/dir")), "plan_data_dir is used (a missing directory fails)")
p21 <- cm_params(utility_form = "2021")
ok(p21$beta == p21$beta_single_2021 && p21$un_debt_theta == p21$un_debt_theta_2021, "utility_form = \"2021\" takes the 2021 beta and theta")
p21b <- cm_params(utility_form = "2021", beta = 30)
ok(p21b$beta == 30 && p21b$un_debt_theta == p21b$un_debt_theta_2021, "an explicit beta override wins over the 2021 beta")

# ---- 3. The environment is not read by cm_params(); the legacy shim maps it ------------------------------------------
env_all <- c(HISIM_SPEND_SCALE = "0.79", HISIM_GENEROSITY = "1", HISIM_GEN_EPS = "0.3", HISIM_GEN_FORM = "csr", HISIM_GEN_CSR_IDF = "1,1,1",
             HISIM_FAM_SEGMENT = "1", HISIM_FAM_SEGMENT_TYPES = "ESI", HISIM_FAM_SEGMENT_DAMP = "0.4", HISIM_TRANSITION = "1",
             HISIM_TRANS_LAMBDA_COV = "0.72", HISIM_MCD_BAR = "0", HISIM_DEBT_FULL_FPL = "100", HISIM_FAMILY_GLITCH = "2",
             HISIM_UN_WEALTH = "1", HISIM_THETA_W_CUT = "5000", HISIM_THETA_W_LOW = "0.5", HISIM_OFF_DOMINANCE = "0", HISIM_SILVER_LOAD = "0")
with_env(env_all, { pe <- cm_params(); ps <- cm_params_from_env(); pr <- ref$cm_params() })
ok(identical(pe, pdd), "cm_params() ignores every HISIM_* variable")
same_fields(ps, pr, "legacy shim vs the reference constructor, 18 variables set")
same_fields(with_env(c(HISIM_REAL_PLANS = "prices"), cm_params_from_env()), with_env(c(HISIM_REAL_PLANS = "prices"), ref$cm_params()), "shim, HISIM_REAL_PLANS=prices")
same_fields(with_env(c(HISIM_REAL_PLANS = "0", HISIM_UTILITY_FORM = "2021"), cm_params_from_env()),
            with_env(c(HISIM_REAL_PLANS = "0", HISIM_UTILITY_FORM = "2021"), ref$cm_params()), "shim, real plans off and the 2021 form")
same_fields(with_env(c(HISIM_DEFAULTS = "p2", HISIM_REAL_PLANS = "designs"), cm_params_from_env()),
            with_env(c(HISIM_DEFAULTS = "p2", HISIM_REAL_PLANS = "designs"), ref$cm_params()), "shim, HISIM_DEFAULTS=p2 with designs only")
same_fields(cm_params_from_env(), ref$cm_params(), "shim with nothing set")
ok(errs(with_env(c(HISIM_FAM_MCDKEEP = "1"), cm_params_from_env()), "pruned"), "shim: HISIM_FAM_MCDKEEP=1 is an error (switch pruned)")
ok(errs(with_env(c(HISIM_DEFAULTS = "p3"), cm_params_from_env())), "shim: an unknown HISIM_DEFAULTS is an error")
q <- with_env(c(HISIM_PROJ_PARTS = "pop,income", HISIM_EMP_REWEIGHT = "1", HISIM_ESI_SHARE_G = "0.005", HISIM_WEALTH_FILE = "x.rds", HISIM_PLAN_DATA = "choice_model/data"), cm_params_from_env())
ok(identical(q$proj_parts, c("pop", "income")) && isTRUE(q$emp_reweight) && q$esi_share_g == 0.005 && q$wealth_file == "x.rds", "shim maps the projection variables to proj_parts, emp_reweight, esi_share_g and wealth_file")
ok(identical(cm_base_file(root), file.path(root, "data/processed/base_file/asec2026_persons_v4.rds")) &&
     identical(with_env(c(HISIM_BASE_FILE = "data/x.rds"), cm_base_file(root)), cm_base_file(root)) &&
     identical(with_env(c(HISIM_BASE_FILE = "data/x.rds"), cm_base_file_from_env(root)), file.path(root, "data/x.rds")),
   "cm_base_file() ignores HISIM_BASE_FILE; cm_base_file_from_env() honours it")

# ---- 3b. Config files (choice_model/config/) ----------------------------------------------------------------------
ok(identical(cm_params_from_config("choice_model/config/s14.R"), cm_params("s14")), "config s14.R gives cm_params(\"s14\") exactly")
ok(identical(cm_params_from_config("choice_model/config/d72.R"), cm_params()), "config d72.R gives cm_params() (the D72 default) exactly")
ok(identical(cm_params_from_config("choice_model/config/p4.R"), cm_params("p4")), "config p4.R gives cm_params(\"p4\") exactly")
pA <- cm_params_from_config("choice_model/config/configA.R")
cfgA <- cm_read_config("choice_model/config/configA.R")
ok(identical(names(cfgA), c("preset", "overrides")) && identical(cfgA$preset, "s14"), "config files return list(preset, overrides)")
# Config A against the numbers printed in the session 15d report (parsed from the text, not retyped here).
rpt <- readLines("docs/research/session15/session15d_t9_report.md", warn = FALSE)
tab <- function(label) as.numeric(sub("^\\|[^|]*\\|\\s*([0-9.e-]+)\\s*\\|.*$", "\\1", rpt[grepl(label, rpt, fixed = TRUE) & grepl("^\\| ", rpt)][1]))
ok(pA$un_debt_theta == tab("| theta (R0) |") && pA$beta == tab("| beta, with permanent kappa") && pA$offer_kappa == tab("| permanent kappa (employer)") &&
     pA$offer_kappa_temp == tab("| temporary kappa (employer)"), "config A theta, beta and both kappas equal the session 15d report's fitted table")
sp_rpt <- as.numeric(sub(".*= \\(1/1\\.1253\\) x S = ([0-9.]+).*", "\\1", rpt[grepl("HISIM_SPEND_SCALE = (1/1.1253) x S", rpt, fixed = TRUE)][1]))
sc_rpt <- as.numeric(sub(".*scaled by S = ([0-9.]+).*", "\\1", rpt[grepl("premium level scaled by S", rpt, fixed = TRUE)][1]))
ok(pA$spend_scale == sp_rpt && pA$prem_scale == sc_rpt && isTRUE(pA$fam_segment) && isFALSE(pA$generosity),
   sprintf("config A spend_scale %.6f and prem_scale %.2f equal the report; segment ON, generosity OFF", sp_rpt, sc_rpt))
ok(identical(pA[setdiff(names(pA), names(cfgA$overrides))], pd[setdiff(names(pd), names(cfgA$overrides))]), "config A changes only its seven listed fields")
ok(cm_params_from_config("choice_model/config/configA.R", beta = 9e-4)$beta == 9e-4 && cm_params_from_config("choice_model/config/configA.R", beta = 9e-4)$offer_kappa == 2.304e-4,
   "overrides passed to cm_params_from_config() win over the file")
ok(errs(cm_params_from_config("choice_model/config/no_such.R"), "not found") && errs(cm_params_from_config("choice_model/config/configA.R", betta = 1), "unknown"), "bad path and unknown override names error")
ok(identical(with_env(c(HISIM_CONFIG = "choice_model/config/configA.R"), cm_params_from_env()), pA), "shim: HISIM_CONFIG alone equals cm_params_from_config()")
pL <- with_env(c(HISIM_CONFIG = "choice_model/config/configA.R", HISIM_FAM_SEGMENT = "0", HISIM_SPEND_SCALE = "0.8"), cm_params_from_env())
ok(isFALSE(pL$fam_segment) && pL$spend_scale == 0.8 && pL$beta == 1.085e-3 && pL$prem_scale == 0.89, "shim: HISIM_CONFIG is the base layer, other HISIM_* variables go on top")
ok(identical(cm_params_from_env(), cm_params("s14")), "shim with nothing set equals cm_params(\"s14\") (the legacy shim keeps the pre-D72 default)")

# ---- 4. pov_scale and prem_scale plumb through ---------------------------------------------------------------------
ok(near(poverty_line_2025(c(1, 2, 4, 1, 1), c(6L, 6L, 6L, 2L, 15L), pov_scale = 0.8), 0.8 * c(15650, 21150, 32150, 19550, 17990)),
   "poverty_line_2025(pov_scale): scales every guideline")
ok(near(poverty_line(c(1, 2, 4, 1, 1), c(6L, 6L, 6L, 2L, 15L), year = 2024L), c(15060, 20440, 31200, 18810, 17310)) &&
     near(poverty_line(c(3, 3, 3), c(6L, 2L, 15L), 0.9, 2024L), 0.9 * c(15060 + 2 * 5380, 18810 + 2 * 6730, 17310 + 2 * 6190)) &&
     identical(poverty_line(c(1, 3, 5), c(6L, 2L, 15L), 0.8, 2025L), poverty_line_2025(c(1, 3, 5), c(6L, 2L, 15L), 0.8)) &&
     identical(poverty_line(3L, 6L, 1, NULL), poverty_line_2025(3L, 6L)), "poverty_line(year): 2024 and 2025 HHS guidelines, 48 states, Alaska, Hawaii; 2025 is the default")
ok(identical(poverty_line_2025(3L, 6L), poverty_line_2025(3L, 6L, 1)) && is.null(getOption("hisim.pov_scale")), "pov_scale defaults to 1 and no hisim.pov_scale option exists")
bf <- cm_base_file(root)
if (!file.exists(bf)) {
  cat("SKIP person-file tests: ", bf, " not found\n")
} else {
  p <- readRDS(bf)
  # person_benchmark(): the one place prem_scale acts.
  b1 <- data.table::copy(p); person_benchmark(b1)
  b9 <- data.table::copy(p); person_benchmark(b9, 0.89)
  rel <- function(x, y) max(abs(x - y) / pmax(abs(y), 1e-9), na.rm = TRUE)
  ok(rel(b9$base21, 0.89 * b1$base21) < 1e-12 && rel(b9$bench_own, 0.89 * b1$bench_own) < 1e-12 && rel(b9$bench_imputed, 0.89 * b1$bench_imputed) < 1e-12,
     "person_benchmark(prem_scale = 0.89): state base premium, own benchmark and imputed benchmark scale by 0.89")
  ok(rel(b9$bench_share, b1$bench_share) < 1e-12, "... and the benchmark share is unchanged")
  b1b <- data.table::copy(p); person_benchmark(b1b, 1)
  ok(identical(b1b$bench_own, b1$bench_own) && identical(b1b$base21, b1$base21), "prem_scale = 1 is bit-identical to the unscaled benchmark")
  # Same as the retired readRDS() mask: scale pe_slcsp_tu on the file, then person_benchmark(); bit-identical by construction.
  bm <- data.table::copy(p); bm[, pe_slcsp_tu := pe_slcsp_tu * 0.89]; person_benchmark(bm)
  ok(identical(bm$bench_own, b9$bench_own) && identical(bm$base21, b9$base21), "prem_scale = 0.89 equals scaling pe_slcsp_tu on the file (what t9_prelude.R did), bit for bit")
  # build_singles(): prm$prem_scale scales the benchmark, not the worker contribution; prm$pov_scale moves projected income.
  s1 <- build_singles(p, cm_params()); s9 <- build_singles(p, cm_params(prem_scale = 0.89))
  ok(rel(s9$d$bench_own, 0.89 * s1$d$bench_own) < 1e-12, "build_singles: prm$prem_scale scales singles' benchmark premium")
  ok(identical(cm_params(prem_scale = 0.89)$esi_ee_contrib_single, cm_params()$esi_ee_contrib_single), "... while worker contributions are not scaled")
  gchk <- cm_check_pov_guideline(p, cm_params())
  ok(!is.null(gchk) && abs(gchk[["rel_gap"]]) < 0.005 && errs(cm_check_pov_guideline(p, cm_params(pov_guideline_year = 2024)), "Poverty guideline vintage"),
     "cm_check_pov_guideline: the 2026 file matches the 2025 guideline within 0.5% and fails against the 2024 guideline")
  sp <- build_singles(p, cm_params(pov_scale = 0.9))
  chg <- s1$d$fpl_proj != s1$d$fpl & s1$d$magi_proj > 0
  ok(any(chg) && near(sp$d$magi_proj[chg] / s1$d$magi_proj[chg], 0.9, 1e-12) && identical(sp$d$magi_proj[s1$d$fpl_proj == s1$d$fpl], s1$d$magi_proj[s1$d$fpl_proj == s1$d$fpl]),
     "build_singles: prm$pov_scale rescales projected MAGI only where it is rebuilt from projected FPL (CMS-mapped enrollees)")
  rm(b1, b9, b1b, bm, s1, s9, sp); invisible(gc())
  # Families: prem_scale reaches build_families() (same person_benchmark call).
  f1 <- build_families(p, cm_params()); f9 <- build_families(p, cm_params(prem_scale = 0.89))
  ok(rel(f9$hiu$base21, 0.89 * f1$hiu$base21) < 1e-12, "build_families: prm$prem_scale scales the families' base premium")
  rm(f1, f9); invisible(gc())
  # Projection switches are read from prm (proj_inputs), not from the environment.
  # proj_indices() reads CBO's premium-growth-model clone (references/code_releases/github/, git-ignored, main checkout only).
  ix <- tryCatch(proj_indices(root), error = function(e) NULL); pop <- if (!is.null(ix)) proj_pop_ratios(root)
  if (is.null(ix)) cat("SKIP projection-switch tests: proj_indices() inputs not found (references/code_releases/github/premium-growth-model)\n")
  sch <- applicable_pct_schedules(); yr <- 2030L
  if (!is.null(ix)) {
  i_all <- proj_inputs(p, cm_params(), sch, ix[year == yr], pop)
  i_one <- proj_inputs(p, cm_params(proj_parts = "pop"), sch, ix[year == yr], pop)
  ok(i_all$ix$r > 1 && i_one$ix$r == 1 && i_one$ix$k == 1 && i_one$ix$a == 1, "proj_parts = \"pop\" holds the price and income factors at 1")
  g <- 0.01
  i_g <- proj_inputs(p, cm_params(esi_share_g = g), sch, ix[year == yr], pop)
  ok(near(i_g$prm$esi_ee_contrib_single, cm_params()$esi_ee_contrib_single * i_g$ix$r * (1 - g)^(yr - 2026L), 1e-9) &&
       near(i_all$prm$esi_ee_contrib_single, cm_params()$esi_ee_contrib_single * i_all$ix$r, 1e-9), "esi_share_g shrinks workers' premium share by (1 - g)^(year - 2026)")
  i_e <- tryCatch(proj_inputs(p, cm_params(emp_reweight = TRUE), sch, ix[year == yr], pop), error = function(e) NULL)
  if (is.null(i_e)) cat("NOTE emp_reweight = TRUE could not run here (CBO employment file missing?); not checked\n")
  ok(is.null(attr(i_all$p, "emp_factors")) && (is.null(i_e) || !is.null(attr(i_e$p, "emp_factors"))), "emp_reweight = TRUE adds the employment reweighting; FALSE does not")
  rm(i_all, i_one, i_g, i_e)
  }
  rm(p); invisible(gc())
}

# ---- 5. Static guards ---------------------------------------------------------------------------------------------
src_lines <- function(f) readLines(f, warn = FALSE)
code_only <- function(x) sub("#.*$", "", x)   # crude: drops trailing comments (no '#' inside the strings that matter here)
shim_start <- grep("LEGACY SHIM", src_lines("choice_model/R/00_params.R"))[1]
getenv_hits <- unlist(lapply(list.files("choice_model/R", pattern = "[.]R$", full.names = TRUE), function(f) {
  l <- src_lines(f); h <- which(grepl("Sys[.]getenv|Sys[.]setenv|getOption[(]", code_only(l)))
  if (basename(f) == "00_params.R") h <- h[h < shim_start]
  if (length(h)) paste0(f, ":", h) else NULL }))
ok(length(getenv_hits) == 0, sprintf("no Sys.getenv / Sys.setenv / getOption in choice_model/R/ outside the legacy shim (hits: %s)", paste(getenv_hits, collapse = ", ") %||% ""))
chk_files <- setdiff(list.files("choice_model", pattern = "[.]R$", recursive = TRUE, full.names = TRUE), "choice_model/tests/test_params.R")   # this file names the pattern
chk_files <- chk_files[!grepl("/tests/reference/", chk_files)]
ok(!any(grepl("options[(]hisim", unlist(lapply(chk_files, function(f) code_only(src_lines(f)))))),
   "no options(hisim.*) side channel anywhere under choice_model/")
files_all <- list.files("choice_model", pattern = "[.]R$", recursive = TRUE, full.names = TRUE)
files_all <- files_all[!grepl("/archive/|/tests/reference/", files_all)]   # archived & frozen reference files keep old snapshots for the record
mask_hits <- unlist(lapply(files_all, function(f) {
  l <- code_only(src_lines(f)); h <- which(grepl("^\\s*(readRDS|source)\\s*(<-|=)\\s*function", l) | grepl("assign\\(\\s*[\"'](readRDS|source)[\"']", l))
  if (length(h)) paste0(f, ":", h) else NULL }))
ok(length(mask_hits) == 0, sprintf("no script masks readRDS() or source() (hits: %s)", paste(mask_hits, collapse = ", ") %||% ""))
ok(!file.exists("choice_model/analysis/t9_prelude.R") && file.exists("choice_model/analysis/archive/t9_prelude.R"), "t9_prelude.R is archived, not in analysis/")
cat("All params tests passed.\n")
