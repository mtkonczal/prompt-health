# test_p5_age_coverage.R: p5_age_coverage and p5_mass_by_pid (R/23_age_coverage.R). Part 1 synthetic (additive across split rows, family members by hand, any_source dual, PAR own line).
# Part 2 (real base file, OFF base_cal): totals over ages 0:120 equal the modeled persons. DRAFT, never run.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p5_age_coverage.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
cn <- c("UN", "MCD", "ESI", "mB", "mS", "mG", "oB", "oS", "oG", "PAR")
mkP <- function(...) { m <- matrix(0, nrow = length(list(...)[[1]]), ncol = length(cn), dimnames = list(NULL, cn)); a <- list(...); for (k in names(a)) m[, k] <- a[[k]]; m }
d <- data.table(pid = c(1, 1, 2, 3), wgt = c(60e6, 40e6, 10e6, 5e6), A_AGE = c(21, 21, 24, 40))
sP <- mkP(UN = c(0.1, 0.2, 0.5, 0.3), MCD = c(0.3, 0.5, 0.2, 0.3), ESI = c(0.2, 0.1, 0.1, 0.2), mS = c(0.1, 0.1, 0.1, 0.1), oS = c(0.1, 0.0, 0.0, 0.1), PAR = c(0.2, 0.1, 0.1, 0))
F0 <- list(fam = list(mem = data.table(h = integer(0), pub = logical(0), A_AGE = numeric(0), is_o1 = logical(0), is_o2 = logical(0), lawful = logical(0), wgt = numeric(0), pid = numeric(0)))); fP0 <- matrix(0, 0, length(fm_alts), dimnames = list(NULL, fm_alts))
S1 <- list(d = d); e1 <- list(sP = sP, fP = fP0)
a <- p5_age_coverage(S1, F0, e1)
g <- function(x, sc, cv, gr) x[scope == sc & convention == cv & group == gr, millions]
ok(abs(g(a, "singles", "esi_priority", "PAR") - (60 * 0.2 + 40 * 0.1 + 10 * 0.1)) < 1e-9 && abs(g(a, "singles", "esi_priority", "ESI") - (60 * 0.2 + 40 * 0.1 + 10 * 0.1)) < 1e-9, "singles: weight x probability, PAR on its own line, ESI excludes PAR, ages 40 excluded")
rows <- lapply(seq_len(nrow(d)), function(k) p5_age_coverage(list(d = d[k]), F0, list(sP = sP[k, , drop = FALSE], fP = fP0)))
tot <- Reduce(function(x, y) { z <- copy(x); z[, millions := millions + y$millions]; z }, rows)
ok(isTRUE(all.equal(a$millions, tot$millions)) && isTRUE(all.equal(attr(a, "persons_m")[["total"]], 110)), "ADDITIVE across split rows: the coverage of the table equals the sum over its rows; persons = 60 + 40 + 10")
ok(abs(g(a, "total", "esi_priority", "ESI_PLUS_PAR") - (g(a, "total", "esi_priority", "ESI") + g(a, "total", "esi_priority", "PAR"))) < 1e-12, "memo ESI_PLUS_PAR = ESI + PAR")
ok(abs(sum(a[scope == "total" & convention == "esi_priority" & group %in% c("UN", "MCD", "ESI", "PAR", "MKT", "OFF"), millions]) - 110) < 1e-9, "esi_priority groups add to the persons in the age range")
ok(abs(g(a, "singles", "any_source", "MCD") - g(a, "singles", "esi_priority", "MCD")) < 1e-12 && g(a, "singles", "any_source", "DUAL_ESI_MCD") == 0, "singles have no duals: any_source equals esi_priority")
# family members by hand: one HIU, members: parent (45), child 20 (pub), child 17 (pub). fP: EF1 0.5, EPO1 0.3, ECD1 0.2
mem <- data.table(h = 1L, pub = c(FALSE, TRUE, TRUE), A_AGE = c(45, 20, 17), is_o1 = c(TRUE, FALSE, FALSE), is_o2 = FALSE, lawful = TRUE, wgt = c(8e6, 8e6, 8e6), pid = c(10, 11, 12))
F1 <- list(fam = list(mem = mem)); fP <- matrix(0, 1, length(fm_alts), dimnames = list(NULL, fm_alts)); fP[1, "EF1"] <- 0.5; fP[1, "EPO1"] <- 0.3; fP[1, "ECD1"] <- 0.2
b <- p5_age_coverage(list(d = d[0]), F1, list(sP = sP[0, , drop = FALSE], fP = fP), ages = 17:20)
ok(abs(g(b, "families", "esi_priority", "MCD") - (8 * 0.3 + 8 * 0.3)) < 1e-9, "family members: EPO1 puts public-eligible children on Medicaid (0.3 x 8M each); ECD1 keeps the child on ESI (esi_priority)")
ok(abs(g(b, "families", "esi_priority", "ESI") - 8 * 0.7 * 2) < 1e-9, "family members: ESI by hand (EF1 0.5 + ECD1 0.2 on the plan, 0.7 x 8M each)")
ok(abs(g(b, "families", "any_source", "DUAL_ESI_MCD") - 8 * 0.2) < 1e-9 && abs(g(b, "families", "any_source", "MCD") - (g(b, "families", "esi_priority", "MCD") + 8 * 0.2)) < 1e-9, "any_source: the D child (age 17 under ECD1: 0.2 x 8M) also counts in MCD; the age-20 child is not a D child")
ok(abs(g(b, "total", "esi_priority", "UN") + g(b, "total", "esi_priority", "MCD") + g(b, "total", "esi_priority", "ESI") + g(b, "total", "esi_priority", "MKT") + g(b, "total", "esi_priority", "OFF") - 16) < 1e-9, "family members in the age range add up to their persons (two members, 8M each)")
pm <- p5_mass_by_pid(S1, F1, list(sP = sP, fP = fP))
ok(nrow(pm) == 6L && abs(pm[pid == 1, w] - 100) < 1e-9 && abs(pm[pid == 1, PAR] - (60 * 0.2 + 40 * 0.1)) < 1e-9 && abs(pm[pid == 11, MCD] - 8 * 0.3) < 1e-9, "p5_mass_by_pid: split rows of a person are summed; members by probability")
ok(errs(p5_mass_by_pid(list(d = data.table(pid = c(1, 10), wgt = c(1, 1), A_AGE = c(20, 20))), F1, list(sP = mkP(UN = c(1, 1)), fP = fP))), "p5_mass_by_pid: a pid that is both single and member stops")
cat("Part 1 done\n")
if (!file.exists(cm_base_file(normalizePath(".")))) { cat("no base file: Part 2 skipped\n"); quit(save = "no") }
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); plans <- build_plan_designs(p, cm_params())
bc <- calibrate_baseline(p, cm_params(), sch$current_law_2026, plans); be <- bc$base_eval
allages <- p5_age_coverage(bc$S, bc$F, be, ages = 0:120)
ok(abs(attr(allages, "persons_m")[["total"]] - (sum(bc$S$d$wgt) + sum(bc$F$fam$mem$wgt)) / 1e6) < 1e-9 && abs(sum(allages[scope == "total" & convention == "esi_priority" & group %in% c("UN", "MCD", "ESI", "PAR", "MKT", "OFF"), millions]) - attr(allages, "persons_m")[["total"]]) < 1e-6, "real base (OFF): ages 0:120 add to the modeled persons, singles and family members")
ok(abs(g(allages, "total", "esi_priority", "MCD") - sum(ledger_medicaid_persons(bc$S, bc$F, be)$modeled_m)) < 1e-6, "real base: modeled MCD persons equal the ledger's modeled Medicaid persons")
a1925 <- p5_age_coverage(bc$S, bc$F, be, ages = 19:25); cat(sprintf("19-25 modeled persons at base (OFF): singles %.3fM, family members %.3fM\n", attr(a1925, "persons_m")[["singles"]], attr(a1925, "persons_m")[["families"]]))
cat("ALL OK\n")
