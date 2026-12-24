# =============================================================================
# literature_checks.R: published findings the model is compared with and never fit to.
#   1. Tebaldi (2025), Table 3 row 4: a 1% rise in Silver net premiums, by age.
#   2. How many workers drop employer coverage when their premium rises (Cutler 2002 and others), offers fixed.
#   3. How much Medicaid and CHIP for children replaces private coverage (Dubay-Kenney; Gruber-Simon).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/literature_checks.R [OUT_DIR]
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/calibration/moments.R")
args <- commandArgs(TRUE); out <- if (length(args)) args[1] else "choice_model/output/literature_checks"
dir.create(out, recursive = TRUE, showWarnings = FALSE)

# A 1% rise in the Silver net premium. For a worker whose family buys Silver, only the family's premium rises, not the worker's own contribution.
silver_net_charge <- function(C_f, pct = 0.01) {
  out <- C_f * 0
  if ("mS" %in% colnames(C_f)) out[, "mS"] <- pct * pmax(C_f[, "mS"], 0)
  for (k in 1:2) {
    sm <- paste0("SM", k, "S"); sk <- paste0("S", k)
    if (sm %in% colnames(C_f) && sk %in% colnames(C_f)) {
      out[, sm] <- pct * pmax(C_f[, sm] - C_f[, sk], 0)
    }
  }
  out
}

worker_takeup <- function(S, F, base, prm) {
  sA <- cm_availability(S$d, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) {
    fA[base$fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  }
  fA <- fm_pub_dominance(fA, F, prm)
  s_charge <- base$sp$C * 0
  s_charge[, "ESI"] <- 0.1 * base$sp$C[, "ESI"]
  shock <- lit_choice_after_charge(S, F, prm, base, sA, fA, s_charge, 0.1 * lit_esi_f_cost(base$fp))
  enrolled <- function(e) {
    m <- F$fam$mem
    h <- F$fam$hiu
    family <- vapply(1:2, function(k) {
      w <- m$wgt[match(h[[paste0("pid", k)]], m$pid)]
      w[!h[[paste0("offer", k)]]] <- 0
      sum(w * rowSums(e$fP[, eo_alts_offer[[k]], drop = FALSE]))
    }, numeric(1))
    sum(S$d$wgt * e$sP[, "ESI"]) + sum(family)
  }
  (enrolled(shock) / enrolled(base) - 1) / 0.1
}

child_destinations <- function(S, F, e, pids) {
  singles <- which(S$d$pid %in% pids)
  m <- F$fam$mem[pid %in% pids]
  categories <- c("MCD", "ESI", "MKT", "OFF", "UN")
  sc <- cbind(e$sP[, c("MCD", "ESI")], MKT = rowSums(e$sP[, lit_market_s]),
              OFF = rowSums(e$sP[, c("oB", "oS", "oG")]), UN = e$sP[, "UN"])
  totals <- c(colSums(sc[singles, , drop = FALSE] * S$d$wgt[singles]), DUAL = 0)
  for (a in fm_alts) {
    cv <- fm_member_cover(m, a)
    type <- fm_member_type(a, cv)
    w <- m$wgt * e$fP[m$h, a]
    for (cat in categories) totals[cat] <- totals[cat] + sum(w[type == cat | (cat == "MCD" & cv == "D")])
    totals["DUAL"] <- totals["DUAL"] + sum(w[cv == "D"])
  }
  stopifnot(abs(sum(totals[categories]) - totals[["DUAL"]] -
                  sum(S$d$wgt[singles]) - sum(m$wgt)) < 1e-5)
  totals
}

child_crowdout <- function(bc, people, coverage_path) {
  # Keep nonfinancial eligibility fixed by using citizens. Use PolicyEngine
  # units (the threshold and income share are ratios, e.g. 2.5 for 250% FPL).
  limits <- fread("choice_model/data/child_income_limits_2026.csv")
  i <- match(people$GESTFIPS, limits$fips)
  age <- people$A_AGE
  threshold <- pmax(limits$chip[i], ifelse(age == 0, limits$infant[i],
                    ifelse(age < 6, limits$young_child[i], limits$older_child[i])))
  ratio <- people$pe_medicaid_income_level
  children <- people[which(age < 19 & PRCITSHP %in% 1:4 & !medicaid_chip_elig_hisim &
                           ratio > threshold & ratio <= threshold + 1), pid]
  stopifnot(length(children) > 0L)
  new_eligibility <- function(p) {
    p[pid %in% children, `:=`(medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE)]
    p
  }
  scenario <- build_scenario_state(bc, elig_modifier = new_eligibility)
  e <- eval_both(scenario$S, scenario$F, bc$prm, bc$sched_base, 1)
  changes <- child_destinations(scenario$S, scenario$F, e, children) -
    child_destinations(bc$S, bc$F, bc$base_eval, children)
  stopifnot(changes[["MCD"]] > 0,
            abs(sum(changes[names(changes) != "DUAL"]) - changes[["DUAL"]]) < 1e-5)
  fwrite(data.table(coverage = names(changes), change_people = as.numeric(changes)),
         coverage_path)
  -sum(changes[c("ESI", "MKT", "OFF")]) / changes[["MCD"]]
}

sched <- applicable_pct_schedules()$current_law_2026
bc <- policy_base(); prm <- bc$prm; people <- readRDS(bc$p_file)
S <- bc$S; F <- bc$F; base <- bc$base_eval
s <- S$d; m <- F$fam$mem; h <- F$fam$hiu

# ---- 1. Tebaldi (2025) Table 3 row 4 ----
has_dep <- drop(rowsum(as.integer(m$hiu_member_type == 3L), m$h, reorder = FALSE)) > 0
hc <- F$fam$held_constant
if (!is.null(hc) && nrow(hc)) has_dep <- has_dep | h$hiu_id %in% hc$hiu_id[hc$hiu_member_type == 3L]
in_fpl <- function(x) is.finite(x) & x >= 138 & x <= 400
us <- in_fpl(s$fpl_proj) & base$sp$ptc > 0
uf <- in_fpl(h$fpl_proj[m$h]) & base$fp$ptc[m$h] > 0 & m$ptc_elig_m & !has_dep[m$h]
bins <- function(age, w, keep) vapply(seq_len(nrow(LIT_TB)), function(i) w * keep * (age >= LIT_TB$start[i] & age <= LIT_TB$end[i]),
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
f_charge <- silver_net_charge(base$fp$C, pct = 0.01)
after <- lit_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
b0 <- silver_enrolled(base); b1 <- silver_enrolled(after)
row4 <- data.table(
  bin = LIT_TB$moment,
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
