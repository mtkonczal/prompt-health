# =============================================================================
# premium_gap.R
# Why is the model's benchmark premium response to enhanced credits about
# -4% to -5% when CBO's is -9.0% (S.3385, 2028) and about -8.2% (61734,
# steady state)? Analysis only: no defaults change, nothing is refit.
#
# 1. Exact decomposition of the premium change at the solved premium loop.
#    The loop solves phi = R(phi) / R0, R = claims / premiums at factor 1
#    (R/10_premium_loop.R). Write each nongroup choice's claims as the
#    standard-tier claims plus, for CSR silver, the cost-sharing reduction
#    the insurer bears: c = c_std + csr. Because base-year claims equal R0 x
#    base premiums,
#        phi - 1 = R1/R0 - 1
#                = sum_i [ dP_i (c_std,i - Rs0 g_i) + (P1 csr1 - P0 csr0 - Rc0 dP g)_i ] / (R0 G1)
#    (g = gross premium at factor 1, G1 = scenario premiums at factor 1,
#    R0 = Rs0 + Rc0: the base pool's standard-claims and CSR-cost ratios).
#    The first term is "standard claims vs premium" of the choice change,
#    measured against the pool's own standard ratio Rs0;
#    split per person into entry/exit (change in the probability of being in
#    the pool, valued at the scenario tier mix) and tier switching (change in
#    tier mix for those already in). The second term is the CSR silver-loading
#    channel net of the pool-average CSR load: whether the choice change
#    brings more or less CSR cost per premium dollar than the base pool.
#    Families: HIU dollars are split to members by expected spending (claims)
#    and by age-rating weight (premium), so tables can be by person age.
# 2. Cheap counterfactuals, no refit:
#    (a) state risk pools: the loop solved separately by state (51 pools) and
#        by Medicaid-expansion group (2 pools); average benchmark change;
#    (b) age rating: the premium change re-measured with a flat (1:1) and a
#        5:1 age curve, choices held fixed; and the entrants' adult age mix
#        reweighted to the CMS 2025->2026 OEP pattern of leavers;
#    (c) theta and the 2021 form: rerun this script with other arguments;
#    (d) employer-offer entrants: what X million non-selected employer
#        enrollees moving to the marketplace (as an offer model would
#        produce) would do to the pool;
#    (e) silver-only CSR loading: benchmark change if the CSR cost is loaded
#        on silver premiums only, choices held fixed.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/premium_gap.R [beta theta [tag]]
#   2021 form: prefix HISIM_UTILITY_FORM=2021 (beta on the log scale).
# Outputs: choice_model/output/premium_gap_<tag>_<stamp>_*.csv, a progress
# file premium_gap_progress_<tag>.txt, and the printed log.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(trailingOnly = TRUE)
prm <- cm_params_from_env(); sched <- applicable_pct_schedules()
if (length(args) >= 2) { prm$beta <- as.numeric(args[1]); prm$un_debt_theta <- as.numeric(args[2]) }
tag <- if (length(args) >= 3) args[3] else
  sprintf("%s_b%.3g_t%.2g%s", if (prm$utility_form == "2021") "u2021" else "u2019", prm$beta, prm$un_debt_theta,
          if (isTRUE(prm$un_wealth)) sprintf("_w%g_%g", prm$un_w_theta_cut, prm$un_w_theta_low) else "")
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
out_dir <- file.path(root, "choice_model/output")
prog <- file.path(out_dir, sprintf("premium_gap_progress_%s.txt", tag))
cat("", file = prog)
note <- function(...) { m <- sprintf(...); cat(m, "\n"); cat(format(Sys.time(), "%H:%M:%S"), m, "\n", file = prog, append = TRUE) }
out <- function(x, what) fwrite(x, file.path(out_dir, sprintf("premium_gap_%s_%s_%s.csv", tag, stamp, what)))
note("Utility form %s; beta %.3g, theta %.3f, spend_scale %.4f; base file %s", prm$utility_form, prm$beta,
     prm$un_debt_theta, prm$spend_scale, basename(cm_base_file_from_env(root)))
if (isTRUE(prm$un_wealth)) note("Wealth-based uninsured cost ON (session 10): theta x %g below net worth $%g, cap = %.3f x income + %g x liquid assets",
                                prm$un_w_theta_low, prm$un_w_theta_cut, prm$un_w_cap[["c1"]], prm$un_w_cap[["c2"]])

t0 <- Sys.time()
p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sched$current_law_2026, plans)
F <- setup_families(p, prm, sched$current_law_2026, plans)
# Session 9: HISIM_OFFERS=1 adds the employer offer response to the main
# decomposition (R/11_employer_offers.R). The mixture over offer states is
# decomposed with the with-offer state's CSR levels, so dropped holders' CSR
# changes are approximated; the state-pool and other counterfactuals below
# still run without offers.
# Session 11: HISIM_OFFERS=temp uses the temporary-policy kappa (prm$offer_kappa_temp).
use_offers <- Sys.getenv("HISIM_OFFERS") %in% c("1", "temp")
if (use_offers) { eo_h <- eo_holders(p, S, F, prm)
  eo_kap <- as.numeric(Sys.getenv("HISIM_OFFER_KAPPA", if (Sys.getenv("HISIM_OFFERS") == "temp") prm$offer_kappa_temp else prm$offer_kappa)) }
