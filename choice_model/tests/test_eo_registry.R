# =============================================================================
# test_eo_registry.R   (Step 6 Wave 0: the offer-evaluator registry in R/11_employer_offers.R and the score_policy() refusals)
#   1. two active composites stop; unregistering removes an entry;
#   2. with no "mbk" / "po" gain-universe entry the old refusals hold; registering lifts them; unregistering restores them; the real
#      entries (po, Step 6 G4; mbk, Step 6 G5) claim the gain universe;
#      d88_hold_ungated refuses po and mk_family_alt;
#   3. the registry dispatch of the public option equals the direct po_* call exactly (d72 base, one premium factor).
# Fake entries are registered through with_fake(), which unregisters them on exit, so none leaks into later checks.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_eo_registry.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
err_of <- function(expr) tryCatch({ force(expr); "" }, error = function(e) conditionMessage(e))
with_fake <- function(entries, code) {
  for (nm in names(entries)) do.call(eo_register_composite, c(list(name = nm), entries[[nm]]))
  on.exit(for (nm in names(entries)) eo_unregister_composite(nm))
  force(code)
}
reg0 <- sort(ls(eo_composite_registry))
ok(identical(reg0, c("mbk", "po")), "after a full source the registry holds mbk (R/21, G5) and the public option (R/28)")
mbk_real <- as.list(eo_composite_get("mbk"))[c("s_on", "f_on", "mix_on", "s_eval", "f_eval", "mix", "gain_universe")]

# ---- 1. stacking and unregistering -----------------------------------------------------------------------------
on_all <- list(s_on = function(S) TRUE, f_on = function(F) TRUE, mix_on = function(S, F) TRUE)
ok(grepl("do not stack", with_fake(list(fake_a = on_all, fake_b = on_all), err_of(eo_composite_for("s", S = list())))), "two active composites stop")
ok(identical(with_fake(list(fake_a = on_all), eo_composite_for("f", F = list())$name), "fake_a"), "one active composite is returned")
ok(identical(sort(ls(eo_composite_registry)), reg0), "with_fake() leaves the registry as it found it")
ok(is.null(eo_composite_for("s", S = list())) && is.null(eo_composite_for("mix", S = list(), F = list())), "a plain state matches no entry")

# ---- 2. refusals ----------------------------------------------------------------------------------------------------
sc <- applicable_pct_schedules()$current_law_2026
stub <- function(prm) structure(list(prm = prm, sched_base = sc, V0 = list(), b0 = list(L = 0)), class = "base_cal")
pL <- cm_params_from_config("choice_model/config/v02_literature.R"); pD <- cm_params()
ok(isTRUE(pL$offer_two_way) && !isTRUE(pD$offer_two_way), "L has two-way offers, d72 does not")
r_off <- "mk_family_alt does not support offer response"; r_mk2 <- "mk_family_alt does not support offer_two_way"; r_po2 <- "po does not support offer_two_way"
sp_mk_off <- list(sched_scen = sc, mk_family_alt = TRUE, offers = list(mode = "perm"))
sp_mk <- list(sched_scen = sc, mk_family_alt = TRUE); sp_po <- list(sched_scen = sc, po = po_config())
ok(!grepl(r_off, err_of(score_policy(stub(pD), sp_mk_off))) && !grepl(r_mk2, err_of(score_policy(stub(pL), sp_mk))),
   "the real mbk entry (G5): mBk with an offer response and under two-way offers is not refused")
