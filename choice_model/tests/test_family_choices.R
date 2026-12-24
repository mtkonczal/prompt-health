# test_family_choices.R: which plans a family can choose, on four hand-made families, and the premium cutoff.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_family_choices.R
source("choice_model/tests/helpers.R")

p0 <- simple_params()

# Four families, one offer each. 1: worker + non-Medicaid spouse + Medicaid child. 2: worker + Medicaid child (EPO repeats SPO).
# 3: worker on Medicaid + two others who are not. 4: no head offer; the offer is imputed.
hu <- data.table(hiu_id = c(11, 12, 13, 14), n_mod = 3L, n_pub = c(1, 1, 1, 0), offer1 = TRUE, offer2 = FALSE, split_ok = c(TRUE, TRUE, TRUE, FALSE), has_pubkid = c(TRUE, TRUE, FALSE, FALSE),
  pub_not_o1 = c(TRUE, TRUE, FALSE, FALSE), pub_not_o2 = FALSE, pub_not_o12 = c(TRUE, TRUE, FALSE, FALSE), n_on = 2L, n_off = 2L, n_on_x1 = 1L, n_on_x2 = 1L,
  epo_ok1 = c(TRUE, FALSE, FALSE, FALSE), epo_ok2 = FALSE, offer_imputed = c(FALSE, FALSE, FALSE, TRUE), income = 50000)
C <- matrix(0, 4, length(fm_alts), dimnames = list(NULL, fm_alts)); prem <- list(C = C, ptc = rep(0, 4)); fam <- list(hiu = hu)
A0 <- fm_availability(fam, p0, prem)
A1 <- fm_availability(fam, simple_params(fam_split_dedupe = TRUE), prem)
ok(identical(unname(A0[, "EPO1"]), c(TRUE, TRUE, TRUE, FALSE)) && identical(unname(A1[, "EPO1"]), c(TRUE, FALSE, FALSE, FALSE)), "dedupe keeps EPO only where it covers the holder and someone else")
ok(identical(A0[, setdiff(colnames(A0), "EPO1")], A1[, setdiff(colnames(A1), "EPO1")]) && A1[2, "SPO1"], "dedupe changes nothing else; the repeated choice survives as SPO")
A2 <- fm_availability(fam, simple_params(fam_imputed_offer_real = FALSE), prem); own <- c("S1", "SPO1", "SM1B", "SM1S", "SM1G")
ok(!any(A2[4, own]) && A2[4, "EF1"] && identical(A2[1:3, ], A0[1:3, ]), "switched off, an imputed offer cannot cover the head alone; the family alternative stays")
ok(identical(fm_epo_ok(c(1, 2, 1, 2), c(FALSE, FALSE, TRUE, TRUE)), c(FALSE, TRUE, FALSE, FALSE)), "EPO behind a real offer needs two covered members, one of them the policyholder")
ok(identical(fm_epo_ok(c(1, 2, 1, 2), c(FALSE, FALSE, TRUE, TRUE), rep(TRUE, 4)), c(FALSE, TRUE, TRUE, TRUE)), "EPO behind an imputed offer is dropped only when it covers the head alone")

# Public option at work: an imputed offer opens no door.
F <- list(fam = list(mem = data.table(pid = 1:4, NOEMP = 1L)), po = list(rows = list(avail = rep(TRUE, 4))))
hu2 <- copy(hu)[, `:=`(pid1 = 1:4, pid2 = NA_integer_)]; pp <- p0; pp$po_employer_access <- "all_firms"; pq <- pp; pq$fam_imputed_offer_real <- FALSE
ok(all(po_esi_fam_ok(F, list(hiu = hu2), pp)$e1) && identical(po_esi_fam_ok(F, list(hiu = hu2), pq)$e1, c(TRUE, TRUE, TRUE, FALSE)), "public plan at work needs a real offer")

# Budget cutoffs
C2 <- C; C2[, "mS"] <- 0.31 * hu$income; pr2 <- list(C = C2, ptc = rep(0, 4))
ok(!any(fm_availability(fam, p0, pr2)[, "mS"]) && all(fm_availability(fam, simple_params(budget_frac = Inf), pr2)[, "mS"]), "budget_frac = Inf removes the cutoff")
cut <- cm_budget_cut(simple_params(budget_frac = 0.15, budget_frac_hi = 0.45), 1e6 + 1:1e4)
ok(identical(cm_budget_cut(p0, 1:3), 0.30) && min(cut) >= 0.15 && max(cut) <= 0.45 && abs(mean(cut) - 0.30) < 0.002, "gradual cutoffs are spread evenly over the range")

bf <- function(...) inherits(try(simple_params(...), silent = TRUE), "try-error")
ok(bf(budget_frac_hi = NA_real_) && bf(budget_frac = 0.3, budget_frac_hi = 0.2) && bf(budget_frac = Inf, budget_frac_hi = 0.5) && bf(budget_frac_hi = "a"), "invalid gradual cutoffs are refused")

d_zero_inc <- data.table(elig_mcd = FALSE, elig_esi = TRUE, elig_mkt = TRUE, obs = "UN", income = 0)
prem_z <- list(C = matrix(1000, 1L, length(cm_alts), dimnames = list(NULL, cm_alts)), ptc = 0)
prm_inf <- simple_params(budget_frac = Inf)
A_inf <- cm_availability(d_zero_inc, prm_inf, prem_z)
ok(!anyNA(A_inf) && isTRUE(A_inf[1, "ESI"]) && isTRUE(A_inf[1, "mS"]),
   "budget_frac = Inf bypasses budget screen cleanly even at income == 0 (no Inf*0 NaN)")