# Session 10: imputed net worth for a by-wealth table (reporting only; attached
# whenever the wealth file exists, so default runs can be compared too).
has_w <- file.exists(prm$wealth_file)
if (has_w && is.null(S$d$networth)) { cm_attach_wealth(S$d, prm$wealth_file); cm_attach_wealth(F$fam$hiu, prm$wealth_file) }
stopifnot(!has_w || (!is.null(S$d$networth) && !is.null(F$fam$hiu$networth)))
rm(p); invisible(gc())
note("Setup and calibration: %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
t1 <- Sys.time()
b <- eval_both(S, F, prm, sched$current_law_2026, 1)
note("One evaluation of both models: %.1f s", as.numeric(difftime(Sys.time(), t1, units = "secs")))
R0 <- b$R
if (use_offers) {
  e <- eo_scenario(S, F, prm, sched$current_law_2026, sched$enhanced, R0, eo_kap, h = eo_h, base = b)
  eo_dv <- eo_drop_vectors(e$holders, S, F)
  st <- eval_both_offers(S, F, prm, sched$enhanced, 1, e$V0, eo_dv)   # static, same offer drops
  note("Employer offer response on: kappa %.3e, offers lost %.2fM", eo_kap, e$passes[.N, offers_lost_m])
} else {
  st <- eval_both(S, F, prm, sched$enhanced, 1)                  # static: enhanced credits at base premiums
  e <- solve_premiums(S, F, prm, sched$enhanced, R0, verbose = FALSE, base = b)   # base: silver-only loading (session 11)
}
# Session 11: with silver-only loading on (the default since session 11), the
# loop prices tiers separately, so the benchmark change phi - 1 no longer
# equals the pool ratio change R1/R0 - 1. The decomposition below explains
# R1/R0 - 1 (all tiers at factor 1, scenario choices); section (e) then gives
# the silver-loaded benchmark change from the same choices, which reproduces
# the loop's phi.
if (isTRUE(prm$silver_load)) note("Silver-only CSR loading ON: index rate %+.2f%%, CSR load on silver %.4f (base %.4f), benchmark %+.2f%%",
                                  100 * (e$phi_std - 1), e$csr_load, e$csr_load_base, 100 * (e$phi - 1))
note("Premium loop: phi %.4f (premiums %+.2f%%); static R(1)/R0 - 1 = %+.2f%%; R0 %.3f",
     e$phi, 100 * (e$phi - 1), 100 * (st$R / R0 - 1), R0)

# ---- Common pieces ----------------------------------------------------------------------------
ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
d <- S$d; n <- nrow(d); sw <- d$wgt
mem <- F$fam$mem; hu <- F$fam$hiu; H <- nrow(hu); hh <- mem$h; fw <- hu$W / hu$n_mod
pool_alts <- c("mB", "mS", "mG", "oB", "oS", "oG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
std_s <- list(csr = rep("S", n)); std_f <- list(csr = rep("S", H), csr_sm = list(rep("S", H), rep("S", H)))
age_band <- function(a) as.character(cut(a, c(-Inf, 18, 26, 35, 45, 55, 65), right = FALSE,
                                         labels = c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64")))
fpl_band <- function(f) as.character(cut(f, c(-Inf, 100, 150, 200, 250, 300, 400, 500, Inf), right = FALSE,
                                         labels = c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300",
                                                    "FPL_300_400", "FPL_400_500", "FPL_GT500")))
# Ten states without the ACA Medicaid expansion in 2026 (as in base_file/R/11_marketplace_adjust.R).
nonexp_fips <- c(AL = 1L, FL = 12L, GA = 13L, KS = 20L, MS = 28L, SC = 45L, TN = 47L, TX = 48L, WI = 55L, WY = 56L)
sumby <- function(x, g, K) { r <- numeric(K); a <- rowsum(x, g); r[as.integer(rownames(a))] <- a[, 1]; r }

# ---- 1. Person-level decomposition --------------------------------------------------------------
# Singles: n x 6 matrices over nongroup alternatives.
g_s <- b$sp$gross1[, ng]                                       # gross premium at factor 1 (policy-independent)
cstd_s <- cm_claims(S$sg, S$mom, std_s)                         # standard-tier claims
cl0_s <- cm_claims(S$sg, S$mom, b$sp); cl1_s <- cm_claims(S$sg, S$mom, e$sp)
P0 <- b$sP[, ng]; P1 <- e$sP[, ng]
# Base pool split of R0 into standard claims (Rs0) and CSR cost (Rc0) per premium dollar.
cstd_f0 <- fm_claims(F$fam, F$ca, std_f)
Rs0 <- (sum(sw * P0 * cstd_s) + sum(fw * b$fP * cstd_f0)) / b$prem1; Rc0 <- R0 - Rs0
note("Base pool: R0 %.3f = standard claims %.3f + CSR cost %.3f per premium dollar", R0, Rs0, Rc0)
xs <- sw * (cstd_s - Rs0 * g_s)
sing <- data.table(
  unit = "single", w = sw, age = d$A_AGE, fpl = d$fpl_proj, state = d$GESTFIPS, nw = if (has_w) d$networth else NA_real_,
  p0 = rowSums(P0), p1 = rowSums(P1),
  X0 = rowSums(P0 * xs), X1 = rowSums(P1 * xs),
  C0 = rowSums(P0 * sw * (cl0_s - cstd_s)), C1 = rowSums(P1 * sw * (cl1_s - cstd_s)), C1b = rowSums(P1 * sw * (cl0_s - cstd_s)),
  CL0 = rowSums(P0 * sw * cl0_s), CL1 = rowSums(P1 * sw * cl1_s), G0 = rowSums(P0 * sw * g_s), G1 = rowSums(P1 * sw * g_s),
  dUN = e$sP[, "UN"] - b$sP[, "UN"], dESI = e$sP[, "ESI"] - b$sP[, "ESI"], dMCD = e$sP[, "MCD"] - b$sP[, "MCD"],
  credit0 = b$sp$elig_ptc & b$sp$ptc > 0, credit1 = e$sp$elig_ptc & e$sp$ptc > 0,
  rr = cstd_s[, "mS"] / (Rs0 * g_s[, "mS"]))

# Families: member rows; HIU claims split by expected spending, premiums by rating weight.
g_f <- b$fp$gross1
cstd_f <- cstd_f0
cl0_f <- fm_claims(F$fam, F$ca, b$fp); cl1_f <- fm_claims(F$fam, F$ca, e$fp)
Es_m <- rowMeans(F$fam$Sp)
z <- numeric(nrow(mem))
acc <- list(p0 = z, p1 = z, X0 = z, X1 = z, C0 = z, C1 = z, C1b = z, CL0 = z, CL1 = z, G0 = z, G1 = z)
for (a in pool_alts) {
  isF <- fm_member_cover(mem, a) == "F"
  es <- Es_m * isF; rw <- mem$rate_w * isF
  ses <- sumby(es, hh, H); srw <- sumby(rw, hh, H)
  sh_s <- ifelse(ses[hh] > 0, es / ses[hh], 0); sh_r <- ifelse(srw[hh] > 0, rw / srw[hh], 0)
  pa0 <- b$fP[hh, a]; pa1 <- e$fP[hh, a]; fwm <- fw[hh]
  cst <- cstd_f[hh, a]; c0 <- cl0_f[hh, a]; c1 <- cl1_f[hh, a]; ga <- g_f[hh, a]
  xm <- fwm * (cst * sh_s - Rs0 * ga * sh_r)
  acc$p0 <- acc$p0 + pa0 * isF; acc$p1 <- acc$p1 + pa1 * isF
  acc$X0 <- acc$X0 + pa0 * xm; acc$X1 <- acc$X1 + pa1 * xm
  acc$C0 <- acc$C0 + pa0 * fwm * (c0 - cst) * sh_s; acc$C1 <- acc$C1 + pa1 * fwm * (c1 - cst) * sh_s
  acc$C1b <- acc$C1b + pa1 * fwm * (c0 - cst) * sh_s
  acc$CL0 <- acc$CL0 + pa0 * fwm * c0 * sh_s; acc$CL1 <- acc$CL1 + pa1 * fwm * c1 * sh_s
  acc$G0 <- acc$G0 + pa0 * fwm * ga * sh_r; acc$G1 <- acc$G1 + pa1 * fwm * ga * sh_r
}
# Member-level probabilities of each non-pool coverage type (for where entrants come from).
pt <- function(P, t) { r <- z; for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(mem, a)); r <- r + P[hh, a] * (ty == t) }; r }
# Own standalone silver claims and own age-rated benchmark (risk classification; also used in 2d).
sil <- plans[plan == "S"]
own_cl_m <- Es_m - rowMeans(oop(F$fam$Sp, D = sil$D, c0 = 1, c1 = sil$c1, M = sil$M))
fmem <- data.table(
  unit = "family", w = mem$wgt, age = mem$A_AGE, fpl = hu$fpl_proj[hh], state = hu$GESTFIPS[hh], nw = if (has_w) hu$networth[hh] else NA_real_,
  p0 = acc$p0, p1 = acc$p1, X0 = acc$X0, X1 = acc$X1, C0 = acc$C0, C1 = acc$C1, C1b = acc$C1b,
  CL0 = acc$CL0, CL1 = acc$CL1, G0 = acc$G0, G1 = acc$G1,
  dUN = pt(e$fP, "UN") - pt(b$fP, "UN"), dESI = pt(e$fP, "ESI") - pt(b$fP, "ESI"), dMCD = pt(e$fP, "MCD") - pt(b$fP, "MCD"),
  credit0 = (b$fp$elig_ptc & b$fp$ptc > 0)[hh], credit1 = (e$fp$elig_ptc & e$fp$ptc > 0)[hh],
  rr = own_cl_m / (Rs0 * hu$base21[hh] * mem$ac))
X <- rbind(sing, fmem)
acc_p0 <- fmem$p0
rm(acc, xs); invisible(gc())

# Identity check: the pieces must add up to the loop's (R1 - R0) G1.
D <- R0 * e$prem1
lhs <- e$claims - R0 * e$prem1
rhs <- sum(X$X1 - X$X0) + sum(X$C1 - X$C0) - Rc0 * sum(X$G1 - X$G0)
note("Identity check: (R1 - R0) G1 = %.4e; sum of pieces = %.4e (rel. diff %.1e); phi - 1 = %+.4f%%, R1/R0 - 1 = %+.4f%%",
     lhs, rhs, abs(lhs - rhs) / abs(lhs), 100 * (e$phi - 1), 100 * (e$R / R0 - 1))
# With offers on, the mixture is decomposed with the with-offer CSR levels
# (see above), so the identity holds only approximately (1.9% at P2, 2026-11-26).
stopifnot(abs(lhs - rhs) / abs(lhs) < if (use_offers) 0.05 else 1e-6)

X[, dp := p1 - p0]
X[, e1 := fifelse(p1 > 1e-12, X1 / p1, fifelse(p0 > 1e-12, X0 / p0, 0))]
# CSR net of the pool-average load: enrollment part (more/fewer CSR dollars per premium dollar) and level part.
X[, `:=`(ext = dp * e1, int = (X1 - X0) - dp * e1, csr_enroll = (C1b - C0) - Rc0 * (G1 - G0), csr_level = C1 - C1b)]
# Entry-related contribution: entry/exit plus the CSR term in proportion to the new share of enrollment.
X[, entry_all := ext + fifelse(dp > 0 & p1 > 1e-12, (csr_enroll + csr_level) * dp / p1, 0)]
X[, `:=`(ent = w * pmax(dp, 0), lev = w * pmax(-dp, 0))]
# Entrant and leaver flows in dollars (scenario mix for entrants, base mix for leavers).
X[, `:=`(ent_cl = fifelse(dp > 0 & p1 > 1e-12, dp * CL1 / p1, 0), ent_g = fifelse(dp > 0 & p1 > 1e-12, dp * G1 / p1, 0),
         lev_cl = fifelse(dp < 0 & p0 > 1e-12, -dp * CL0 / p0, 0), lev_g = fifelse(dp < 0 & p0 > 1e-12, -dp * G0 / p0, 0))]
X[, `:=`(age_b = age_band(age), fpl_b = fpl_band(fpl),
         rr_b = as.character(cut(rr, c(-Inf, 0.5, 0.8, 1.25, 2, Inf), right = FALSE,
                                 labels = c("rr_lt0.5", "rr_0.5_0.8", "rr_0.8_1.25", "rr_1.25_2", "rr_ge2"))),
         credit = fcase(credit0, "credit_current_law", credit1, "credit_enhanced_only", default = "no_credit"),
         stgrp = fifelse(state %in% nonexp_fips, "nonexpansion", "expansion"),
         nw_b = as.character(cut(nw, c(-Inf, 0, 1e4, 1e5, 5e5, Inf), right = FALSE,
                                 labels = c("NW_LT0", "NW_0_10K", "NW_10K_100K", "NW_100K_500K", "NW_GE500K"))))]
# Where entrants come from: each person's entry split by the non-pool types that lost probability.
X[, src_tot := pmax(-dUN, 0) + pmax(-dESI, 0) + pmax(-dMCD, 0)]
X[, `:=`(sh_UN = fifelse(src_tot > 0, pmax(-dUN, 0) / src_tot, 1 / 3), sh_ESI = fifelse(src_tot > 0, pmax(-dESI, 0) / src_tot, 1 / 3),
         sh_MCD = fifelse(src_tot > 0, pmax(-dMCD, 0) / src_tot, 1 / 3))]

base_cl_pp <- sum(X$CL0) / sum(X$w * X$p0)            # base pool claims per person
pp <- function(v) 100 * sum(v) / D                      # contribution, percentage points of premium
summ <- function(x) x[, .(pool0_m = sum(w * p0) / 1e6, entrants_m = sum(ent) / 1e6, leavers_m = sum(lev) / 1e6,
                          net_m = sum(w * dp) / 1e6,
                          entry_exit_pp = pp(ext), tier_switch_pp = pp(int), csr_pp = pp(csr_enroll + csr_level), total_pp = pp(ext + int + csr_enroll + csr_level),
                          entrant_ratio = (sum(ent_cl) / sum(ent_g)) / R0, leaver_ratio = (sum(lev_cl) / sum(lev_g)) / R0,
                          entrant_claims_rel = (sum(ent_cl) / sum(ent)) / base_cl_pp)]
dims <- c("age_b", "fpl_b", "rr_b", "credit", "unit", "stgrp", if (has_w) "nw_b")
tabs <- rbindlist(c(list(cbind(dim = "all", group = "all", summ(X))),
                    lapply(dims, function(v) { y <- X[, summ(.SD), by = v]; setnames(y, v, "group"); cbind(dim = v, y) }),
                    list(cbind(dim = "entrant_source", group = c("from_uninsured", "from_employer", "from_medicaid"),
                               rbindlist(lapply(c("sh_UN", "sh_ESI", "sh_MCD"), function(s) {
                                 Y <- X[dp > 0]; ww <- Y[[s]]
                                 data.table(entrants_m = sum(Y$ent * ww) / 1e6, entry_pp = pp(Y$ext * ww),
                                            entrant_ratio = (sum(Y$ent_cl * ww) / sum(Y$ent_g * ww)) / R0,
                                            entrant_claims_rel = (sum(Y$ent_cl * ww) / sum(Y$ent * ww)) / base_cl_pp) }))))),
                 fill = TRUE)
setorder(tabs, dim, group)
tabs[dim == "all", group := "all"]
note("Decomposition (pp of premium; standard part vs Rs0, CSR net of the pool-average load): entry/exit %+.2f (entrants %+.2f, leavers %+.2f), tier switching %+.2f, CSR %+.2f (enrollment %+.2f, level %+.2f); total %+.2f",
     pp(X$ext), pp(X$ext[X$dp > 0]), pp(X$ext[X$dp < 0]), pp(X$int), pp(X$csr_enroll + X$csr_level), pp(X$csr_enroll), pp(X$csr_level),
     pp(X$ext + X$int + X$csr_enroll + X$csr_level))
ent_share <- sum(X$ent_g) / e$prem1
ent_ratio <- (sum(X$ent_cl) / sum(X$ent_g)) / R0
note("Entrants: %.2fM people, %.1f%% of scenario premium dollars; claims/premium %.3f x R0; claims per person %.3f x base pool. Leavers: %.2fM, ratio %.3f x R0",
     sum(X$ent) / 1e6, 100 * ent_share, ent_ratio, (sum(X$ent_cl) / sum(X$ent)) / base_cl_pp, sum(X$lev) / 1e6, (sum(X$lev_cl) / sum(X$lev_g)) / R0)
note("Entrant claims/premium needed for CBO's -9.0%% at this entrant volume (rough, no loop feedback): about %.2f x R0", 1 - 0.09 / ent_share)
cat("\nDecomposition by group (pp = percentage points of the benchmark change; entrant/leaver ratios are claims incl. CSR per premium dollar relative to R0; rr bands: own standard silver claims vs Rs0 x own age-rated benchmark):\n")
print(tabs, digits = 3)
out(tabs, "decomp")

# ---- 2a. State and state-group risk pools ------------------------------------------------------
eval_units <- function(phiS, phiF, sch) {
  sp <- cm_premiums(d, prm, sch, factor = phiS)
  sP <- cm_predict(d, cm_base_utility(d, prm, sp, S$mom), cm_availability(d, prm, sp), S$cal, prm)
  fp <- fm_premiums(F$fam, prm, sch, factor = phiF)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift, fA)
  sCl <- cm_claims(S$sg, S$mom, sp); fCl <- fm_claims(F$fam, F$ca, fp)
  list(s_cl = rowSums(sw * sP[, ng] * sCl), s_pr = rowSums(sw * sP[, ng] * sp$gross1),
       f_cl = rowSums(fw * fP * fCl), f_pr = rowSums(fw * fP * fp$gross1),
       s_mkt = sw * rowSums(sP[, c("mB", "mS", "mG")]), f_mkt = rowSums(fP * F$tc$W$MKT))
}
solve_groups <- function(gS, gF, K, label, tol = 1e-6, maxit = 40) {
  Rg <- function(phi, sch) {
    u <- eval_units(phi[gS], phi[gF], sch)
    list(R = (sumby(u$s_cl, gS, K) + sumby(u$f_cl, gF, K)) / (sumby(u$s_pr, gS, K) + sumby(u$f_pr, gF, K)),
         mkt = sumby(u$s_mkt, gS, K) + sumby(u$f_mkt, gF, K))
  }
  base <- Rg(rep(1, K), sched$current_law_2026); R0g <- base$R
  G <- function(phi) { r <- Rg(phi, sched$enhanced); list(g = r$R / R0g - phi, mkt = r$mkt) }
  a <- rep(0.6, K); bb <- rep(1.2, K); fa <- G(a)$g; fb <- G(bb)$g
  for (k in 1:5) {                                     # widen brackets where needed
    bad <- sign(fa) == sign(fb); if (!any(bad)) break
    a[bad & fa < 0] <- a[bad & fa < 0] - 0.2; bb[bad & fb > 0] <- bb[bad & fb > 0] + 0.2
    fa <- G(a)$g; fb <- G(bb)$g
  }
  if (any(sign(fa) == sign(fb))) stop("solve_groups: no bracket for some groups in ", label, call. = FALSE)
  for (it in seq_len(maxit)) {                         # Illinois method, all groups at once
    c <- bb - fb * (bb - a) / (fb - fa); r <- G(c); fc <- r$g
    flip <- sign(fc) != sign(fb)
    a[flip] <- bb[flip]; fa[flip] <- fb[flip]; fa[!flip] <- fa[!flip] / 2
    bb <- c; fb <- fc
    if (max(abs(fb)) < tol) break
  }
  note("  %s pools: %d groups, %d iterations, max |g| %.1e", label, K, it, max(abs(fb)))
  data.table(pooling = label, group = seq_len(K), R0 = R0g, phi = bb, mkt_base_m = base$mkt / 1e6, mkt_enh_m = r$mkt / 1e6)
}
t2 <- Sys.time()
st_lev <- sort(unique(c(d$GESTFIPS, hu$GESTFIPS)))
pools <- rbind(
  solve_groups(rep(1L, n), rep(1L, H), 1L, "national"),
  solve_groups(1L + (d$GESTFIPS %in% nonexp_fips), 1L + (hu$GESTFIPS %in% nonexp_fips), 2L, "expansion_group"),
  solve_groups(match(d$GESTFIPS, st_lev), match(hu$GESTFIPS, st_lev), length(st_lev), "state"))
