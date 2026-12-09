# EXPLORATORY (not a reported score). Stop rule: closes when the net-cost difference between "enhanced + public option" and "enhanced alone" (2026, d72,
# central plan) is split into additive lines with residual < $0.5B, forward and reverse order.
# Net change = PTC gross + Medicaid + ESI offset (ledger identity), so the PTC change is split sequentially in steps a-d on FROZEN evaluations (a
# score_policy call cannot hold choices fixed); e and f are the ledger differences. Steps (cumulative, in this order):
#   a  benchmark rule only: credits at the plan's benchmark ratio (statute), private prices and all choices at the enhanced-alone equilibrium
#   b  private price response: private premium factors move to the PO equilibrium (rho cut plus the pool index), choices held
#   c  plan mix: the PO equilibrium's public share within each column; credit capped at the public gross premium for the switchers; column totals held
#   d  enrollment: column totals move to the PO equilibrium (entry and exit, by origin)
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_decomp.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params(); root <- normalizePath("."); sch <- applicable_pct_schedules(); sched <- sch$enhanced
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, sch$current_law_2026)
run <- function(po = NULL) score_policy(bc, c(list(label = "x", sched_scen = sched), if (!is.null(po)) list(po = po)), include = c("state", "eval"))
rr <- run(); rp <- run(po_config()); r0 <- run(po_config(rho = 0))
rof <- score_policy(bc, list(label = "x", sched_scen = sched, offers = list(mode = "perm"), po = po_config()), include = c("state", "eval"))
er <- rr$eval; ep <- rp$eval; S <- rp$state$S; F <- rp$state$F; Sr <- rr$state$S; Fr <- rr$state$F
stopifnot(identical(S$d$pid, Sr$d$pid))
x <- ep$po; po <- S$po; fvR <- er$factors; fvP <- ep$factors
ratS <- po_bench_ratio(x$bench_ratio, po$rows$rSmin, po$rows$avail, po, po$rows$exit)
ratF <- po_bench_ratio(x$bench_ratio, F$po$rows$rSmin, F$po$rows$avail, po, F$po$rows$exit)
gross_po <- tier_gross(S$d$bench_own, x$fpo, tier_ratio(S$d$GESTFIPS, prm))
H <- nrow(F$fam$hiu); fw <- F$fam$hiu$W / F$fam$hiu$n_mod
PiF <- ep$po$fwpub / pmax(ep$fP, 1e-300); PiF[ep$fP <= 0] <- 0; PiS <- x$Pi
mkev <- function(fl) {
  facv <- if (fl$fac) fvP else fvR; fvS <- tier_factor(facv)[["S"]]
  sp <- cm_premiums(S$d, prm, sched, factor = facv, bench_vec = S$d$bench_own * fvS * (if (fl$bench) ratS else 1))
  bf <- if (fl$bench) fvS * ratF else NULL
  fp <- fm_premiums(F$fam, prm, sched, factor = facv, bench_fac = bf)
  Ps <- if (fl$ch) ep$sP else er$sP; Pf <- if (fl$ch) ep$fP else er$fP
  list(s = list(sp = sp, P = Ps, Pi = if (fl$pi) PiS else 0 * PiS, gross_po = gross_po),
       f = list(fp = fp, P = Pf, Pi = if (fl$pi) PiF else 0 * PiF, fpo = x$fpo, bfac = bf, fac = facv))
}
ptc <- function(fl) { e <- mkev(fl); (sum(ptcf_s_state(S, e$s, 1)) + sum(ptcf_f_state(e$f, F$fam, e$f$fac, 1, sched))) / 1e9 }
steps <- c(a = "bench", b = "fac", c = "pi", d = "ch")
seqpieces <- function(ord) {
  fl <- list(bench = FALSE, fac = FALSE, pi = FALSE, ch = FALSE); prev <- ptc(fl); out <- numeric(0)
  for (k in ord) { fl[[steps[[k]]]] <- TRUE; cur <- ptc(fl); out[k] <- cur - prev; prev <- cur }
  list(pieces = out, start = ptc(list(bench = FALSE, fac = FALSE, pi = FALSE, ch = FALSE)), end = prev)
}
fwd <- seqpieces(c("a", "b", "c", "d")); rev <- seqpieces(c("d", "c", "b", "a"))
l_ref <- rr$ledger; l_po <- rp$ledger
cat(sprintf("PTC state check: start %.4f vs ledger ref %.4f; end %.4f vs ledger PO %.4f\n", fwd$start, l_ref$ptc$scen$total_B, fwd$end, l_po$ptc$scen$total_B))
# ---- origin split of step d (forward order: all of a, b, c already on) ----
e <- mkev(list(bench = TRUE, fac = TRUE, pi = TRUE, ch = FALSE))
cred_s <- (1 - PiS[, 1:3]) * sapply(c("B", "S", "G"), function(t) pmin(e$s$sp$ptc, e$s$sp$gross[, t])) + PiS[, 1:3] * pmin(e$s$sp$ptc, gross_po)
colnames(cred_s) <- c("mB", "mS", "mG")
grp_s <- c(UN = "UN", MCD = "MCD", ESI = "ESI", mB = "MKT", mS = "MKT", mG = "MKT", oB = "OFF", oS = "OFF", oG = "OFF")
dP <- ep$sP[, names(grp_s)] - er$sP[, names(grp_s)]; pos <- pmax(dP, 0); neg <- pmax(-dP, 0); N <- rowSums(neg); N[N == 0] <- Inf
cs <- cbind(matrix(0, nrow(dP), ncol(dP), dimnames = dimnames(dP))); cs[, colnames(cred_s)] <- cred_s
inflow_c <- rowSums(pos * cs)                      # sum_a pos_a c_a
by_origin <- function(pos, neg, cs, grp, w) {      # exact coupling: unit entering a comes from b with probability neg_b / N
  N <- rowSums(neg); N[N == 0] <- Inf; inflow <- rowSums(pos * cs); posum <- rowSums(pos)
  sapply(unique(grp), function(g) { b <- names(grp)[grp == g]; sum(w * rowSums(sweep(neg[, b, drop = FALSE], 1, N, "/") * (inflow - posum * cs[, b, drop = FALSE]))) })
}
o_s <- by_origin(pos, neg, cs, grp_s, S$d$wgt) / 1e9
fam_g <- c(UN = "UN", PUB = "MCD", ECD1 = "MCD", ECD2 = "MCD", EF1 = "ESI", EF2 = "ESI", EPO1 = "ESI", EPO2 = "ESI", S1 = "SPLIT", S2 = "SPLIT", S12 = "SPLIT",
           SPO1 = "SPLIT", SPO2 = "SPLIT", SPO12 = "SPLIT", mB = "MKT", mS = "MKT", mG = "MKT", SM1B = "MKT", SM1S = "MKT", SM1G = "MKT", SM2B = "MKT", SM2S = "MKT", SM2G = "MKT",
           oB = "OFF", oS = "OFF", oG = "OFF")
