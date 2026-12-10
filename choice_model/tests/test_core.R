# Unit tests for the choice-model core. Run from the project root:
#   Rscript choice_model/tests/test_core.R
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
near <- function(a, b, tol = 1e-9) isTRUE(all(abs(a - b) < tol))

# ---- OOP ----
ok(near(oop(c(0, 500, 2000, 10000, 1e6), D = 1000, c0 = 1, c1 = 0.2, M = 4000), c(0, 500, 1200, 2800, 4000)),
   "oop: c0 = 1 pays to the deductible, then coinsurance, then the cap")
ok(near(oop(c(1000, 5000, 6000), D = 1000, c0 = 0.2, c1 = 0.3, M = 9000), c(200, 1000, 1300)),
   "oop: c0 > 0 kinks at D / c0 and is continuous there (CBO utility formula)")
ok(near(oop(c(900, 1100), D = 1000, c0 = 0, c1 = 0.2, M = 5000), c(0, 1020)),
   "oop: c0 = 0 jumps by D at the deductible (as CBO codes it)")
m <- matrix(c(100, 3000, 50, 20000), 2)
ok(identical(dim(oop(m, D = 1000, c1 = 0.2, M = 5000)), dim(m)), "oop: keeps matrix shape")

# ---- Moments ----
P <- matrix(c(0.5, 0.5), 1); O <- matrix(c(0, 100), 1)
mo <- oop_moments(P, O)
ok(near(mo$e, 50) && near(mo$v, 2500), "oop_moments: mean 50, variance 2500 for a 50/50 draw of 0 or 100")

# ---- Applicable percentage ----
cl <- applicable_pct_schedules()$current_law_2026; en <- applicable_pct_schedules()$enhanced
ok(near(applicable_pct(c(120, 132.9, 133, 150, 175, 400), cl), c(2.10, 2.10, 3.14, 4.19, 5.395, 9.96)),
   "applicable_pct: 2026 schedule incl. the jump at 133% FPL")
ok(is.na(applicable_pct(401, cl)), "applicable_pct: no credit above 400% FPL under current law")
ok(near(applicable_pct(c(140, 175, 500), en), c(0, 1, 8.5)), "applicable_pct: enhanced schedule, 8.5% cap above 400%")
ok(near(ptc_amount(TRUE, 200, 31300, 8000, 1, cl), 8000 - 0.066 * 31300), "ptc_amount: benchmark minus required contribution")

# ---- Nested logit ----
set.seed(1)
V <- matrix(rnorm(5 * 4, sd = 1000), 5); colnames(V) <- paste0("a", 1:4)
A <- matrix(TRUE, 5, 4); A[2, 3] <- FALSE
nest <- c("n1", "n2", "n2", "n3")
P1 <- nl_probs(V, A, nest, c(n1 = 1, n2 = 1, n3 = 1), beta = 1e-3)
e <- exp(1e-3 * V) * A
ok(near(P1, e / rowSums(e), 1e-12), "nl_probs: all mu = 1 reduces to multinomial logit")
ok(near(rowSums(nl_probs(V, A, nest, c(n1 = 1, n2 = 0.4, n3 = 1), 1e-3)), rep(1, 5), 1e-12), "nl_probs: rows sum to 1")
# Direct translation of CBO's single-person formulas (simulate_single_person_HIUs.sas).
mu2 <- 0.4; x <- exp(1e-3 * V) * A
S2 <- x[, 2]^(1 / mu2) + x[, 3]^(1 / mu2)
den <- x[, 1] + S2^mu2 + x[, 4]
sas <- cbind(x[, 1] / den, S2^mu2 / den * x[, 2]^(1 / mu2) / S2, S2^mu2 / den * x[, 3]^(1 / mu2) / S2, x[, 4] / den)
ok(near(nl_probs(V, A, nest, c(n1 = 1, n2 = mu2, n3 = 1), 1e-3), sas, 1e-12), "nl_probs: matches CBO's nested logit formulas")
Pbig <- nl_probs(V * 1e3, A, nest, c(n1 = 1, n2 = mu2, n3 = 1), 1e-3)
ok(!anyNA(Pbig) && near(rowSums(Pbig), rep(1, 5), 1e-12), "nl_probs: no overflow with utilities in the millions")

