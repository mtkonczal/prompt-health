# =============================================================================
# test_displaced_income.R   (NewPath Phase 4, T3a; R/19_displaced_income.R, scenario option displaced_income)
# Part 1 (person file, no model): the rules act only on displaced persons in the band with fpl_proj_mkt NA; "none" changes nothing; cps_runrate is a floor
# that follows PEARNVAL x 52 / WKSWORK for WKSWORK 1-51; donor_map draws employed displaced persons' values from non-expansion donors in the same band,
# reproducibly, restoring the RNG state; imputed rows carry mkt_sub_adj FALSE; project_ptc_income() reads the value and leaves ptc_reporter FALSE (not NA);
# fpl_proj is NOT set to max(fpl, 100).
# Part 2 (base calibration, Switch A scenario state): displaced_income "none" == the default state (identical singles and family tables); an imputation
# rule changes fpl_proj only on imputed persons (and their HIUs), raises the number of credit-eligible singles, and leaves non-displaced singles unchanged.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_displaced_income.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
root <- normalizePath("."); bf <- cm_base_file(root); prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"))
p0 <- readRDS(bf); mod <- p3_switch_a(); base_h <- p0$medicaid_chip_elig_hisim %in% TRUE
ps <- mod(data.table::copy(p0)); disp <- base_h & !(ps$medicaid_chip_elig_hisim %in% TRUE)
ok(sum(disp) == 7353, "Switch A displaced rows: 7,353 (the count gate)")
tu <- p0[, .(n = .N, nfpl = uniqueN(pe_aca_magi_fpl_pct), sz = tax_unit_size[1]), by = .(PH_SEQ, taxunit_ID)]
ok(all(tu$nfpl == 1) && all(tu$n == tu$sz), sprintf("tax-unit key (PH_SEQ, taxunit_ID): %d units, one FPL each, size = tax_unit_size", nrow(tu)))
ok(identical(cm_displaced_income(data.table::copy(ps), base_h, "none", prm), ps), "rule none returns the table unchanged")
ok(errs(cm_displaced_income(data.table::copy(ps), base_h, "bogus", prm)) && errs(cm_displaced_income(data.table::copy(ps), base_h, "cps_runrate", prm, band = c(100, 50))), "bad rule and bad band are errors")
fpl <- p0$pe_aca_magi_fpl_pct; inband <- disp & is.na(p0$fpl_proj_mkt) & fpl >= 50 & fpl < 100
# ---- cps_runrate
a <- cm_displaced_income(data.table::copy(ps), base_h, "cps_runrate", prm); ta <- attr(a, "t3a"); ix <- ta$rows
tuk0 <- paste(p0$PH_SEQ, p0$taxunit_ID); real_tu <- tuk0 %in% tuk0[!is.na(p0$fpl_proj_mkt)] | p0$hiu_id %in% p0$hiu_id[!is.na(p0$fpl_proj_mkt)]
ok(length(ix) > 100 && all(inband[ix]) && all(!real_tu[ix]) && all(!is.na(a$fpl_proj_mkt[ix])) && all(a$mkt_sub_adj[ix] == FALSE), sprintf("cps_runrate: %d rows imputed, all displaced in the 50-100 band, mkt_sub_adj FALSE", length(ix)))
ok(identical(a$fpl_proj_mkt[-ix], ps$fpl_proj_mkt[-ix]) && identical(a$mkt_sub_adj[-ix], ps$mkt_sub_adj[-ix]), "cps_runrate: every other row unchanged")
ok(all(a$fpl_proj_mkt[ix] > fpl[ix]), "cps_runrate: imputed projected FPL is above annual FPL (a floor, never lower)")
ok(any(a$fpl_proj_mkt[ix] < 100) && any(a$fpl_proj_mkt[ix] >= 100), "cps_runrate: not set to max(fpl, 100): some imputed values stay below 100, some cross it")
i1 <- ix[1]; tu <- which(p0$PH_SEQ == p0$PH_SEQ[i1] & p0$taxunit_ID == p0$taxunit_ID[i1]); part <- p0$PEARNVAL[tu] > 0 & p0$WKSWORK[tu] >= 1 & p0$WKSWORK[tu] <= 51
upl <- sum(ifelse(part, p0$PEARNVAL[tu] * 52 / p0$WKSWORK[tu] - p0$PEARNVAL[tu], 0)); pl <- poverty_line_2025(p0$tax_unit_size[i1], p0$GESTFIPS[i1], prm$pov_scale)
ok(abs(a$fpl_proj_mkt[i1] - (fpl[i1] + 100 * upl / pl)) < 1e-8, "cps_runrate: first row equals FPL + 100 x tax-unit uplift / poverty line (PEARNVAL x 52 / WKSWORK minus PEARNVAL)")
no_pat <- inband & !(p0$PEARNVAL > 0 & p0$WKSWORK >= 1 & p0$WKSWORK <= 51); ok(sum(no_pat) > 0, "there are band persons with no part-year pattern") 
# ---- donor_map
b <- cm_displaced_income(data.table::copy(ps), base_h, "donor_map", prm); tb <- attr(b, "t3a"); jx <- tb$rows
emp <- (p0$PEARNVAL > 0) | (p0$WSAL_VAL > 0); emp[is.na(emp)] <- FALSE
donor_vals <- p0$fpl_proj_mkt[!is.na(p0$fpl_proj_mkt) & eo_sgrp(p0$GESTFIPS) == "nonexp" & emp & fpl >= 50 & fpl < 100]
inb <- inband & !real_tu; units <- unique(tuk0[inb & emp])
ok(all(inb[jx]) && all(tuk0[jx] %in% units) && all(b$fpl_proj_mkt[jx] %in% donor_vals) && all(b$mkt_sub_adj[jx] == FALSE) && length(jx) == sum(inb & tuk0 %in% units), sprintf("donor_map: %d displaced band persons in %d tax units drew from %d non-expansion donor values", length(jx), length(units), length(donor_vals)))
ok(all(tapply(b$fpl_proj_mkt[jx], tuk0[jx], function(v) length(unique(v))) == 1), "donor_map: ONE draw per tax unit (every displaced member of a unit has the same value)")
ok(!anyNA(tb$donor_share_ge100) && tb$donor_kish_n > 10 && tb$donor_kish_n <= tb$n_donor_rows, sprintf("donor_map: donor diagnostics (rows %d, share >= 100%% %.2f, Kish n %.1f)", tb$n_donor_rows, tb$donor_share_ge100, tb$donor_kish_n))
ok(ta$n_skipped_real_income >= 0 && all(!real_tu[ix]) && all(!real_tu[jx]), sprintf("precedence guard: no imputation where the tax unit or HIU has a real projected income (%d band persons skipped)", ta$n_skipped_real_income))
ok(identical(b$fpl_proj_mkt[-jx], ps$fpl_proj_mkt[-jx]), "donor_map: every other row unchanged")
b2 <- cm_displaced_income(data.table::copy(ps), base_h, "donor_map", prm); b3 <- cm_displaced_income(data.table::copy(ps), base_h, "donor_map", prm, seed = 1L)
ok(identical(b$fpl_proj_mkt, b2$fpl_proj_mkt) && !identical(b$fpl_proj_mkt, b3$fpl_proj_mkt), "donor_map: reproducible for a seed, different for another")
set.seed(7); r1 <- runif(1); set.seed(7); invisible(cm_displaced_income(data.table::copy(ps), base_h, "donor_map", prm)); ok(identical(runif(1), r1), "donor_map: the global RNG state is restored")
# ---- the value is read by project_ptc_income
sg <- build_singles(a, prm)$d; ii <- match(p0$pid[ix], sg$pid); ii <- ii[!is.na(ii)]
ok(length(ii) > 50 && all(abs(sg$fpl_proj[ii] - a$fpl_proj_mkt[match(sg$pid[ii], a$pid)]) < 1e-9) && !anyNA(sg$ptc_reporter) && !any(sg$ptc_reporter[ii]), sprintf("build_singles: %d imputed singles get fpl_proj = the imputed value, ptc_reporter FALSE (not NA)", length(ii)))
sg0 <- build_singles(ps, prm)$d; same <- !(sg$pid %in% a$pid[ix])
ok(identical(sg$fpl_proj[same], sg0$fpl_proj[same]), "build_singles: non-imputed singles keep fpl_proj")
ok(sum(sg$ptc_base_elig & sg$fpl_proj >= 100) > sum(sg0$ptc_base_elig & sg0$fpl_proj >= 100), "build_singles: more singles are credit-eligible with the imputation")
# ---- Part 2: scenario state
bc <- calibrate_baseline(readRDS(bf), prm, applicable_pct_schedules()$current_law_2026, p_file = bf)
s0 <- build_scenario_state(bc, mod); s1 <- build_scenario_state(bc, mod, displaced_income = list(rule = "none")); s2 <- build_scenario_state(bc, mod, displaced_income = list(rule = "cps_runrate", band = c(50, 100), seed = 20261129L))
ok(identical(s0$S$d, s1$S$d) && identical(s0$F$fam$hiu, s1$F$fam$hiu), "scenario state: displaced_income none == the default state (singles and HIU tables identical)")
ch <- s2$S$d$fpl_proj != s0$S$d$fpl_proj; ok(sum(ch) > 50 && all(s2$S$d$pid[ch] %in% a$pid[ix]), sprintf("scenario state: only imputed singles change fpl_proj (%d)", sum(ch)))
ok(sum(s2$S$d$ptc_base_elig) > sum(s0$S$d$ptc_base_elig), "scenario state: more credit-eligible singles with cps_runrate")
cat("\nALL PASSED: test_displaced_income\n")
