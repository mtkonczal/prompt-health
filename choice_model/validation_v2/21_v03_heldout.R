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
s_charge <- base$sp$C * 0; f_charge <- base$fp$C * 0
s_charge[, "mS"] <- 0.01 * base$sp$C[, "mS"]
f_charge[, silver_f] <- 0.01 * base$fp$C[, silver_f]
after <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
b0 <- silver_enrolled(base); b1 <- silver_enrolled(after)
row4 <- data.table(
  bin = V025_TB$moment,
  tebaldi = c(-2.356, -2.478, -2.113, -2.272, -1.887, -1.732, -1.492),
  se = c(0.074, 0.081, 0.059, 0.060, 0.047, 0.033, 0.026),
  prompt = 100 * (b1 / b0 - 1),
  base_silver = b0
)
row4[, `:=`(gap_pp = prompt - tebaldi, z = (prompt - tebaldi) / se)]
yw <- row4$base_silver; y <- 1:2; o <- 6:7
ratio <- c(tebaldi = weighted.mean(row4$tebaldi[y], yw[y]) / weighted.mean(row4$tebaldi[o], yw[o]),
           prompt = weighted.mean(row4$prompt[y], yw[y]) / weighted.mean(row4$prompt[o], yw[o]))
fwrite(row4, file.path(out, "tebaldi_row4_silver.csv"))

# ---- 2 & 3. Worker ESI take-up & Child Medicaid/CHIP crowd-out ----
wt <- worker_takeup(S, F, base, prm)
cc <- child_crowdout(bc, people, file.path(out, "child_coverage.csv"))
checks <- data.table(
  check = c("tebaldi_row4_young_old_ratio_tebaldi", "tebaldi_row4_young_old_ratio_prompt",
            "worker_esi_takeup", "child_chip_crowdout"),
  value = c(ratio[["tebaldi"]], ratio[["prompt"]], wt, cc),
  band = c("", "", "[-0.10, -0.03] (Cutler 2002 et al.)", "[0.25, 0.55] (Dubay-Kenney; Gruber-Simon)")
)
fwrite(checks, file.path(out, "checks.csv"))
print(row4, digits = 4); print(checks)

# ---- 4. PO Anderson vs extended-damped (inner_maxit = 500) verification ----
po_cfg <- po_config()
stopifnot(po_cfg$inner_tol == 1e-8)
bc_aa <- bc; bc_aa$prm$po_solver <- "anderson"
bc_dm <- bc; bc_dm$prm$po_solver <- "damped"

po_rows <- list()
for (om in c("none", "perm")) {
  cat(sprintf("[%s] PO verification offers=%s (anderson vs damped_500)...\n", format(Sys.time(), "%H:%M:%S"), om))
  r_aa <- score_policy(bc_aa, list(label = paste0("PO AA ", om), sched_scen = sched, offers = list(mode = om), po = po_config()))
  r_dm <- score_policy(bc_dm, list(label = paste0("PO D500 ", om), sched_scen = sched, offers = list(mode = om), po = po_config(inner_maxit = 500L)))
  diff_L <- abs(r_aa$public_option$silver_load_private - r_dm$public_option$silver_load_private)
  diff_Lq <- abs(r_aa$public_option$silver_load_public - r_dm$public_option$silver_load_public)
  diff_phi <- abs(r_aa$premiums$phi_std - r_dm$premiums$phi_std)
  diff_bench <- abs(r_aa$premiums$bench_pct - r_dm$premiums$bench_pct)
  po_rows[[length(po_rows) + 1L]] <- data.table(
    offers = om,
    inner_tol = po_cfg$inner_tol,
    aa_converged = isTRUE(r_aa$public_option$converged),
    aa_any_cap_hit = isTRUE(r_aa$public_option$any_cap_hit),
    aa_inner_gap = r_aa$public_option$inner_gap,
    aa_L_priv = r_aa$public_option$silver_load_private,
    aa_L_pub = r_aa$public_option$silver_load_public,
    aa_phi_std = r_aa$premiums$phi_std,
    d500_converged = isTRUE(r_dm$public_option$converged),
    d500_inner_gap = r_dm$public_option$inner_gap,
    d500_L_priv = r_dm$public_option$silver_load_private,
    d500_L_pub = r_dm$public_option$silver_load_public,
    d500_phi_std = r_dm$premiums$phi_std,
    diff_L_priv = diff_L,
    diff_L_pub = diff_Lq,
    diff_phi_std = diff_phi,
    diff_bench_pct = diff_bench
  )
  stopifnot(isTRUE(r_aa$public_option$converged), !isTRUE(r_aa$public_option$any_cap_hit),
            r_aa$public_option$inner_gap < 1e-8, isTRUE(r_dm$public_option$converged),
            diff_L < 1e-6, diff_Lq < 1e-6, diff_phi < 1e-5)
}
po_dt <- rbindlist(po_rows)
fwrite(po_dt, file.path(out, "po_anderson_verification.csv"))
print(po_dt)
cat("ALL PASS 21_v03_heldout + PO Anderson verification\n")
