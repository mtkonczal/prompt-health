# =============================================================================
# t3_family_glitch.R  (session 15, task 3a; t8c copy: modes via T8C_MODES, reverse via T8C_REVERSE=1, segment fit table; run with HISIM_FAM_SEGMENT=1 to test the segment calibration)
# Mirror image of CBO 58313 (July 2022) Table 4: finalizing the proposed
# "family glitch" fix raises nongroup enrollment +0.9M, lowers employer -0.6M,
# uninsured -0.4M, Medicaid/CHIP +0.1M; deficit +$33.6B over 2022-2032
# (outlays +$43.7B, revenues +$10.1B; annual outlays about $4.3-5.6B in
# FY2023-2032, Table 4).
#
# Design. The replica's current law includes the fix. The BASELINE here is the
# pre-2023 glitch rule (HISIM_FAMILY_GLITCH, R/07_family_data.R), calibrated to
# the same observed 2026 coverage (shifters re-fit under the glitch rule); the
# POLICY is the fix (eligibility recomputed under the current-law rule, same
# shifters). This is the effect of the fix, as CBO scores it. Two glitch
# readings: mode 1 (reporters of subsidized coverage keep the credit) and
# mode 2 (the firewall also binds reporters).
#   household-only: premium loop only.
#   offers: permanent offer response (kappa), WTP of each holder at the glitch
#     baseline vs the fix (custom loop below: R/11 eo_scenario() assumes one F).
# Sensitivity (household-only): shifters calibrated under the FIX and the
# glitch re-imposed (the reverse direction).
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t3_family_glitch.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
prog <- file.path(root, "choice_model/output/s15_t8c_glitch_progress.txt")
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = prog, append = TRUE) }
cat("", file = prog)

prm <- cm_params_from_env(); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
if (prm$family_glitch != "0") stop("Run with HISIM_FAMILY_GLITCH unset (the script sets the modes itself).")
p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
say("setup singles (unaffected by the glitch)")
S <- setup_singles(p, prm, cl, plans)
say("setup families, fix (current law)")
F_fix <- setup_families(p, prm, cl, plans)
b_fix <- eval_both(S, F_fix, prm, cl, 1)
say("fix-calibrated base R0 %.4f", b_fix$R)
h <- eo_holders(p, S, F_fix, prm)
kap <- prm$offer_kappa

grp <- c("UN", "MKT", "OFF", "MCD", "ESI")
tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
comp <- function(x) sapply(grp, function(g) tot(x, g))   # enrollment is already in millions (cm_enrollment)
ptc_b <- function(S, F, e, fac) ptc_total(S, F, e, fac)

# Variant of F with eligibility recomputed under prm_x (same shifters and alternatives).
f_variant <- function(F, prm_x) {
  f <- F
  f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem)
  fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x)
  f
}

# Offer-response scenario between two worlds that differ in family eligibility.
eo_scen_two <- function(S, Fb, Fs, prm_b, prm_s, sched, R0, kappa, h, base, passes = 2) {
  Vb <- eo_setup(S, Fb, prm_b); Vs <- eo_setup(S, Fs, prm_s)
  w_base <- eo_wtp(S, Fb, Vb, prm_b, sched, 1)
  wb <- c(w_base$s[h[src == "s", row]], w_base$f1[h[src == "f1", row]], w_base$f2[h[src == "f2", row]])
  ord <- c(which(h$src == "s"), which(h$src == "f1"), which(h$src == "f2"))
  phi <- 1; hist <- list()
  for (pass in seq_len(passes)) {
    w_s <- eo_wtp(S, Fs, Vs, prm_s, sched, phi)
    ws <- c(w_s$s[h[src == "s", row]], w_s$f1[h[src == "f1", row]], w_s$f2[h[src == "f2", row]])
    dW <- numeric(nrow(h)); dW[ord] <- ws - wb
    hd <- eo_drop_probs(h, dW, kappa); dv <- eo_drop_vectors(hd, S, Fs)
    ef <- function(S, F, prm, sched, phi) eval_both_offers(S, Fs, prm_s, sched, phi, Vs, dv)
    lp <- solve_premiums(S, Fs, prm_s, sched, R0, verbose = FALSE, eval_fun = ef, base = base)
    hist[[pass]] <- data.table(pass = pass, offers_lost_m = sum(hd$wgt * hd$d) / 1e6, holders_m = sum(hd$wgt) / 1e6, phi = lp$phi)
    phi <- if (!is.null(lp$factors)) lp$factors else lp$phi
  }
  lp$passes <- rbindlist(hist); lp
}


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
add <- function(mode, path, base_e, scen_e, Fb, Fs, extra = list()) {
  d <- comp(scen_e) - comp(base_e)
  fb <- if (is.null(base_e$factors)) 1 else base_e$factors
  ob <- ptc_b(S, Fb, base_e, fb); os <- ptc_b(S, Fs, scen_e, if (is.null(scen_e$factors)) 1 else scen_e$factors)
  r <- data.table(mode = mode, path = path, uninsured = d[["UN"]], nongroup = d[["MKT"]] + d[["OFF"]], marketplace = d[["MKT"]],
                  outside = d[["OFF"]], medicaid_chip = d[["MCD"]], employer = d[["ESI"]],
                  benchmark_pct = 100 * ((if (is.null(scen_e$phi)) 1 else scen_e$phi) - 1),
                  ptc_outlay_base_B = ob, ptc_outlay_scen_B = os, ptc_outlay_change_B = os - ob)
  for (n in names(extra)) r[[n]] <- extra[[n]]
  rows[[length(rows) + 1]] <<- r
  print(r, digits = 3)
}

