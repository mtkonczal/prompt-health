# test_medikids_federal_share.R: the 100% federal share for newly eligible children (ledger_fmap100() in R/18_ledger.R), against sums done by hand.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_medikids_federal_share.R
source("choice_model/tests/helpers.R")
ledger_member_prob <- function(F, fP, type, fk = NULL) F$pm            # STUB (see header)

per <- ledger_medicaid_per_enrollee(); dd <- function(g) { i <- match(g, per$group); per$per_enrollee_total_memo[i] - per$per_enrollee_fed[i] }
dc <- dd("child"); dh <- dd("chip"); da <- dd("adult_other")
ok(all(is.finite(c(dc, dh, da))) && dc > 0 && dh > 0 && da > 0, "per-enrollee (total - federal) gaps exist and are positive for child, chip, adult_other")

# singles rows: pid, wgt, age, chip eligibility, flags P2/P1/P3/chip, scenario and base MCD probabilities
sd <- data.table(pid = 1:4, wgt = c(100, 50, 40, 10), A_AGE = c(5L, 5L, 6L, 22L), pe_medicaid_group = NA_character_, pe_chip_eligible = c(FALSE, FALSE, TRUE, FALSE),
                 mk_fmap100_hisim = c(TRUE, FALSE, FALSE, TRUE), mk_fmap100_rules = c(TRUE, TRUE, FALSE, FALSE), mk_fmap100_p3 = c(FALSE, TRUE, FALSE, FALSE),
                 mk_fmap100_chip = c(FALSE, FALSE, TRUE, FALSE))
pS1 <- c(.8, .5, .9, .6); pS0 <- c(.2, .5, .9, .1)
fd <- data.table(pid = 5:6, wgt = c(20, 30), A_AGE = c(10L, 30L), pe_medicaid_group = NA_character_, pe_chip_eligible = FALSE, mk_fmap100_hisim = c(TRUE, FALSE), mk_fmap100_rules = c(TRUE, FALSE),
                 mk_fmap100_p3 = FALSE, mk_fmap100_chip = FALSE)
pF1 <- c(.7, .2); pF0 <- c(.3, .2)
mk_sc <- function(sdt, fdt, pS, pF) list(S = list(d = sdt), F = list(fam = list(mem = fdt), pm = pF))
sP <- function(p) { m <- matrix(0, length(p), 2, dimnames = list(NULL, c("MCD", "UN"))); m[, "MCD"] <- p; m[, "UN"] <- 1 - p; m }
ss <- mk_sc(sd, fd, pS1, pF1); base_cal <- list(S = list(d = copy(sd)), F = list(fam = list(mem = copy(fd)), pm = pF0), base_eval = list(sP = sP(pS0)))
# the stub reads F$pm for BOTH the scenario and the base calls: the scenario F carries pF1 and the base F carries pF0
e <- list(sP = sP(pS1), fP = NULL, fk = NULL)

