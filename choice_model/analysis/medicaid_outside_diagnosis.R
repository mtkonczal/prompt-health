# =============================================================================
# medicaid_outside_diagnosis.R
# Why do two held-out responses to the enhanced premium tax credits miss CBO?
# (analysis only; session 13, 2026-11-26)
#
#   Medicaid/CHIP:          model +0.14M (temporary offers) to +0.22M (permanent)
#                           vs CBO +0.4M (S.3385, 2028) and +0.5M (60437)
#   Nongroup outside the
#   marketplace:            model about 0 (-0.07M to +0.04M) vs CBO -0.5M (both)
#
# Runs the session 11 defaults (real plans, silver-only CSR loading, beta
# 1.05e-3, theta 0.027, kappa 2.36e-4 permanent / 1.0e-4 temporary) in three
# scenarios against the current-law base: household only, permanent offers,
# temporary offers. Then:
#  Part A  Medicaid: who gains, by unit, age, observed base coverage, offer
#          status and family alternative; the offer channel at fixed premiums;
#          exposure (Medicaid-eligible people on employer coverage, modeled and
#          held constant).
#  Part B  Outside-marketplace: who holds it in the base year; the change by
#          observed coverage (outflow of holders vs inflow of others); the
#          utility gap between outside and marketplace for holders who gain a
#          credit; nongroup by subsidy status vs CBO 60437 (subsidized +7.4M,
#          unsubsidized marketplace -0.6M, outside -0.5M).
#  Part C  Counterfactuals at the solved premiums (no loop re-solve, no refit):
#          M1 uniform offer drops (same employer loss, spread over all holders);
#          M2 coworker cells without the wage band (CBO's firms mix wages),
#             at the same kappa and with kappa rescaled to the same employer loss;
#          M3 held-constant Medicaid-eligible employer enrollees (arithmetic bound);
#          O1 outside-marketplace premiums held at base (no pass-through of the
#             premium decline to outside plans);
#          O2 outside silver priced at the index rate (no silver load on
#             outside silver);
#          O3 dominance: outside plans unavailable to units that get a credit
#             (CBO-style: a credit-eligible buyer purchases the same plan on
#             the exchange);
#          O4 dominance for the newly credit-eligible only.
#
# Model code: CM_R_DIR (a frozen copy, e.g. `git archive HEAD choice_model/R`);
# default choice_model/R. The script overrides a few functions in its own
# session (hooks for O1-O4); nothing in choice_model/R is changed.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 CM_R_DIR=<copy>/choice_model/R \
#     Rscript choice_model/analysis/medicaid_outside_diagnosis.R
# Writes choice_model/output/medicaid_outside_<stamp>_<table>.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
rdir <- Sys.getenv("CM_R_DIR", file.path(root, "choice_model/R"))
for (f in sort(list.files(rdir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
out_csv <- function(x, name) fwrite(x, file.path(root, sprintf("choice_model/output/medicaid_outside_%s_%s.csv", stamp, name)))
tic <- function(msg) { cat(sprintf("[%s] %s\n", format(Sys.time(), "%H:%M:%S"), msg)); flush.console() }
M <- function(x) sum(x) / 1e6

prm <- cm_params_from_env(); sch <- applicable_pct_schedules()
cat(sprintf("Code: %s\nUtility %s; real plans %s; silver load %s; beta %.3g, theta %.3f, spend_scale %.4f; kappa perm %.3g, temp %.3g\n",
            rdir, prm$utility_form, isTRUE(prm$real_plans), isTRUE(prm$silver_load), prm$beta, prm$un_debt_theta, prm$spend_scale,
            prm$offer_kappa, prm$offer_kappa_temp))
p <- readRDS(cm_base_file_from_env(root))
cat("Base file:", cm_base_file_from_env(root), "\n")

# ---- Hooks (counterfactuals O1-O4) ----------------------------------------------------------
# HOOK$off_factor: c(B, S, G) factors for outside-marketplace premiums (NULL = same as marketplace).
# HOOK$dominance: "all" (outside unavailable to units with a credit) or "new" (only units with
# a credit in the scenario and none at current law); NULL = off.
HOOK <- list(off_factor = NULL, dominance = NULL)
ptc_cl_s <- NULL; ptc_cl_f <- NULL     # current-law credits, set after setup
cm_premiums_orig <- cm_premiums; fm_premiums_orig <- fm_premiums
cm_premiums <- function(d, prm, sched, factor = 1) {
  out <- cm_premiums_orig(d, prm, sched, factor)
  if (!is.null(HOOK$off_factor)) {
    g <- tier_gross(d$bench_own, tier_factor(HOOK$off_factor), tier_ratio(d$GESTFIPS, prm))
    out$C[, c("oB", "oS", "oG")] <- g
  }
  out
}
fm_premiums <- function(fam, prm, sched, factor = 1) {
  out <- fm_premiums_orig(fam, prm, sched, factor)
  if (!is.null(HOOK$off_factor)) {
    hu <- fam$hiu
    g <- tier_gross(hu$base21, tier_factor(HOOK$off_factor), tier_ratio(hu$GESTFIPS, prm), hu$rate_off)
    out$C[, c("oB", "oS", "oG")] <- g
  }
  out
}
dom_rows_s <- function(d, prem) {
  x <- prem$ptc > 0 & d$lawful_present == TRUE
  if (identical(HOOK$dominance, "new")) x <- x & !(ptc_cl_s > 0)
  x
}
dom_rows_f <- function(fam, prem) {
  x <- prem$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off       # every plan member could be on the marketplace plan
  if (identical(HOOK$dominance, "new")) x <- x & !(ptc_cl_f > 0)
  x
}
# eval_both and the offer module's evaluators force the observed alternative
# available; the dominance hook must apply after that, so they are copied here
# with the hook added (logic otherwise identical to the frozen code).
eval_both <- function(S, F, prm, sched, phi) {
  sp <- cm_premiums(S$d, prm, sched, factor = phi)
  sV <- cm_base_utility(S$d, prm, sp, S$mom); sA <- cm_availability(S$d, prm, sp)
  if (!is.null(HOOK$dominance)) sA[dom_rows_s(S$d, sp), c("oB", "oS", "oG")] <- FALSE
  sP <- cm_predict(S$d, sV, sA, S$cal, prm)
  fp <- fm_premiums(F$fam, prm, sched, factor = phi)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (!is.null(HOOK$dominance)) fA[dom_rows_f(F$fam, fp), c("oB", "oS", "oG")] <- FALSE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift, fA)
  ng <- c("mB", "mS", "mG", "oB", "oS", "oG")
  sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  sCl <- cm_claims(S$sg, S$mom, sp); fCl <- fm_claims(F$fam, F$ca, fp)
  claims <- sum(sw * sP[, ng] * sCl) + sum(fw * fP * fCl)
  prem1 <- sum(sw * sP[, ng] * sp$gross1) + sum(fw * fP * fp$gross1)
  list(sP = sP, fP = fP, sp = sp, fp = fp, R = claims / prem1, claims = claims, prem1 = prem1,
       s_enr = cm_enrollment(S$d, sP), f_enr = fm_enrollment(F$fam, fP, F$tc))
}
eo_s_eval <- function(S, d, prm, sched, phi, no_offer) {
  sp <- cm_premiums(d, prm, sched, factor = phi)
  A <- cm_availability(d, prm, sp)
  if (no_offer) A[, "ESI"] <- FALSE
  if (!is.null(HOOK$dominance)) A[dom_rows_s(d, sp), c("oB", "oS", "oG")] <- FALSE
  Vs <- cm_base_utility(d, prm, sp, S$mom) + cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
  list(sp = sp, P = nl_probs(Vs, A, cm_nest[cm_alts], prm$mu, prm$beta),
       L = nl_logsum(Vs, A, cm_nest[cm_alts], prm$mu, prm$beta), Cl = cm_claims(S$sg, S$mom, sp))
}
eo_f_eval <- function(F, fam, prm, sched, phi, dropped) {
  fp <- fm_premiums(fam, prm, sched, factor = phi)
  A <- fm_availability(fam, prm, fp)
  A[cbind(seq_len(nrow(A)), F$oa$idx)] <- TRUE
  for (k in dropped) A[, eo_alts_offer[[k]]] <- FALSE
  if (!is.null(HOOK$dominance)) A[dom_rows_f(fam, fp), c("oB", "oS", "oG")] <- FALSE
  V <- fm_base_utility(fam, prm, fp, F$mom) + F$cal$shift
  list(fp = fp, P = gnl_probs(V, A, F$alpha, prm$mu_family, prm$beta),
       L = gnl_logsum(V, A, F$alpha, prm$mu_family, prm$beta), Cl = fm_claims(fam, F$ca, fp))
}

# ---- Setup and scenarios ----------------------------------------------------------------------
# HISIM_DIAG_CACHE (optional): an .rds path; if it exists, setup and scenarios are loaded from it
# instead of recomputed; if not, they are saved there (for rerunning the tables only).
cache <- Sys.getenv("HISIM_DIAG_CACHE")
if (nzchar(cache) && file.exists(cache)) {
  tic(paste("loading cache", cache)); list2env(readRDS(cache), environment())
  ptc_cl_s <- b$sp$ptc; ptc_cl_f <- b$fp$ptc
} else {
tic("setup")
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
ptc_cl_s <- b$sp$ptc; ptc_cl_f <- b$fp$ptc
tic(sprintf("setup done; base R0 %.4f", b$R))
H <- eo_holders(p, S, F, prm)
V0 <- eo_setup(S, F, prm)
tic("offer setup done")
sc <- list()
sc$hh <- solve_premiums(S, F, prm, sch$enhanced, b$R, verbose = FALSE, base = b)
tic(sprintf("household only: benchmark %+.2f%%", 100 * (sc$hh$phi - 1)))
if (Sys.getenv("HISIM_DIAG_PROFILE") == "1") { tic("profile stop"); quit(save = "no") }
sc$perm <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, prm$offer_kappa, V0 = V0, h = H, base = b)
tic(sprintf("permanent offers: benchmark %+.2f%%, offers lost %.2fM", 100 * (sc$perm$phi - 1), sc$perm$passes[.N, offers_lost_m]))
sc$temp <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, prm$offer_kappa_temp, V0 = V0, h = H, base = b)
tic(sprintf("temporary offers: benchmark %+.2f%%, offers lost %.2fM", 100 * (sc$temp$phi - 1), sc$temp$passes[.N, offers_lost_m]))
if (nzchar(cache)) { saveRDS(list(plans = plans, S = S, F = F, b = b, H = H, V0 = V0, sc = sc), cache, compress = FALSE); tic("cache saved") }
}
fac_of <- function(e) if (!is.null(e$factors)) e$factors else e$phi

