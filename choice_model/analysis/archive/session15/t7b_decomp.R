# =============================================================================
# t7b_decomp.R  (session 15, task t7b; analysis only, no defaults change)
# Decomposition of the benchmark premium response (premium_gap.R section 1 + 2e,
# verbatim machinery) under masks on the generosity multiplier m, plus the model's
# silver enrollment by CSR tier and FPL band (for the CMS comparison).
#   HISIM_T7B_MASK = none (default; m as the HISIM_GEN_* switches say)
#                  | csr1   (m = 1 for S73/S87/S94 only)
#                  | all1   (m = 1 for every plan = no generosity effect)
#                  | csrrel (S73/S87/S94 get m_S x federal-style relative factors; see HISIM_T7B_REL, default 1.03,1.08,1.15)
#   HISIM_T7B_AVREF_OVERRIDE is not used: set HISIM_GEN_AVREF as usual.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7b_decomp.R beta theta tag
# Outputs: choice_model/output/s15_t7b_decomp_<tag>_<stamp>_*.csv
# The masks are applied by wrapping cm_generosity_m() AFTER the model files are sourced, so
# shared model code is untouched. Scope "claims" means utility (hence calibration) does not
# depend on m, so the mask only changes insurer claims (premium loop), as intended.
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
prog <- file.path(out_dir, sprintf("s15_t7b_decomp_progress_%s.txt", tag))
cat("", file = prog)
note <- function(...) { m <- sprintf(...); cat(m, "\n"); cat(format(Sys.time(), "%H:%M:%S"), m, "\n", file = prog, append = TRUE) }
out <- function(x, what) fwrite(x, file.path(out_dir, sprintf("s15_t7b_decomp_%s_%s_%s.csv", tag, stamp, what)))
note("Utility form %s; beta %.3g, theta %.3f, spend_scale %.4f; base file %s", prm$utility_form, prm$beta,
     prm$un_debt_theta, prm$spend_scale, basename(cm_base_file_from_env(root)))
if (isTRUE(prm$un_wealth)) note("Wealth-based uninsured cost ON (session 10): theta x %g below net worth $%g, cap = %.3f x income + %g x liquid assets",
                                prm$un_w_theta_low, prm$un_w_theta_cut, prm$un_w_cap[["c1"]], prm$un_w_cap[["c2"]])


# ---- t7b: mask on the generosity multiplier (wraps the shared function; shared code untouched) ----
mask <- Sys.getenv("HISIM_T7B_MASK", "none")
stopifnot(mask %in% c("none", "csr1", "all1", "csrrel"))
cm_generosity_m_orig <- cm_generosity_m
cm_generosity_m <- function(plans, prm) {
  plans <- cm_generosity_m_orig(plans, prm)
  csr_k <- c("S73", "S87", "S94")
  if (mask == "csr1") plans[plan %in% csr_k, `:=`(gen_m = 1, gen_m_oop = 1)]
  if (mask == "all1") plans[, `:=`(gen_m = 1, gen_m_oop = 1)]
  if (mask == "csrrel") {   # CSR variants: m_S x relative utilization factor (federal-style; from memory, UNVERIFIED)
    rel <- as.numeric(strsplit(Sys.getenv("HISIM_T7B_REL", "1.03,1.08,1.15"), ",")[[1]])
    mS <- plans[plan == "S", gen_m]
    for (i in 1:3) plans[plan == csr_k[i], `:=`(gen_m = mS * rel[i], gen_m_oop = if (identical(prm$gen_scope, "both")) mS * rel[i] else 1)]
  }
  plans
}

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


# ---- t7b: model silver enrollment by CSR tier and FPL band (on-exchange silver, base year, persons) ----
sil_tab <- list()
sP0 <- b$sP[, "mS"] * sw; cs <- as.character(b$sp$csr)
sil_tab[[1]] <- data.table(unit = "single", csr = cs, fpl_b = fpl_band(d$fpl_proj), n = sP0)
for (a in c("mS", "SM1S", "SM2S")) {
  isF <- fm_member_cover(mem, a) == "F"
  csr_h <- if (a == "mS") as.character(b$fp$csr) else as.character(b$fp$csr_sm[[as.integer(substr(a, 3, 3))]])
  sil_tab[[length(sil_tab) + 1]] <- data.table(unit = "family", csr = csr_h[hh], fpl_b = fpl_band(hu$fpl_proj[hh]), n = mem$wgt * b$fP[hh, a] * isF)
}
st_all <- rbindlist(sil_tab)
st_csr <- st_all[, .(n_m = sum(n) / 1e6), by = csr][, share := n_m / sum(n_m)]
st_csr_u <- st_all[, .(n_m = sum(n) / 1e6), by = .(unit, csr)][, share := n_m / sum(n_m), by = unit]
st_fpl <- st_all[, .(n_m = sum(n) / 1e6), by = fpl_b][, share := n_m / sum(n_m)]
cat("\nModel on-exchange silver enrollment (base year) by CSR tier (singles + families, persons):\n"); print(st_csr, digits = 3); print(st_csr_u, digits = 3)
cat("\nBy FPL band:\n"); print(st_fpl, digits = 3)
out(st_csr, "silver_csr_shares"); out(st_fpl, "silver_fpl_shares")

dec <- data.table(tag = tag, mask = mask, gen_on = prm$generosity, spend_scale = prm$spend_scale, gen_eps = prm$gen_eps, gen_av_ref = attr(plans, "gen_av_ref"),
                  beta = prm$beta, theta = prm$un_debt_theta, R0 = R0, Rs0 = Rs0, Rc0 = Rc0,
                  phi_loop_pct = 100 * (e$phi - 1), static_pct = 100 * (st$R / R0 - 1),
                  index_rate_pct = 100 * (e$phi_std - 1), csr_load_base = e$csr_load_base, csr_load_enh = e$csr_load,
                  silver_loaded_benchmark_pct = sl$silver_loaded_benchmark_change_pct,
                  pool_R1_over_R0_pct = 100 * (e$R / R0 - 1),
                  entry_pp = pp(X$ext[X$dp > 0]), exit_pp = pp(X$ext[X$dp < 0]), entry_exit_pp = pp(X$ext), tier_pp = pp(X$int),
                  csr_enroll_pp = pp(X$csr_enroll), csr_level_pp = pp(X$csr_level), csr_pp = pp(X$csr_enroll + X$csr_level),
                  total_pp = pp(X$ext + X$int + X$csr_enroll + X$csr_level),
                  insured_change_m = -((e$s_enr[group == "UN", predicted] + e$f_enr[group == "UN", predicted]) - (b$s_enr[group == "UN", predicted] + b$f_enr[group == "UN", predicted])),
                  pool0_m = sum(X$w * X$p0) / 1e6, pool1_m = sum(X$w * X$p1) / 1e6,
                  m_S = if ("gen_m" %in% names(plans)) plans[plan == "S", gen_m] else 1, m_S94 = if ("gen_m" %in% names(plans)) plans[plan == "S94", gen_m] else 1)
cat("\nt7b summary:\n"); print(t(dec))
out(dec, "summary")
note("Done in %.1f min. Outputs tagged %s_%s", as.numeric(difftime(Sys.time(), t0, units = "mins")), tag, stamp)
