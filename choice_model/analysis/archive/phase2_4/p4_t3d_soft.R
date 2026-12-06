# =============================================================================
# p4_t3d_soft.R   (Phase 4 T3d SOFT scenario checks S1-S3; ANALYSIS ONLY; derived from choice_model/analysis/p3_pubchild_probs.R and p3_pubchild_tables.R /
# p3_dual_convention.R; thresholds are the ones declared in choice_model/output/p4_t3d_design.md, "v3 pre-registration", section 5, BEFORE any run).
# Soft because the CBO comparators were already read (D28). No refit. Report old next to new; surprises unsmoothed.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t3d_soft.R          # S1, S2: ONE families calibration per arm (4 arms, about 12 min)
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t3d_soft.R --s3     # also S3 (ePTC family gain): ONE EXTRA calibration (+ offers) per arm
# Arms (as p4_t3d_arms.R): OFF; g_dual only; covariate (option A); structural (option B). The segment arm is a fit check and is not run here.
# S1, S2: the 2023 family-glitch fix, families only, static, Session 14 config, families calibrated under glitch mode 1 (exactly p3_pubchild_probs.R), model count (D = ESI).
#   S1 = share of the family Medicaid gain from flows OUT of ECD1/ECD2 (diag: 89.4%, p3_pubchild_diag.md:15,26,98).  S2 = the model-count Medicaid change (diag: +0.471M; CBO 58313 +0.1M).
# S3 = the same share for the enhanced-credit scenario perm_offers (p3_dual_convention.R: families calibrated under current law with the Session 14 glitch mode, offers
#   machinery as run_projection.R); OFF value about 80% (PROGRESS_PLAN D36r; p3_dual_convention.md:39 lists ECD1/ECD2 +0.4316M, 82.6%).
# Writes choice_model/output/p4_t3d_soft_<date>.rds (never overwrites an undated name).
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
do_s3 <- "--s3" %in% commandArgs(trailingOnly = TRUE)
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R")); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026; enh <- sch$enhanced
stopifnot(identical(prm$family_glitch, "0"), isFALSE(prm$fam_ecd_shifter))
p <- readRDS(cm_base_file(root)); plans <- build_plan_designs(p, prm)
arms <- list(arm0_off = list(), arm1_gdual = list(fam_ecd_shifter = TRUE),
             arm3_covariate_A = list(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate"),
             arm4_structural_B = list(fam_ecd_shifter = TRUE, fam_ecd_dtype = "mcd"),
             arm5_structural_Bprime = list(fam_ecd_shifter = TRUE, fam_ecd_dtype = "mcd", fam_ecd_newton = "consistent"))   # addendum 2
set_arm <- function(pr, a) { for (k in names(a)) pr[[k]] <- a[[k]]
  stopifnot(is.logical(pr$fam_ecd_shifter), pr$fam_ecd_epo %in% c("none", "segment", "covariate"), pr$fam_ecd_dtype %in% c("esi", "mcd"), pr$fam_ecd_cells %in% c("all", "band"), pr$fam_ecd_newton %in% c("as_reported", "consistent")); pr }

grp <- c(UN = "UN", PUB = "PUB", EF1 = "EF1/EF2", EF2 = "EF1/EF2", EPO1 = "EPO1/EPO2", EPO2 = "EPO1/EPO2", ECD1 = "ECD1/ECD2", ECD2 = "ECD1/ECD2",
         S1 = "S*", S2 = "S*", S12 = "S*", SPO1 = "SPO*", SPO2 = "SPO*", SPO12 = "SPO*", mB = "m*", mS = "m*", mG = "m*", oB = "o*", oS = "o*", oG = "o*",
         SM1B = "SM*", SM1S = "SM*", SM1G = "SM*", SM2B = "SM*", SM2S = "SM*", SM2G = "SM*")[fm_alts]
gl <- unique(grp)
flows <- function(dP, Wm) {            # pro rata flow allocation within HIU (p3_pubchild_tables.R / p3_dual_convention.R); by_src sums to sum(dP * Wm)
  neg <- pmax(-dP, 0); pos <- pmax(dP, 0); T <- rowSums(pos); T[T == 0] <- NA
  dest <- rowSums(pos * Wm) / T; dest[is.na(dest)] <- 0
  list(total = sum(dP * Wm), by_src = colSums(neg * (dest - Wm)))
}
ecd_share <- function(dP, Wm) { f <- flows(dP, Wm); list(total_M = f$total / 1e6, ecd_M = sum(f$by_src[c("ECD1", "ECD2")]) / 1e6, share = sum(f$by_src[c("ECD1", "ECD2")]) / f$total) }
Dweights <- function(fam) { Dw <- matrix(0, nrow(fam$hiu), length(fm_alts), dimnames = list(NULL, fm_alts))
  for (a in c("ECD1", "ECD2")) Dw[, a] <- c(rowsum(fam$mem$wgt * (fm_member_cover(fam$mem, a) == "D"), fam$mem$h, reorder = TRUE)); Dw }

# ---- S1, S2: family-glitch fix, one calibration per arm (as p3_pubchild_probs.R) -------------------------------------------------------
f_variant <- function(F, prm_x) { f <- F; f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem); fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x); f }
fam_eval <- function(F, prm_x) { fp <- fm_premiums(F$fam, prm_x, cl, factor = 1)
  fA <- fm_availability(F$fam, prm_x, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (isTRUE(prm_x$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  F$probs(fm_base_utility(F$fam, prm_x, fp, F$mom) + F$cal$shift, fA) }
stamp <- format(Sys.Date())
s12 <- lapply(names(arms), function(nm) tryCatch({      # each arm in tryCatch (addendum 2): a non-converging arm is reported, never tuned, and cannot kill the others
  say("S1/S2 arm %s: family calibration under glitch mode 1", nm)
  pa <- set_arm(prm, arms[[nm]]); pg <- pa; pg$family_glitch <- "1"
  Fg <- setup_families(p, pg, cl, plans); Ff <- f_variant(Fg, pa)
  Pb <- fam_eval(Fg, pa); Ps <- fam_eval(Ff, pa); dP <- Ps - Pb
  tcW <- Fg$tc$W; Dw <- Dweights(Fg$fam)
  m0 <- ecd_share(dP, tcW$MCD); m1 <- ecd_share(dP, tcW$MCD + Dw)
  hu <- Fg$fam$hiu; sel <- (hu$offer1 | hu$offer2) & hu$split_ok & hu$has_pubkid
  list(arm = nm, dMCD_M = m0$total_M, ecd_gain_M = m0$ecd_M, S1_share = m0$share, dMCD_D_as_MCD_M = m1$total_M,
       g_dual = if (is.null(Fg$cal$dual)) NA_real_ else Fg$cal$dual$g, g_epo = if (is.null(Fg$cal$dual$epo)) NA_real_ else Fg$cal$dual$epo$g,
       obs_on_ECD = sum(fm_alts[Fg$oa$idx] %in% c("ECD1", "ECD2")),
       P_ECD1_SC = sum(hu$W[sel] * Pb[sel, "ECD1"]) / sum(hu$W[sel]), P_EPO1_SC = sum(hu$W[sel] * Pb[sel, "EPO1"]) / sum(hu$W[sel]), P_EF1_SC = sum(hu$W[sel] * Pb[sel, "EF1"]) / sum(hu$W[sel]))
}, error = function(e) { say("S1/S2 arm %s FAILED: %s", nm, conditionMessage(e)); list(arm = nm, failed = conditionMessage(e)) })); names(s12) <- names(arms)
saveRDS(s12, sprintf("choice_model/output/p4_t3d_soft_s12_%s.rds", stamp))
oks <- function(l) Filter(function(a) is.null(a$failed), l)
T12 <- rbindlist(oks(s12))
for (nm in names(s12)) if (!is.null(s12[[nm]]$failed)) cat(sprintf("%s: DID NOT CONVERGE / FAILED (reported, not tuned): %s\n", nm, s12[[nm]]$failed))
cat("\n== S1 / S2 (family-glitch fix, families only, model count D = ESI) ==\n"); print(T12, digits = 4)
# reproduction check of the OFF arm against the committed diagnostic (same code path): +0.471M and 89.4%
off <- s12$arm0_off; if (!is.null(off$failed)) stop("OFF arm failed: ", off$failed, call. = FALSE)
if (abs(off$dMCD_M - 0.4712) > 0.01 || abs(off$S1_share - 0.894) > 0.01) stop(sprintf("OFF arm does NOT reproduce the diagnostic (dMCD %.4fM vs 0.4712M, ECD share %.3f vs 0.894): stop and investigate before reading any arm.", off$dMCD_M, off$S1_share), call. = FALSE)
say("OFF arm reproduces the diagnostic: dMCD %.4fM (0.4712M), ECD share %.1f%% (89.4%%)", off$dMCD_M, 100 * off$S1_share)
verdict <- function(x, lo, hi, lower_is_better = TRUE) if (x <= lo) "IMPROVES" else if (x >= hi) "NO EFFECT" else "PARTIAL"
cat("\n== Pre-registered thresholds (design v3 section 5) ==\n")
cat(sprintf("%-20s %-28s %-30s\n", "arm", "S1 share from ECD outflows", "S2 model-count Medicaid change (M)"))
for (nm in names(oks(s12))) { a <- s12[[nm]]
  cat(sprintf("%-20s %5.1f%% -> %-10s (<=60 improves, >=80 none)   %+.3f -> %-10s (<=0.30 improves, >=0.42 none; CBO +0.1)\n", nm, 100 * a$S1_share, verdict(100 * a$S1_share, 60, 80), a$dMCD_M, verdict(a$dMCD_M, 0.30, 0.42))) }
cat("Reading (design v3 and its addendum): judge D37a from ARM 4 ONLY, and only if B.1 and B.2 pass (p4_t3d_arms.R / test_ecd_shifter.R) AND S1 improves. S1/S2 for arms 1 and 3 are reported, not graded as closing. S2 points at a CBO number already seen (+0.1M): supportive, never decisive.\n")

# ---- S3 (optional): enhanced credit, perm_offers, one EXTRA calibration per arm (as p3_dual_convention.R) -------------------------------
s3 <- NULL
if (do_s3) {
  say("S3: singles (shared across arms)"); S <- setup_singles(p, prm, cl, plans)
  s3 <- lapply(names(arms), function(nm) tryCatch({
    say("S3 arm %s: families under current law", nm)
    pa <- set_arm(prm, arms[[nm]]); F <- setup_families(p, pa, cl, plans)
    b <- eval_both(S, F, pa, cl, 1); R0 <- b$R; b0 <- if (isTRUE(pa$silver_load)) silver_components(S, F, b) else NULL
    V0 <- eo_setup(S, F, pa); h <- eo_holders(p, S, F, pa); phi_base <- c(B = 1, S = 1, G = 1)
    e <- eo_scenario(S, F, pa, cl, enh, R0, pa$offer_kappa, V0 = V0, h = h, phi_base = phi_base, b0 = b0)
    fac <- if (is.null(e$factors)) e$phi else e$factors
    ev <- eval_both_offers(S, F, pa, enh, fac, V0, eo_drop_vectors(e$holders, S, F))
    tcW <- fm_type_counts(F$fam)$W; r <- ecd_share(ev$fP - b$fP, tcW$MCD)
    list(arm = nm, fam_dMCD_M = r$total_M, ecd_gain_M = r$ecd_M, S3_share = r$share)
  }, error = function(e) { say("S3 arm %s FAILED: %s", nm, conditionMessage(e)); list(arm = nm, failed = conditionMessage(e)) })); names(s3) <- names(arms)
  s3 <- c(s3); T3 <- rbindlist(oks(s3)); cat("\n== S3 (enhanced credit, permanent offer response, families, model count) ==\n"); print(T3, digits = 4)
  for (nm in names(oks(s3))) cat(sprintf("%-20s S3 share %5.1f%% -> %s (<=55 improves; OFF about 80, D36r)\n", nm, 100 * s3[[nm]]$S3_share, if (100 * s3[[nm]]$S3_share <= 55) "IMPROVES" else "NOT IMPROVED"))
}
f <- sprintf("choice_model/output/p4_t3d_soft_%s.rds", format(Sys.Date())); saveRDS(list(s12 = s12, s3 = s3), f); say("saved %s", f)