# ---- Person-level coverage-type probabilities ------------------------------------------------
types <- c("UN", "MCD", "ESI", "MKT", "OFF")
mem <- F$fam$mem; hu <- F$fam$hiu; d <- S$d
fm_ty <- lapply(stats::setNames(fm_alts, fm_alts), function(a) fm_member_type(a, fm_member_cover(mem, a)))
ptype <- function(e) {
  s <- cbind(UN = e$sP[, "UN"], MCD = e$sP[, "MCD"], ESI = e$sP[, "ESI"],
             MKT = rowSums(e$sP[, c("mB", "mS", "mG")]), OFF = rowSums(e$sP[, c("oB", "oS", "oG")]))
  f <- matrix(0, nrow(mem), 5, dimnames = list(NULL, types))
  for (a in fm_alts) for (t in types) f[, t] <- f[, t] + e$fP[mem$h, a] * (fm_ty[[a]] == t)
  rbind(s, f)
}
# Subsidized marketplace: probability of a marketplace plan with a positive credit.
# For offer scenarios the credit depends on the offer state (a dropped offer removes the firewall),
# so the probability is mixed over states exactly as eval_both_offers mixes choices.
psub_one <- function(sP, sptc, fP, fptc, hiu) {
  s <- rowSums(sP[, c("mB", "mS", "mG")]) * (sptc > 0)
  f <- numeric(nrow(mem))
  for (a in c("mB", "mS", "mG")) f <- f + fP[mem$h, a] * (fm_ty[[a]] == "MKT") * (fptc[mem$h] > 0)
  for (k in 1:2)                         # worker on ESI, family in the marketplace with a credit on non-takers
    for (a in paste0("SM", k, c("B", "S", "G"))) f <- f + fP[mem$h, a] * (fm_ty[[a]] == "MKT") * (hiu[[paste0("elig_x", k)]][mem$h])
  list(s = s, f = f)
}
psub <- function(e, V0x = V0, Sx = S) {
  if (is.null(e$holders)) { z <- psub_one(e$sP, e$sp$ptc, e$fP, e$fp$ptc, hu); return(c(z$s, z$f)) }
  fe <- fac_of(e); dv <- eo_drop_vectors(e$holders, Sx, F)
  s1 <- eo_s_eval(Sx, Sx$d, prm, sch$enhanced, fe, FALSE); s0 <- eo_s_eval(Sx, V0x$d0, prm, sch$enhanced, fe, TRUE)
  ss <- (1 - dv$ds) * psub_one(s1$P, s1$sp$ptc, e$fP, e$fp$ptc, hu)$s + dv$ds * psub_one(s0$P, s0$sp$ptc, e$fP, e$fp$ptc, hu)$s
  states <- list(list(f = F$fam, k = character(0), w = (1 - dv$d1) * (1 - dv$d2)), list(f = V0x$f01, k = "1", w = dv$d1 * (1 - dv$d2)),
                 list(f = V0x$f10, k = "2", w = (1 - dv$d1) * dv$d2), list(f = V0x$f00, k = c("1", "2"), w = dv$d1 * dv$d2))
  ff <- numeric(nrow(mem))
  for (st in states) {
    if (!any(st$w > 0)) next
    ev <- eo_f_eval(F, st$f, prm, sch$enhanced, fe, st$k)
    ff <- ff + st$w[mem$h] * psub_one(e$sP, e$sp$ptc, ev$P, ev$fp$ptc, st$f$hiu)$f
  }
  c(ss, ff)
}

