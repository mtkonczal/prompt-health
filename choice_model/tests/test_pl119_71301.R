# P.L. 119-21 sec. 71301 credit bar (R/27_pl119_ptc_bar.R; cm_params(ptc_bar_71301_from)). Checks: default OFF; the imputation
# is deterministic and independent of row order; only lawful noncitizens not born in Cuba or Haiti are barred; the barred total
# is near OHSS's non-LPR stock scaled to the file's lawful noncitizens; cm_apply_ptc_bar_71301 only adds bars.
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
prm <- cm_params(preset = "d72")
ok(is.na(prm$ptc_bar_71301_from), "default ptc_bar_71301_from is NA (OFF)")
ok(inherits(try(cm_params(preset = "d72", ptc_bar_71301_from = 2025), silent = TRUE), "try-error"), "ptc_bar_71301_from before 2026 is refused")
ok(!inherits(try(cm_params(preset = "d72", ptc_bar_71301_from = 2027), silent = TRUE), "try-error"), "ptc_bar_71301_from = 2027 is accepted")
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
pb <- cm_params(preset = "d72", ptc_bar_71301_from = 2026)
e <- tryCatch(calibrate_baseline(p, pb, applicable_pct_schedules()$current_law_2026, p_file = "x.rds"), error = function(e) conditionMessage(e))
ok(is.character(e) && grepl("needs p_base in memory", e, fixed = TRUE), "static base with the bar refuses p_file (it would be re-read unbarred)")
cat("All sec. 71301 tests passed.\n")
