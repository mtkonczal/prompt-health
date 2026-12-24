# test_medikids_rules.R: who keeps a premium credit under MediKids, and who becomes eligible.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_medikids_rules.R
source("choice_model/tests/helpers.R")
bc <- base_2026(); prm <- bc$prm; p <- readRDS(bc$p_file); cl <- applicable_pct_schedules()$current_law_2026; sched <- bc$sched_base
sp <- p$pid[(p$hiu_size %in% 1L) & (p$A_AGE >= 19L) & !(p$medicaid_chip_elig_hisim %in% TRUE) & !p5_held_constant(p) & p$pid %in% bc$S$d$pid & p$pe_aca_magi_fpl_pct >= 100 & p$lawful_present %in% TRUE]
sp <- utils::head(sort(sp), 50L)
mk <- function(keep) function(pc) { pc[pc$pid %in% sp, `:=`(medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE)]
                                    if (keep) pc[, ptc_mk_keep := pid %in% sp]; pc }
s_bar <- build_scenario_state(bc, mk(FALSE)); s_keep <- build_scenario_state(bc, mk(TRUE))
ok("ptc_mk_keep" %in% names(s_keep$S$d) && any(s_keep$S$d$ptc_mk_keep), "ptc_mk_keep REACHES the singles table d (names(d)) and is TRUE for the flipped singles")
ok(!"ptc_mk_keep" %in% names(s_bar$S$d) || !any(s_bar$S$d$ptc_mk_keep %in% TRUE), "without the column (bar): no singles row carries a keep flag")
i <- s_keep$S$d$pid %in% sp
ok(!any(s_bar$S$d$ptc_base_elig[i]), "bar: flipped singles have NO credit eligibility (rules TRUE and elig_mcd bar)")
elig_exp <- with(s_keep$S$d[i], lawful_present == TRUE & fpl_proj >= 100 & !affordable_esi)
ok(identical(unname(s_keep$S$d$ptc_base_elig[i]), unname(elig_exp | s_keep$S$d$ptc_reporter[i] == TRUE) & !(s_keep$S$d$ptc_barred[i] %in% TRUE)) && any(s_keep$S$d$ptc_base_elig[i]),
   "keep: flipped singles' credit eligibility equals the rule without the two Medicaid bars, and some are eligible (non-vacuous)")
ok(identical(s_keep$S$d$ptc_base_elig[!i], s_bar$S$d$ptc_base_elig[!i]), "keep: every other single's credit eligibility is unchanged")
# ---- the wrapper itself (person-level; no calibration) ----
mkb <- p5_medikids(); mke <- p5_medikids(credit = "enrolled_only")
pb <- mkb(data.table::copy(p)); pe <- mke(data.table::copy(p)); d1 <- p3_switch_describe(mkb, p)
ok(sum(pb$mk_new) == d1$affected_rows && all(p$A_AGE[pb$mk_new] <= 18L), "wrapper: mk_new rows equal the inner flip (describe affected_rows) and are all children 0-18")
ok(!any(pb$ptc_mk_keep) && identical(pe$ptc_mk_keep, pe$mk_new), "wrapper: ptc_mk_keep is all FALSE under credit = bar and equals mk_new under enrolled_only")
ok(all(pb$mk_fmap100_hisim == pb$mk_new) && all(pb$mk_fmap100_hisim <= pb$mk_fmap100_p3) && all(pb$mk_fmap100_hisim <= pb$mk_fmap100_rules),
   "wrapper: P2 (hisim) is contained in P1 (rules) and P3, and equals the newly eligible rows")
ok(abs(d1$fmap100_P3_m - d1$fmap100_P2_hisim_m - d1$reporters_only_undocumented_m) < 1e-9, "wrapper: P3 = P2 + undocumented reporters-only (describe)")
ok(errs(p5_medikids(age_lt = 26L), "1, 19"), "wrapper: ages 19 and over are refused")
dk <- p3_switch_describe(p5_medikids(lpr_bar = "keep"), p)
ok(dk$fmap100_P2_hisim_m == dk$newly_eligible_m, "wrapper: describe() honors lpr_bar = keep (P2 equals the inner newly eligible count)")
ok(grepl("official", d1$uninsured_definition, fixed = TRUE) && abs(d1$uninsured_kids_newly_eligible_m + d1$uninsured_kids_previously_eligible_m - sum(p$wgt[!is.na(p$A_AGE) & p$A_AGE < 19 & p$uninsured %in% 1]) / 1e6) < 1e-9,
   "wrapper: describe() uses the base file uninsured column (NOW_COV == 2) and uninsured children split into newly plus previously eligible add up to it")
ok(is.numeric(d1$flagrule_uninsured_kids_newly_eligible_m) && is.finite(d1$flagrule_uninsured_with_cov_esi_out_kids_m), "wrapper: describe() prints the flag-rule counts and the cov_esi_out check")
cat("All p5 MediKids singles-credit tests passed.\n")
