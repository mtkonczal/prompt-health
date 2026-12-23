# =============================================================================
# test_v0315_switches.R: the v0.3.15 stage 3 switches on small hand-made units. No data, no model run.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_v0315_switches.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
fails <- 0L
ok <- function(cond, msg) { good <- isTRUE(tryCatch(cond, error = function(e) { cat("     error:", conditionMessage(e), "\n"); FALSE }))
  cat(if (good) "ok  " else "FAIL", msg, "\n"); if (!good) fails <<- fails + 1L }
p0 <- cm_params()
ok(!p0$fam_split_dedupe && p0$fam_imputed_offer_real && !p0$single_contrib_full && !p0$ledger_liab_once && is.null(p0$budget_frac_hi), "every switch is off by default")
ok(inherits(try(cm_params(fam_split_dedupe = NA), silent = TRUE), "try-error"), "a missing switch value is refused")

# Four families, one offer each. 1: worker + non-Medicaid spouse + Medicaid child. 2: worker + Medicaid child (EPO repeats SPO).
# 3: worker on Medicaid + two others who are not. 4: no head offer; the offer is imputed.
hu <- data.table(hiu_id = c(11, 12, 13, 14), n_mod = 3L, n_pub = c(1, 1, 1, 0), offer1 = TRUE, offer2 = FALSE, split_ok = c(TRUE, TRUE, TRUE, FALSE), has_pubkid = c(TRUE, TRUE, FALSE, FALSE),
  pub_not_o1 = c(TRUE, TRUE, FALSE, FALSE), pub_not_o2 = FALSE, pub_not_o12 = c(TRUE, TRUE, FALSE, FALSE), n_on = 2L, n_off = 2L, n_on_x1 = 1L, n_on_x2 = 1L,
  epo_ok1 = c(TRUE, FALSE, FALSE, FALSE), epo_ok2 = FALSE, offer_imputed = c(FALSE, FALSE, FALSE, TRUE), income = 50000)
C <- matrix(0, 4, length(fm_alts), dimnames = list(NULL, fm_alts)); prem <- list(C = C, ptc = rep(0, 4)); fam <- list(hiu = hu)
A0 <- fm_availability(fam, p0, prem)
A1 <- fm_availability(fam, cm_params(fam_split_dedupe = TRUE), prem)
ok(identical(unname(A0[, "EPO1"]), c(TRUE, TRUE, TRUE, FALSE)) && identical(unname(A1[, "EPO1"]), c(TRUE, FALSE, FALSE, FALSE)), "dedupe keeps EPO only where it covers the holder and someone else")
ok(identical(A0[, setdiff(colnames(A0), "EPO1")], A1[, setdiff(colnames(A1), "EPO1")]) && A1[2, "SPO1"], "dedupe changes nothing else; the repeated choice survives as SPO")
A2 <- fm_availability(fam, cm_params(fam_imputed_offer_real = FALSE), prem); own <- c("S1", "SPO1", "SM1B", "SM1S", "SM1G")
ok(!any(A2[4, own]) && A2[4, "EF1"] && identical(A2[1:3, ], A0[1:3, ]), "switched off, an imputed offer cannot cover the head alone; the family alternative stays")
ok(identical(fm_epo_ok(c(1, 2, 1, 2), c(FALSE, FALSE, TRUE, TRUE)), c(FALSE, TRUE, FALSE, FALSE)), "EPO behind a real offer needs two covered members, one of them the policyholder")
ok(identical(fm_epo_ok(c(1, 2, 1, 2), c(FALSE, FALSE, TRUE, TRUE), rep(TRUE, 4)), c(FALSE, TRUE, TRUE, TRUE)), "EPO behind an imputed offer is dropped only when it covers the head alone")