# ---- Generalized nested logit ----
alpha_nl <- cbind(n1 = c(1, 0, 0, 0), n2 = c(0, 1, 1, 0), n3 = c(0, 0, 0, 1))
ok(near(gnl_probs(V, A, alpha_nl, c(n1 = 1, n2 = mu2, n3 = 1), 1e-3), nl_probs(V, A, nest, c(n1 = 1, n2 = mu2, n3 = 1), 1e-3), 1e-12),
   "gnl_probs: 0/1 allocations reproduce the nested logit")
# Direct translation of CBO's GNL (simulate_multi_person_HIUs.sas): alternative 2 split across nests n1 and n2.
al <- cbind(n1 = c(1, 0.3, 0, 0), n2 = c(0, 0.7, 1, 0), n3 = c(0, 0, 0, 1)); mus <- c(n1 = 0.6, n2 = 0.4, n3 = 1)
x <- exp(1e-3 * V) * A
tn <- sapply(colnames(al), function(m) list((sweep(x, 2, al[, m], "*"))^(1 / mus[[m]])))
Sm <- sapply(tn, rowSums); den <- rowSums(sweep(Sm, 2, mus, "^"))
direct <- Reduce(`+`, lapply(colnames(al), function(m) { s <- Sm[, m]; w <- ifelse(s > 0, s^mus[[m]] / den / s, 0); tn[[m]] * w }))
ok(near(gnl_probs(V, A, al, mus, 1e-3), direct, 1e-12), "gnl_probs: matches CBO's GNL formulas with fractional allocations")
ok(near(rowSums(gnl_probs(V * 1e3, A, al, mus, 1e-3)), rep(1, 5), 1e-12), "gnl_probs: rows sum to 1 with huge utilities (alphas sum to 1 here)")

# ---- Age curve ----
ok(near(aca_age_curve(c(10, 21, 40, 64, 70)), c(0.765, 1, 1.278, 3, 3)), "aca_age_curve: default federal curve, 3:1")
# ---- Poverty line and projected income ----
ok(near(poverty_line_2025(c(1, 2, 4, 1, 1), c(6L, 6L, 6L, 2L, 15L)), c(15650, 21150, 32150, 19550, 17990)),
   "poverty_line_2025: 48 states, Alaska, Hawaii")
pr <- cm_params()
toy <- data.table(fpl = c(50, 250, 600, 50), NOW_MRKS = c(1L, 1L, 1L, 2L), lawful_present = TRUE,
                  tax_unit_size = 1, GESTFIPS = 6L, magi = c(7825, 39125, 93900, 7825))
project_ptc_income(toy, pr)
ok(near(toy$fpl_proj, c(100, 250, 400, 50)) && near(toy$magi_proj, c(15650, 39125, 62600, 7825)),
   "project_ptc_income: reporters clamped to [100, 400]% FPL, non-reporters unchanged")
pr$ptc_reporters_eligible <- FALSE; toy2 <- copy(toy)[, c("ptc_reporter", "fpl_proj", "magi_proj") := NULL]
project_ptc_income(toy2, pr)
ok(near(toy2$fpl_proj, toy2$fpl) && !any(toy2$ptc_reporter), "project_ptc_income: switch off leaves annual income")
# ---- Uninsured cost ----
pu <- cm_params(); pu$spend_scale <- 1; pu$un_kappa <- c(k0 = 0.1, k1 = 0.05); pu$un_cap <- c(c0 = 1000, c1 = 0.1); pu$un_debt_theta <- 0.5
Su <- matrix(c(5000, 50000), 1)
# fpl 200: kappa 0.2 -> billed 1000, 10000; cap 1000 + 0.1 * 20000 = 3000 -> paid 1000, 3000;
# c(200) = 0.5 -> debt 0.5 * (5000 - 1000) = 2000, 0.5 * (50000 - 3000) = 23500; theta 0.5 -> cost 2000, 14750
ok(near(uninsured_cost(Su, 200, 20000, pu, "paid"), c(1000, 3000)) && near(uninsured_cost(Su, 200, 20000, pu, "debt"), c(2000, 23500)) &&
   near(uninsured_cost(Su, 200, 20000, pu), c(2000, 14750)), "uninsured_cost: paid, income-scaled unpaid debt, cost at theta")
ok(near(uninsured_cost(Su, 600, 0, modifyList(pu, list(un_cap = c(c0 = Inf, c1 = 0))), "debt"), c(5000, 50000) * (1 - 0.1 - 0.05 * 6)),
   "uninsured_cost: above 400% FPL all unpaid spending counts as debt")
ok(near(uninsured_cost(Su, 2000, 0, pu, "paid"), c(1000, 1000)), "uninsured_cost: kappa capped at 1")