pools[pooling == "expansion_group", group_name := c("expansion", "nonexpansion")[group]]
pools[pooling == "state", group_name := as.character(st_lev[group])]
pools[pooling == "national", group_name := "US"]
# Unweighted pool sample size by state (noise check).
nst <- rbind(data.table(st = d$GESTFIPS, p = rowSums(b$sP[, ng])), data.table(st = hu$GESTFIPS[hh], p = acc_p0))[, .(n_pool_unw = sum(p)), by = st]
pools[pooling == "state", n_pool_unw := nst$n_pool_unw[match(as.integer(group_name), nst$st)]]
note("State pools solved in %.1f min", as.numeric(difftime(Sys.time(), t2, units = "mins")))
pool_sum <- pools[, .(n_groups = .N, mean_change_base_mkt_wt = 100 * sum((phi - 1) * mkt_base_m) / sum(mkt_base_m),
                      mean_change_enh_mkt_wt = 100 * sum((phi - 1) * mkt_enh_m) / sum(mkt_enh_m),
                      median_change = 100 * stats::median(phi - 1), p10 = 100 * stats::quantile(phi - 1, 0.1), p90 = 100 * stats::quantile(phi - 1, 0.9)),
                  by = pooling]
cat("\n(a) Benchmark premium change by pooling (percent; group means weighted by modeled marketplace enrollment):\n"); print(pool_sum, digits = 3)
print(pools[pooling != "state"], digits = 4)
out(pools, "pools"); out(pool_sum, "pools_summary")