r <- ledger_fmap100(base_cal, ss, e)
x1 <- sd$wgt * pS1; x0 <- sd$wgt * pS0; y1 <- fd$wgt * pF1; y0 <- fd$wgt * pF0
tol <- function(a, b) abs(a - b) < 1e-9 * max(1, abs(b))
# P2 headline (rows 1 and 4 of singles, member 5 of families)
new2 <- ((x1 - x0)[1] * dc + (x1 - x0)[4] * da + (y1 - y0)[1] * dc) / 1e9; rec2 <- (x0[1] * dc + x0[4] * da + y0[1] * dc) / 1e9
ok(tol(r$headline$new_B, new2) && tol(r$headline$reclass_B, rec2) && tol(r$adj_total_B, new2 + rec2), "P2 headline: new and reclassification and total match the hand computation")
ok(tol(r$adj_0_18_B, ((x1[1]) * dc + y1[1] * dc) / 1e9) && tol(r$adj_19_25_B, x1[4] * da / 1e9) && abs(r$adj_26p_B) < 1e-15, "age split: 0-18, 19-25 and 26+ match (singles row 4 is the only 19-25 row)")
ok(tol(r$headline$singles_total_B + r$headline$families_total_B, r$adj_total_B), "unit split adds to the total")
ok(identical(r$flagged_age_range, c(5L, 22L)), "flagged age range is the range of the P2-flagged rows")
# P1 and P3 returned by flag
t1 <- (x1[1] + x1[2] + y1[1]) * dc / 1e9; ok(tol(r$sens$P1$total_B, t1) && tol(r$sens$P1$new_B, ((x1 - x0)[1] + (x1 - x0)[2] + (y1 - y0)[1]) * dc / 1e9), "P1 sensitivity (rules flag) returned and matches")
ok(tol(r$sens$P3$total_B, x1[2] * dc / 1e9) && abs(r$sens$P3$new_B) < 1e-15 && tol(r$sens$P3$reclass_B, x0[2] * dc / 1e9), "P3 sensitivity returned and matches (row 2: no change, so all of it is reclassification)")
ok(tol(r$sens$uniform_aca_adult$total_B, (x1[1] + x1[4] + y1[1]) * dd("aca_adult") / 1e9), "uniform-group sensitivity prices every flagged P2 person at the aca_adult gap")
# chip_reading = "b": the separate-CHIP enrollees (singles row 3, chip group) are added to the flagged set
rb <- ledger_fmap100(base_cal, ss, e, chip_reading = "b")
ok(tol(rb$adj_total_B, r$adj_total_B + x1[3] * dh / 1e9) && tol(rb$headline$new_B, r$headline$new_B) && tol(rb$headline$reclass_B, r$headline$reclass_B + x0[3] * dh / 1e9), "chip_reading b: the headline adds the CHIP-flagged persons at the chip gap (row 3: no change, so reclassification)")
ok(tol(rb$sens$P1$total_B, r$sens$P1$total_B + x1[3] * dh / 1e9) && tol(rb$sens$P3$total_B, r$sens$P3$total_B + x1[3] * dh / 1e9), "chip_reading b: P1 and P3 add the same CHIP-flagged persons")
ok(tol(r$adj_total_B, ledger_fmap100(base_cal, ss, e, chip_reading = "a")$adj_total_B), "chip_reading a is the default and equals the explicit a")
# refusals and optional columns
sd2 <- copy(sd)[, mk_fmap100_chip := NULL]; fd2 <- copy(fd)[, mk_fmap100_chip := NULL]
ok(errs(ledger_fmap100(base_cal, mk_sc(sd2, fd2, pS1, pF1), e, chip_reading = "b")), "chip_reading b without the mk_fmap100_chip column stops")
ok(!errs(ledger_fmap100(base_cal, mk_sc(sd2, fd2, pS1, pF1), e)), "chip_reading a does not need the chip column")
sd3 <- copy(sd)[, mk_fmap100_hisim := NULL]
ok(errs(ledger_fmap100(base_cal, mk_sc(sd3, fd, pS1, pF1), e)), "missing P2 flag column stops")
sd4 <- copy(sd)[, c("mk_fmap100_rules", "mk_fmap100_p3") := NULL]; fd4 <- copy(fd)[, c("mk_fmap100_rules", "mk_fmap100_p3") := NULL]
r4 <- ledger_fmap100(base_cal, mk_sc(sd4, fd4, pS1, pF1), e)
ok(is.null(r4$sens$P1) && is.null(r4$sens$P3) && tol(r4$adj_total_B, r$adj_total_B), "without the P1/P3 columns the sensitivities are NULL and the headline is unchanged")
# chip_reading = "state": the same people, each weighted by the share of their state's CHIP that is a separate program
for (st in list(c(39L, 0), c(53L, 1), c(6L, 0.45))) {
  sg <- copy(sd)[, GESTFIPS := as.integer(st[1])]; fg <- copy(fd)[, GESTFIPS := as.integer(st[1])]
  rs <- ledger_fmap100(base_cal, mk_sc(sg, fg, pS1, pF1), e, chip_reading = "state")
  ok(tol(rs$adj_total_B, r$adj_total_B + st[2] * x1[3] * dh / 1e9), sprintf("chip_reading state: FIPS %d counts %.0f%% of its CHIP enrollees", as.integer(st[1]), 100 * st[2]))
}
cat("ALL OK\n")