# Person attributes.
ptc_enh_s <- sc$hh$sp$ptc; ptc_enh_f <- sc$hh$fp$ptc
fpl_band <- function(f) as.character(cut(f, c(-Inf, 100, 138, 200, 250, 400, 600, Inf), right = FALSE,
                                         labels = c("lt100", "100_138", "138_200", "200_250", "250_400", "400_600", "600p")))
bhp_states <- c(36L, 27L, 41L)            # NY Essential Plan, MinnesotaCare, Oregon BHP (2024-)
pa <- rbind(
  data.table(unit = "single", w = d$wgt, age = d$A_AGE, fpl = d$fpl, fpl_proj = d$fpl_proj, lawful = d$lawful_present == TRUE,
             pub = d$elig_mcd, pub_rules = d$medicaid_chip_elig_rules == TRUE, obs = d$obs,
             offer_hiu = d$elig_esi, offer_holder = d$elig_esi, aff_esi = d$affordable_esi,
             ptc_cl = ptc_cl_s > 0, ptc_enh = ptc_enh_s > 0, credit_enh = ptc_enh_s, fips = as.integer(d$GESTFIPS)),
  data.table(unit = "family", w = mem$wgt, age = mem$A_AGE, fpl = hu$fpl[mem$h], fpl_proj = hu$fpl_proj[mem$h], lawful = mem$lawful,
             pub = mem$pub, pub_rules = mem$medicaid_chip_elig_rules == TRUE, obs = mem$obs_type,
             offer_hiu = hu$offer1[mem$h] | hu$offer2[mem$h], offer_holder = mem$is_o1 | mem$is_o2, aff_esi = hu$affordable_family[mem$h],
             ptc_cl = ptc_cl_f[mem$h] > 0, ptc_enh = ptc_enh_f[mem$h] > 0, credit_enh = ptc_enh_f[mem$h], fips = as.integer(hu$GESTFIPS[mem$h])))
pa[, `:=`(kid = age < 19, fband = fpl_band(fpl), pband = fpl_band(fpl_proj), bhp_state = fips %in% bhp_states,
          role = fifelse(offer_holder, "offer holder", fifelse(offer_hiu, "family of holder", "no offer in HIU")))]
P <- lapply(c(base = list(b), sc), ptype)
for (nm in names(P)) pa[, (paste0(nm, "_", types)) := as.data.table(P[[nm]])]
cat(sprintf("\nModeled people: %.1fM (singles %.1fM, family members %.1fM)\n", M(pa$w), M(pa[unit == "single", w]), M(pa[unit == "family", w])))

