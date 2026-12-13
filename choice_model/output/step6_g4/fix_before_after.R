# G4 code-error fixes, before/after at fixed base factors, no offer drops (EXPLORATORY; no parameter changes). Same setup as the G4 review diag2.R.
setwd("/Users/mtkonczal/Documents/GitHub/prompt-health")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
cfgL <- file.path(getwd(), "choice_model/config/v02_literature.R")
prmN <- cm_params_from_config(cfgL); prmS <- cm_params_from_config(cfgL, po_employer_access = "small_group")
people <- readRDS(cm_base_file(file = prmN$base_file)); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(people, prmN, cl)
S <- bc$S; F <- bc$F; L0 <- bc$b0$L; fac <- bc$factors_base
a <- list(S = po_attach_singles(S, po_config(), L0), F = po_attach_families(F, po_config(), L0))
cat("offer_gain_dw", prmS$offer_gain_dw, " esi_decline_passthrough", prmS$esi_decline_passthrough, " q_esi", a$S$po$q_esi, "\n")
# ---- Fix 2: gainers' base offer value
p <- p2_person_file(bc)
gN <- eo_gain_universe(S, F, copy(p), prmS, bc$plans); gP <- eo_gain_universe(a$S, a$F, copy(p), prmS, bc$plans)
gB <- p2_gain_base_noplan(gP)
pick <- function(w, nh) ifelse(nh$src == "s", w$s[nh$row], ifelse(nh$src == "f1", w$f1[nh$row], w$f2[nh$row]))
nh <- gP$nh; wN <- pick(eo_wtp(gN$S, gN$F, gN$V0, prmS, cl, fac, targets = gN$nh), nh)
wP <- pick(eo_wtp(gP$S, gP$F, gP$V0, prmS, cl, fac, targets = nh), nh)
wB <- pick(eo_wtp(gB$S, gB$F, gB$V0, prmS, cl, fac, targets = nh), nh)
ww <- nh$wgt; sm <- nh$NOEMP %in% 1:3
mm <- function(x) sprintf("mean $%.0f all, $%.0f small-firm, $%.0f other", weighted.mean(x, ww), weighted.mean(x[sm], ww[sm]), weighted.mean(x[!sm], ww[!sm]))
cat(sprintf("Gainers %d (%.2fM CPS wgt). Base offer value minus the no-plan value: BEFORE (plan's universe) %s; AFTER (gain$base without the plan) %s; max |after| %.2e\n",
            nrow(nh), sum(ww) / 1e6, mm(wP - wN), mm(wB - wN), max(abs(wB - wN))))
cat(sprintf("Gainers' own dW at fixed factors and the same schedule (scenario value minus base value): BEFORE %s; AFTER %s\n", mm(wP - wP), mm(wP - wB)))
# ---- Fix 3: exclusion line
eS <- po_eval_mix(a$S, a$F, prmS, cl, fac); e0 <- eval_both(S, F, prmS, cl, fac)
strip <- function(e) { e$po$esi <- NULL; e }
mt <- ledger_mtr(S, F)
for (k in c("before", "after")) {
  e1 <- if (k == "before") strip(eS) else eS
  t1 <- ledger_esi_tax_state(S, F, e1, prmS, prmS$esi_prem_growth_2026, mt); t0 <- ledger_esi_tax_state(S, F, e0, prmS, prmS$esi_prem_growth_2026, mt)
  xs <- po_exclusion_split(S, F, e1, e0, e1, e0, 2026L, prmS, mt)
  gch <- ledger_esi_change(t0, t1, t1, prmS$esi_decline_passthrough)
  cat(sprintf("%s: ESI premium base %.2f $B (pairing %.2f, change %+.2f); exclusion line change (cost, - = saving) total %+.2f $B [voluntary employer gain %+.2f (x passthrough), employee gain %+.2f]; employer-part gain before passthrough %+.2f\n",
              toupper(k), t1$base_B, t0$base_B, t1$base_B - t0$base_B, xs[["total"]], gch$voluntary["total", "employer"], gch$voluntary["total", "employee"], (t0$tax_parts_B - t1$tax_parts_B)[1, "employer"]))
}
cat(sprintf("public employer persons %.3fM (fixed factors, no drops)\n", po_esi_persons(S, F, eS) / 1e6))