# ---- 2b. Age rating, choices held fixed; and entrants' age mix reweighted to CMS ----------------
# Re-measure R1/R0 with another age curve on the same choices (insurers would
# price that way; households would also re-choose, which this ignores).
ac_s <- aca_age_curve(d$A_AGE)
rating_cf <- function(curve, label) {
  gs <- g_s * (curve(d$A_AGE) / ac_s)
  rw1 <- ifelse(mem$rate_w == 0, 0, curve(mem$A_AGE))
  gf <- g_f
  for (a in pool_alts) {
    isF <- fm_member_cover(mem, a) == "F"
    r_new <- sumby(rw1 * isF, hh, H); r_old <- sumby(mem$rate_w * isF, hh, H)
    gf[, a] <- g_f[, a] * ifelse(r_old > 0, r_new / r_old, 1)
  }
  cl0 <- sum(sw * P0 * cl0_s) + sum(fw * b$fP * cl0_f); cl1 <- sum(sw * P1 * cl1_s) + sum(fw * e$fP * cl1_f)
  pr0 <- sum(sw * P0 * gs) + sum(fw * b$fP * gf); pr1 <- sum(sw * P1 * gs) + sum(fw * e$fP * gf)
  data.table(rating = label, R0 = cl0 / pr0, R1 = cl1 / pr1, change_pct = 100 * ((cl1 / pr1) / (cl0 / pr0) - 1))
}
curve5 <- function(age) aca_age_curve(age)^(log(5) / log(3))       # 5:1, same shape, 64 vs 21 = 5
rat <- rbind(rating_cf(aca_age_curve, "federal_3to1 (model)"), rating_cf(function(a) rep(1, length(a)), "flat_1to1"),
             rating_cf(curve5, "5to1"))