# ---- Projected income for the credit (base file v4 columns vs legacy clamp) ----
pp <- cm_params()
d <- data.table(fpl = c(80, 260, 260, 450), magi = c(12000, 40000, 40000, 70000), lawful_present = c(TRUE, TRUE, TRUE, TRUE),
                NOW_MRKS = c(1L, 1L, 2L, 2L), tax_unit_size = 1L, GESTFIPS = 12L,
                fpl_proj_mkt = c(105, 135, NA, 520), mkt_sub_adj = c(TRUE, TRUE, FALSE, FALSE))
project_ptc_income(d, pp)
ok(near(d$fpl_proj, c(105, 135, 260, 520)) && identical(d$ptc_reporter, c(TRUE, TRUE, FALSE, FALSE)),
   "project_ptc_income: v4 uses CMS-mapped projected income for enrollees only")
pp$mkt_proj_income <- FALSE
project_ptc_income(d, pp)
ok(near(d$fpl_proj, c(100, 260, 260, 450)) && identical(d$ptc_reporter, c(TRUE, TRUE, FALSE, FALSE)),
   "project_ptc_income: legacy rule clamps NOW_MRKS reporters' annual income to 100-400%")

# ---- 2021 utility form: expected log utility (session 7) ----
p19 <- cm_params(preset = "s14")
ok(p19$utility_form == "2019" && p19$beta == 1.05e-3, "cm_params: s14 uses the 2019 form and its fitted beta")
# Historical Session 14 and P2 presets.
ok(isTRUE(p19$real_plans) && isTRUE(p19$silver_load) && p19$un_debt_theta == 0.030 && p19$offer_kappa == 2.45e-4 && p19$offer_kappa_temp == 9.75e-5 &&
     isTRUE(p19$mcd_credit_bar) && isTRUE(p19$off_dominance),
   "cm_params: s14 preserves real plans, silver loading, theta 0.030, kappa 2.45e-4 / 9.75e-5, M4 and O4")
pP2 <- cm_params(preset = "p2")
ok(!isTRUE(pP2$real_plans) && !isTRUE(pP2$silver_load) && pP2$beta == 6.5e-4 && pP2$un_debt_theta == 0.08 &&
     pP2$offer_kappa == 1.879e-4 && identical(pP2$tier_prem_ratio, c(B = 0.80, S = 1.00, G = 1.05)) &&
     !isTRUE(pP2$mcd_credit_bar) && !isTRUE(pP2$off_dominance),
   "cm_params: preset p2 restores P2 (representative plans, one premium factor, no M4/O4)")
pOff <- cm_params(real_plans = FALSE, silver_load = FALSE)
ok(!isTRUE(pOff$real_plans) && !isTRUE(pOff$silver_load) && pOff$beta == cm_params()$beta, "cm_params: plan and silver-loading switches leave beta alone")
# Session 14 (task 1) switches: on by default (s14), off under p2, overridable.
pNoFix <- cm_params(mcd_credit_bar = FALSE, off_dominance = FALSE)
ok(isFALSE(pNoFix$mcd_credit_bar) && isFALSE(pNoFix$off_dominance), "cm_params: mcd_credit_bar = FALSE and off_dominance = FALSE turn the fixes off")
p21 <- cm_params(utility_form = "2021")
ok(p21$utility_form == "2021" && p21$beta == p21$beta_single_2021 && p21$un_debt_theta == p21$un_debt_theta_2021,
   "cm_params: utility_form = \"2021\" switches beta and theta to their 2021 values")
# Hand case: 50/50 states with costs 0 and 10,000; income 50,000; premium 2,000.
# V = 0.5 ln(48,000) + 0.5 ln(38,000) = 0.5 (10.778956 + 10.545341) = 10.662149
ok(near(log_eu(matrix(0.5, 1, 2), matrix(c(0, 10000), 1), 50000, 2000, 1000), 10.6621486, 1e-6),
   "log_eu: 0.5 ln(48000) + 0.5 ln(38000) = 10.66215")
# Floor: income 5,000, premium 2,000 -> consumption 3,000 and -7,000, floored at 1,000.
ok(near(log_eu(matrix(0.5, 1, 2), matrix(c(0, 10000), 1), 5000, 2000, 1000), 0.5 * log(3000) + 0.5 * log(1000), 1e-12),
   "log_eu: consumption floored at log_cons_floor")
