# test_law_2025_immigrant_credits.R: the 2025 law's bar on premium credits for some lawfully present immigrants (R/27_pl119_ptc_bar.R): who is barred, and that the total is near federal counts.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_law_2025_immigrant_credits.R
source("choice_model/tests/helpers.R")
prm <- cm_params()
ok(is.na(prm$ptc_bar_71301_from), "default ptc_bar_71301_from is NA (OFF)")
ok(inherits(try(cm_params(ptc_bar_71301_from = 2025), silent = TRUE), "try-error"), "ptc_bar_71301_from before 2026 is refused")
ok(!inherits(try(cm_params(ptc_bar_71301_from = 2027), silent = TRUE), "try-error"), "ptc_bar_71301_from = 2027 is accepted")
p <- readRDS(cm_base_file(normalizePath(".")))
b1 <- cm_ptc_bar_71301(p, prm)
b2 <- cm_ptc_bar_71301(p, prm)
ok(identical(b1, b2), "imputation is deterministic")
set.seed(1); o <- sample.int(nrow(p)); pr <- p[o]
ok(identical(cm_ptc_bar_71301(pr, prm), b1[o]), "imputation does not depend on row order")
pool <- p$lawful_present %in% TRUE & p$PRCITSHP %in% 5
ok(all(pool[b1]), "only lawfully present noncitizens are barred")
ok(!any(b1 & p$PENATVTY %in% c(327, 332)), "no one born in Cuba or Haiti is barred")
sh <- fread(file.path(prm$plan_data_dir, "pl119_71301_cell_shares.csv"))
k <- match(paste(p$legal_cell_country, p$legal_cell_age), paste(sh$country, sh$age))
expct <- sum(p$wgt[pool & !(p$PENATVTY %in% c(327, 332))] * sh$share_barred[k[pool & !(p$PENATVTY %in% c(327, 332))]])
got <- sum(p$wgt[b1])
cat(sprintf("     barred %.3fM (expected %.3fM; lawful noncitizens %.2fM; OHSS non-LPR 3.77M of 16.82M)\n", got / 1e6, expct / 1e6, sum(p$wgt[pool]) / 1e6))
ok(abs(got / expct - 1) < 0.05, "weighted barred count within 5% of its expectation")
q <- copy(p); q[, ptc_barred := FALSE]; q[1, ptc_barred := TRUE]
cm_apply_ptc_bar_71301(q, b1)
ok(isTRUE(q$ptc_barred[1]) && identical(q$ptc_barred[-1], b1[-1]), "cm_apply_ptc_bar_71301 adds bars and keeps existing ones")
pb <- cm_params(ptc_bar_71301_from = 2026)
e <- tryCatch(calibrate_baseline(p, pb, applicable_pct_schedules()$current_law_2026, p_file = "x.rds"), error = function(e) conditionMessage(e))
ok(is.character(e) && grepl("needs p_base in memory", e, fixed = TRUE), "static base with the bar refuses p_file (it would be re-read unbarred)")
cat("All sec. 71301 tests passed.\n")
