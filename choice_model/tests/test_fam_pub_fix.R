# =============================================================================
# test_fam_pub_fix.R: D87 family Medicaid/CHIP fix (design docs/research/designs/d86_family_medicaid_fix_design.md).
# Change 1 (fam_obs_tie2): the second match score in fm_observed_alt() for exact ties. Synthetic HIUs only; no data files.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_fam_pub_fix.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1)
for (f in c("00_params.R", "08_family_utility.R", "09_family_calibrate.R")) source(file.path("choice_model/R", f))
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }

# Members: h, weight, age, public-eligible, lawful, offer holder 1 / 2, observed type.
mem <- data.table::rbindlist(list(
  # H1: every member public-eligible and a nongroup reporter (obs OFF): the 2025 zero-score tie. Expect PUB.
  data.table(h = 1L, wgt = c(1000, 800), A_AGE = c(35, 8), pub = TRUE, lawful = TRUE, is_o1 = FALSE, obs_type = "OFF"),
  # H2: lawful off-exchange reporters whose off-exchange alternatives off_dominance removed; head has an offer. Expect a
  #     marketplace alternative (mB), not EF1, though EF1 comes first in fm_alts.
  data.table(h = 2L, wgt = c(900, 700), A_AGE = c(40, 38), pub = FALSE, lawful = TRUE, is_o1 = c(TRUE, FALSE), obs_type = "OFF"),
  # H3: parent on employer coverage, public child on Medicaid: EPO1 ties SPO1 (later in fm_alts) on both scores; unchanged.
  data.table(h = 3L, wgt = c(1200, 600), A_AGE = c(45, 10), pub = c(FALSE, TRUE), lawful = TRUE, is_o1 = c(TRUE, FALSE), obs_type = c("ESI", "MCD")),
  # H4: mixed tie between UN and PUB: an uninsured non-public adult and a public-eligible nongroup reporter. Expect PUB.
  data.table(h = 4L, wgt = c(500, 500), A_AGE = c(30, 5), pub = c(FALSE, TRUE), lawful = TRUE, is_o1 = FALSE, obs_type = c("UN", "OFF")),
  # H5: EF1 / ECD1 tie (identical member types) broken by the observed dual child: tie2 must leave obs_dual in charge. Expect ECD1.
  data.table(h = 5L, wgt = c(1100, 400), A_AGE = c(42, 12), pub = c(FALSE, TRUE), lawful = TRUE, is_o1 = c(TRUE, FALSE), obs_type = "ESI")
,
  # H6: mixed status, equal weights: a lawful Marketplace reporter and a member not lawfully present reporting nongroup (OFF).
  #     mB and oB tie on the type score; the one-way equivalence must keep the old pick, mB.
  data.table(h = 6L, wgt = c(600, 600), A_AGE = c(33, 31), pub = FALSE, lawful = c(TRUE, FALSE), is_o1 = FALSE, obs_type = c("MKT", "OFF"))
))
mem[, is_o2 := FALSE]
fam <- list(mem = mem, hiu = data.table(h = 1:6))
H <- 6L
A_elig <- matrix(FALSE, H, length(fm_alts), dimnames = list(NULL, fm_alts))
A_elig[, c("UN")] <- TRUE
A_elig[1, "PUB"] <- TRUE
A_elig[2, c("EF1", "S1", "mB", "mS", "mG")] <- TRUE
A_elig[3, c("PUB", "EF1", "EPO1", "ECD1", "S1", "SPO1")] <- TRUE
A_elig[4, c("PUB", "mB", "mS", "mG")] <- TRUE
A_elig[5, c("PUB", "EF1", "EPO1", "ECD1", "S1", "SPO1")] <- TRUE
A_elig[6, c("mB", "mS", "mG", "oB", "oS", "oG")] <- TRUE
A <- A_elig
od <- c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE)   # H5's child is an observed dual

old <- fm_observed_alt(fam, A, A_elig)
new <- fm_observed_alt(fam, A, A_elig, tie2 = TRUE)
old_d <- fm_observed_alt(fam, A, A_elig, obs_dual = od)
new_d <- fm_observed_alt(fam, A, A_elig, obs_dual = od, tie2 = TRUE)
pick <- function(x) fm_alts[x$idx]

