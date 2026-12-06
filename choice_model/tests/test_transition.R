# Tests for the transition layer (R/15_transition.R). No data needed.
#   Rscript choice_model/tests/test_transition.R
suppressPackageStartupMessages(library(data.table))
root <- normalizePath(".")
for (f in c("R/00_params.R", "R/15_transition.R")) source(file.path(root, "choice_model", f))
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAILED: ", msg, call. = FALSE); cat("ok:", msg, "\n") }
ss <- data.table(year = 2026:2031, D_ss = c(4, 4, 4, 0, 0, 0), D_fix = c(3.6, 3.6, 3.6, 0, 0, 0), b_ss = c(-8, -8, -8, 0, 0, 0), c_ss = c(50, 50, 50, 0, 0, 0))

# 1. Switch OFF (default): static path returned untouched.
prm0 <- cm_params()
ok(identical(prm0$transition, FALSE), "default transition switch is OFF")
r0 <- transition_apply(ss, 2028, 1, 1, prm0)
ok(identical(as.data.frame(r0), as.data.frame(ss)), "switch off: static path returned bit-identical")

# 2. Switch ON.
prm1 <- cm_params(transition = TRUE)
ok(isTRUE(prm1$transition), "cm_params(transition = TRUE) turns the layer on")
# 3. lambda = 1, v = 1, phi2026 = 1: realized path equals the static path (years in force), zero after expiry.
r <- trans_path(ss, 2028, 1, 1, 1, 1)
ok(all.equal(r$X, ss$D_ss) == TRUE, "lambda 1, v 1, phi 1 reproduces the static insured effect, 0 after expiry")
ok(all.equal(r$b, ss$b_ss) == TRUE, "... and the static premium effect")
ok(all.equal(r$cost, ss$c_ss) == TRUE, "... and the static cost")
# 4. Geometric decay after expiry at speed lambda.
r <- trans_path(ss, 2028, 1, 1, 0.7, 0.7)
ok(abs(r$X[4] - 0.3 * r$X[3]) < 1e-12 && abs(r$X[5] - 0.3 * r$X[4]) < 1e-12, "insured effect decays by (1 - lambda_c) a year after expiry")
ok(abs(r$b[4] - 0.3 * r$b[3]) < 1e-12, "premium effect decays by (1 - lambda_p) a year after expiry")
# 5. Premiums not reset in 2026 (phi 0): 2026 coverage uses D_fix only.
r <- trans_path(ss, 2028, 1, 0, 0.7, 0.7)
ok(abs(r$X[1] - 0.7 * 3.6) < 1e-12 && r$b[1] == 0, "phi2026 = 0: 2026 target is D_fix, benchmark effect 0")
# 6. Timing input scales 2026 only.
r2 <- trans_path(ss, 2028, 0.1, 0, 0.7, 0.7)
ok(abs(r2$X[1] - 0.1 * r$X[1]) < 1e-12, "v scales the 2026 effect")
# 7. Monotone convergence while in force; never exceeds the static effect.
ss2 <- ss; ss2[, `:=`(D_ss = 4, D_fix = 3.6, b_ss = -8, c_ss = 50)]
r <- trans_path(ss2, 2031, 1, 0, 0.5, 0.5)
ok(all(diff(r$X) > 0) && all(r$X < 4 + 1e-12), "realized insured effect rises toward, and stays below, the steady state")
ok(all(r$cost <= 50 + 1e-9), "realized cost never exceeds the static cost")
# 8. Fiscal-year conversion preserves the total (apart from the last year's tail).
cy <- c(0, 10, 10, 10); ok(abs(sum(trans_fy(cy)) - (sum(cy) - 0.25 * cy[4])) < 1e-12, "trans_fy shifts a quarter of each year into the next FY")
cat("all transition tests passed\n")
