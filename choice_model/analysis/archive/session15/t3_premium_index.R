# =============================================================================
# t3_premium_index.R  (session 15, task 3b)
# CBO 61734, "Modify the Premium Adjustment Methodology": nullifying the June
# 2025 rule (premium measure NHEA private premiums ex-Medigap, +67% 2013-2025,
# instead of employer premiums, +60%) raises deficits $14.4B over FY2026-2035
# and insurance coverage by 0.2M in 2035.
#
# The statutory indexing, checked against CMS guidance (see report):
#   premium adjustment percentage (PAP) 2026: 1.6726771319 under the June 2025
#   rule (final), 1.6002042901 under the employer-premium method (CMS Oct 2024
#   guidance; 60.0% growth 2013-2025). Applicable percentages and the employer
#   affordability threshold are scaled by (PAP / income growth), so they move
#   one-for-one with PAP at fixed income growth: factor f_a = 1.6002/1.6727.
#   MOOP = floor(6350 x PAP / 50) x 50: $10,600 (rule) vs $10,150.
# Scenario ("nullified"): applicable percentages, below-133% flat rate and the
# affordability threshold x f_a. Variant B also scales the nongroup plan MOOPs
# by 10150/10600 (stylized; real-plan median MOOPs are mostly below the cap,
# so B overstates the cost-sharing channel). Baseline = enacted rule (2026
# current law, observed). Shifters are the base year's; nothing is refit.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t3_premium_index.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
prog <- file.path(root, "choice_model/output/s15_t3_index_progress.txt")
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = prog, append = TRUE) }
cat("", file = prog)

PAP_rule <- 1.6726771319; PAP_old <- 1.6002042901
f_a <- PAP_old / PAP_rule
moop <- function(pap) floor(6350 * pap / 50) * 50
f_m <- moop(PAP_old) / moop(PAP_rule)
say("f_a %.5f (applicable pct, affordability); MOOP %d -> %d, f_m %.5f", f_a, moop(PAP_rule), moop(PAP_old), f_m)

prm <- cm_params_from_env(); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
say("setup base: singles, families")
S <- setup_singles(p, prm, cl, plans)
F <- setup_families(p, prm, cl, plans)
b <- eval_both(S, F, prm, cl, 1)
say("base R0 %.4f", b$R)
h <- eo_holders(p, S, F, prm)
kap <- prm$offer_kappa

grp <- c("UN", "MKT", "OFF", "MCD", "ESI")
tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
comp <- function(x) sapply(grp, function(g) tot(x, g))   # enrollment is already in millions (cm_enrollment)

# Scenario objects: rebuild singles and families under prm2 (affordability) and plans2 (MOOP),
# keep the base shifters, as proj_build() does.
make_world <- function(prm2) {
  plans2 <- build_plan_designs(p, prm2)
  sg <- build_singles(p, prm2); d <- sg$d
  if (!identical(d$pid, S$d$pid)) stop("Singles rows differ.", call. = FALSE)
  S2 <- modifyList(S, list(sg = sg, d = d, mom = cm_oop_moments(d, sg$P, sg$S, plans2, prm2)))
  fam <- build_families(p, prm2)
  if (!identical(fam$mem$pid, F$fam$mem$pid)) stop("Family members differ.", call. = FALSE)
  F2 <- modifyList(F, list(fam = fam, mom = fm_all_moments(fam, plans2, prm2), tc = fm_type_counts(fam), ca = fm_claims_all(fam, plans2, prm2)))
  chg_s <- sum(S$d$wgt * (d$ptc_base_elig != S$d$ptc_base_elig)) / 1e6
  chg_f <- sum(F$fam$hiu$W * (fam$hiu$ptc_base_elig != F$fam$hiu$ptc_base_elig)) / 1e6
  say("units whose credit-eligibility flag changes: singles %.3fM, family HIU-weights %.3fM", chg_s, chg_f)
  list(S = S2, F = F2, prm = prm2)
}