cat("\n(b1) Premium change re-measured under other age curves, choices fixed at the model's solution:\n"); print(rat, digits = 4)
out(rat, "rating")

# Entrants' adult age mix reweighted to the CMS 2025->2026 OEP leavers (adults 18-64; children held).
oep <- fread(file.path(root, "choice_model/output/oep_2025_2026_change.csv"))
ad <- c("Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64")
cms_l <- oep[group %in% ad, .(age_b = group, cms_leavers = y2025_m - y2026_m)]
mod_l <- X[age_b %in% ad, .(net_m = sum(w * dp) / 1e6, ext_pp = pp(ext)), by = age_b]
aw <- merge(mod_l, cms_l, by = "age_b")
aw[, `:=`(model_share = net_m / sum(net_m), cms_share = cms_leavers / sum(cms_leavers))]
aw[, reweighted_ext_pp := ext_pp * cms_share / model_share]
cat("\n(b2) Adult entrants by age: model net entry vs CMS 2025->2026 leavers (shares), entry/exit contribution (pp):\n"); print(aw, digits = 3)
note("Age reweighting: adult entry/exit %+.2f pp -> %+.2f pp at CMS's age mix (first order, before loop feedback)",
     sum(aw$ext_pp), sum(aw$reweighted_ext_pp))