# ---- Headline composition -----------------------------------------------------------------
PS <- lapply(c(base = list(b), sc), psub)
comp <- rbindlist(lapply(names(sc), function(nm) {
  e <- sc[[nm]]; x <- P[[nm]] - P$base
  data.table(scenario = nm, insured = -M(pa$w * x[, "UN"]), marketplace = M(pa$w * x[, "MKT"]), medicaid = M(pa$w * x[, "MCD"]),
             outside = M(pa$w * x[, "OFF"]), employer = M(pa$w * x[, "ESI"]), benchmark_pct = 100 * (e$phi - 1),
             subsidized_mkt = M(pa$w * (PS[[nm]] - PS$base)), unsub_mkt = M(pa$w * (x[, "MKT"] - (PS[[nm]] - PS$base))))
}))
cat("\nComposition (millions; CBO 60437: insured +3.4, marketplace +6.9 = subsidized +7.4 / unsubsidized -0.6, Medicaid +0.5, outside -0.5, employer -3.5;\n S.3385 2028: +4.0, +6.2, +0.4, -0.5, -2.1):\n")
print(comp, digits = 3); out_csv(comp, "composition")
# Unsubsidized nongroup: base levels, conversion of base unsubsidized enrollees who gain a credit, and entry.
pa[, newly_elig := ptc_enh & !ptc_cl & lawful]
for (nm in names(PS)) pa[, (paste0(nm, "_SUB")) := PS[[nm]]]
N1 <- rbindlist(lapply(names(sc), function(nm) {
  un0 <- pa$base_MKT - pa$base_SUB; un1 <- pa[[paste0(nm, "_MKT")]] - pa[[paste0(nm, "_SUB")]]
  pa[, .(scenario = nm, base_unsub_mkt = M(w * un0), base_outside = M(w * base_OFF),
         base_unsub_mkt_newly_eligible = M(w * un0 * newly_elig), base_outside_newly_eligible = M(w * base_OFF * newly_elig),
         d_unsub_mkt = M(w * (un1 - un0)), d_unsub_mkt_newly_eligible = M(w * (un1 - un0) * newly_elig),
         d_unsub_mkt_from_obs_esi = M(w * (un1 - un0) * (obs == "ESI")),
         d_outside = M(w * (get(paste0(nm, "_OFF")) - base_OFF)), d_outside_newly_eligible = M(w * (get(paste0(nm, "_OFF")) - base_OFF) * newly_elig),
         scen_outside_newly_eligible = M(w * get(paste0(nm, "_OFF")) * newly_elig * (unit == "single" | hu$n_on[c(rep(NA_integer_, nrow(d)), mem$h)] == hu$n_off[c(rep(NA_integer_, nrow(d)), mem$h)])))]
}))
cat("\nN1. Unsubsidized nongroup (millions). 'newly eligible' = lawful, credit under enhanced credits, none at current law (household-only credits, with offers).\n")
cat("    scen_outside_newly_eligible = outside coverage still held by the newly eligible in the scenario (O5: reclassified to the marketplace if they buy the same plan on the exchange).\n")
print(N1, digits = 3); out_csv(N1, "N1_unsubsidized")
if (Sys.getenv("HISIM_DIAG_PROFILE") == "2") { tic("stop after N1"); quit(save = "no") }


# =============================================================================
# Part A. Medicaid/CHIP
# =============================================================================
dm <- function(nm) pa$w * (pa[[paste0(nm, "_MCD")]] - pa$base_MCD)
for (nm in names(sc)) pa[, (paste0("d_mcd_", nm)) := dm(nm)]
A1 <- pa[, .(people_m = M(w), pub_eligible_m = M(w * pub), base_mcd_m = M(w * base_MCD),
             d_hh = M(d_mcd_hh), d_perm = M(d_mcd_perm), d_temp = M(d_mcd_temp)), by = .(unit, kid, obs)][order(unit, kid, obs)]
cat("\nA1. Change in Medicaid/CHIP by unit, child (<19) and observed base coverage (millions):\n"); print(A1, digits = 3); out_csv(A1, "A1_mcd_by_obs")
A2 <- pa[, .(people_m = M(w), pub_eligible_m = M(w * pub), d_hh = M(d_mcd_hh), d_perm = M(d_mcd_perm), d_temp = M(d_mcd_temp)), by = .(unit, role, kid)][order(unit, role, kid)]
cat("\nA2. Change in Medicaid/CHIP by offer role (millions):\n"); print(A2, digits = 3); out_csv(A2, "A2_mcd_by_role")

# Offer channel at fixed premiums: offers on vs off, both at the scenario's solved factors.
offer_split <- function(e, nm) {
  nod <- eval_both(S, F, prm, sch$enhanced, fac_of(e))
  pn <- ptype(nod)
  x <- data.table(scenario = nm, unit = pa$unit, role = pa$role, kid = pa$kid, pub = pa$pub, w = pa$w,
                  d_mcd_drop = pa$w * (P[[nm]][, "MCD"] - pn[, "MCD"]), d_esi_drop = pa$w * (P[[nm]][, "ESI"] - pn[, "ESI"]),
                  d_mkt_drop = pa$w * (P[[nm]][, "MKT"] - pn[, "MKT"]), d_un_drop = pa$w * (P[[nm]][, "UN"] - pn[, "UN"]),
                  d_off_drop = pa$w * (P[[nm]][, "OFF"] - pn[, "OFF"]),
                  d_mcd_hh = pa$w * (pn[, "MCD"] - P$base[, "MCD"]))
  x
}
osp <- rbind(offer_split(sc$perm, "perm"), offer_split(sc$temp, "temp"))
A3 <- osp[, .(d_mcd_offer_drops = M(d_mcd_drop), d_esi_offer_drops = M(d_esi_drop), d_mkt = M(d_mkt_drop), d_un = M(d_un_drop),
              d_off = M(d_off_drop), d_mcd_household = M(d_mcd_hh)), by = .(scenario, unit, role, pub)][order(scenario, unit, role, pub)]
cat("\nA3. Offer channel at the scenario's solved premiums: with offer drops minus without (millions); d_mcd_household = no drops vs base:\n")
print(A3, digits = 3); out_csv(A3, "A3_offer_channel")
A3t <- osp[, .(d_mcd_offer = M(d_mcd_drop), d_esi_offer = M(d_esi_drop), d_mcd_household = M(d_mcd_hh)), by = scenario]
A3t[, mcd_per_esi_lost := -d_mcd_offer / d_esi_offer]
cat("\nA3 totals: Medicaid gained per employer enrollee lost through offer drops (CBO 60437 total: 0.5 / 3.5 = 0.14):\n"); print(A3t, digits = 3)

