# Bad inputs stop with an error instead of giving a wrong answer. Synthetic inputs only.
source("choice_model/tests/helpers.R")
source("choice_model/calibration/gnl_kernel.R")
fails <- function(expr) inherits(try(expr, silent = TRUE), "try-error")

# Settings
for (bad in list(list(beta_age_form = "bogus"), list(beta_family_rule = "bogus"), list(real_plans = NA), list(real_plans = character(0)),
                 list(mu = c(UN = 1, MCD = 1, ESI = 1, MKT = -0.5, OFF = 0.35)), list(min_cell_n = -10L), list(spend_scale = 0),
                 list(tier_share_target = c(B = 0.5, S = 0.5, G = 0.5)), list(tier_share_target = c(X = 0.4, S = 0.4, G = 0.2))))
  stopifnot(fails(do.call(cm_params, bad)))
for (ok in list(list(), list(real_plans = "designs"), list(real_plans = FALSE), list(beta_age_form = "step"), list(tier_share_target = c(S = 0.4287, B = 0.3985, G = 0.1728))))
  stopifnot(is.list(do.call(cm_params, ok)))

# Choice probabilities, in R and in the compiled version used for fitting
nest <- cbind(A = c(1, 0, 0), B = c(0, 1, 1)); mu <- c(A = 1, B = 0.5)
V <- matrix(c(0, 1, 2), 1); yes <- matrix(TRUE, 1, 3)
check <- function(f) {
  stopifnot(abs(sum(f(V, yes, nest, mu)) - 1) < 1e-12,
            fails(f(V, matrix(c(TRUE, NA, TRUE), 1), nest, mu)), fails(f(matrix(c(NaN, 1, 2), 1), yes, nest, mu)),
            fails(f(V, yes, nest * c(1, -1, 1), mu)), fails(f(V, yes, nest, c(A = 1, B = 0))))
  # a plan that isn't available may have no utility
  stopifnot(abs(sum(f(matrix(c(NaN, 1, 2), 1), matrix(c(FALSE, TRUE, TRUE), 1), nest, mu)) - 1) < 1e-12)
}
check(gnl_probs)
reference <- gnl_probs
if (isTRUE(use_gnl_kernel())) { check(gnl_probs); gnl_probs <- reference }

# Out-of-pocket costs: one deductible for each row
s <- matrix(1:6 * 1000, 3, 2)
stopifnot(identical(dim(oop(s, rep(500, 3), 1, 0.2, rep(4000, 3))), dim(s)), fails(oop(s, c(500, 600), 1, 0.2, 4000)))

# The price solver halves a step that leaves the allowed range (above 0.52) and carries on to the answer, 0.5. The first full step, to 0.55, is outside.
j <- suppressMessages(joint_solve(function(x) if (x > 0.52) NULL else list(r = x - 0.5), x = 0.3, B = matrix(2)))
stopifnot(!is.null(j), abs(j$x - 0.5) < 1e-6)
stopifnot(is.null(suppressMessages(joint_solve(function(x) NULL, x = 1))))
# Rating-area price ratios apply only with real plan prices.
ra <- data.frame(RatingAreaId = c("a", NA), ra_ratio_b = c(0.7, NA), ra_ratio_s = c(0.95, NA), ra_ratio_g = c(1.2, NA))
for (rp in list(FALSE, "designs")) { pr <- cm_params(real_plans = rp); stopifnot("national ratios when real plan prices are off" = identical(tier_ratio(c(1L, 1L), pr, ra), pr$tier_prem_ratio)) }
stopifnot("rating-area ratio with real plan prices" = tier_ratio(c(1L, 1L), cm_params(), ra)[1, "B"] == 0.7,
          "dual children need the pooled Medicaid shifter" = fails(cm_params(fam_ecd_dtype = "mcd", regularize_shifters = TRUE)))
cat("Input guards hold.\n")