ok(identical(pick(old), c("UN", "UN", "EPO1", "UN", "EF1", "mB")), "old rule: zero-score and UN/PUB ties fall to UN (the D86 bug), EF1/ECD1 tie to EF1")
ok(identical(fm_observed_alt(fam, A, A_elig, tie2 = FALSE)$idx, old$idx), "tie2 = FALSE reproduces the old index")
ok(pick(new)[1] == "PUB", "H1: all-public-eligible nongroup reporters match PUB")
ok(pick(new)[2] == "mB", "H2: off-exchange reporters with off alternatives removed match a marketplace alternative, not EF1")
ok(pick(new)[3] == "EPO1", "H3: a match the second score cannot split is unchanged")
ok(pick(new)[4] == "PUB", "H4: a UN/PUB tie with a public-eligible nongroup reporter goes to PUB")
ok(pick(old_d)[5] == "ECD1" && pick(new_d)[5] == "ECD1", "H5: obs_dual still breaks the EF1/ECD1 tie with tie2 on")
ok(pick(new)[6] == "mB", "H6: a mixed-status mB/oB tie keeps mB (one-way OFF-to-MKT equivalence)")
ok(identical(pick(new_d)[c(1:4, 6)], pick(new)[c(1:4, 6)]), "obs_dual changes nothing outside its own tie")
ok(identical(new$matched_share, old$matched_share) && identical(new_d$matched_share, old_d$matched_share), "matched_share is unchanged by tie2")
ok(all(new$A[cbind(1:H, new$idx)]), "the chosen alternative is made available")
ok(all(A_elig[cbind(1:H, new$idx)]), "the chosen alternative is always eligible")

# An ineligible alternative is never chosen by the second score.
A2 <- A_elig; A2[1, "PUB"] <- FALSE
ok(fm_alts[fm_observed_alt(fam, A2, A2, tie2 = TRUE)$idx][1] == "UN", "H1 without an eligible PUB stays UN")

cat("All D87 Change 1 tests passed.\n")

# ---- Change 2 (fam_pub_dominance): enrolled children stay enrolled ------------------------------------------------------
m2 <- data.table::rbindlist(list(
  data.table(h = 1L, A_AGE = c(40, 7), pub = c(FALSE, TRUE)),   # observed mB, child on Medicaid: gated
  data.table(h = 2L, A_AGE = c(36, 9), pub = c(FALSE, TRUE)),   # observed UN, child uninsured: not gated (eligible-but-uninsured kept)
  data.table(h = 3L, A_AGE = c(30, 28), pub = TRUE),            # observed PUB, adults only: not gated (children only)
  data.table(h = 4L, A_AGE = c(44, 15), pub = c(FALSE, TRUE)),  # observed ECD1, child dual (cover D): gated
  data.table(h = 5L, A_AGE = c(41, 6), pub = c(FALSE, FALSE))   # observed mB, child not eligible in the base
))
m2[, `:=`(wgt = 1000, lawful = TRUE, is_o1 = A_AGE >= 19 & h == 4L, is_o2 = FALSE)]
obs2 <- match(c("mB", "UN", "PUB", "ECD1", "mB"), fm_alts)
pd_m <- fm_pubdom_members(m2, obs2)
ok(identical(pd_m, c(FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE)), "gate: enrolled children under 19 on M or D only")
A0 <- matrix(TRUE, 5, length(fm_alts), dimnames = list(NULL, fm_alts))
on <- list(fam_pub_dominance = TRUE); off <- list(fam_pub_dominance = FALSE)
Fb <- list(fam = list(mem = m2), pubdom_m = pd_m)
ok(identical(fm_pub_dominance(A0, Fb, on)[, "UN"], c(FALSE, TRUE, TRUE, FALSE, TRUE)), "UN removed only where an enrolled child is gated")
Ad <- fm_pub_dominance(A0, Fb, on)
ok(identical(Ad[, c("S1", "S2", "S12")], cbind(S1 = c(FALSE, TRUE, TRUE, FALSE, TRUE), S2 = c(FALSE, TRUE, TRUE, FALSE, TRUE), S12 = c(FALSE, TRUE, TRUE, FALSE, TRUE))), "self-only alternatives removed in gated HIUs where SPOk is available")
A0n <- A0; A0n[1, "SPO2"] <- FALSE
ok(fm_pub_dominance(A0n, Fb, on)[1, "S2"], "S2 kept when SPO2 is unavailable")
keep <- setdiff(fm_alts, c("UN", "S1", "S2", "S12"))
ok(identical(Ad[, keep], A0[, keep]), "no other alternative is touched")
ok(identical(fm_pub_dominance(A0, Fb, off), A0), "flag off: availability unchanged")
ok(identical(fm_pub_dominance(A0, list(fam = list(mem = m2), pubdom_m = NULL), on), A0), "no base gate (switch off at calibration): unchanged")
m2s <- data.table::copy(m2); m2s[c(2, 10), pub := c(FALSE, TRUE)]   # scenario: H1's child loses eligibility; H5's child becomes newly eligible
Fs <- list(fam = list(mem = m2s), pubdom_m = pd_m)
ok(identical(fm_pub_dominance(A0, Fs, on)[, "UN"], c(TRUE, TRUE, TRUE, FALSE, TRUE)), "a child who loses eligibility releases the gate; a newly eligible child is not gated")

