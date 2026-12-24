# test_family_public_coverage_scenario.R: when a scenario takes eligibility from a few adults, untouched families keep exactly their baseline choices and families covered by Medicaid never show up uninsured.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_family_public_coverage_scenario.R
source("choice_model/tests/helpers.R")
bf <- cm_base_file(normalizePath("."))
if (!file.exists(bf)) stop("Base person file not found: ", bf, call. = FALSE)
prm <- cm_params()
ok(isTRUE(prm$fam_obs_tie2) && isTRUE(prm$fam_pub_dominance), "default preset has both coverage-priority flags on")
cl <- applicable_pct_schedules()$current_law_2026
p <- readRDS(bf)
bc <- base_2026(); prm <- bc$prm
F0 <- bc$F; S0 <- bc$S; mem0 <- F0$fam$mem
ok(!is.null(F0$pubdom_m) && any(F0$pubdom_m), "the base state carries the gate")
obs0 <- fm_alts[F0$oa$idx]
gated <- c(rowsum(as.numeric(F0$pubdom_m & mem0$pub), mem0$h, reorder = TRUE)) > 0
ok(all(!F0$A0[gated, "UN"]) && all(F0$A0[obs0 == "UN", "UN"]), "base: gated families lose UN; families observed on UN keep it")

# Structural scenario: 40 public-eligible adults in families lose eligibility (displaced). Singles are untouched.
set.seed(87)
pids <- sample(mem0[pub & A_AGE >= 19 & A_AGE < 65, pid], 40)
ss <- build_scenario_state(bc, function(x) { x[pid %in% pids, `:=`(medicaid_chip_elig_hisim = FALSE, medicaid_chip_elig_rules = FALSE)]; x })
ok(!ss$fast_path && ss$n_changed_hiu > 0, sprintf("scenario is structural (%d families changed)", ss$n_changed_hiu))
ok(identical(ss$F$pubdom_m, F0$pubdom_m), "the scenario state carries the base gate unchanged")
e0 <- eval_both(S0, F0, prm, cl, 1); e1 <- eval_both(ss$S, ss$F, prm, cl, 1)
keep <- setdiff(seq_len(nrow(F0$fam$hiu)), ss$changed_hiu)
un_pub <- keep[obs0[keep] == "UN" & F0$fam$hiu$n_pub[keep] > 0]
ok(length(un_pub) > 0, sprintf("untouched families include %d observed on UN with a public-eligible member", length(un_pub)))
ok(max(abs(e1$fP[keep, ] - e0$fP[keep, ])) < 1e-12, "untouched families get exactly the base probabilities")
ok(all(e1$fP[un_pub, "UN"] > 0), "families observed on UN with a public-eligible member keep UN in the scenario")
g1 <- c(rowsum(as.numeric(ss$F$pubdom_m & ss$F$fam$mem$pub), ss$F$fam$mem$h, reorder = TRUE)) > 0
ok(all(e1$fP[g1, "UN"] == 0), "gated families put no mass on UN in the scenario")
cat("All scenario tests passed.\n")