out(aw, "age_reweight")
# Same exercise by income band (CMS income bands that map to the model's).
cms_i <- oep[group %in% unique(X$fpl_b), .(fpl_b = group, cms_leavers = y2025_m - y2026_m)]
mod_i <- X[, .(net_m = sum(w * dp) / 1e6, ext_pp = pp(ext)), by = fpl_b]
iw <- merge(mod_i, cms_i, by = "fpl_b")
cat("\nBy income band (model net entry vs CMS leavers, millions; CMS 100-150% includes the 100-138% sub-band):\n"); print(iw, digits = 3)
out(iw, "income_compare")
# Reweight entrants' income mix, first order: entry-related contributions by band scaled so the
# entrant count by band matches a target share, total entrants unchanged.
#  - CBO 60437 (permanent extension): "about half of the increase in enrollment" below 400% FPL;
#    the model's band mix is kept within each side.
#  - CMS 2025->2026 OEP leavers by band (300-400% FPL, which grew, set to zero).
eb <- X[, .(ent_m = sum(ent) / 1e6, entry_pp = pp(entry_all)), by = fpl_b]
eb[, gt400 := fpl_b %in% c("FPL_400_500", "FPL_GT500")]
eb[, model_share := ent_m / sum(ent_m)]
eb[, cbo_share := 0.5 * model_share / sum(model_share[gt400 == FALSE]) * (!gt400) + 0.5 * model_share / sum(model_share[gt400 == TRUE]) * gt400]
eb <- merge(eb, cms_i, by = "fpl_b", all.x = TRUE)
eb[, cms_share := pmax(cms_leavers, 0) / sum(pmax(cms_leavers, 0), na.rm = TRUE)]
eb[, `:=`(entry_pp_cbo_mix = entry_pp * cbo_share / model_share, entry_pp_cms_mix = entry_pp * cms_share / model_share)]
mult0 <- (e$phi - 1) / (st$R / R0 - 1)
inc_rw <- data.table(mix = c("model", "cbo_60437_half_above_400", "cms_oep_leavers"),
                     share_gt400 = c(eb[gt400 == TRUE, sum(model_share)], 0.5, eb[gt400 == TRUE, sum(cms_share)]),
                     entry_pp = c(sum(eb$entry_pp), sum(eb$entry_pp_cbo_mix), sum(eb$entry_pp_cms_mix)))