# Exposure: Medicaid-eligible people on employer coverage, modeled and held constant.
hc_s <- S$sg$held_constant; hc_f <- F$fam$held_constant
expo <- rbind(
  pa[obs == "ESI", .(group = "modeled, observed employer", people_m = M(w), pub_m = M(w * pub), pub_kids_m = M(w * pub * kid)), by = unit],
  hc_s[cov_esi_adj == 1, .(unit = "single", group = "held constant, employer", people_m = M(wgt), pub_m = M(wgt * (medicaid_chip_elig_hisim == TRUE)),
                            pub_kids_m = M(wgt * (medicaid_chip_elig_hisim == TRUE) * (A_AGE < 19)))],
  hc_f[cov_esi_adj == 1 & A_AGE <= 64, .(unit = "family", group = "held constant, employer", people_m = M(wgt), pub_m = M(wgt * (medicaid_chip_elig_hisim == TRUE)),
                                          pub_kids_m = M(wgt * (medicaid_chip_elig_hisim == TRUE) * (A_AGE < 19)))])
cat("\nA4. Exposure: people on employer coverage and how many are Medicaid/CHIP-eligible (millions):\n"); print(expo, digits = 3); out_csv(expo, "A4_exposure")
# Why held constant (families): ESI from outside the home, or adults with both ESI and Medicaid.
hcw <- hc_f[cov_esi_adj == 1 & A_AGE <= 64, .(people_m = M(wgt), pub_m = M(wgt * (medicaid_chip_elig_hisim == TRUE))),
            by = .(reason = fcase(cov_medicare_adj == 1, "Medicare", cov_other_adj == 1, "other coverage", cov_esi_out == 1, "ESI from outside the HIU",
                                  pe_medicaid_category %in% disability_medicaid_categories, "disability Medicaid", A_AGE >= 19 & cov_medicaid_adj == 1, "adult ESI + Medicaid",
                                  default = "other"))]
cat("Held-constant family members on employer coverage, by reason:\n"); print(hcw, digits = 3)

# Drop incidence by wage band and size (permanent kappa).
hd <- sc$perm$holders
A5 <- hd[, .(holders_m = M(wgt), drop_rate = sum(wgt * d) / sum(wgt), mean_dW = sum(wgt * dW) / sum(wgt)), by = .(wage)][order(wage)]
cat("\nA5. Offer drops by wage band (permanent kappa):\n"); print(A5, digits = 3)
# Medicaid-eligible members per offer, by holder wage band (families with an offer and singles holding one).
sd_elig <- as.numeric(S$d$elig_mcd); hd[src != "s", n_pub := hu$n_pub[row]]; hd[src == "s", n_pub := sd_elig[row]]   # S$d: `d` is a column of hd
A5b <- hd[, .(holders_m = M(wgt), pub_members_per_holder = sum(wgt * n_pub) / sum(wgt), drop_rate = sum(wgt * d) / sum(wgt),
              pub_members_in_dropped_m = M(wgt * d * n_pub)), by = wage][order(wage)]
cat("Public-eligible modeled members per offer and in dropped offers, by holder wage band:\n"); print(A5b, digits = 3)
out_csv(merge(A5, A5b, by = c("wage", "holders_m", "drop_rate")), "A5_incidence")

# Families: Medicaid change by alternative (permanent offers vs base).
fa <- rbindlist(lapply(fm_alts, function(a) data.table(alt = a, d_prob_people = M((sc$perm$fP[, a] - b$fP[, a]) * hu$W),
                                                     d_mcd = M((sc$perm$fP[, a] - b$fP[, a]) * F$tc$W$MCD[, a]),
                                                     d_mcd_hh = M((sc$hh$fP[, a] - b$fP[, a]) * F$tc$W$MCD[, a]))))
cat("\nA6. Families: change in Medicaid members carried by each alternative (millions):\n"); print(fa[order(-abs(d_mcd))][1:12], digits = 3)
out_csv(fa, "A6_family_alts")

# =============================================================================
# Part B. Outside-marketplace nongroup
# =============================================================================
B1 <- pa[, .(base_off_m = M(w * base_OFF)), by = .(unit, lawful, fband, ptc_cl, ptc_enh, pub, aff_esi)][base_off_m > 0.005][order(-base_off_m)]
cat(sprintf("\nB1. Base-year outside-marketplace holders: %.2fM modeled (observed %.2fM). By unit, lawful, annual FPL band, credit at current law / enhanced, Medicaid-eligible, affordable offer:\n",
            M(pa$w * pa$base_OFF), M(pa$w * (pa$obs == "OFF"))))
print(B1[1:30], digits = 3); out_csv(B1, "B1_off_holders")
B1b <- rbind(pa[, .(cut = "lawful", g = as.character(lawful), off_m = M(w * base_OFF)), by = lawful][, lawful := NULL],
             pa[, .(cut = "annual FPL", g = fband, off_m = M(w * base_OFF)), by = fband][, fband := NULL],
             pa[, .(cut = "age", off_m = M(w * base_OFF)), by = .(g = as.character(cut(age, c(-1, 18, 25, 34, 44, 54, 64))))][, .(cut, g, off_m)],
             pa[, .(cut = "credit current law", g = as.character(ptc_cl), off_m = M(w * base_OFF)), by = ptc_cl][, ptc_cl := NULL],
             pa[, .(cut = "credit enhanced", g = as.character(ptc_enh), off_m = M(w * base_OFF)), by = ptc_enh][, ptc_enh := NULL],
             pa[, .(cut = "credit gained (enh, not CL)", g = as.character(x), off_m = M(w * base_OFF)), by = .(x = ptc_enh & !ptc_cl)][, x := NULL],
             pa[, .(cut = "BHP state (NY, MN, OR)", g = as.character(bhp_state), off_m = M(w * base_OFF)), by = bhp_state][, bhp_state := NULL],
             pa[, .(cut = "unit", g = unit, off_m = M(w * base_OFF)), by = unit][, unit := NULL])
