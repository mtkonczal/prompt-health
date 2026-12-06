# =============================================================================
# test_generosity.R  (session 15, task 6)
# Unit tests for the plan-generosity spending adjustment (HISIM_GENEROSITY=1,
# cm_generosity_m in 01_plan_design.R and its uses in 04, 08, 10).
#   Rscript choice_model/tests/test_generosity.R      (from the project root)
# Synthetic data only; no base file needed.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
fails <- 0L
ok <- function(cond, msg) { cat(if (isTRUE(cond)) "ok   " else { fails <<- fails + 1L; "FAIL " }, msg, "\n", sep = "")}
near <- function(a, b, tol = 1e-9) all(abs(a - b) < tol)

prm <- cm_params()
ok(!isTRUE(prm$generosity) && prm$gen_eps == 0.2 && identical(prm$gen_scope, "claims"), "defaults: switch OFF, eps 0.2, scope claims")

# ---- the multiplier ----
pl <- data.table(plan = c("B", "S", "G", "S94", "ESI"), D = c(7500, 5300, 1600, 100, 1900),
                 c1 = c(.4, .3, .2, .1, .2), M = c(10600, 10600, 8000, 3500, 5000),
                 av_our_pop = c(0.60, 0.72, 0.84, 0.95, 0.82))
p1 <- prm; p1$generosity <- TRUE
g <- cm_generosity_m(copy(pl), p1)
ok(near(g[plan == "ESI", gen_m], 1), "m = 1 at the reference plan (ESI AV by default)")
ok(near(g[plan == "B", gen_m], ((1 - .60) / (1 - .82))^(-0.2)), "m follows ((1-AV)/(1-AVref))^(-eps)")
ok(!is.unsorted(g[match(c("B", "S", "G", "S94"), plan), gen_m]) && g[plan == "B", gen_m] < 1 && g[plan == "S94", gen_m] > 1,
   "m rises with AV: below 1 under the reference, above 1 over it")
ok(all(g$gen_m_oop == 1), "scope claims: OOP multiplier is 1")
p0 <- p1; p0$gen_eps <- 0
ok(all(cm_generosity_m(copy(pl), p0)$gen_m == 1), "eps = 0 gives m = 1 everywhere")
p2 <- p1; p2$gen_av_ref <- 0.80
ok(near(cm_generosity_m(copy(pl), p2)[plan == "G", gen_m], ((1 - .84) / (1 - .80))^(-0.2)), "explicit AV_ref overrides the ESI default")
pav <- p1; pav$gen_form <- "av"; pav$gen_eta <- 0.3
ok(near(cm_generosity_m(copy(pl), pav)[plan == "B", gen_m], (0.60 / 0.82)^0.3), "form av: m = (AV/AVref)^eta")
p3 <- p1; p3$gen_scope <- "both"
g3 <- cm_generosity_m(copy(pl), p3); ok(near(g3$gen_m_oop, g3$gen_m), "scope both: OOP multiplier equals m")

# ---- singles: moments and claims ----
set.seed(1)
n <- 6; Pm <- matrix(runif(n * 16), n); Pm <- Pm / rowSums(Pm)
Sm <- matrix(rep(c(0, 100, 300, 600, 1000, 1500, 2200, 3000, 4000, 5500, 7500, 10000, 14000, 20000, 30000, 60000), each = n), n)
d <- data.table(fpl = rep(250, n), income = rep(60000, n), liq = NA_real_, networth = NA_real_)
plans_off <- copy(pl); plans_on <- cm_generosity_m(copy(pl), p1); plans_both <- cm_generosity_m(copy(pl), p3)
m_off <- cm_oop_moments(d, Pm, Sm, plans_off, prm)
m_on <- cm_oop_moments(d, Pm, Sm, plans_on, p1)
m_both <- cm_oop_moments(d, Pm, Sm, plans_both, p3)
Es <- rowSums(Pm * Sm)
ok(is.null(m_off$gen_claims), "switch off: no induced-claims element")
cl_off <- cm_claims(list(P = Pm, S = Sm), m_off, list(csr = rep("S", n)))
ok(near(cl_off[, "mB"], Es - m_off$plan$B$e), "switch off: claims = E[S] - E[OOP] (unchanged)")
ok(near(m_on$plan$B$e, m_off$plan$B$e), "scope claims: consumer OOP moments unchanged")
ok(all(m_both$plan$B$e < m_off$plan$B$e), "scope both: bronze OOP falls (spending m < 1)")
cl_on <- cm_claims(list(P = Pm, S = Sm), m_on, list(csr = rep("S", n)))
mB <- plans_on[plan == "B", gen_m]
ok(near(cl_on[, "mB"], mB * Es - rowSums(Pm * oop(Sm * mB, D = 7500, c0 = 1, c1 = .4, M = 10600))), "claims = E[S m] - E[OOP(S m)] for bronze")
ok(near(cl_on[, "oS"] - (Es - m_off$plan$S$e), (plans_on[plan == "S", gen_m] - 1) * Es -
          (rowSums(Pm * oop(Sm * plans_on[plan == "S", gen_m], D = 5300, c0 = 1, c1 = .3, M = 10600)) - m_off$plan$S$e)), "silver claims shift matches the closed form")
ok(all(cl_on[, "mB"] < cl_off[, "mB"]) && all(cl_on[, "mG"] > cl_off[, "mG"]), "bronze claims fall, gold claims rise relative to the reference level")
# Uninsured and Medicaid are untouched by the switch.
ok(near(m_on$un$e, m_off$un$e) && near(m_on$mcd$e, m_off$mcd$e), "uninsured and Medicaid moments unchanged (uninsured cost rule not double counted)")

# ---- families: claims ----
H <- 3; R <- 5
mem <- data.table(h = rep(1:H, each = 2))
Sp <- matrix(rexp(nrow(mem) * R, 1 / 3000), nrow(mem))
fam <- list(mem = mem, Sp = Sp)
pe <- plans_on[plan == "G"]; po <- plans_off[plan == "G"]
cvr <- rep("F", nrow(mem))
tot <- rowsum(Sp, mem$h, reorder = TRUE)
ok(near(fm_plan_claims(fam, cvr, po, prm), rowMeans(tot) - rowMeans(oop(tot, D = po$D * 2, c0 = 1, c1 = po$c1, M = po$M * 2))), "families off: unchanged claims formula")
gm <- pe$gen_m
ok(near(fm_plan_claims(fam, cvr, pe, p1), rowMeans(tot * gm) - rowMeans(oop(tot * gm, D = pe$D * 2, c0 = 1, c1 = pe$c1, M = pe$M * 2))), "families on: claims use induced spending")

cat(if (fails == 0L) "\nAll generosity tests passed.\n" else sprintf("\n%d generosity test(s) FAILED.\n", fails))
if (fails > 0L) quit(status = 1)