# Diminishing marginal utility: a $1,000 premium costs ln(20/19) = 0.05129 at
# $20,000 of income and ln(200/199) = 0.00501 at $200,000, about 10x less.
du <- function(Y) log_eu(matrix(1, 1, 1), matrix(0, 1, 1), Y, 0, 1) - log_eu(matrix(1, 1, 1), matrix(0, 1, 1), Y, 1000, 1)
ok(near(c(du(20000), du(200000)), c(0.0512933, 0.0050125), 1e-6), "log_eu: a dollar matters about 10x less at 10x the income")
# Singles, end to end: uninsured cost inside the log includes theta x debt.
pl <- data.table(plan = c("B", "S", "G", "S73", "S87", "S94", "ESI"), D = c(4000, 2000, 1000, 1500, 500, 100, 1000),
                 c1 = 0.2, M = c(8000, 8000, 6000, 6000, 3000, 2000, 4000))
pq <- modifyList(p21, list(spend_scale = 1, un_kappa = c(k0 = 0.1, k1 = 0.05), un_cap = c(c0 = Inf, c1 = 0), un_debt_theta = 0.5))
dd <- data.table(fpl = 200, income = 40000)
Pq <- matrix(0.5, 1, 2); Sq <- matrix(c(0, 50000), 1)
mq <- cm_oop_moments(dd, Pq, Sq, pl, pq)
Cq <- matrix(c(0, 0, 1200, 900, 1500, 2100, 4000, 5000, 5600), 1, dimnames = list(NULL, cm_alts))
Vq <- cm_base_utility(dd, pq, list(C = Cq, csr = "S87"), mq) / pq$beta_single_2021
# Uninsured, fpl 200: kappa 0.2 -> paid 0, 10,000; debt c(200) = 0.5 x (50,000 - 10,000) = 20,000; theta 0.5 -> cost 0, 20,000.
# ESI (D 1,000, c1 0.2, M 4,000): OOP 0 and 4,000. Marketplace silver with CSR 87 (D 500, M 3,000): 0 and 3,000.
ok(near(Vq[1, "UN"], 0.5 * log(40000) + 0.5 * log(20000), 1e-12) &&
   near(Vq[1, "ESI"], 0.5 * log(40000 - 1200) + 0.5 * log(40000 - 1200 - 4000), 1e-12) &&
   near(Vq[1, "mS"], 0.5 * log(40000 - 1500) + 0.5 * log(40000 - 1500 - 3000), 1e-12) &&
   near(Vq[1, "oS"], 0.5 * log(40000 - 5000) + 0.5 * log(40000 - 5000 - 8000), 1e-12) &&
   near(Vq[1, "MCD"], 0.5 * log(40000) + 0.5 * log(40000 - p21$mcd_oop_share * 50000), 1e-12),
   "cm_base_utility (2021): hand-computed log utility for uninsured (theta x debt), ESI, CSR silver, Medicaid")
ok(Vq[1, "ESI"] > Vq[1, "UN"] && is.null(cm_oop_moments(dd, Pq, Sq, pl, p19)$O),
   "cm_base_utility (2021): insurance beats a 50% chance of $20,000 of uninsured cost; 2019 moments carry no state costs")
# Families: two members on one family plan, two draws; spending (1,000; 0) and (3,000; 20,000).
# Totals 4,000 and 20,000; family D = 2 x 1,000, M = 2 x 4,000 (family_multiplier 2), c1 0.2:
# OOP 2,000 + 0.2 x 2,000 = 2,400 and 2,000 + 0.2 x 18,000 = 5,600.
fam_t <- list(mem = data.table(h = c(1L, 1L)), Sp = matrix(c(1000, 3000, 0, 20000), 2), hiu = data.table(fpl = 300, income = 60000, n_mod = 2L))
fo <- fm_oop_moments(fam_t, c("F", "F"), pl[plan == "ESI"], pq)
ok(near(fo$O, matrix(c(2400, 5600), 1)) && near(fo$e, 4000), "fm_oop_moments (2021): keeps per-draw family OOP")
mom_t <- sapply(c("UN", "PUB", "EF1", "EPO1", "ECD1", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12", paste0("m", c("B", "S", "G", "S73", "S87", "S94")),
                  paste0("o", c("B", "S", "G")), paste0("SM", rep(1:2, each = 6), c("B", "S", "G", "S73", "S87", "S94"))),
                function(k) fo, simplify = FALSE)