cat("\nB1b. Base-year outside-marketplace holders, one cut at a time (millions):\n"); print(B1b, digits = 3); out_csv(B1b, "B1b_off_margins")

doff <- function(nm) pa$w * (pa[[paste0(nm, "_OFF")]] - pa$base_OFF)
pa[, `:=`(d_off_hh = doff("hh"), d_off_perm = doff("perm"), d_off_temp = doff("temp"))]
B2 <- pa[, .(base_off_m = M(w * base_OFF), d_hh = M(d_off_hh), d_perm = M(d_off_perm), d_temp = M(d_off_temp)), by = obs][order(obs)]
cat("\nB2. Change in outside-marketplace coverage by observed base coverage (holders' outflow vs others' inflow; millions):\n"); print(B2, digits = 3); out_csv(B2, "B2_off_by_obs")
B3 <- pa[, .(base_off_m = M(w * base_OFF), d_hh = M(d_off_hh), d_perm = M(d_off_perm), d_temp = M(d_off_temp)),
         by = .(holder = obs == "OFF", fband, credit_gained = ptc_enh & !ptc_cl)][order(holder, fband, credit_gained)]
cat("\nB3. Change in outside-marketplace coverage by holder status, annual FPL band and whether the unit gains a credit (millions):\n"); print(B3, digits = 3); out_csv(B3, "B3_off_by_income")

# Holders who gain a credit: credit size, probabilities, shifters, and the utility gap.
hs <- which(d$obs == "OFF" & ptc_enh_s > 0 & !(ptc_cl_s > 0))
sh <- cm_shift_matrix(d, S$cal$cells, S$cal$delta, S$cal$tau)
Vb <- cm_base_utility(d, prm, b$sp, S$mom) + sh
Ve <- cm_base_utility(d, prm, sc$hh$sp, S$mom) + sh
best <- function(V, cols, i) apply(V[i, cols, drop = FALSE], 1, max)
B4 <- data.table(holders_m = M(d$wgt[hs]), mean_credit_enh = weighted.mean(ptc_enh_s[hs], d$wgt[hs]),
                 mean_fpl = weighted.mean(d$fpl[hs], d$wgt[hs]), mean_age = weighted.mean(d$A_AGE[hs], d$wgt[hs]),
                 p_off_base = weighted.mean(rowSums(b$sP[hs, c("oB", "oS", "oG")]), d$wgt[hs]),
                 p_off_hh = weighted.mean(rowSums(sc$hh$sP[hs, c("oB", "oS", "oG")]), d$wgt[hs]),
                 p_mkt_base = weighted.mean(rowSums(b$sP[hs, c("mB", "mS", "mG")]), d$wgt[hs]),
                 p_mkt_hh = weighted.mean(rowSums(sc$hh$sP[hs, c("mB", "mS", "mG")]), d$wgt[hs]),
                 shifter_off_minus_mkt = weighted.mean(sh[hs, "oS"] - sh[hs, "mS"], d$wgt[hs]),
                 gap_base_mkt_minus_off = weighted.mean(best(Vb, c("mB", "mS", "mG"), hs) - best(Vb, c("oB", "oS", "oG"), hs), d$wgt[hs]),
                 gap_enh_mkt_minus_off = weighted.mean(best(Ve, c("mB", "mS", "mG"), hs) - best(Ve, c("oB", "oS", "oG"), hs), d$wgt[hs]))
cat("\nB4. Singles holding outside coverage who gain a credit under enhanced credits (dollars; household-only scenario):\n"); print(B4, digits = 4); out_csv(B4, "B4_single_holders_gain")
# Shifter cells: outside vs marketplace by income band (singles; dollars).
shc <- rbindlist(lapply(c("MKT", "OFF"), function(g) data.table(group = g, cell = names(S$cal$delta[[g]]), shifter = unname(S$cal$delta[[g]]))))
cat("Singles' shifters (dollars), marketplace vs outside, by cell:\n"); print(dcast(shc, cell ~ group, value.var = "shifter"), digits = 5)
cat(sprintf("Tier offsets (shared by marketplace and outside): B %.0f, S %.0f, G %.0f\n", S$cal$tau[["B"]], S$cal$tau[["S"]], S$cal$tau[["G"]]))
fshc <- rbindlist(lapply(c("MKT", "OFF", "MCD"), function(g) data.table(group = g, cell = names(F$cal$delta[[g]]), shifter = unname(F$cal$delta[[g]]))))
cat("Family member shifters (dollars per member), marketplace vs outside vs Medicaid, by cell:\n"); print(dcast(fshc, cell ~ group, value.var = "shifter"), digits = 5)
out_csv(rbind(cbind(unit = "single", shc), cbind(unit = "family", fshc)), "B5_shifters")

# =============================================================================
# Part C. Counterfactuals at the solved premiums (no re-solve, no refit)
# =============================================================================
cf_row <- function(label, scen, e) {
  x <- ptype(e) - P$base
  data.table(counterfactual = label, scenario = scen, insured = -M(pa$w * x[, "UN"]), marketplace = M(pa$w * x[, "MKT"]),
             medicaid = M(pa$w * x[, "MCD"]), outside = M(pa$w * x[, "OFF"]), employer = M(pa$w * x[, "ESI"]))
}
eval_offers_at <- function(e, dv) eval_both_offers(S, F, prm, sch$enhanced, fac_of(e), V0, dv)
dv_of <- function(hdx) eo_drop_vectors(hdx, S, F)
C <- list()
for (nm in names(sc)) C[[length(C) + 1]] <- cf_row("model (solved)", nm, sc[[nm]])

