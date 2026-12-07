# Pinned to pre-D72 preset (D72, 2026-12-06): cm_params() / "p4" calls name "s14" / "p4s14" so this runner reproduces its committed results; no other logic changed.
# MediKids Stage 1 COUNT GATE: counts only, no score_policy, no coverage outcome.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_count_gate.R
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
p <- readRDS(bf); prm <- cm_params("s14"); cl <- applicable_pct_schedules()$current_law_2026
arms <- list(stage1_as_written = p5_medikids(credit = "enrolled_only"),                                   # undocumented included, five-year bar waived
             stage1_keep_pe = p5_kids_all(undocumented = "keep_pe"),             # sensitivity, NOT the bill
             stage1_S_F_fpl400 = p5_kids_all(fpl_max = 400, undocumented = "include"),   # S-F sensitivity: as written plus an FPL cap of 400 (NOT the bill)
             full_text_age_lt_26 = p5_medikids(age_lt = 26L, stage2 = TRUE))                    # Stage 2 size, counts only (19-25 held-constant not yet handled)
out <- lapply(arms, function(m) p3_switch_describe(m, p))
for (nm in names(out)) { cat("\n==================== ARM:", nm, "====================\n"); d <- out[[nm]]
  for (k in setdiff(names(d), c("by_state_band", "by_state_m", "note"))) { cat(k, ": "); print(d[[k]]) } }
# Which newly eligible children sit in HIUs where the 36B rule could matter (parents credit-eligible on the marketplace)? Counts only.
cat("\ncalibrating the base (one time) for the HIU counts...\n")
bc <- calibrate_baseline(p, prm, cl, p_file = bf); F0 <- bc$F
pc <- arms$stage1_as_written(data.table::copy(p)); newpid <- pc$pid[pc$mk_new %in% TRUE]
mem <- F0$fam$mem; hiu <- F0$fam$hiu
mem_new <- mem$pid %in% newpid & mem$A_AGE < 19L
# hiu$W is the SUM OF MEMBER WEIGHTS (07_family_data.R hiu table), i.e. persons in the HIU, not an HIU count. Report: rows (unweighted HIUs), persons in those
# HIUs, and an HIU count weighted by the FIRST member's weight (the head row; a proxy, since the family weight is not carried separately).
hw <- mem$wgt[!duplicated(mem$h)]; stopifnot(length(hw) == nrow(hiu))
hh <- data.frame(h = seq_len(nrow(hiu)), W = hiu$W, hw = hw, n_new = as.numeric(rowsum(as.numeric(mem_new), mem$h, reorder = TRUE)[, 1]),
                 ptc = hiu$ptc_base_elig, fpl = hiu$fpl_proj)
hh <- hh[hh$n_new > 0, ]
rep1 <- function(lab, i) cat(sprintf("%s: %d HIU rows; %.2fM persons in them; %.2fM HIUs (head-weight proxy)\n", lab, sum(i), sum(hh$W[i]) / 1e6, sum(hh$hw[i]) / 1e6))
rep1("HIUs with a newly eligible child", rep(TRUE, nrow(hh)))
rep1("  of which base ptc_base_elig TRUE", hh$ptc)
rep1("  of which ptc_base_elig TRUE and fpl_proj <= 400 (current-law credit window)", hh$ptc & hh$fpl <= 400)
# Observed nongroup (marketplace + off-marketplace + nongroup flags, any income) newly eligible children, and the credit-eligible subset (HIUs with ptc_base_elig and fpl_proj <= 400).
ngflag <- function(nm) if (nm %in% names(mem)) mem[[nm]] %in% 1 else rep(FALSE, nrow(mem))
mem_ng <- mem_new & (ngflag("cov_marketplace_adj") | ngflag("cov_offmarket_adj") | ngflag("cov_nongroup_adj"))
cr_h <- hh$h[hh$ptc & hh$fpl <= 400]
cat(sprintf("  newly eligible children OBSERVED nongroup (modeled HIUs, any income): %.3fM persons; in credit-eligible HIUs at fpl_proj <= 400: %.3fM\n", sum(mem$wgt[mem_ng]) / 1e6, sum(mem$wgt[mem_ng & mem$h %in% cr_h]) / 1e6))
ng_m <- sum(mem$wgt[mem_ng]) / 1e6
cat(sprintf("  BUILD RULE (pre-registered before this count, p5_medikids_design.md v2.1): observed nongroup newly eligible children %.3fM (modeled family HIUs) vs 0.25M => %s\n",
            ng_m, if (ng_m >= 0.25) "headline waits for mBk" else "proceeds without mBk"))
cat("  SCOPE: this count covers MODELED family HIUs only. Held-constant persons (flagged, never moved) and singles are excluded, which is right for the rule: mBk exists only in\n",
    "  family-HIU alternatives (a single has no family plan; a held-constant child cannot exit, so it adds no mechanical nongroup exit). The person-file describe() counts above include them.\n")