eo_unregister_composite("mbk")   # the refusals below are checked with no mbk entry; the real one is restored after them
ok(grepl(r_off, err_of(score_policy(stub(pD), sp_mk_off))), "no mbk entry: mBk with an offer response is refused")
ok(grepl(r_mk2, err_of(score_policy(stub(pL), sp_mk))), "no mbk entry: mBk under two-way offers is refused")
ok(!grepl(r_po2, err_of(score_policy(stub(pL), sp_po))), "the real po entry claims the gain universe (G4): po under two-way offers is not refused")
mbk_off <- list(f_on = function(F) !is.null(F$k)); mbk_gain <- c(mbk_off, list(gain_universe = TRUE))
ok(!grepl(r_off, with_fake(list(mbk = mbk_off), err_of(score_policy(stub(pD), sp_mk_off)))), "registering mbk lifts the offer-response refusal")
ok(grepl(r_mk2, with_fake(list(mbk = mbk_off), err_of(score_policy(stub(pL), sp_mk)))), "an mbk entry without the gain universe keeps the two-way refusal")
ok(!grepl(r_mk2, with_fake(list(mbk = mbk_gain), err_of(score_policy(stub(pL), sp_mk)))), "an mbk entry claiming the gain universe lifts the two-way refusal")
po_entry <- as.list(eo_composite_get("po"))[c("s_on", "f_on", "mix_on", "s_eval", "f_eval", "mix")]
ok(grepl(r_po2, with_fake(list(po = c(po_entry, list(gain_universe = FALSE))), err_of(score_policy(stub(pL), sp_po)))), "a po entry without the gain universe keeps the po two-way refusal")
eo_unregister_composite("po")   # the fake po replaced the real one by name; put the real entry back exactly as R/28 registers it
do.call(eo_register_composite, c(list(name = "po"), po_entry, list(gain_universe = TRUE)))
ok(grepl(r_off, err_of(score_policy(stub(pD), sp_mk_off))) && grepl(r_mk2, err_of(score_policy(stub(pL), sp_mk))) &&
     !grepl(r_po2, err_of(score_policy(stub(pL), sp_po))), "after restoring po (mbk still unregistered), the mbk refusals hold and po is accepted as R/28 registers it")
do.call(eo_register_composite, c(list(name = "mbk"), mbk_real))
ok(identical(sort(ls(eo_composite_registry)), reg0) && isTRUE(eo_composite_get("mbk")$gain_universe) && !grepl(r_mk2, err_of(score_policy(stub(pL), sp_mk))),
   "the real mbk entry restored: registry as after a full source, two-way refusal lifted")
r_d88 <- "d88_hold_ungated does not combine with po or mk_family_alt"
ok(grepl(r_d88, err_of(score_policy(stub(pD), c(sp_po, list(d88_hold_ungated = TRUE))))) && grepl(r_d88, err_of(score_policy(stub(pD), c(sp_mk, list(d88_hold_ungated = TRUE))))),
   "d88_hold_ungated refuses po and mk_family_alt")

# ---- 3. PO dispatch equals the direct po_* path ---------------------------------------------------------------------
bc <- calibrate_baseline(readRDS(cm_base_file(normalizePath("."))), pD, sc)
cfg <- po_config(q_override = 0.9, rho = 0)
S <- po_attach_singles(bc$S, cfg, bc$b0$L); F <- po_attach_families(bc$F, cfg, bc$b0$L)
ok(po_active(S$po) && po_active(F$po$cfg), "the test plan is active on singles and families")
phi <- tier_factor(1.1); V0 <- eo_setup(S, F, pD)
dv <- list(ds = numeric(nrow(S$d)), d1 = numeric(nrow(F$fam$hiu)), d2 = numeric(nrow(F$fam$hiu)))
ok(identical(eo_s_eval(S, S$d, pD, sc, phi, FALSE, need_L = TRUE), po_s_eval(S, S$d, pD, sc, po_ctx(S, NULL, phi), FALSE, TRUE, TRUE, FALSE)),
   "eo_s_eval() through the registry is identical to po_s_eval()")
ok(identical(eo_f_eval(F, V0$f01, pD, sc, phi, "1", need_L = TRUE), po_f_eval(F, V0$f01, pD, sc, po_ctx(NULL, F, phi), "1", TRUE, TRUE, FALSE)),
   "eo_f_eval() through the registry is identical to po_f_eval() (offer 1 dropped)")
ok(identical(eval_both_offers(S, F, pD, sc, phi, V0, dv), po_eval_mix(S, F, pD, sc, phi, NULL, V0, dv)),
   "eval_both_offers() through the registry is identical to po_eval_mix()")
cat("All registry tests passed.\n")