# M1: uniform drops with the same offer-driven employer loss.
for (nm in c("perm", "temp")) {
  e <- sc[[nm]]; tgt <- A3t[scenario == nm, d_esi_offer]
  nod <- eval_both(S, F, prm, sch$enhanced, fac_of(e)); pn <- ptype(nod)
  esi_at <- function(u) { hx <- copy(e$holders); hx[, d := u]; pe <- ptype(eval_offers_at(e, dv_of(hx))); list(esi = M(pa$w * (pe[, "ESI"] - pn[, "ESI"])), pe = pe) }
  u1 <- sum(e$holders$wgt * e$holders$d) / sum(e$holders$wgt)
  r1 <- esi_at(u1); u2 <- u1 * tgt / r1$esi; r2 <- esi_at(u2)
  x <- r2$pe - P$base
  C[[length(C) + 1]] <- data.table(counterfactual = sprintf("M1 uniform drops (rate %.3f)", u2), scenario = nm, insured = -M(pa$w * x[, "UN"]),
                                   marketplace = M(pa$w * x[, "MKT"]), medicaid = M(pa$w * x[, "MCD"]), outside = M(pa$w * x[, "OFF"]), employer = M(pa$w * x[, "ESI"]))
  tic(sprintf("M1 %s done (uniform rate %.3f; offer-driven ESI %.2fM vs target %.2fM)", nm, u2, r2$esi, tgt))
}

# M2: coworker cells without the wage band (size x industry x state group), CBO-style mixed-wage firms.
H2 <- copy(H)
wk <- p[A_AGE >= 19 & A_AGE <= 64 & WSAL_VAL > 0]
wk[, `:=`(size = eo_size(NOEMP), ind = A_MJIND, sgrp = eo_sgrp(GESTFIPS), offer = NOW_OWNGRP == 1 | ESICOULD == 1)]
H2[, `:=`(cell = NA_character_, P0 = NA_real_)]
for (lv in list(c("size", "ind", "sgrp"), c("size", "sgrp"), c("size"))) {
  nh <- H2[, .N, by = lv]; nw <- wk[, .(n_w = .N, P0c = sum(wgt * offer) / sum(wgt)), by = lv]
  cand <- merge(H2[is.na(cell), c("src", "row", lv), with = FALSE], merge(nh, nw, by = lv, all.x = TRUE), by = lv, all.x = TRUE)
  ok <- cand[N >= prm$offer_min_cell_n & !is.na(n_w) & n_w >= prm$offer_min_cell_n]
  ok[, cellv := do.call(paste, c(.SD, sep = "|")), .SDcols = lv]
  H2[ok, on = .(src, row), `:=`(cell = i.cellv, P0 = i.P0c)]
}
H2[is.na(cell), `:=`(cell = "all", P0 = wk[, sum(wgt * offer) / sum(wgt)])]
H2[, P0 := pmin(pmax(P0, 0.02), 0.98)]
cat(sprintf("\nM2 cells: %d (wage-band cells: %d)\n", uniqueN(H2$cell), uniqueN(H$cell)))
for (nm in c("perm", "temp")) {
  kap <- if (nm == "perm") prm$offer_kappa else prm$offer_kappa_temp
  e2 <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, kap, V0 = V0, h = H2, base = b)
  C[[length(C) + 1]] <- cf_row(sprintf("M2 no wage band, same kappa %.3g (benchmark %+.2f%%)", kap, 100 * (e2$phi - 1)), nm, e2)
  # Rescale kappa so the employer change matches the model's (one secant step from kappa).
  esi_m <- C[[which(sapply(C, function(z) z$counterfactual == "model (solved)" & z$scenario == nm))]]$employer
  esi_2 <- tail(C, 1)[[1]]$employer
  esi_hh <- C[[which(sapply(C, function(z) z$counterfactual == "model (solved)" & z$scenario == "hh"))]]$employer
  kap2 <- kap * (esi_m - esi_hh) / (esi_2 - esi_hh)
  e3 <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, kap2, V0 = V0, h = H2, base = b)
  C[[length(C) + 1]] <- cf_row(sprintf("M2 no wage band, kappa %.3g (benchmark %+.2f%%)", kap2, 100 * (e3$phi - 1)), nm, e3)
  tic(sprintf("M2 %s done", nm))
}

# M3: arithmetic bound for held-constant Medicaid-eligible employer enrollees.
drop_rate_perm <- sum(sc$perm$holders$wgt * sc$perm$holders$d) / sum(sc$perm$holders$wgt)
drop_rate_temp <- sum(sc$temp$holders$wgt * sc$temp$holders$d) / sum(sc$temp$holders$wgt)
hc_pub <- sum(expo[group == "held constant, employer", pub_m])
# Take-up: the model's Medicaid probability among public-eligible people whose family lost its offer
# (offer-drop channel per exposed person, A3) relative to the public-eligible people in dropped offers.
mcd_from_drops <- A3t[scenario == "perm", d_mcd_offer]
pub_in_dropped <- sum(A5b$pub_members_in_dropped_m)
takeup <- mcd_from_drops / pub_in_dropped
M3 <- data.table(held_constant_pub_esi_m = hc_pub, drop_rate_perm = drop_rate_perm, drop_rate_temp = drop_rate_temp,
                 medicaid_takeup_after_drop = takeup,
                 bound_perm_m = hc_pub * drop_rate_perm * takeup, bound_temp_m = hc_pub * drop_rate_temp * takeup,
                 bound_perm_full_takeup_m = hc_pub * drop_rate_perm)
