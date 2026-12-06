# =============================================================================
# run_families.R
# Family (multiperson HIU) choice model, pass 2, and the all-household
# comparison with CBO: singles + families, enhanced premium tax credits
# restored in 2026, against CBO 61734 (+3.6M insured in 2030, +3.8M in 2035,
# with benchmark premiums 7.6% lower; this model is static, so no premium feedback).
#
#   OMP_NUM_THREADS=1 Rscript choice_model/run_families.R      # about 2-4 minutes
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
out_dir <- file.path(root, "choice_model/output")
prm <- cm_params_from_env(); sched <- applicable_pct_schedules()
p <- readRDS(cm_base_file_from_env(root))   # v4 default; HISIM_BASE_FILE overrides (same as validation/validate.R)
stamp <- paste0(stamp, "_", sub("[.]rds$", "", basename(cm_base_file_from_env(root))))
cat(sprintf("Base file %s; beta %.3g, theta %.3f, spend_scale %.4f, utility form %s, real plans %s\n", basename(cm_base_file_from_env(root)), prm$beta, prm$un_debt_theta, prm$spend_scale, prm$utility_form, isTRUE(prm$real_plans)))
t0 <- Sys.time()
M <- function(x) sum(x) / 1e6

# ---- Families -----------------------------------------------------------------------
fam <- build_families(p, prm)
hu <- fam$hiu; mem <- fam$mem
cat(sprintf("Multiperson HIUs: %s modeled (%s member records, %.1fM people); held-constant members %.1fM\n",
            format(nrow(hu), big.mark = ","), format(nrow(mem), big.mark = ","), M(mem$wgt), M(fam$held_constant$wgt)))
cat(sprintf("Heads with offers: one %.0f%%, two %.0f%% of HIUs; offer imputed for observed ESI without a head offer: %d HIUs\n",
            100 * mean(hu$offer1 & !hu$offer2), 100 * mean(hu$offer2), sum(hu$offer_imputed)))
barred_worker <- mem$on_plan & !mem$ptc_elig_m & ((mem$is_o1 & hu$self_aff1[mem$h]) | (mem$is_o2 & hu$self_aff2[mem$h])) &
  !hu$affordable_family[mem$h] & !hu$ptc_reporter[mem$h]
cat(sprintf("Credit eligibility before the income cap: %.1fM members eligible; %.1fM workers barred by an affordable self-only offer while their family is not\n",
            M(mem$wgt * mem$ptc_elig_m), M(mem$wgt * barred_worker)))
plans <- build_plan_designs(p, prm)
mom <- fm_all_moments(fam, plans, prm)
tc <- fm_type_counts(fam)
cat(sprintf("Spending draws: %d per HIU. Built in %.0f s\n", prm$family_draws, as.numeric(difftime(Sys.time(), t0, units = "secs"))))

prem0 <- fm_premiums(fam, prm, sched$current_law_2026)
V0 <- fm_base_utility(fam, prm, prem0, mom)
A0 <- fm_availability(fam, prm, prem0)
prem_free <- prem0; prem_free$C[] <- 0
oa <- fm_observed_alt(fam, A0, fm_availability(fam, prm, prem_free))
A0 <- oa$A
cat(sprintf("Observed alternatives: %.1f%% of family members' observed coverage types reproduced by their HIU's best-matching alternative; %d HIUs needed it made available (budget constraint)\n",
            100 * oa$matched_share, oa$forced))
obs_alt_tab <- data.table(alt = fm_alts[oa$idx], W = hu$W)[, .(people_m = sum(W) / 1e6), by = alt][order(-people_m)]
cat("People by observed (matched) alternative, millions:\n"); print(obs_alt_tab, digits = 3)
cat(sprintf("Credit-eligible family members (current law, with income cap): %.1fM\n", M(mem$wgt * (mem$ptc_elig_m & prem0$elig_ptc[mem$h]))))
alpha <- fm_alpha(fam, A0)
cat("GNL allocations:\n"); print(round(alpha, 3))
probs <- function(V, A) gnl_probs(V, A, alpha, prm$mu_family, prm$beta)

cal <- calibrate_member_shifters(fam, V0, A0, tc, probs, prm, obs_idx = oa$idx)
P0 <- probs(V0 + cal$shift, A0)
enr0 <- fm_enrollment(fam, P0, tc)
enr0[, observed_matched := sapply(group, function(t) sum(tc$W[[t]][cbind(seq_len(nrow(hu)), oa$idx)])) / 1e6]
cat("\nPerson-level coverage of modeled family members, millions. predicted = observed_matched by construction;\nobserved = raw CPS types (the gap is coverage mixes no alternative represents):\n"); print(enr0, digits = 4)
mk <- sapply(c("mB", "mS", "mG"), function(a) sum(P0[, a] * tc$W$MKT[, a])); cat("Marketplace tier shares:", round(mk / sum(mk), 3), "\n")
alt_share <- data.table(alt = fm_alts, people_m = colSums(P0 * hu$W) / 1e6)
cat("\nPredicted people by family alternative, millions:\n"); print(alt_share[order(-people_m)], digits = 3)
shf <- rbind(rbindlist(lapply(names(cal$delta), function(t) data.table(type = t, cell = names(cal$delta[[t]]), shifter_per_member = round(cal$delta[[t]]),
                                                                     target_m = round(cal$targets[[t]] / 1e6, 3)))),
             data.table(type = "tier", cell = names(cal$tau), shifter_per_member = round(cal$tau), target_m = NA_real_))
