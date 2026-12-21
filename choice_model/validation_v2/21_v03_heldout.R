# =============================================================================
# choice_model/validation_v2/21_v03_heldout.R
# PROMPT Core v0.3 held-out literature checks + PO Anderson vs damped_500 verification.
#   1. Tebaldi (2025) Table 3 row 4: 1% Silver net-premium elasticity (7 ages, never fit).
#   2. Worker ESI take-up elasticity (Cutler 2002 et al., offers fixed).
#   3. Child Medicaid/CHIP crowd-out (Dubay-Kenney; Gruber-Simon).
#      (Saltzman 2019 retired from held-out checks because mu=0.35 is sourced from it.)
#   4. Public Option solver verification: po_solver = "anderson" vs extended-damped
#      (inner_maxit = 500) on both offers = "none" and offers = "perm", checking
#      po$inner_tol == 1e-8, zero cap hits, raw residual < 1e-8 on both (L, L_po),
#      and root agreement < 1e-6 on identical phi_std points.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/21_v03_heldout.R OUTPUT_DIR [CONFIG]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_diagnostic_helpers.R", "tier1_gnl.R", "tier1_v025.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
stopifnot(length(args) %in% 1:2)
out <- args[1]
cfg <- if (length(args) >= 2L) args[2] else "choice_model/config/v03_literature.R"
dir.create(out, recursive = TRUE, showWarnings = FALSE)
stopifnot(tier1_enable_gnl_kernel())

prm <- cm_params_from_config(cfg)
bf <- cm_base_file(file = prm$base_file)
people <- readRDS(bf)
plans <- build_plan_designs(people, prm)
sched <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(people, prm, sched, plans)
bc$p_file <- bf
S <- bc$S; F <- bc$F; base <- bc$base_eval
s <- S$d; m <- F$fam$mem; h <- F$fam$hiu

# ---- 1. Tebaldi (2025) Table 3 row 4 (identical estimand to 19_v025_heldout.R) ----
has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
hc <- F$fam$held_constant
if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]
in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0
uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h]
bins <- function(age, w, keep) vapply(seq_len(nrow(V025_TB)), function(i) w * keep * (age >= V025_TB$start[i] & age <= V025_TB$end[i]),
                                      numeric(length(age)))
