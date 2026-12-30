# test_price_sensitivity.R: how price sensitivity depends on age and income, and the age groups used in calibration.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_price_sensitivity.R
source("choice_model/tests/helpers.R")

p <- simple_params()
ok(identical(cm_beta_age(c(30, 60), p, 7), 7), "no knots: the scalar comes back unchanged")
ok(identical(fm_beta_hiu(list(hiu = data.frame(x = 1:2), mem = data.frame(h = 1:2, A_AGE = c(30, 60))), p), p$beta),
   "no knots: family scale is the scalar")
p$beta_age_knots <- c(28.5, 34.5, 40.5, 46.5, 52.5, 58.5, 63)
p$beta_age_values <- c(70, 66, 62, 50, 40, 30, 24)
b <- cm_beta_age(c(20, 28.5, 31.5, 63, 64), p, NA)
ok(isTRUE(all.equal(b, c(70, 70, 68, 24, 24))), "linear: flat outside the knots, interpolated between")
p$beta_age_form <- "step"
ok(isTRUE(all.equal(cm_beta_age(c(25, 31, 32, 55, 56, 64), p, NA), c(70, 70, 66, 40, 30, 24))), "step: constant within Tebaldi's bins")
p$beta_age_form <- "linear"
fam <- list(hiu = data.frame(id = 1:3), mem = data.frame(h = c(1, 1, 1, 2, 3), A_AGE = c(28.5, 63, 10, 40.5, 12)))
ok(isTRUE(all.equal(fm_beta_hiu(fam, p), c((70 + 24) / 2, 62, 70))), "family: adult mean, children excluded, beta(26) fallback")
p$beta_family_rule <- "oldest_adult"
ok(isTRUE(all.equal(fm_beta_hiu(fam, p), c(24, 62, 70))), "family: oldest-adult sensitivity")
ok(identical(cm_bsub(5, 3:4), 5) && identical(cm_bsub(c(1, 2, 3, 4), 3:4), c(3, 4)), "cm_bsub: scalar or per-row scale")

q <- simple_params()
ok(identical(cm_age_band(c(30, 31, 50, 51), q), c("a_le30", "a_31_50", "a_31_50", "a_51p")), "CBO age bands unchanged without cuts")
q$shifter_age_cuts <- c(25, 31, 37, 43, 49, 55, 61)
ok(identical(cm_age_band(c(25, 26, 31, 32, 61, 62), q), c("a_le25", "a_26_31", "a_26_31", "a_32_37", "a_56_61", "a_62p")),
   "Tebaldi-edge bands")
fpl <- rep("f_138_250", 3); age <- c("a_56_61", "a_62p", "a_50_55")
n_full <- c("f_138_250|a_56_61" = 40, "f_138_250|a_62p" = 10, "f_138_250|a_50_55" = 30); n_fpl <- c(f_138_250 = 80)
ok(identical(cm_pool_cells(fpl, age, n_full, n_fpl, q), c("f_138_250|a_56_61", "f_138_250|a_56_61", "f_138_250|a_50_55")),
   "a leftover of 10 can't stand alone: it joins the band's largest age cell")
ok(identical(cm_pool_cells(fpl, age, n_full * c(1, 3, 1), n_fpl + 20, q)[2], "f_138_250|a_62p") && identical(cm_pool_cells(fpl, age, n_full / 2, n_fpl / 2, q), rep("f_138_250", 3)) &&
   identical(cm_pool_cells(fpl, age, n_full / 10, n_fpl / 10, q), rep("all", 3)), "big enough cells stay, a thin band is one cell, and a very thin band goes to all")
q$shifter_pool_adjacent <- TRUE
ok(identical(cm_pool_cells(fpl, age, n_full, n_fpl, q), c("f_138_250|a_56_61", "f_138_250|a_56_61", "f_138_250|a_50_55")),
   "thin cell joins its adjacent age band in the same FPL band")
hi <- function(n1, n2) { a <- rep(c("a1", "a2"), c(n1, n2)); unique(cm_high_mcd_cells(rep("x", n1 + n2), rep(TRUE, n1 + n2), a, rep(1, n1 + n2))) }
ok(identical(hi(150, 120), c("high_income|a1", "high_income|a2")) && identical(hi(150, 40), "high_income") && identical(hi(60, 30), NA_character_),
   "high-income Medicaid: a leftover too small to stand alone merges the band; a band too small gets no cell")
fv <- list(hiu = data.frame(id = 1:3, beta_hiu = c(47, 62, 70), beta_sig = cm_beta_sig(p)), mem = NULL)
ok(isTRUE(all.equal(fm_beta_hiu(fv, p), c(47, 62, 70))), "member-less variant uses the stored hiu$beta_hiu")
ok(inherits(try(fm_beta_hiu(list(hiu = data.frame(id = 1:3), mem = NULL), p), silent = TRUE), "try-error"),
   "member-less variant without a stored scale is an error, not a silent beta(26)")
q2 <- try(simple_params(beta_age_knots = c(30, 60), beta_age_values = c(40, 30), beta = 50), silent = TRUE)
ok(inherits(q2, "try-error"), "an explicit scalar beta override with age knots set is an error")