mom_t$UN <- list(O = matrix(c(0, 30000), 1)); mom_t$mS73 <- list(O = matrix(c(500, 1000), 1))
Cf <- matrix(seq(0, 2500, 100), 1, dimnames = list(NULL, fm_alts))
Vf <- fm_base_utility(fam_t, pq, list(C = Cf, csr = "S73", csr_sm = list("S", "S")), mom_t) / pq$beta_family_2021
Vf <- Vf + log(sqrt(2))
ok(near(Vf[1, "UN"], 0.5 * log(60000) + 0.5 * log(30000), 1e-12) &&
   near(Vf[1, "EF2"], 0.5 * log(60000 - 300 - 2400) + 0.5 * log(60000 - 300 - 5600), 1e-12) &&
   near(Vf[1, "mS"], 0.5 * log(60000 - 1500 - 500) + 0.5 * log(60000 - 1500 - 1000), 1e-12),
   "fm_base_utility (2021): hand-computed family log utility, EF2 reuses EF1's costs, marketplace silver uses the CSR draws")

# Household SCF resources are shared across uninsured members.
wealth_fam <- fam_t
wealth_fam$hiu <- copy(fam_t$hiu)[, `:=`(liq = 0, networth = 0)]
wealth_prm <- modifyList(pq, list(un_wealth = TRUE, un_w_cap = c(c0 = 1000, c1 = 0, c2 = 1),
                                 un_debt_theta = 0, un_w_kappa = c(k0 = 1, k1 = 0)))
wealth_mom <- fm_oop_moments(wealth_fam, c("U", "U"), pl[plan == "ESI"], wealth_prm)
ok(all(wealth_mom$O == 1000), "2021: one SCF cash cap applies to both uninsured family members")

# ---- Employer offer module: log-sums (session 9) ----
set.seed(7)
Vt <- matrix(rnorm(12, 0, 800), 3, 4, dimnames = list(NULL, c("a", "b", "c", "d")))
At <- matrix(TRUE, 3, 4); At[2, 4] <- FALSE
nt <- c("n1", "n1", "n2", "n2"); mut <- c(n1 = 0.5, n2 = 1)
Ls <- nl_logsum(Vt, At, nt, mut, 1e-3)
ok(near(nl_logsum(Vt, At, nt, c(n1 = 1, n2 = 1), 1e-3), log(rowSums(exp(1e-3 * Vt) * At))),
   "nl_logsum: with all mu = 1 it is the plain logit log-sum")
eps <- 1e-3; Vp <- Vt; Vp[, 1] <- Vp[, 1] + eps
ok(near((nl_logsum(Vp, At, nt, mut, 1e-3) - Ls) / (1e-3 * eps), nl_probs(Vt, At, nt, mut, 1e-3)[, 1], tol = 1e-5),
   "nl_logsum: derivative with respect to beta * V_j is P_j (expected maximum utility)")
alt <- matrix(c(1, 1, 0, 0, 0, 0, 1, 1), 4, 2, dimnames = list(NULL, c("n1", "n2")))
ok(near(gnl_logsum(Vt, At, alt, mut, 1e-3), Ls), "gnl_logsum: equals nl_logsum with 0/1 allocations")
alt2 <- matrix(c(1, 0.5, 0, 0, 0, 0.5, 1, 1), 4, 2, dimnames = list(NULL, c("n1", "n2")))
Vq <- Vt; Vq[, 2] <- Vq[, 2] + eps
ok(near((gnl_logsum(Vq, At, alt2, mut, 1e-3) - gnl_logsum(Vt, At, alt2, mut, 1e-3)) / (1e-3 * eps),
        gnl_probs(Vt, At, alt2, mut, 1e-3)[, 2], tol = 1e-5),
   "gnl_logsum: derivative with respect to beta * V_j is P_j with fractional allocations")

# The 2025 ASEC includes a teen reference person whose parent is an otherwise
# unparented minor. The adult HIU anchors the household's dependent chain.
source("base_file/R/03_hiu.R")
teen <- data.table(PH_SEQ = 1L, A_LINENO = 1:4, pid = 101:104,
                   A_SPOUSE = 0L, PEPAR1 = c(2L, 0L, 1L, 0L), PEPAR2 = 0L,
                   A_AGE = c(16L, 18L, 2L, 43L), PERRP = c(40L, 50L, 48L, 52L),
                   A_FAMREL = c(1L, 4L, 3L, 2L), PF_SEQ = 1L, A_EXPRRP = 0L)
built <- build_hius(teen)
ok(all(built$hiu_id == 104) && identical(built$hiu_member_type, c(3L, 3L, 3L, 1L)),
   "HIU fallback preserves an unanchored teen parent and their dependent chain")
cat("All tests passed.\n")