for (mode in strsplit(Sys.getenv("T8C_MODES", "1"), ",")[[1]]) {
  say("=== glitch mode %s: calibrate the glitch baseline", mode)
  prm_g <- prm; prm_g$family_glitch <- mode
  F_g <- setup_families(p, prm_g, cl, plans)
  b_g <- eval_both(S, F_g, prm_g, cl, 1)
  say("glitch baseline R0 %.4f (fix %.4f)", b_g$R, b_fix$R)
  # People whose credit eligibility the fix changes (persons, M)
  F_f <- f_variant(F_g, prm)                      # fix rule on the glitch-calibrated objects
  de <- sum(F_f$fam$mem$wgt * (F_f$fam$mem$ptc_elig_m & !F_g$fam$mem$ptc_elig_m)) / 1e6
  say("mode %s: persons newly credit-eligible under the fix %.2fM; persons eligible glitch %.2fM, fix %.2fM", mode, de,
      sum(F_g$fam$mem$wgt * F_g$fam$mem$ptc_elig_m) / 1e6, sum(F_f$fam$mem$wgt * F_f$fam$mem$ptc_elig_m) / 1e6)
  # static (no premium response) and household-only with the premium loop
  e_static <- eval_both(S, F_f, prm, cl, 1)
  add(mode, "static (phi=1)", b_g, e_static, F_g, F_f, list(newly_eligible_m = de))
  { # segment fit: predicted vs observed coverage among newly eligible persons (baseline and scenario)
    mem <- F_f$fam$mem; ne <- mem$ptc_elig_m & !F_g$fam$mem$ptc_elig_m
    ty <- function(F, fP, t) { v <- numeric(nrow(F$fam$mem)); for (a in fm_alts) v <- v + fP[F$fam$mem$h, a] * (fm_member_type(a, fm_member_cover(F$fam$mem, a)) == t); v }
    segt <- rbindlist(lapply(fm_types, function(t) data.table(type = t, observed = sum(mem$wgt[ne & mem$obs_type == t]) / 1e6,
              base_pred = sum(mem$wgt[ne] * ty(F_g, b_g$fP, t)[ne]) / 1e6, scen_pred = sum(mem$wgt[ne] * ty(F_f, e_static$fP, t)[ne]) / 1e6)))
    cat("segment fit, newly eligible persons (M):\n"); print(segt, digits = 3)
    fwrite(segt, file.path(root, sprintf("choice_model/output/s15_t8c_seg_fit_mode%s_%s.csv", mode, stamp)))
  }
  say("household-only premium loop")
  e_hh <- solve_premiums(S, F_f, prm, cl, b_g$R, verbose = FALSE, base = b_g)
  add(mode, "household-only", b_g, e_hh, F_g, F_f, list(newly_eligible_m = de))
  say("offers (kappa %.3e)", kap)
  e_of <- eo_scen_two(S, F_g, F_f, prm_g, prm, cl, b_g$R, kap, h, b_g)
  add(mode, "with permanent offer response", b_g, e_of, F_g, F_f, list(newly_eligible_m = de, offers_lost_m = e_of$passes[.N, offers_lost_m]))
  if (Sys.getenv("T8C_REVERSE", "0") == "1") {
  # Sensitivity: reverse direction, shifters calibrated under the fix, glitch re-imposed.
  F_gr <- f_variant(F_fix, prm_g)
  e_r <- solve_premiums(S, F_gr, prm, cl, b_fix$R, verbose = FALSE, base = b_fix)
  r <- comp(e_r) - comp(b_fix)
  rows[[length(rows) + 1]] <- data.table(mode = mode, path = "reverse: glitch re-imposed on fix-calibrated base (household-only; sign flipped to read as the fix)",
                                         uninsured = -r[["UN"]], nongroup = -(r[["MKT"]] + r[["OFF"]]), marketplace = -r[["MKT"]], outside = -r[["OFF"]],
                                         medicaid_chip = -r[["MCD"]], employer = -r[["ESI"]], benchmark_pct = NA_real_,
                                         ptc_outlay_base_B = NA_real_, ptc_outlay_scen_B = NA_real_,
                                         ptc_outlay_change_B = -(ptc_b(S, F_gr, e_r, e_r$factors) - ptc_b(S, F_fix, b_fix, 1)), newly_eligible_m = NA_real_)
  print(rows[[length(rows)]], digits = 3)
  }
  rm(F_g, F_f, b_g, e_static, e_hh, e_of); gc(verbose = FALSE)
}
res <- rbindlist(rows, fill = TRUE)
cbo <- data.table(mode = "CBO 58313 (avg 2023-2032; outlays +$43.7B/11 FY)", path = "CBO", uninsured = -0.4, nongroup = 0.9, employer = -0.6, medicaid_chip = 0.1,
                  ptc_outlay_change_B = 43.708 / 11)
res <- rbind(res, cbo, fill = TRUE)
fwrite(res, file.path(root, sprintf("choice_model/output/s15_t8c_family_glitch_%s.csv", stamp)))
say("done; wrote s15_t8c_family_glitch_%s.csv", stamp)
print(res, digits = 3)
