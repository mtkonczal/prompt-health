# Unit test for the fast-path cache key (R/13b_projection_fast.R: proj_hom_key, proj_hom_get). Seconds, no real data.
#   Rscript choice_model/tests/test_hom_key.R
# Regression: the old key hashed five sums (sum(Sp), sum(UN e), sum(singles un e), sum(tier_ded), esi D), so two different
# 2026 states (different pub, lawful, offers, mcd_oop_share, c1, family_multiplier, a future pub_exit_takeup) could share a
# key and proj_hom_get() would silently return the other state's cached parts.
suppressPackageStartupMessages(library(data.table))
source("choice_model/R/13b_projection_fast.R")
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
set.seed(1)
mem <- data.table(pid = 1:6, h = c(1, 1, 2, 2, 3, 3), pub = c(FALSE, TRUE, FALSE, FALSE, TRUE, FALSE), lawful = TRUE,
                  is_o1 = c(TRUE, FALSE, TRUE, FALSE, FALSE, TRUE), is_o2 = FALSE, A_AGE = c(40, 8, 35, 5, 12, 30))
Sp <- matrix(runif(6 * 20, 0, 5000), 6, 20)
prm <- list(mcd_oop_share = 0.02, tier_c1 = c(B = .4, S = .3), tier_ded = c(B = 6000, S = 1500), family_multiplier = 2,
            esi_plan = list(D = 1500, c1 = 0.2, M = 4000), un_cap = c(c0 = Inf, c1 = 0))
# UN moments depend on nothing in `pub`: identical across the states below by construction.
mk <- function(mem = mem, Sp = Sp) list(fam = list(mem = mem, hiu = data.table(h = 1:3), Sp = Sp),
                                         mom = list(UN = list(e = c(10, 20, 30), v = c(1, 2, 3))))
S26 <- list(mom = list(un = list(e = c(1, 2, 3))))
F0 <- mk(mem, Sp)
k0 <- proj_hom_key(S26, F0, prm)
ok(identical(k0, proj_hom_key(S26, mk(data.table::copy(mem), Sp + 0), prm)), "same state (deep copy): same key")
m2 <- copy(mem); m2[1, pub := TRUE]
ok(!identical(k0, proj_hom_key(S26, mk(m2, Sp), prm)), "identical Sp and UN moments, different pub: different key")
chg <- function(col, val) { m <- copy(mem); m[1, (col) := val]; m }
ok(!identical(k0, proj_hom_key(S26, mk(chg("lawful", FALSE), Sp), prm)), "different lawful: different key")
ok(!identical(k0, proj_hom_key(S26, mk(chg("is_o1", FALSE), Sp), prm)), "different offer holder (is_o1): different key")
ok(!identical(k0, proj_hom_key(S26, mk(chg("A_AGE", 20), Sp), prm)), "different age (kid/adult cover codes): different key")
ok(!identical(k0, proj_hom_key(S26, mk(chg("h", 2L), Sp), prm)), "different HIU assignment: different key")
S2 <- Sp; S2[3, 4] <- S2[3, 4] + 1e-9
ok(!identical(k0, proj_hom_key(S26, mk(mem, S2), prm)), "one draw differs: different key")
for (nm in list(list("mcd_oop_share", 0.03), list("family_multiplier", 3), list("tier_c1", c(B = .4, S = .31)), list("tier_ded", c(B = 6000, S = 1501)))) {
  p <- prm; p[[nm[[1]]]] <- nm[[2]]
  ok(!identical(k0, proj_hom_key(S26, F0, p)), paste0("different ", nm[[1]], ": different key"))
}
p <- prm; p$esi_plan$c1 <- 0.25
ok(!identical(k0, proj_hom_key(S26, F0, p)), "different ESI coinsurance (nested): different key")
p <- prm; p$pub_exit_takeup <- 0.5
ok(!identical(k0, proj_hom_key(S26, F0, p)), "a new prm field (future pub_exit_takeup): different key")
# The cache itself: two states with identical UN moments but different pub must not share parts.
calls <- 0L
proj_hom_prepare <- function(S26, F26, prm26) { calls <<- calls + 1L; list(parts = list(tag = sum(F26$fam$mem$pub)), recomb_dev = 0) }
rm(list = ls(.proj_hom_cache), envir = .proj_hom_cache)
a <- proj_hom_get(list(prm26 = prm), S26, F0)
b <- proj_hom_get(list(prm26 = prm), S26, mk(m2, Sp))
ok(calls == 2L && a$parts$tag != b$parts$tag, "cache: two states with identical UN moments but different pub get their own parts")
a2 <- proj_hom_get(list(prm26 = prm), S26, mk(data.table::copy(mem), Sp))
ok(calls == 2L && identical(a2, a), "cache: the same state again is a hit (no recomputation)")
cat("ALL HOM-KEY TESTS PASSED\n")
