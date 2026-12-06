# =============================================================================
# p3_pubchild_probs.R   (pub-child diagnostic; ANALYSIS ONLY, no model code changed)
# Re-runs ONLY the t7c "fwd" setup (analysis/t7c_glitch_decomp.R): families calibrated under glitch mode 1, static (phi = 1),
# families only, Session 14 config through cm_params_from_config(); policy = the 2023 fix evaluated with the same shifters.
# The saved s15_t7c_decomp_fwd.rds keeps only group sums of the HIU x alternative probabilities; this script saves the full
# H x 26 base and scenario matrices plus what choice_model/analysis/p3_pubchild_tables.R needs to attribute the Medicaid gain by
# source alternative, to count D (dual-covered child) as ESI vs Medicaid, and to read base EF1 / EPO1 / ECD1 probabilities.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p3_pubchild_probs.R
# Writes choice_model/output/p3_pubchild_probs_fwd.rds. One family setup (about 2.5 min) and two evaluations.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R")); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
stopifnot(identical(prm$family_glitch, "0"))
p <- readRDS(cm_base_file(root)); plans <- build_plan_designs(p, prm)
prm_g <- prm; prm_g$family_glitch <- "1"

f_variant <- function(F, prm_x) {      # as in t7c_glitch_decomp.R
  f <- F; f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem)
  fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x); f
}
fam_eval <- function(F) {              # family-only evaluation at premium factor 1, as eval_both() does for families
  fp <- fm_premiums(F$fam, prm, cl, factor = 1)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift, fA)
  list(fP = fP, A = fA, C = fp$C, ptc = fp$ptc)
}
say("setup families, glitch mode 1 (calibrated)")
F_g <- setup_families(p, prm_g, cl, plans)
F_f <- f_variant(F_g, prm)
eb <- fam_eval(F_g); es <- fam_eval(F_f)
tc <- fm_type_counts(F_g$fam)          # member covers do not depend on credit eligibility: the same for base and scenario
hu <- F_g$fam$hiu; mem <- F_g$fam$mem
keep_h <- c("h", "hiu_id", "W", "n_mod", "n_pub", "n_off", "n_on", "n_kids", "offer1", "offer2", "split_ok", "has_pubkid", "head_age", "fpl_proj", "obs")
H <- hu[, ..keep_h]; H[, n_heads := mem[, sum(is_head), by = h]$V1]; H[, obs_alt := fm_alts[F_g$oa$idx]]
keep_m <- c("h", "wgt", "A_AGE", "pub", "lawful", "is_head", "is_o1", "is_o2", "obs_type", "on_plan", "cov_esi_adj", "cov_medicaid_adj",
            "cov_marketplace_adj", "cov_offmarket_adj")
M <- mem[, ..keep_m]
res <- list(fP_b = eb$fP, fP_s = es$fP, A_b = eb$A, C_b = eb$C, tcW = tc$W, tcN = tc$N, hiu = H, mem = M, alts = fm_alts,
            outlay_note = sprintf("fwd static families only; ptc rows not saved"), prm_glitch = prm_g$family_glitch)
saveRDS(res, file.path(root, "choice_model/output/p3_pubchild_probs_fwd.rds"))
# check: the Medicaid change implied by the matrices equals t7c's +0.471M
dMCD <- sum((es$fP - eb$fP) * tc$W$MCD) / 1e6
say("Medicaid change from the saved matrices: %+.4fM (t7c fwd +0.471M); rows %d, alternatives %d", dMCD, nrow(eb$fP), ncol(eb$fP))
say("done")
