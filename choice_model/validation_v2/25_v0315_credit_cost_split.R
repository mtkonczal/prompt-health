# 25_v0315_credit_cost_split.R: splits the added credits under permanent enhanced credits (2026 terms) between current and new enrollees.
# Arguments: solved premium factors B,S,G and total added credits ($B) from the candidate's scorecard run. About one minute.
#   Rscript choice_model/validation_v2/25_v0315_credit_cost_split.R 0.975274990901478,0.966448758517886,0.975274990901478 48.4459315545731
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L); options(width=200)
for (f in sort(list.files("choice_model/R","^[0-9].*[.]R$",full.names=TRUE))) source(f)
sch <- applicable_pct_schedules(); prm <- cm_params_from_config("choice_model/config/v0315_literature.R"); bf <- cm_base_file(normalizePath("."), prm$base_file)
cfac <- as.numeric(strsplit(commandArgs(TRUE)[1], ",")[[1]]); fac <- c(B=cfac[1],S=cfac[2],G=cfac[3]); total <- as.numeric(commandArgs(TRUE)[2]); print(fac)
bc <- calibrate_baseline(readRDS(bf), prm, sch$current_law_2026); S <- bc$S; F <- bc$F; prm <- bc$prm; one <- c(B=1,S=1,G=1)
es <- function(s, f) eo_s_eval(S, S$d, prm, s, f, FALSE, need_L=FALSE); ef <- function(s, f) eo_f_eval(F, F$fam, prm, s, f, character(0), need_L=FALSE)
s0 <- es(sch$current_law_2026, one); f0 <- ef(sch$current_law_2026, one); s1 <- es(sch$enhanced, fac); f1 <- ef(sch$enhanced, fac)
swapP <- function(e1, e0) { e1$P <- e0$P; e1 }
A <- c(ptcf_s_state(S, s0, 1), ptcf_f_state(f0, F$fam, one, 1, sch$current_law_2026))
if (!is.null(f0$fk)) { m1 <- f1; m1$P <- f0$P; m1$fk$Pi <- f0$fk$Pi; m1$fk$Pk <- f0$fk$Pk } else m1 <- swapP(f1, f0)
B <- c(ptcf_s_state(S, swapP(s1, s0), 1), ptcf_f_state(m1, F$fam, fac, 1, sch$enhanced))
C <- c(ptcf_s_state(S, s1, 1), ptcf_f_state(f1, F$fam, fac, 1, sch$enhanced))
V0 <- eo_setup(S, F, prm); chk <- c(proj_ptc_full(S,F,prm,V0,sch$current_law_2026,one)$B, proj_ptc_full(S,F,prm,V0,sch$enhanced,fac)$B)
stopifnot(abs(chk - c(sum(A), sum(C))/1e9) < 1e-6)
fpl <- c(S$d$fpl_proj, F$fam$hiu$fpl_proj); stopifnot(length(fpl) == length(A))
g <- cut(fpl, c(-Inf,1.5,2,2.5,3,4,Inf), right=FALSE, labels=c("<150","150-200","200-250","250-300","300-400","400+")); if (max(fpl, na.rm=TRUE) > 100) g <- cut(fpl/100, c(-Inf,1.5,2,2.5,3,4,Inf), right=FALSE, labels=levels(g))
r <- data.table(fpl=g, base=A/1e9, same_people=(B-A)/1e9, new_enrollees=(C-B)/1e9)[, lapply(.SD, sum), keyby=fpl]
r <- rbind(r, r[, c(list(fpl="All"), lapply(.SD, sum)), .SDcols=2:4]); print(r, digits=3)
cat(sprintf("offer changes (total less the above): %.2f of %.2f\n", total - r[fpl=="All", same_people + new_enrollees], total))
fwrite(r, "results/v0315_stage4/credit_cost_split_2026.csv")