# Every observed-alternative forcing site (fm_force_index) applies fm_pub_dominance() within the next lines, except the
# reporting-only counts (16_scenario.R p2_forced_counts) and 21_nondep_par.R's base branch (F$A0 already carries it).
# Also the registered Tier 1 harness in validation_v2 (tier1_household.R, tier1_diagnostic_helpers.R), which builds its own family
# availability. Closed exploratory scripts that predate D87 are listed and skipped (they run the old flags-off record).
skip_v2 <- c("01b_diag_d28c70a.R", "04_explore_mkt_gap_2025.R")
site_ok <- TRUE
for (f in c(list.files("choice_model/R", "[.]R$", full.names = TRUE),
            setdiff(list.files("choice_model/validation_v2", "[.]R$", full.names = TRUE), file.path("choice_model/validation_v2", skip_v2)))) {
  L <- readLines(f)
  for (i in grep("fm_force_index(F, nrow(", L, fixed = TRUE)) {
    if (grepl("ix <- fm_force_index", L[i], fixed = TRUE)) next                        # p2_forced_counts: reporting only
    win <- paste(L[i:min(length(L), i + 4)], collapse = "\n")
    if (!grepl("fm_pub_dominance(", win, fixed = TRUE)) { site_ok <- FALSE; cat("missing at", f, i, "\n") }
  }
}
ok(site_ok, "every forcing site applies fm_pub_dominance()")
ok(any(grepl("A0 <- fm_pub_dominance(A0", readLines("choice_model/R/10_premium_loop.R"), fixed = TRUE)), "the base availability A0 applies it")
# Every constructor of a family state list that carries the observed alternative (oa = ...) also carries the gate.
ctor_ok <- TRUE
for (f in list.files("choice_model/R", "[.]R$", full.names = TRUE)) {
  L <- readLines(f)
  for (i in grep("oa = (oa|F26[$]oa)", L)) {
    win <- paste(L[i:min(length(L), i + 4)], collapse = "\n")
    if (!grepl("pubdom_m", win, fixed = TRUE)) { ctor_ok <- FALSE; cat("no pubdom_m near", f, i, "\n") }
  }
}
ok(ctor_ok, "every family-state constructor with oa carries pubdom_m (base, projections)")
# The Medicare buy-in composite rebuilds UN and S columns from an ungated availability, so it must re-apply the rule after its loop.
Lm <- readLines("choice_model/R/26_medicare_buyin.R")
ok(any(grepl("MBI_VAR_COLS <- c(\"UN\"", Lm, fixed = TRUE)) &&
     min(grep("fA <- fm_pub_dominance(fA, F, pc)", Lm, fixed = TRUE)[grep("fA <- fm_pub_dominance(fA, F, pc)", Lm, fixed = TRUE) > grep("fA[kk, a] <- avM | avB", Lm, fixed = TRUE)]) <
       grep("fP <- F$probs(fV, fA)", Lm, fixed = TRUE)[1], "the MBI composite re-applies the rule before probabilities")
cat("All D87 Change 2 tests passed.\n")
