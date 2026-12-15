# v0.2.5 preregistered held-out checks (docs/prereg_v025_age_beta.md, "Held-out comparisons"; Gemini final review). Never
# fit. Run at the installed v0.2.5 L.
#   1. Tebaldi (2025) Table 3 row 4: % change in Silver enrollment when the premium of every Silver plan rises 1%, by age
#      bin, on the same Tebaldi universe as the Tier 1 fit (subsidized 138-400% FPL, 26-64, no dependents). PROMPT
#      analogue: a 1% increase in the premium paid (net of the credit) for on-exchange Silver (mS and the Silver
#      split-family alternatives); Silver enrollment = members covered by those alternatives. Premium-paid basis follows
#      Tebaldi's p_ij (premium paid by the buyer, p. 598); a $0 net premium stays $0.
#   2. Worker ESI take-up elasticity (offers fixed) and child Medicaid/CHIP crowd-out (existing diagnostic helpers).
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/19_v025_heldout.R OUTPUT_DIR
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_diagnostic_helpers.R", "tier1_gnl.R", "tier1_v025.R")) source(file.path("choice_model", "validation_v2", f))
args <- commandArgs(TRUE); stopifnot(length(args) == 1L)
out <- args[1]; stopifnot(!dir.exists(out)); dir.create(out, recursive = TRUE)
stopifnot(tier1_enable_gnl_kernel())
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
stopifnot(!is.null(prm$beta_age_knots))
people <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(people, prm)
sched <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(people, prm, sched, plans)
S <- bc$S; F <- bc$F; base <- bc$base_eval
s <- S$d; m <- F$fam$mem; h <- F$fam$hiu

# Universe: identical to v025_moments() (tier1_v025.R).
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
row4 <- data.table(bin = V025_TB$moment, tebaldi = c(-2.356, -2.478, -2.113, -2.272, -1.887, -1.732, -1.492),
                   se = c(0.074, 0.081, 0.059, 0.060, 0.047, 0.033, 0.026), prompt = 100 * (b1 / b0 - 1), base_silver = b0)
row4[, `:=`(gap_pp = prompt - tebaldi, z = (prompt - tebaldi) / se)]
yw <- row4$base_silver; y <- 1:2; o <- 6:7
ratio <- c(tebaldi = weighted.mean(row4$tebaldi[y], yw[y]) / weighted.mean(row4$tebaldi[o], yw[o]),
           prompt = weighted.mean(row4$prompt[y], yw[y]) / weighted.mean(row4$prompt[o], yw[o]))
fwrite(row4, file.path(out, "tebaldi_row4_silver.csv"))
wt <- worker_takeup(S, F, base, prm)
cc <- child_crowdout(bc, people, file.path(out, "child_coverage.csv"))
fwrite(data.table(check = c("tebaldi_row4_young_old_ratio_tebaldi", "tebaldi_row4_young_old_ratio_prompt", "worker_esi_takeup", "child_chip_crowdout"),
                  value = c(ratio[["tebaldi"]], ratio[["prompt"]], wt, cc),
                  band = c("", "", "[-0.10, -0.03] (Cutler 2002 et al.)", "[0.25, 0.55] (Dubay-Kenney; Gruber-Simon)")), file.path(out, "checks.csv"))
print(row4, digits = 4); print(ratio); message(sprintf("worker take-up %.4f; child crowd-out %.4f", wt, cc))