inc_rw[, `:=`(delta_first_order_pp = entry_pp - entry_pp[1])][, delta_with_loop_pp := delta_first_order_pp * mult0]
cat("\nEntrants' income mix reweighted (entry-related pp, first order; loop multiplier applied in the last column):\n"); print(eb, digits = 3); print(inc_rw, digits = 3)
out(eb, "income_reweight_bands"); out(inc_rw, "income_reweight")

# ---- 2d. Employer-offer entrants: non-selected employer enrollees moved to the marketplace -------
# An offer model moves whole firms' workers, not self-selected households.
# Proxy: base-year employer enrollees under 65 with annual income 100-400% FPL
# (credit-eligible once the offer is gone), on a silver plan at their CSR level.
# Own claims vs own age-rated benchmark, relative to the same measure for the
# base pool (apples to apples), then the first-order effect of adding X million.
csr_of <- function(f) fcase(f <= 150, "S94", f <= 200, "S87", f <= 250, "S73", default = "S")
own_claims_s <- function(t) { r <- numeric(n); for (k in unique(t)) { i <- t == k; r[i] <- (rowSums(S$sg$P * S$sg$S) - S$mom$plan[[k]]$e)[i] }; r }
own_claims_f <- function(t) { r <- numeric(nrow(mem)); for (k in unique(t)) { i <- t == k; pl <- plans[plan == k]
  r[i] <- Es_m[i] - rowMeans(oop(F$fam$Sp[i, , drop = FALSE], D = pl$D, c0 = 1, c1 = pl$c1, M = pl$M)) }; r }
cand <- rbind(
  data.table(unit = "single", w = sw, age = d$A_AGE, fpl = d$fpl, esi = d$obs == "ESI", p0 = rowSums(P0),
             cl_csr = own_claims_s(csr_of(d$fpl)), cl_pool = own_claims_s(as.character(b$sp$csr)), g = d$bench_own),
  data.table(unit = "family", w = mem$wgt, age = mem$A_AGE, fpl = hu$fpl[hh], esi = mem$obs_type == "ESI", p0 = acc_p0,
             cl_csr = own_claims_f(csr_of(hu$fpl[hh])), cl_pool = own_claims_f(as.character(b$fp$csr)[hh]), g = hu$base21[hh] * mem$ac))
pool_ratio <- cand[, sum(w * p0 * cl_pool) / sum(w * p0 * g)]
esi_t <- rbindlist(lapply(list(c(100, 400), c(100, 250), c(250, 400), c(400, Inf)), function(rg) {
  y <- cand[esi == TRUE & fpl >= rg[1] & fpl < rg[2]]
  data.table(income = sprintf("%g-%g%% FPL", rg[1], rg[2]), esi_people_m = sum(y$w) / 1e6, mean_age = sum(y$w * y$age) / sum(y$w),
             rel_ratio = (sum(y$w * y$cl_csr) / sum(y$w * y$g)) / pool_ratio, mean_benchmark = sum(y$w * y$g) / sum(y$w)) }))
