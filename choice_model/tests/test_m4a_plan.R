# Medicare for America, stage 2: hand-checked cases for the income scale and the rule that a tax unit pays once. Run from the repo root.
suppressPackageStartupMessages(library(data.table)); setDTthreads(1)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
eq <- function(a, b, m) if (!isTRUE(all.equal(a, b, tolerance = 1e-9, check.attributes = FALSE))) stop("FAILED: ", m, call. = FALSE)
eq(m4a_ramp(c(100, 200, 400, 600, 900)), c(0, 0, .5, 1, 1), "income scale")
# Tax unit 1: two insurance units, each paying 1000 with probability .5, limit 1000. Expected 750, not 1000. Tax unit 2: one part, under its limit. Unit 3: limit binds in one alternative only.
q <- data.table(tu = c(1, 1, 2, 3, 3), part = c(1, 2, 3, 4, 4), v = c(1000, 1000, 500, 200, 800), pr = c(.5, .5, 1, .5, .5)); r <- m4a_joint_cap(q, c(1000, 900, 400))
eq(r$keep[r$tu == 1], .75, "two insurance units pay one amount"); eq(r$keep[r$tu == 2], 1, "below the limit nothing changes"); eq(r$keep[r$tu == 3], .6, "limit applies inside each alternative")
# Three always-on parts at 300 each with a limit of 700.
eq(m4a_joint_cap(data.table(tu = 1, part = 1:3, v = 300, pr = 1), 700)$keep, 700 / 900, "three parts")
# The same two units seen from the choice side: a unit that would owe 1000 expects .5 * 1000 + .5 * 500 = 750, and the two units' expected payments add to the 750 collected.
o <- m4a_others(q, c(1000, 900, 400)); eq(sort(unique(o$part)), c(1, 2), "only tax units with several units that can pass the limit"); w <- m4a_share(c(1000, 1000, 500), c(1, 2, 3), c(1000, 1000, 900), o); eq(w, c(750, 750, 500), "expected share over the other unit's alternatives"); eq(sum(.5 * w[1:2]), 2000 * .5 * r$keep[r$tu == 1], "choice and accounting agree")
cat("test_m4a_plan: all checks passed\n")