cf <- matrix(0, H, length(fam_g), dimnames = list(NULL, names(fam_g)))
for (a in intersect(c("mB", "mS", "mG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G"), names(fam_g))) {
  Pa <- 0 * ep$fP; Pa[, a] <- 1; ev <- e$f; ev$P <- Pa
  cf[, a] <- ptcf_f_state(ev, F$fam, e$f$fac, 1, sched) / fw
}
dF <- ep$fP[, names(fam_g)] - er$fP[, names(fam_g)]
o_f <- by_origin(pmax(dF, 0), pmax(-dF, 0), cf, fam_g, fw) / 1e9
og <- tapply(c(o_s, o_f), c(names(o_s), names(o_f)), sum)
cat(sprintf("origin split of step d (B): %s; sum %.4f vs step d %.4f\n", paste(sprintf("%s %.2f", names(og), og), collapse = ", "), sum(og), fwd$pieces[["d"]]))
# ---- table ----
net_ref <- l_ref$net_change_B; net_po <- l_po$net_change_B
med <- l_po$medicaid$change_B - l_ref$medicaid$change_B; esi <- -(l_po$esi$revenue_gain_B - l_ref$esi$revenue_gain_B)
# ESI line split (review F): workers whose employer drops the offer vs workers who decline a still-offered plan. The decline part is the line evaluated with the
# drop vectors removed at the same factors; the drop part is the remainder. In the central run (no offer response) the drop part is zero.
esi_split <- function(r) {
  e <- r$eval; ss <- r$state
  if (is.null(r$offers)) return(c(decline = -(r$ledger$esi$revenue_gain_B - l_ref$esi$revenue_gain_B), drops = 0))
  ep_ <- eval_both_po(ss$S, ss$F, prm, sched, e$factors, e$po$L_po); lp <- ledger_compute(bc, ss, ep_, e$factors, NULL, sched, NULL)
  c(decline = -(lp$esi$revenue_gain_B - l_ref$esi$revenue_gain_B), drops = -(r$ledger$esi$revenue_gain_B - lp$esi$revenue_gain_B))
}
es_c <- esi_split(rp); es_o <- esi_split(rof)
bk <- if (!is.null(l_po$public_option)) l_po$public_option$backstop_B + l_po$public_option$startup_B else 0
tab <- data.table(line = c("Enhanced alone: net federal cost change", "a benchmark rule", "b private price response (rho and pool index)", "c plan mix (credit capped at public gross)",
                           "d enrollment (entry and exit)", "e Medicaid/CHIP line", "f ESI exclusion offset (all: decline a still-offered plan; no offer response here)", "public backstop and start-up", "Enhanced + public option: net (sum)", "Enhanced + public option: net (ledger)", "Residual"),
                  forward_B = c(net_ref, fwd$pieces[c("a", "b", "c", "d")], med, esi, bk, NA, net_po, NA), reverse_B = c(NA, rev$pieces[c("a", "b", "c", "d")], NA, NA, NA, NA, NA, NA))