# What mBk (v4 composite) cannot remove. fam_k reverts ALL newly eligible children, so the k variant puts ALL of a HIU's newly eligible children on the family plan, exactly as the base
# alternative m*/o* did (fm_member_cover: every non-pub lawful member is F in mB, R/08_family_utility.R:57-58): a HIU whose newly eligible children are all observed nongroup is fully
# represented, and the base itself had no split. So the component mBk cannot remove is: (a) HIUs whose OBSERVED alternative is SM* (no k variant); (a2) proxy: k-eligible HIUs where an SM*
# alternative is AVAILABLE (offer, 2+ modeled members, a member on the plan besides the holder, base table), since the mechanical M applies to SM* probability mass, observed or not;
# (b) HIUs whose newly eligible children are observed in MIXED coverage (some nongroup, some not). (c) a scenario-only limit, not a forced exit but a missing alternative: the SPLIT outcome
# (some newly eligible children on the plan, others on Medicaid) is unavailable; it is not counted. Persons, millions, among newly eligible children OBSERVED nongroup unless stated.
nn <- as.numeric(rowsum(as.numeric(mem_new), mem$h, reorder = TRUE)[, 1])
ngn <- as.numeric(rowsum(as.numeric(mem_ng), mem$h, reorder = TRUE)[, 1])
mixed_h <- ngn >= 1 & ngn < nn
smh <- grepl("^SM", fm_alts[F0$oa$idx])
sm_av <- ((hiu$offer1 & hiu$n_mod >= 2 & hiu$n_on_x1 > 0) | (hiu$offer2 & hiu$n_mod >= 2 & hiu$n_on_x2 > 0)) %in% TRUE
mAb <- mem_ng & smh[mem$h]; mA2 <- mem_ng & sm_av[mem$h]; mB <- mem_ng & mixed_h[mem$h]
cat(sprintf("  (a) observed nongroup newly eligible children in HIUs whose OBSERVED alternative is SM*: %.3fM\n", sum(mem$wgt[mAb]) / 1e6))
cat(sprintf("  (a2) same, in k-eligible HIUs where an SM* alternative is AVAILABLE (proxy, base table; observed or not): %.3fM\n", sum(mem$wgt[mA2]) / 1e6))
cat(sprintf("  (b) same, in HIUs whose newly eligible children are observed in MIXED coverage (some nongroup, some not): %.3fM\n", sum(mem$wgt[mB]) / 1e6))
X_obs <- sum(mem$wgt[mAb | mB]) / 1e6; X_av <- sum(mem$wgt[mA2 | mB]) / 1e6
cat(sprintf("  PRIMARY X (availability-based, an upper-bound statement) = (a2) + (b), union: %.3fM of %.3fM observed nongroup newly eligible children (%.0f%%)\n", X_av, ng_m, 100 * X_av / ng_m))
cat(sprintf("  beside it, observed-based X = (a) + (b), union: %.3fM (%.0f%%)\n", X_obs, 100 * X_obs / ng_m))
cat(sprintf("  INFO only, NOT a component (all-on-plan is represented by the k variant): observed nongroup newly eligible children in HIUs with 2+ newly eligible children: %.3fM; HIUs with 2+ where ALL are observed nongroup: %.3fM\n",
            sum(mem$wgt[mem_ng & (nn[mem$h] >= 2)]) / 1e6, sum(mem$wgt[mem_ng & (nn[mem$h] >= 2) & (ngn[mem$h] == nn[mem$h])]) / 1e6))
cat("  (c) LIMITATION (not counted): the split outcome (some newly eligible children on the plan, others on Medicaid) is a missing alternative in the scenario, not a forced exit.\n")
# Availability of the k variant versus the M variant on k-eligible HIUs (design v8). Counts only: where the k variant makes a nongroup alternative available that the M variant lacks
# (for example no non-eligible lawful member is left on the plan, so a kids-only nongroup plan), and the reverse.
ss_k <- build_scenario_state(bc, arms$stage1_as_written, mk_family_alt = TRUE); Fk <- ss_k$F; Kx <- Fk$k; kk2 <- Kx$kk; prm2 <- bc$prm; sched2 <- bc$sched_base
fp2 <- fm_premiums(Fk$fam, prm2, sched2, factor = 1); fA2 <- fm_availability(Fk$fam, prm2, fp2); fA2[fm_force_index(Fk, nrow(fA2))] <- TRUE
if (isTRUE(prm2$off_dominance)) fA2[fp2$ptc > 0 & Fk$fam$hiu$n_on == Fk$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
fV2 <- fm_base_utility(Fk$fam, prm2, fp2, Fk$mom) + Fk$cal$shift
cx <- p5_k_compose(Fk, fV2, fA2, prm2, sched2, 1)
ext <- cx$Ak[, FM_ALTS_K, drop = FALSE] & !fA2[kk2, FM_ALTS_K, drop = FALSE]; lost <- fA2[kk2, FM_ALTS_K, drop = FALSE] & !cx$Ak[, FM_ALTS_K, drop = FALSE]
ext_h <- rowSums(ext) > 0; lost_h <- rowSums(lost) > 0; noM <- rowSums(fA2[kk2, FM_ALTS_K, drop = FALSE]) == 0
kids_only <- F0$fam$hiu$n_mod[kk2] == nn[kk2]
w_new <- function(i) sum(mem$wgt[mem_new & (mem$h %in% kk2[i])]) / 1e6
cat(sprintf("K-VARIANT AVAILABILITY (k-eligible HIUs %d): k variant makes a nongroup alternative available that the M variant lacks in %d HIUs (%.3fM newly eligible children); of these, the M variant has NO nongroup alternative at all in %d HIUs; HIUs whose modeled members are ALL newly eligible children: %d (of the %d extension HIUs: %d); reverse (M available, k not): %d HIUs (%.3fM children)\n",
            length(kk2), sum(ext_h), w_new(ext_h), sum(ext_h & noM), sum(kids_only), sum(ext_h), sum(ext_h & kids_only), sum(lost_h), w_new(lost_h)))
cat("  k-variant availability vs BASE A0 (HIU x nongroup-column cells):\n"); print(p5_k_avail_crosstab(Fk, bc, cx, fA2), row.names = FALSE)
saveRDS(out, "choice_model/output/p5_medikids_count_gate_2026-11-30.rds")