# ---- beta_fpl_eta inertness, clamping, and fpl_proj_base invariance ----
with_ages <- function(...) do.call(simple_params, c(cm_settings()[c("beta_age_knots", "beta_age_values", "shifter_age_cuts")], list(...)))   # income scales the age-specific values
prm0 <- with_ages()
ok(!cm_beta_fpl_on(prm0), "with eta = 0, income has no effect on price sensitivity")

d_syn <- data.table(A_AGE = c(25, 40, 60, 40, 40),
                    fpl_proj = c(100, 214.2, 550, 300, 700),
                    fpl_proj_base = c(100, 214.2, 550, 300, 700))
b0 <- cm_beta_single(d_syn, prm0)
prm_e <- with_ages(beta_fpl_eta = 0.70, beta_fpl_hi = 400)
b1 <- cm_beta_single(d_syn, prm_e)

ok(abs(b1[2] - b0[2]) < 1e-12, "at fpl_proj_base == beta_fpl_ref (214.2), multiplier is 1.0")
ok(abs(b1[1] / b0[1] - (138 / 214.2)^0.70) < 1e-12, "below beta_fpl_lo (138), FPL is clamped to 138")
ok(abs(b1[3] / b0[3] - (400 / 214.2)^0.70) < 1e-12, "above beta_fpl_hi (400), FPL is clamped to 400")
ok(abs(b1[5] / b0[5] - (400 / 214.2)^0.70) < 1e-12 &&
   abs(b1[3] / b0[3] - b1[5] / b0[5]) < 1e-12 &&
   b1[4] > b1[2] && b1[5] > b1[4],
   "monotone increasing in clamped FPL for eta > 0 (same age) and flat multiplier above 400")

# Invariance when fpl_proj shifts (simulating offer-drop wage pass-through)
d_drop <- copy(d_syn)
d_drop[, fpl_proj := fpl_proj + 50]
ok(identical(cm_beta_single(d_drop, prm_e), b1),
   "cm_beta_single uses fpl_proj_base and is invariant to offer-drop fpl_proj shift")

# ---- Stale beta_sig refusal on member-less HIU variants ----
hu <- data.table(h = 1:2, head_age = c(30, 55), fpl_proj = c(200, 350), fpl_proj_base = c(200, 350))
mem <- data.table(h = c(1L, 1L, 2L), A_AGE = c(30, 28, 55))
fam_syn <- list(hiu = copy(hu), mem = mem)
bh <- fm_beta_hiu(fam_syn, prm_e)
fam_nomem <- list(hiu = copy(hu)[, `:=`(beta_hiu = bh, beta_sig = cm_beta_sig(prm_e))], mem = NULL)
ok(identical(fm_beta_hiu(fam_nomem, prm_e), bh), "member-less HIU returns stamped beta_hiu when sig matches")

prm_e2 <- with_ages(beta_fpl_eta = 0.70, beta_fpl_hi = 600)
err_hi <- tryCatch({ fm_beta_hiu(fam_nomem, prm_e2); FALSE }, error = function(e) grepl("different scale settings", conditionMessage(e)))
ok(err_hi, "member-less HIU refuses stale beta_sig when beta_fpl_hi changes")

prm_e3 <- with_ages(beta_fpl_eta = 0.50, beta_fpl_hi = 400)
err_eta <- tryCatch({ fm_beta_hiu(fam_nomem, prm_e3); FALSE }, error = function(e) grepl("different scale settings", conditionMessage(e)))
ok(err_eta, "member-less HIU refuses stale beta_sig when beta_fpl_eta changes")

# ---- Group-specific shifter age cuts ----
prm_g <- with_ages(shifter_age_cuts_groups = c("MKT", "ESI"))
ages <- c(22, 28, 35, 46, 58, 63)
ok(identical(cm_age_levels_group(prm_g, "MKT"), cm_age_band_labels(prm_g$shifter_age_cuts)) &&
   identical(cm_age_levels_group(prm_g, "ESI"), cm_age_band_labels(prm_g$shifter_age_cuts)) &&
   identical(cm_age_levels_group(prm_g, "OFF"), c("a_le30", "a_31_50", "a_51p")) &&
   identical(cm_age_levels_group(prm_g, "MCD_elig"), c("a_le30", "a_31_50", "a_51p")) &&
   identical(cm_age_levels_group(prm_g, "MCD_rep"), c("a_le30", "a_31_50", "a_51p")),
   "shifter_age_cuts_groups applies Tebaldi cuts to MKT/ESI and CBO 3-band cuts to OFF/MCD")
ok(identical(cm_age_band_group(ages, prm_g, "OFF"), c("a_le30", "a_le30", "a_31_50", "a_31_50", "a_51p", "a_51p")),
   "cm_age_band_group maps OFF ages to CBO 3 bands")
ok(identical(cm_age_band_group(ages, prm0, "OFF"), cm_age_band(ages, prm0)),
   "NULL shifter_age_cuts_groups keeps legacy cm_age_band behavior")

# ---- Strict fpl_proj_base guard & budget_frac = Inf NaN guard ----
d_nofb <- copy(d_syn)[, fpl_proj_base := NULL]
err_nofb <- tryCatch({ cm_beta_single(d_nofb, prm_e); FALSE }, error = function(e) grepl("fpl_proj_base required", conditionMessage(e)))
ok(err_nofb, "cm_beta_single refuses missing fpl_proj_base when eta != 0 (no silent fallback)")