eo_scen_two <- function(Sb, Fb, Ss, Fs, prm_b, prm_s, sched_b, sched_s, R0, kappa, h, base, passes = 2) {
  Vb <- eo_setup(Sb, Fb, prm_b); Vs <- eo_setup(Ss, Fs, prm_s)
  w_base <- eo_wtp(Sb, Fb, Vb, prm_b, sched_b, 1)
  wb <- c(w_base$s[h[src == "s", row]], w_base$f1[h[src == "f1", row]], w_base$f2[h[src == "f2", row]])
  ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
  phi <- 1; hist <- list()
  for (pass in seq_len(passes)) {
    w_s <- eo_wtp(Ss, Fs, Vs, prm_s, sched_s, phi)
    ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
    dW <- numeric(nrow(h)); dW[ord] <- ws - wb
    hd <- eo_drop_probs(h, dW, kappa); dv <- eo_drop_vectors(hd, Ss, Fs)
    ef <- function(S, F, prm, sched, phi) eval_both_offers(Ss, Fs, prm_s, sched, phi, Vs, dv)
    lp <- solve_premiums(Ss, Fs, prm_s, sched_s, R0, verbose = FALSE, eval_fun = ef, base = base)
    hist[[pass]] <- data.table(pass = pass, offers_lost_m = sum(hd$wgt * hd$d) / 1e6, holders_m = sum(hd$wgt) / 1e6, phi = lp$phi)
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  lp$passes <- rbindlist(hist); lp
}

cl2 <- cl; cl2$pct <- cl$pct * f_a; cl2$below_pct <- cl$below_pct * f_a

# Full premium tax credit outlay (billions, annual, 2026 dollars): singles' marketplace choices plus
# families' marketplace alternatives INCLUDING the "worker on self-only ESI, rest on the marketplace"
# alternatives SM1/SM2 (proj_ptc() leaves those out; they are the main channel of the family glitch).
# Credit of an alternative = gross premium at the solved tier factor minus the net price the model
# charges (net of the worker's self-only contribution for SMk). Dropped-offer states under the offer
# response are not separately credited (flagged).
ptc_total <- function(S, F, e, fac) {
  mk <- c(B = "mB", S = "mS", G = "mG")
  s <- sum(S$d$wgt * rowSums(sapply(names(mk), function(t) e$sP[, mk[[t]]] * pmin(e$sp$ptc, e$sp$gross[, t]))))
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod; fv <- tier_factor(fac); fp <- e$fp
  cr <- function(alt, tier, net) pmax(fp$gross1[, alt] * fv[[tier]] - net, 0)
  f <- 0
  for (t in c("B", "S", "G")) f <- f + sum(fw * e$fP[, paste0("m", t)] * cr(paste0("m", t), t, fp$C[, paste0("m", t)]))
  for (k in 1:2) for (t in c("B", "S", "G")) {
    a <- paste0("SM", k, t)
    f <- f + sum(fw * e$fP[, a] * cr(a, t, fp$C[, a] - fp$C[, paste0("S", k)]))
  }
  (s + f) / 1e9
}

rows <- list()
add <- function(variant, path, scen_e, Ss, Fs) {
  d <- comp(scen_e) - comp(b)
  ob <- ptc_total(S, F, b, 1)
  os <- ptc_total(Ss, Fs, scen_e, if (is.null(scen_e$factors)) 1 else scen_e$factors)
  r <- data.table(variant = variant, path = path, insured = -d[["UN"]], marketplace = d[["MKT"]], outside = d[["OFF"]],
                  medicaid_chip = d[["MCD"]], employer = d[["ESI"]], benchmark_pct = 100 * ((if (is.null(scen_e$phi)) 1 else scen_e$phi) - 1),
                  ptc_outlay_base_B = ob, ptc_outlay_scen_B = os, ptc_outlay_change_B = os - ob)
  rows[[length(rows) + 1]] <<- r
  print(r, digits = 3)
}

variants <- list(A_schedule_affordability = prm, B_plus_moop = modifyList(prm, list(tier_moop = prm$tier_moop * f_m)))
variants$A_schedule_affordability$affordability_pct <- prm$affordability_pct * f_a
variants$B_plus_moop$affordability_pct <- prm$affordability_pct * f_a
for (v in names(variants)) {
  say("=== variant %s", v)
  w <- make_world(variants[[v]])
  e_static <- eval_both(w$S, w$F, w$prm, cl2, 1)
  add(v, "static (phi=1)", e_static, w$S, w$F)
  e_hh <- solve_premiums(w$S, w$F, w$prm, cl2, b$R, verbose = FALSE, base = b)
  add(v, "household-only", e_hh, w$S, w$F)
  say("offers (kappa %.3e)", kap)
  e_of <- eo_scen_two(S, F, w$S, w$F, prm, w$prm, cl, cl2, b$R, kap, h, b)
  add(v, "with permanent offer response", e_of, w$S, w$F)
  rows[[length(rows)]][, offers_lost_m := e_of$passes[.N, offers_lost_m]]
  rm(w, e_static, e_hh, e_of); gc(verbose = FALSE)
}
res <- rbindlist(rows, fill = TRUE)

# Ten-year scaling: annual 2026 outlay change x sum of premium growth H_t, 2026-2035 (CBO premium
# growth model index; ignores enrollment growth and income drift: flagged).
Hsum <- tryCatch({ ix <- proj_indices(root); ix[year %in% 2026:2035, sum(H)] }, error = function(e) { say("proj_indices failed: %s", conditionMessage(e)); NA_real_ })
res[, `:=`(ten_year_B_Hscaled = ptc_outlay_change_B * Hsum, ten_year_B_flat = ptc_outlay_change_B * 10, H_sum_2026_2035 = Hsum)]
cbo <- data.table(variant = "CBO 61734", path = "CBO", insured = 0.2, ten_year_B_Hscaled = 14.4, ten_year_B_flat = 14.4)
res <- rbind(res, cbo, fill = TRUE)
fwrite(res, file.path(root, sprintf("choice_model/output/s15_t3_premium_index_%s.csv", stamp)))
say("done; wrote s15_t3_premium_index_%s.csv", stamp)
print(res, digits = 3)