cat("\nFamily shifters, dollars per member per year by coverage type (tier: per HIU):\n"); print(shf, nrows = 200)

fam_scen <- function(prem, A = NULL) {
  if (is.null(A)) {
    A <- fm_availability(fam, prm, prem); A[cbind(seq_len(nrow(A)), oa$idx)] <- TRUE
    if (isTRUE(prm$off_dominance)) A[prem$ptc > 0 & fam$hiu$n_on == fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  }
  fm_enrollment(fam, probs(fm_base_utility(fam, prm, prem, mom) + cal$shift, A), tc)
}
prem2 <- fm_premiums(fam, prm, sched$enhanced)
enr2 <- fam_scen(prem2)
prem1 <- prem0; prem1$C[, c("mB", "mS", "mG")] <- prem1$C[, c("mB", "mS", "mG")] + 1200
enr1 <- fam_scen(prem1, A0)

# ---- Singles, same parameters --------------------------------------------------------------
sg <- build_singles(p, prm); d <- sg$d
smom <- cm_oop_moments(d, sg$P, sg$S, plans, prm)
sprem0 <- cm_premiums(d, prm, sched$current_law_2026); SV0 <- cm_base_utility(d, prm, sprem0, smom); SA0 <- cm_availability(d, prm, sprem0)
scal <- cm_calibrate(d, SV0, SA0, prm, verbose = FALSE)
s0 <- cm_enrollment(d, cm_predict(d, SV0, SA0, scal, prm))
sprem2 <- cm_premiums(d, prm, sched$enhanced)
s2 <- cm_enrollment(d, cm_predict(d, cm_base_utility(d, prm, sprem2, smom), cm_availability(d, prm, sprem2), scal, prm))

# ---- Combined enhanced-PTC response ----------------------------------------------------------
resp <- rbind(
  data.table(unit = "families", group = enr0$group, base = enr0$predicted, change = enr2$predicted - enr0$predicted),
  data.table(unit = "singles", group = s0$group, base = s0$predicted, change = s2$predicted - s0$predicted)
)
tot <- resp[, .(base = sum(base), change = sum(change)), by = group][, unit := "all modeled"]
resp <- rbind(resp, tot[, .(unit, group, base, change)])
cat("\nEnhanced PTCs restored for 2026, static, millions (CBO 61734: +3.6M insured in 2030, +3.8M in 2035, with premium feedback):\n")
print(dcast(resp, group ~ unit, value.var = "change"), digits = 3)
cat(sprintf("\nFewer uninsured: families %.2fM, singles %.2fM, total %.2fM. Families' marketplace %+.2fM, employer %+.2fM.\n",
            -resp[unit == "families" & group == "UN", change], -resp[unit == "singles" & group == "UN", change],
            -tot[group == "UN", change], resp[unit == "families" & group == "MKT", change], resp[unit == "families" & group == "ESI", change]))
cat(sprintf("Families, marketplace net premium +$100/month: marketplace %+.2fM (%.1f%%), uninsured %+.2fM\n",
            enr1[group == "MKT", predicted] - enr0[group == "MKT", predicted],
            100 * (enr1[group == "MKT", predicted] / enr0[group == "MKT", predicted] - 1),
            enr1[group == "UN", predicted] - enr0[group == "UN", predicted]))
prev <- tail(sort(Sys.glob(file.path(out_dir, "combined_eptc_response_*.csv"))), 1)
if (length(prev)) {
  pv <- fread(prev)
  cmp <- merge(pv[, .(unit, group, previous = change)], resp[, .(unit, group, now = change)], by = c("unit", "group"))
  cat(sprintf("\nCompared with %s:\n", basename(prev))); print(dcast(cmp[unit != "singles"], group ~ unit, value.var = c("previous", "now")), digits = 3)
}

fwrite(enr0, file.path(out_dir, sprintf("families_person_coverage_%s.csv", stamp)))
fwrite(shf, file.path(out_dir, sprintf("families_shifters_%s.csv", stamp)))
fwrite(alt_share, file.path(out_dir, sprintf("families_alt_shares_%s.csv", stamp)))
fwrite(resp, file.path(out_dir, sprintf("combined_eptc_response_%s.csv", stamp)))
fwrite(as.data.table(alpha, keep.rownames = "alt"), file.path(out_dir, sprintf("families_gnl_alpha_%s.csv", stamp)))
cat(sprintf("\nTotal run time %.1f minutes. Outputs stamped %s\n", as.numeric(difftime(Sys.time(), t0, units = "mins")), stamp))