tab[9, forward_B := net_ref + sum(fwd$pieces) + med + esi + bk]; tab[11, forward_B := tab[9, forward_B] - net_po]
print(tab[, lapply(.SD, function(z) if (is.numeric(z)) round(z, 3) else z)])
cat(sprintf("reverse-order residual %.3f (sum of PTC pieces %.3f vs forward %.3f)\n", sum(rev$pieces) - sum(fwd$pieces), sum(rev$pieces), sum(fwd$pieces)))
cat(sprintf("side run, rho = 0: net %.2f B (central %.2f); phi_S %.4f vs %.4f\n", r0$ledger$net_change_B, net_po, r0$eval$phi, ep$phi))
cat(sprintf("benchmark: private silver factor ref %.4f, PO %.4f (%.1f%%); effective benchmark ratio mean (enrollee-weighted) %.4f\n", tier_factor(fvR)[["S"]], tier_factor(fvP)[["S"]], 100 * (tier_factor(fvP)[["S"]] / tier_factor(fvR)[["S"]] - 1), po_bench_enrollee_ratio(S, F, ep)))
cat(sprintf("offer-response arm (perm kappa): net %.2f B; ESI line change vs enhanced alone %.2f B = workers declining a still-offered plan %.2f + workers whose employer drops the offer %.2f\n",
            rof$ledger$net_change_B, sum(es_o), es_o[["decline"]], es_o[["drops"]]))
cat(sprintf("central arm ESI line change %.2f B: decline %.2f, drops %.2f\n", sum(es_c), es_c[["decline"]], es_c[["drops"]]))
saveRDS(list(tab = tab, origin = og, fwd = fwd, rev = rev), "choice_model/output/po_decomp_exploratory.rds")