mult <- (e$phi - 1) / (st$R / R0 - 1)
add_x <- function(Xm, rel, gbar) { Gx <- Xm * 1e6 * gbar; fo <- e$phi * (rel - 1) * Gx / (e$prem1 + Gx); c(first_order = 100 * fo, with_loop = 100 * fo * mult) }
esi_add <- rbindlist(lapply(c(0.8, 2.2), function(Xm) { r <- esi_t[1]; v <- add_x(Xm, r$rel_ratio, r$mean_benchmark)
  data.table(added_m = Xm, income = r$income, rel_ratio = r$rel_ratio, first_order_pp = v[1], with_loop_pp = v[2]) }))
cat(sprintf("\n(d) Employer enrollees as marketplace entrants (claims/premium relative to the base pool, same measure; pool ratio %.3f). Loop multiplier %.2f:\n",
            pool_ratio, mult)); print(esi_t, digits = 3); print(esi_add, digits = 3)
out(esi_t, "esi_entrants"); out(esi_add, "esi_add")

# ---- 2e. Silver-only CSR loading, choices fixed ---------------------------------------------------
# Index rate from standard claims; silver = index x (1 + CSR load), load = CSR cost / silver premiums.
sil_s <- c("mS", "oS"); sil_f <- c("mS", "oS", "SM1S", "SM2S")
std_R <- function(Ps, Pf) (sum(sw * Ps * cstd_s) + sum(fw * Pf * cstd_f)) / (sum(sw * Ps * g_s) + sum(fw * Pf * g_f))
load <- function(Ps, Pf, cls, clf) (sum(sw * Ps[, sil_s] * (cls - cstd_s)[, sil_s]) + sum(fw * Pf[, sil_f] * (clf - cstd_f)[, sil_f])) /
  (sum(sw * Ps[, sil_s] * g_s[, sil_s]) + sum(fw * Pf[, sil_f] * g_f[, sil_f]))
phi_std <- std_R(P1, e$fP) / std_R(P0, b$fP)
L0 <- load(P0, b$fP, cl0_s, cl0_f); L1 <- load(P1, e$fP, cl1_s, cl1_f)
sl <- data.table(model_change_pct = 100 * (e$phi - 1), index_rate_change_pct = 100 * (phi_std - 1), csr_load_base = L0, csr_load_enh = L1,
                 silver_loaded_benchmark_change_pct = 100 * (phi_std * (1 + L1) / (1 + L0) - 1))
cat("\n(e) Silver-only CSR loading (choices fixed):\n"); print(sl, digits = 4)
out(sl, "silver_load")

# ---- Summary ------------------------------------------------------------------------------------
smry <- data.table(tag = tag, utility_form = prm$utility_form, beta = prm$beta, theta = prm$un_debt_theta, R0 = R0,
                   phi = e$phi, premium_change_pct = 100 * (e$phi - 1), static_pct = 100 * (st$R / R0 - 1), loop_multiplier = mult,
                   insured_change_m = -((e$s_enr[group == "UN", predicted] + e$f_enr[group == "UN", predicted]) -
                                          (b$s_enr[group == "UN", predicted] + b$f_enr[group == "UN", predicted])),
                   pool0_m = sum(X$w * X$p0) / 1e6, pool1_m = sum(X$w * X$p1) / 1e6, entrants_m = sum(X$ent) / 1e6, leavers_m = sum(X$lev) / 1e6,
                   Rs0 = Rs0, Rc0 = Rc0,
                   entry_pp = pp(X$ext[X$dp > 0]), exit_pp = pp(X$ext[X$dp < 0]), tier_pp = pp(X$int), csr_pp = pp(X$csr_enroll + X$csr_level),
                   entrant_std_ratio = (sum(X$ent_cl - fifelse(X$dp > 0 & X$p1 > 1e-12, X$dp * X$C1 / X$p1, 0)) / sum(X$ent_g)) / Rs0,
                   entrant_premium_share = ent_share, entrant_ratio = ent_ratio, entrant_claims_rel = (sum(X$ent_cl) / sum(X$ent)) / base_cl_pp,
                   entrants_age_lt35_share = X[age >= 18 & age < 35, sum(ent)] / X[age >= 18, sum(ent)],
                   pool0_age_lt35_share = X[age >= 18 & age < 35, sum(w * p0)] / X[age >= 18, sum(w * p0)],
                   entrants_gt400_share = X[fpl >= 400, sum(ent)] / sum(X$ent),
                   state_pool_change_pct = pool_sum[pooling == "state", mean_change_base_mkt_wt],
                   expgroup_pool_change_pct = pool_sum[pooling == "expansion_group", mean_change_base_mkt_wt],
                   flat_rating_change_pct = rat[rating == "flat_1to1", change_pct], rating5_change_pct = rat[rating == "5to1", change_pct],
                   silver_loaded_change_pct = sl$silver_loaded_benchmark_change_pct,
                   income_cbo_mix_delta_pp = inc_rw[2, delta_with_loop_pp], income_cms_mix_delta_pp = inc_rw[3, delta_with_loop_pp],
                   esi_add_0.8m_pp = esi_add[added_m == 0.8, with_loop_pp], esi_add_2.2m_pp = esi_add[added_m == 2.2, with_loop_pp],
                   esi_rel_ratio = esi_t[1, rel_ratio])
cat("\nSummary:\n"); print(t(smry))
out(smry, "summary")
note("Done in %.1f min. Outputs tagged %s_%s", as.numeric(difftime(Sys.time(), t0, units = "mins")), tag, stamp)
