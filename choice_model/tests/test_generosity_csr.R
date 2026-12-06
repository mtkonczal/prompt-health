# =============================================================================
# test_generosity_csr.R  (session 15, task t8d)
# Unit tests for HISIM_GEN_FORM=csr (federal induced demand factors) in cm_generosity_m.
#   Rscript choice_model/tests/test_generosity_csr.R      (from the project root)
# Synthetic plan table; no base file needed.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
fails <- 0L
ok <- function(cond, msg) { cat(if (isTRUE(cond)) "ok   " else { fails <<- fails + 1L; "FAIL " }, msg, "\n", sep = "")}
near <- function(a, b, tol = 1e-9) all(abs(a - b) < tol)
prm <- cm_params()
ok(identical(prm$gen_form, "price") && !isTRUE(prm$generosity), "defaults unchanged: form price, switch OFF")
ok(near(prm$gen_csr_idf, c(1, 1.12, 1.12)), "default CSR IDFs 1.00, 1.12, 1.12 (CMS 2021 technical paper, Table A.1)")
pl <- data.table(plan = c("B", "S", "G", "S73", "S87", "S94", "ESI"), D = 0, c1 = 0, M = 0,
                 av_our_pop = c(0.659, 0.686, 0.787, 0.727, 0.869, 0.929, 0.819))
p1 <- prm; p1$generosity <- TRUE; p1$gen_form <- "csr"
g <- cm_generosity_m(copy(pl), p1); m <- setNames(g$gen_m, g$plan)
ref <- 1.08 + (0.819 - 0.787) / (0.869 - 0.787) * (1.03 * 1.12 - 1.08)   # IDF at ESI AV, interpolated between gold and S87
ok(near(m[["ESI"]], 1), "m = 1 at the reference plan (ESI AV by default)")
ok(near(m[["B"]], 1.00 / ref) && near(m[["S"]], 1.03 / ref) && near(m[["G"]], 1.08 / ref), "metal plans: IDF / IDF(ref)")
ok(near(m[["S73"]], m[["S"]]), "S73: CSR IDF 1.00, same m as standard silver")
ok(near(m[["S87"]] / m[["S"]], 1.12) && near(m[["S94"]] / m[["S"]], 1.12), "S87 and S94 are 1.12 times standard silver")
ok(all(g$gen_m_oop == 1), "scope claims: OOP multiplier 1")
p2 <- p1; p2$gen_csr_idf <- c(1, 1, 1)
g2 <- setNames(cm_generosity_m(copy(pl), p2)$gen_m, pl$plan)
ok(near(g2[["S94"]], g2[["S"]]) && near(g2[["S87"]], g2[["S73"]]), "CSR IDFs 1,1,1: all silver variants share one m")
p3 <- p1; p3$gen_av_ref <- 0.70   # explicit AV_ref: IDF interpolated between S (.686) and S73 (.727), both 1.03
g3 <- setNames(cm_generosity_m(copy(pl), p3)$gen_m, pl$plan)
ok(near(g3[["S"]], 1), "explicit AV_ref 0.70 (inside the silver plateau): standard silver m = 1")
ok(near(g3[["ESI"]], approx(c(.659, .686, .727, .787, .869, .929), c(1, 1.03, 1.03, 1.08, 1.03 * 1.12, 1.03 * 1.12), 0.819)$y / 1.03), "ESI row is off 1 when AV_ref differs")
ok(near(unname(attr(cm_generosity_m(copy(pl), p1), "gen_av_ref")), 0.819), "gen_av_ref attribute recorded")
p4 <- p1; p4$gen_csr_idf <- c(1, 1)
ok(inherits(try(cm_generosity_m(copy(pl), p4), silent = TRUE), "try-error"), "wrong-length CSR IDF vector fails loudly")
cat(if (fails == 0L) "All generosity-csr tests passed.\n" else sprintf("%d FAILED\n", fails))
if (fails > 0L) quit(status = 1)
