# Audit the CMS proxy and the existing model's R0 pool at Phase 2 parameters.
# This script evaluates one baseline and does not fit or score a policy.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)

filings <- fread(paste0("data/raw/cms_urr_puf_2026-11-25/unzipped/",
                       "PUF_WKSH1_2026_Annual_wPriorYearQuarterlyFilings_20260324.csv"))
x <- filings[MARKET == "Individual" & EFF_DT == "01/01/2026" &
               EXP_BEG_DT == "01/01/2024" & EXP_END_DT == "12/31/2024" & EXP_PRM > 0]
stopifnot(nrow(x) == 320L, !anyDuplicated(x, by = c("ISSUER_ID", "STATE")))
print(x[, .(filings = .N, EXP_CLM = sum(EXP_CLM), EXP_CLM_IN = sum(EXP_CLM_IN),
            EXP_PRM = sum(EXP_PRM), EXP_RSK_ADJ_WK1 = sum(EXP_RSK_ADJ_WK1),
            EXP_REINS_WK1 = sum(EXP_REINS_WK1),
            EXP_CLM_ratio = sum(EXP_CLM) / sum(EXP_PRM),
            EXP_CLM_IN_ratio = sum(EXP_CLM_IN) / sum(EXP_PRM))], digits = 13)

prm <- cm_params_from_config("choice_model/config/rebaseline_phase2.R")
sched <- applicable_pct_schedules()$current_law_2026
people <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(people, prm)
S <- setup_singles(people, prm, sched, plans)
F <- setup_families(people, prm, sched, plans)
e <- eval_both(S, F, prm, sched, 1)
stopifnot(is.null(e$fk))
claims <- fm_claims(F$fam, F$ca, e$fp)
mixed <- grep("^SM[12][BSG]$", colnames(claims), value = TRUE)
stopifnot(length(mixed) == 6L)
w <- F$fam$hiu$W / F$fam$hiu$n_mod
mixed_claims <- sum(w * e$fP[, mixed] * claims[, mixed])
mixed_prem <- sum(w * e$fP[, mixed] * e$fp$gross1[, mixed])
without_mixed <- (e$claims - mixed_claims) / (e$prem1 - mixed_prem)
stopifnot(identical(e$R, e$claims / e$prem1), mixed_claims > 0, mixed_prem > 0)
print(c(claims = e$claims, prem1 = e$prem1, mixed_claims = mixed_claims, mixed_prem1 = mixed_prem,
        R0 = e$R, without_mixed = without_mixed, delta_ratio = e$R - without_mixed), digits = 13)