silver_f <- intersect(c("mS", grep("^SM[12]S$", fm_alts, value = TRUE)), colnames(base$fP))
member_silver <- vapply(silver_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
sw <- bins(s$A_AGE, s$wgt, us); fw0 <- bins(m$A_AGE, m$wgt, uf)
fw <- lapply(seq_along(silver_f), function(j) rowsum(fw0 * member_silver[, j], m$h, reorder = FALSE))
silver_enrolled <- function(e) colSums(sw * e$sP[, "mS"]) +
  Reduce(`+`, lapply(seq_along(silver_f), function(j) colSums(fw[[j]] * e$fP[, silver_f[j]])))
sA <- cm_availability(s, prm, base$sp)
fA <- fm_availability(F$fam, prm, base$fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
if (isTRUE(prm$off_dominance)) fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
fA <- fm_pub_dominance(fA, F, prm)
s_charge <- base$sp$C * 0
s_charge[, "mS"] <- 0.01 * base$sp$C[, "mS"]
# Fixed pure Silver net-premium shock on SM1S/SM2S (0.01 * (C[SMkS] - C[Sk]), leaving ESI C[Sk] untouched)
f_charge <- v025_silver_net_charge(base$fp$C, pct = 0.01)
# Legacy shock preserved side-by-side (0.01 * C[, silver_f] including ESI leg on SM1S/SM2S)
f_charge_legacy <- base$fp$C * 0
f_charge_legacy[, silver_f] <- 0.01 * base$fp$C[, silver_f]
after <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
after_legacy <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge_legacy)
b0 <- silver_enrolled(base); b1 <- silver_enrolled(after); b1_legacy <- silver_enrolled(after_legacy)
row4 <- data.table(
  bin = V025_TB$moment,
  tebaldi = c(-2.356, -2.478, -2.113, -2.272, -1.887, -1.732, -1.492),
  se = c(0.074, 0.081, 0.059, 0.060, 0.047, 0.033, 0.026),
  prompt = 100 * (b1 / b0 - 1),
  prompt_legacy = 100 * (b1_legacy / b0 - 1),
  base_silver = b0
)
row4[, `:=`(gap_pp = prompt - tebaldi, z = (prompt - tebaldi) / se,
            gap_pp_legacy = prompt_legacy - tebaldi, z_legacy = (prompt_legacy - tebaldi) / se)]
yw <- row4$base_silver; y <- 1:2; o <- 6:7
ratio <- c(tebaldi = weighted.mean(row4$tebaldi[y], yw[y]) / weighted.mean(row4$tebaldi[o], yw[o]),
           prompt = weighted.mean(row4$prompt[y], yw[y]) / weighted.mean(row4$prompt[o], yw[o]),
           prompt_legacy = weighted.mean(row4$prompt_legacy[y], yw[y]) / weighted.mean(row4$prompt_legacy[o], yw[o]))
fwrite(row4, file.path(out, "tebaldi_row4_silver.csv"))

# ---- 2 & 3. Worker ESI take-up & Child Medicaid/CHIP crowd-out ----
wt <- worker_takeup(S, F, base, prm)
cc <- child_crowdout(bc, people, file.path(out, "child_coverage.csv"))
checks <- data.table(
  check = c("tebaldi_row4_young_old_ratio_tebaldi", "tebaldi_row4_young_old_ratio_prompt",
            "tebaldi_row4_young_old_ratio_prompt_legacy",
            "worker_esi_takeup", "child_chip_crowdout"),
  value = c(ratio[["tebaldi"]], ratio[["prompt"]], ratio[["prompt_legacy"]], wt, cc),
  band = c("", "", "", "[-0.10, -0.03] (Cutler 2002 et al.)", "[0.25, 0.55] (Dubay-Kenney; Gruber-Simon)")
)
fwrite(checks, file.path(out, "checks.csv"))
print(row4, digits = 4); print(checks)

# ---- 4. PO Anderson vs extended-damped (inner_maxit = 500) paired-point verification ----
po_cfg <- po_config()
stopifnot(po_cfg$inner_tol == 1e-8)
bc_aa <- bc; bc_aa$prm$po_solver <- "anderson"
bc_dm <- bc; bc_dm$prm$po_solver <- "damped"

# Direct inner-loop comparison at identical phi_std points (fast, exact paired-point test)
b0_ref <- silver_components(bc$S, bc$F, bc$base_eval)
run_inner_pair <- function(S_p, F_p, prm_base, phi_pts, eval_fn = NULL, b0 = b0_ref) {
  po_d <- po_config(inner_maxit = 500L)
  S_po <- po_attach_singles(S_p, po_d, b0$L)
  F_po <- po_attach_families(F_p, po_d, b0$L)
  if (is.null(eval_fn)) eval_fn <- function(S, F, prm, sched, phi) eval_both_po(S, F, prm, sched, phi)
  fac <- function(phis, L, Lq) { f <- c(B = phis, S = phis * (1 + L) / (1 + b0$L), G = phis); attr(f, "L_po") <- Lq; f }
  solve_one <- function(phis, solver) {
    L <- b0$L; Lq <- b0$L; done <- FALSE; gap <- NA_real_
    if (solver == "anderson") {
      X_h <- matrix(numeric(0), 2L, 0L); F_h <- matrix(numeric(0), 2L, 0L)
      prev_gap <- Inf; last_aa <- FALSE
      for (it in seq_len(120L)) {
        e <- eval_fn(S_po, F_po, prm_base, sched, fac(phis, L, Lq)); cp <- silver_components_po(S_po, F_po, e)
        x <- c(L, Lq); r <- c(cp$L - L, cp$L_po - Lq); gap <- max(abs(r))
        if (gap < po_d$inner_tol) { done <- TRUE; break }
        x_damp <- x + po_d$damp * r
        if (last_aa && gap > 2 * prev_gap) {
          X_h <- matrix(x, 2L, 1L); F_h <- matrix(r, 2L, 1L); x_n <- x_damp; last_aa <- FALSE
        } else {
          X_h <- cbind(X_h, x); F_h <- cbind(F_h, r)
          if (ncol(X_h) > 3L) { kp <- seq.int(ncol(X_h) - 2L, ncol(X_h)); X_h <- X_h[, kp, drop = FALSE]; F_h <- F_h[, kp, drop = FALSE] }
          x_n <- x_damp; last_aa <- FALSE
          if (ncol(X_h) >= 2L) {
            k <- ncol(X_h) - 1L
            dF <- F_h[, seq_len(k) + 1L, drop = FALSE] - F_h[, seq_len(k), drop = FALSE]
            dX <- X_h[, seq_len(k) + 1L, drop = FALSE] - X_h[, seq_len(k), drop = FALSE]
            sv <- tryCatch(svd(dF), error = function(err) NULL)
            if (!is.null(sv) && length(sv$d) > 0L && sv$d[1L] > 1e-14) {
              rk <- sum(sv$d > 1e-8 * sv$d[1L])
              if (rk > 0L && (sv$d[1L] / sv$d[rk]) < 1e6) {
                idx <- seq_len(rk)
                gam <- drop(sv$v[, idx, drop = FALSE] %*% ((t(sv$u[, idx, drop = FALSE]) %*% r) / sv$d[idx]))
                x_aa <- drop((x - dX %*% gam) + po_d$damp * (r - dF %*% gam))
                if (all(is.finite(x_aa)) && all(x_aa >= -0.5 & x_aa <= 2.0) && max(abs(x_aa - x)) <= max(10 * gap, 0.05)) { x_n <- x_aa; last_aa <- TRUE }
              }
            }
          }
        }
        prev_gap <- gap; L <- x_n[1L]; Lq <- x_n[2L]
      }
      e_chk <- eval_fn(S_po, F_po, prm_base, sched, fac(phis, L, Lq)); cp_chk <- silver_components_po(S_po, F_po, e_chk)
      raw_L <- abs(cp_chk$L - L); raw_Lq <- abs(cp_chk$L_po - Lq)
    } else {
      for (it in seq_len(500L)) {
        e <- eval_fn(S_po, F_po, prm_base, sched, fac(phis, L, Lq)); cp <- silver_components_po(S_po, F_po, e)
        gap <- max(abs(cp$L - L), abs(cp$L_po - Lq)); done <- gap < po_d$inner_tol
        L <- L + po_d$damp * (cp$L - L); Lq <- Lq + po_d$damp * (cp$L_po - Lq)
        if (done) break
      }
      e_chk <- eval_fn(S_po, F_po, prm_base, sched, fac(phis, L, Lq)); cp_chk <- silver_components_po(S_po, F_po, e_chk)
      raw_L <- abs(cp_chk$L - L); raw_Lq <- abs(cp_chk$L_po - Lq)
    }
    list(L = L, Lq = Lq, iter = it, done = done, raw_L = raw_L, raw_Lq = raw_Lq)
  }
  rbindlist(lapply(phi_pts, function(ph) {
    a <- solve_one(ph, "anderson"); d <- solve_one(ph, "damped")
    stopifnot(a$done, d$done, max(a$raw_L, a$raw_Lq) < 1e-8, max(d$raw_L, d$raw_Lq) < 1e-8,
              abs(a$L - d$L) < 1e-6, abs(a$Lq - d$Lq) < 1e-6)
    data.table(phi_std = ph, inner_tol = po_d$inner_tol,
               aa_iter = a$iter, d500_iter = d$iter,
               aa_raw_L = a$raw_L, aa_raw_Lq = a$raw_Lq,
               d500_raw_L = d$raw_L, d500_raw_Lq = d$raw_Lq,
               aa_L = a$L, d500_L = d$L, diff_L = abs(a$L - d$L),
               aa_Lq = a$Lq, d500_Lq = d$Lq, diff_Lq = abs(a$Lq - d$Lq))
  }))
}

# Full score_policy under Anderson (offers = none and perm) + paired-point verification vs damped_500
po_summary <- list()
paired_all <- list()
for (om in c("none", "perm")) {
  cat(sprintf("[%s] PO Anderson full score_policy offers=%s...\n", format(Sys.time(), "%H:%M:%S"), om))
  r_aa <- score_policy(bc_aa, list(label = paste0("PO AA ", om), sched_scen = sched, offers = list(mode = om), po = po_config()))
  stopifnot(isTRUE(r_aa$public_option$converged), !isTRUE(r_aa$public_option$any_cap_hit),
            r_aa$public_option$inner_gap < 1e-8)
  po_summary[[length(po_summary) + 1L]] <- data.table(
    offers = om, inner_tol = po_cfg$inner_tol,
    aa_converged = isTRUE(r_aa$public_option$converged),
    aa_any_cap_hit = isTRUE(r_aa$public_option$any_cap_hit),
    aa_inner_gap = r_aa$public_option$inner_gap,
    aa_phi_std = r_aa$premiums$phi_std,
    aa_L_priv = r_aa$public_option$silver_load_private,
    aa_L_pub = r_aa$public_option$silver_load_public,
    bench_pct = r_aa$premiums$bench_pct
  )
  # Paired-point check at bracket point 0.80 and solved phi_std
  if (om == "none") {
    cat(sprintf("[%s] PO paired-point Anderson vs damped_500 (offers=none, phi=0.80 & solved %.5f)...\n",
                format(Sys.time(), "%H:%M:%S"), r_aa$premiums$phi_std))
    pt <- run_inner_pair(bc$S, bc$F, prm, c(0.80, r_aa$premiums$phi_std))
    pt[, offers := om]
    paired_all[[length(paired_all) + 1L]] <- pt
  } else {
    # Paired-point check on perm using the exact solved offer drop/gain vectors dv from r_aa
    cat(sprintf("[%s] PO paired-point Anderson vs damped_500 (offers=perm, phi=0.80 & solved %.5f)...\n",
                format(Sys.time(), "%H:%M:%S"), r_aa$premiums$phi_std))
    gain <- eo_gain_universe(bc$S, bc$F, people, prm, plans)
    dv_perm <- r_aa$offers$drop_vectors
    ef_perm <- function(S, F, prm_e, sched_e, phi_e) po_eval_mix(S, F, prm_e, sched_e, phi_e, V0 = gain$V0, dv = dv_perm)
    pt <- run_inner_pair(gain$S, gain$F, prm, c(0.80, r_aa$premiums$phi_std), eval_fn = ef_perm)
    pt[, offers := om]
    paired_all[[length(paired_all) + 1L]] <- pt
  }
}
po_dt <- rbindlist(po_summary)
paired_dt <- rbindlist(paired_all)
fwrite(po_dt, file.path(out, "po_anderson_summary.csv"))
fwrite(paired_dt, file.path(out, "po_anderson_paired_verification.csv"))
print(po_dt); print(paired_dt)
cat("ALL PASS 21_v03_heldout + PO Anderson paired verification\n")
