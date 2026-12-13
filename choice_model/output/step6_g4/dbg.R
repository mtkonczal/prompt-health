suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
cfgL <- "choice_model/config/v02_literature.R"
prmN <- cm_params_from_config(cfgL); prmS <- cm_params_from_config(cfgL, po_employer_access = "small_group")
bcf <- "/private/tmp/claude-501/s/329958064705/scratchpad/g4/bcL.rds"
if (file.exists(bcf)) bc <- readRDS(bcf) else { people <- readRDS(cm_base_file(file = prmN$base_file)); bc <- calibrate_baseline(people, prmN, applicable_pct_schedules()$current_law_2026); saveRDS(bc, bcf) }
cl <- applicable_pct_schedules()$current_law_2026
S <- bc$S; F <- bc$F; L0 <- bc$b0$L; V0 <- bc$V0; fac <- bc$factors_base
att <- function(cfg) list(S = po_attach_singles(S, cfg, L0), F = po_attach_families(F, cfg, L0))
dv <- list(ds = ifelse(S$d$elig_esi, 0.2, 0), d1 = ifelse(F$fam$hiu$offer1, 0.15, 0), d2 = ifelse(F$fam$hiu$offer2, 0.1, 0))
a <- att(po_config()); au <- att(po_config(q_esi_override = 1e6))
eN <- po_eval_mix(a$S, a$F, prmN, cl, fac, NULL, V0, dv); eU <- po_eval_mix(au$S, au$F, prmS, cl, fac, NULL, V0, dv)
ds <- abs(eU$sP - eN$sP); df <- abs(eU$fP - eN$fP)
cat("sP max", max(ds), "fP max", max(df), "R", eU$R / eN$R - 1, "\n")
i <- which.max(apply(ds, 1, max)); print(S$d[i, .(elig_esi, NOEMP, esi_cost_post, income)]); print(rbind(eN$sP[i, ], eU$sP[i, ])); print(eU$po$esi$s_pi[i])
h <- which.max(apply(df, 1, max)); print(F$fam$hiu[h, .(offer1, offer2, income)]); print(signif(rbind(eN$fP[h, ], eU$fP[h, ]), 4))
s1 <- po_s_eval(au$S, S$d, prmS, cl, po_ctx(au$S, NULL, fac), FALSE); cat("beta", cm_choice_beta(prmS), "\n")
sV <- cm_base_utility(S$d, prmS, s1$sp, S$mom); print(sV[i, ])