cat("\nM3. Held-constant Medicaid-eligible employer enrollees (arithmetic, millions):\n"); print(M3, digits = 3); out_csv(M3, "M3_held_constant_bound")

# O1-O4: outside-marketplace counterfactuals.
for (nm in names(sc)) {
  e <- sc[[nm]]; fe <- fac_of(e)
  run_cf <- function(label) {
    ee <- if (nm == "hh") eval_both(S, F, prm, sch$enhanced, fe) else eval_offers_at(e, dv_of(e$holders))
    C[[length(C) + 1]] <<- cf_row(label, nm, ee)
  }
  HOOK$off_factor <- c(B = 1, S = 1, G = 1); run_cf("O1 outside premiums held at base")
  HOOK$off_factor <- if (!is.null(e$phi_std)) c(B = e$phi_std, S = e$phi_std, G = e$phi_std) else NULL
  run_cf(sprintf("O2 outside silver at the index rate (%+.2f%% vs silver %+.2f%%)", 100 * ((if (is.null(e$phi_std)) e$phi else e$phi_std) - 1), 100 * (e$phi - 1)))
  HOOK$off_factor <- NULL
  HOOK$dominance <- "all"; run_cf("O3 dominance: outside unavailable with a credit")
  HOOK$dominance <- "new"; run_cf("O4 dominance: newly credit-eligible only")
  HOOK$dominance <- NULL
  tic(sprintf("O1-O4 %s done", nm))
}
# Combination: dominance for the newly eligible plus outside premiums held at base.
for (nm in names(sc)) {
  e <- sc[[nm]]
  HOOK$off_factor <- c(B = 1, S = 1, G = 1); HOOK$dominance <- "new"
  ee <- if (nm == "hh") eval_both(S, F, prm, sch$enhanced, fac_of(e)) else eval_offers_at(e, dv_of(e$holders))
  C[[length(C) + 1]] <- cf_row("O1 + O4 combined", nm, ee)
  HOOK$off_factor <- NULL; HOOK$dominance <- NULL
}

# M4: singles' credit eligibility excludes everyone flagged Medicaid/CHIP-eligible (medicaid_chip_elig_hisim,
# which adds Medicaid reporters to the rules-eligible), as families' does (members with pub = TRUE are never
# on a marketplace plan). The frozen code tests only medicaid_chip_elig_rules for singles, so single Medicaid
# reporters who are ineligible on the rules can leave Medicaid for credits. Singles are rebuilt and
# recalibrated (shifters only; beta, theta, kappa unchanged), then the three scenarios are re-solved.
sel <- d$elig_mcd & d$ptc_base_elig
M4a <- data.table(obs = d$obs, rules = d$medicaid_chip_elig_rules == TRUE, reporter = d$ptc_reporter == TRUE, w = d$wgt)[sel, .(singles_m = M(w)), by = .(obs, rules, reporter)][order(-singles_m)]
cat("\nM4. Singles flagged Medicaid-eligible who are credit-eligible in the frozen code, by observed coverage (millions):\n"); print(M4a, digits = 3); out_csv(M4a, "M4_singles_overlap")
build_singles_orig <- build_singles; eo_singles_no_offer_orig <- eo_singles_no_offer
build_singles <- function(p, prm) { sg <- build_singles_orig(p, prm); sg$d[, ptc_base_elig := ptc_base_elig & !elig_mcd]; sg }
eo_singles_no_offer <- function(d, prm) { d0 <- eo_singles_no_offer_orig(d, prm); d0[, ptc_base_elig := ptc_base_elig & !elig_mcd]; d0 }
S4 <- setup_singles(p, prm, sch$current_law_2026, plans)
stopifnot(identical(S4$d$pid, S$d$pid))
b4 <- eval_both(S4, F, prm, sch$current_law_2026, 1)
H4 <- eo_holders(p, S4, F, prm); V04 <- eo_setup(S4, F, prm)
sc4 <- list(hh = solve_premiums(S4, F, prm, sch$enhanced, b4$R, verbose = FALSE, base = b4),
            perm = eo_scenario(S4, F, prm, sch$current_law_2026, sch$enhanced, b4$R, prm$offer_kappa, V0 = V04, h = H4, base = b4),
            temp = eo_scenario(S4, F, prm, sch$current_law_2026, sch$enhanced, b4$R, prm$offer_kappa_temp, V0 = V04, h = H4, base = b4))
pb4 <- ptype(b4)
for (nm in names(sc4)) {
  x <- ptype(sc4[[nm]]) - pb4
  C[[length(C) + 1]] <- data.table(counterfactual = sprintf("M4 singles: no credit if Medicaid-flagged (R0 %.4f, benchmark %+.2f%%)", b4$R, 100 * (sc4[[nm]]$phi - 1)),
                                   scenario = nm, insured = -M(pa$w * x[, "UN"]), marketplace = M(pa$w * x[, "MKT"]), medicaid = M(pa$w * x[, "MCD"]),
                                   outside = M(pa$w * x[, "OFF"]), employer = M(pa$w * x[, "ESI"]))
  cat(sprintf("M4 %s: Medicaid change singles %+.3fM, families %+.3fM\n", nm, M(pa$w[pa$unit == "single"] * x[pa$unit == "single", "MCD"]),
              M(pa$w[pa$unit == "family"] * x[pa$unit == "family", "MCD"])))
}
build_singles <- build_singles_orig; eo_singles_no_offer <- eo_singles_no_offer_orig
tic("M4 done")
CF <- rbindlist(C)
cat("\nC. Counterfactuals at the solved premiums (changes vs current-law base, millions). CBO 60437 (perm): +3.4 / +6.9 / +0.5 / -0.5 / -3.5; S.3385 (temp): +4.0 / +6.2 / +0.4 / -0.5 / -2.1\n")
print(CF[order(scenario)], digits = 3); out_csv(CF, "C_counterfactuals")
tic("done")