# Public option at work: an imputed offer opens no door.
F <- list(fam = list(mem = data.table(pid = 1:4, NOEMP = 1L)), po = list(rows = list(avail = rep(TRUE, 4))))
hu2 <- copy(hu)[, `:=`(pid1 = 1:4, pid2 = NA_integer_)]; pp <- p0; pp$po_employer_access <- "all_firms"; pq <- pp; pq$fam_imputed_offer_real <- FALSE
ok(all(po_esi_fam_ok(F, list(hiu = hu2), pp)$e1) && identical(po_esi_fam_ok(F, list(hiu = hu2), pq)$e1, c(TRUE, TRUE, TRUE, FALSE)), "public plan at work needs a real offer")

# Budget cutoffs
C2 <- C; C2[, "mS"] <- 0.31 * hu$income; pr2 <- list(C = C2, ptc = rep(0, 4))
ok(!any(fm_availability(fam, p0, pr2)[, "mS"]) && all(fm_availability(fam, cm_params(budget_frac = Inf), pr2)[, "mS"]), "budget_frac = Inf removes the cutoff")
cut <- cm_budget_cut(cm_params(budget_frac = 0.15, budget_frac_hi = 0.45), 1e6 + 1:1e4)
ok(identical(cm_budget_cut(p0, 1:3), 0.30) && min(cut) >= 0.15 && max(cut) <= 0.45 && abs(mean(cut) - 0.30) < 0.002, "gradual cutoffs are spread evenly over the range")

# Tax liability. Unit 100: a single, a two-person family and an ineligible single. Unit 200: one family alone. Unit 300: nobody eligible.
S <- list(d = data.table(pid = 1:3, tu_id = c(100, 100, 300), pe_fed_income_tax_before_refundable = c(9000, 9000, 600), ptc_base_elig = c(TRUE, FALSE, FALSE)))
FF <- list(fam = list(hiu = data.table(h = 1:3), mem = data.table(h = c(1, 1, 2, 2, 3), tu_id = c(100, 100, 200, 200, 300),
  pe_fed_income_tax_before_refundable = c(9000, 9000, 4000, 4000, 600), ptc_elig_m = c(TRUE, FALSE, TRUE, TRUE, FALSE))))
a <- ledger_liability(S, FF); b <- ledger_liability(S, FF, TRUE)
ok(identical(a$s, c(9000, 9000, 600)) && identical(a$h, c(9000, 4000, 600)), "the default gives every unit its tax unit's full liability")
ok(isTRUE(all.equal(b$s, c(3000, 0, 300))) && isTRUE(all.equal(b$h, c(6000, 4000, 300))), "counted once: credit-eligible units split it, and each tax unit adds up to its liability")

FF0 <- FF; FF0$fam$hiu <- data.table(h = 1:4)              # HIU 4 has no member rows; no singles at all
e0 <- ledger_liability(list(d = S$d[0]), FF0, TRUE)
ok(length(e0$s) == 0L && isTRUE(all.equal(e0$h, c(9000, 4000, 600, 0))), "counted once: works with no singles and with a unit that has no member rows")
bf <- function(...) inherits(try(cm_params(...), silent = TRUE), "try-error")
ok(bf(budget_frac_hi = NA_real_) && bf(budget_frac = 0.3, budget_frac_hi = 0.2) && bf(budget_frac = Inf, budget_frac_hi = 0.5) && bf(budget_frac_hi = "a"), "invalid gradual cutoffs are refused")

# The v0.3.15 lock: files unchanged, and the same values as the candidate every published result was run on.
for (k in c("literature", "persistence")) {
  lock <- sprintf("choice_model/config/v0315_%s.R", k); cand <- if (k == "literature") "choice_model/config/v0315_candidate.R" else "choice_model/config/v0315_candidate_persistence.R"
  ok(system2("shasum", c("-a", "256", "-c", sub("[.]R$", ".sha256", lock)), stdout = FALSE) == 0L, paste(lock, "matches its recorded SHA-256"))
  ok(identical(eval(parse(file = lock)), eval(parse(file = cand))) && identical(cm_params_from_config(lock), cm_params_from_config(cand)), paste(lock, "holds the candidate's values"))
}

cat("test_v0315_switches:", if (fails) paste(fails, "failed\n") else "all passed\n"); quit(status = as.integer(fails > 0))
