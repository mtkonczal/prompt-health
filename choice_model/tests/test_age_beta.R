# v0.2.5 age-specific logit scale and Tebaldi-edge shifter cells (docs/prereg_v025_age_beta.md).
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }

p <- cm_params("v02")
ok(identical(cm_beta_age(c(30, 60), p, 7), 7), "no knots: the scalar comes back unchanged")
ok(identical(fm_beta_hiu(list(hiu = data.frame(x = 1:2), mem = data.frame(h = 1:2, A_AGE = c(30, 60))), p), p$beta_family_2021),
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

q <- cm_params("v02")
ok(identical(cm_age_band(c(30, 31, 50, 51), q), c("a_le30", "a_31_50", "a_31_50", "a_51p")), "CBO age bands unchanged without cuts")
q$shifter_age_cuts <- c(25, 31, 37, 43, 49, 55, 61)
ok(identical(cm_age_band(c(25, 26, 31, 32, 61, 62), q), c("a_le25", "a_26_31", "a_26_31", "a_32_37", "a_56_61", "a_62p")),
   "Tebaldi-edge bands")
fpl <- rep("f_138_250", 3); age <- c("a_56_61", "a_62p", "a_50_55")
n_full <- c("f_138_250|a_56_61" = 40, "f_138_250|a_62p" = 10, "f_138_250|a_50_55" = 30); n_fpl <- c(f_138_250 = 80)
ok(identical(cm_pool_cells(fpl, age, n_full, n_fpl, q), c("f_138_250|a_56_61", "f_138_250", "f_138_250|a_50_55")),
   "thin cell without adjacent pooling goes to the FPL band")
q$shifter_pool_adjacent <- TRUE
ok(identical(cm_pool_cells(fpl, age, n_full, n_fpl, q), c("f_138_250|a_56_61", "f_138_250|a_56_61", "f_138_250|a_50_55")),
   "thin cell joins its adjacent age band in the same FPL band")
fv <- list(hiu = data.frame(id = 1:3, beta_hiu = c(47, 62, 70), beta_sig = cm_beta_sig(p)), mem = NULL)
ok(isTRUE(all.equal(fm_beta_hiu(fv, p), c(47, 62, 70))), "member-less variant uses the stored hiu$beta_hiu")
ok(inherits(try(fm_beta_hiu(list(hiu = data.frame(id = 1:3), mem = NULL), p), silent = TRUE), "try-error"),
   "member-less variant without a stored scale is an error, not a silent beta(26)")
q2 <- try(cm_params("v02", beta_age_knots = c(30, 60), beta_age_values = c(40, 30), beta_single_2021 = 50), silent = TRUE)
ok(inherits(q2, "try-error"), "an explicit scalar beta override with age knots set is an error")
q3 <- try(cm_params("v02", beta_age_knots = c(30, 60), beta_age_values = c(40, 30), utility_form = "2019"), silent = TRUE)
ok(inherits(q3, "try-error"), "age knots outside the 2021 form are an error")
ok(is.na(cm_params("v02")$trans_lambda_cov), "transition lambdas are NA (the former values were a CBO fit)")
