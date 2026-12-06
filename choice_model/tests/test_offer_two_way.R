# =============================================================================
# test_offer_two_way.R   (NewPath Phase 4, T2d; R/11_employer_offers.R eo_gain_*, prm$offer_two_way / offer_gain_scale)
# Part 1: parameters. Part 2 (real person file, base calibration, no refit; the scenario evaluations use the enhanced schedule and the REVERSE
# (credit contraction) at the 60437 kappa, one WTP pass, only to exercise the mechanism):
#   - build_singles / build_families with gain_pids = NULL equal the default (bit-identity hooks);
#   - the full-offer universe keeps rows, pids, holder slots; adds offers only to workers with wages and no offer; no HIU has more than two offers;
#   - offer_gain_scale = 0 through the two-way machinery reproduces the one-way run (premium factor, R, enrollment, offers lost) to 1e-9;
#   - under the enhanced schedule (dW < 0 almost everywhere) gains are tiny; under a credit CONTRACTION (dW > 0) gains are positive, only in cells with
#     dWbar > 0, probabilities are in [0, 1), persons are conserved, and employer-sponsored coverage rises against the one-way run.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_offer_two_way.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
ok(identical(cm_params()$offer_two_way, FALSE) && cm_params()$offer_gain_scale == 1 && errs(cm_params(offer_two_way = NA)) && errs(cm_params(offer_gain_scale = -1)), "defaults offer_two_way FALSE, scale 1; bad values are errors")
root <- normalizePath("."); p <- readRDS(cm_base_file(root)); sch <- applicable_pct_schedules(); cl <- sch$current_law_2026; en <- sch$enhanced
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R")); plans <- build_plan_designs(p, prm)
ok(identical(build_singles(p, prm)$d, build_singles(p, prm, gain_pids = NULL)$d), "build_singles(gain_pids = NULL) equals the default")
fa <- build_families(p, prm); fb <- build_families(p, prm, gain_pids = NULL)
ok(identical(fa$hiu, fb$hiu) && identical(fa$mem, fb$mem), "build_families(gain_pids = NULL) equals the default")
S <- setup_singles(p, prm, cl, plans); F <- setup_families(p, prm, cl, plans); b <- eval_both(S, F, prm, cl, 1)
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
gain <- eo_gain_universe(S, F, p, prm, plans)
G <- gain$F$fam$hiu; H0 <- F$fam$hiu
ok(identical(gain$S$d$pid, S$d$pid) && identical(gain$F$fam$mem$pid, F$fam$mem$pid), "universe: same singles and member rows")
ok(all(gain$S$d$elig_esi[S$d$elig_esi %in% TRUE]) && all(G$offer1[H0$offer1]) && all(G$offer2[H0$offer2]) && identical(G$pid1[H0$offer1], H0$pid1[H0$offer1]) && identical(G$pid2[H0$offer2], H0$pid2[H0$offer2]), "universe: every holder keeps its offer and its slot")
ok(!any(G$offer2 & !G$offer1), "universe: slot 2 is never filled without slot 1")
nh <- gain$nh; pw <- p[match(nh$pid, p$pid)]
ok(nrow(nh) > 1000 && all(pw$WSAL_VAL > 0 & pw$A_AGE >= 19 & pw$A_AGE <= 64 & !(pw$NOW_OWNGRP %in% 1 | pw$ESICOULD %in% 1)), sprintf("gainers (%d rows, %.1fM workers): wage earners 19-64 with no offer", nrow(nh), sum(nh$wgt) / 1e6))
ok(all(!duplicated(nh[, .(src, row)])), "gainers are unique per slot")
tot <- function(x, g) sum(x$s_enr[group == g, predicted]) + sum(x$f_enr[group == g, predicted])
# one-way vs two-way(scale 0) on the enhanced schedule
kap <- prm$offer_kappa
run <- function(prm_x, sb, ss, gn) eo_scenario(S, F, prm_x, sb, ss, b$R, kap, V0 = V0, h = h, passes = 1, base = b, gain = gn)
e1 <- run(prm, cl, en, NULL)
prm0 <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), offer_two_way = TRUE, offer_gain_scale = 0)
e0 <- run(prm0, cl, en, gain)
ok(abs(e0$phi - e1$phi) < 1e-9 && abs(e0$R - e1$R) < 1e-9 && max(abs(e0$passes$offers_lost_m - e1$passes$offers_lost_m)) < 1e-9, "scale 0 reproduces the one-way premium factor, R and offers lost (1e-9)")
ok(all(vapply(c("UN", "MCD", "ESI", "MKT", "OFF"), function(g) abs(tot(e0, g) - tot(e1, g)) < 1e-7, NA)), "scale 0 reproduces the one-way enrollment by group (1e-7 million)")
# enhanced schedule, scale 1: dW < 0 almost everywhere, so few gains
prm1 <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), offer_two_way = TRUE)
e2 <- run(prm1, cl, en, gain)
ok(e2$passes$gained_m >= 0 && e2$passes$gained_m < 0.5, sprintf("enhanced schedule: offers gained %.4fM (dW < 0 nearly everywhere)", e2$passes$gained_m))
# credit contraction (base = enhanced, scenario = current law): dW > 0
e3 <- run(prm, en, cl, NULL); e4 <- run(prm1, en, cl, gain)
gp <- e4$gainers; cw <- e4$holders[, .(P0 = P0[1], dWbar = dWbar[1]), by = cell]
ok(e4$passes$gained_m > 0.01, sprintf("credit contraction: offers gained %.3fM workers", e4$passes$gained_m))
ok(all(gp$g >= 0 & gp$g < 1) && all(gp$g[gp$g > 0] > 0) && all(cw$dWbar[match(gp$cell[gp$g > 0], cw$cell)] > 0), "gain probabilities in [0, 1) and positive only in cells with dWbar > 0")
ok(all(vapply(c("UN", "MCD", "ESI", "MKT", "OFF"), function(g) is.finite(tot(e4, g)), NA)) && abs(sum(sapply(c("UN", "MCD", "ESI", "MKT", "OFF"), function(g) tot(e4, g))) - sum(sapply(c("UN", "MCD", "ESI", "MKT", "OFF"), function(g) tot(e3, g)))) < 1e-6, "persons conserved across the one-way and two-way evaluations")
ok(tot(e4, "ESI") > tot(e3, "ESI") && tot(e4, "UN") < tot(e3, "UN") + 1e-9, sprintf("credit contraction: employer coverage rises (%.3fM -> %.3fM), uninsured does not rise", tot(e3, "ESI"), tot(e4, "ESI")))
# gain-driver variants (reviewer C1): own_nonholders and all, on the credit contraction; the gainers' own WTP change is computed in the universe
gain$base <- list(S = gain$S, F = gain$F, V0 = gain$V0, nh = gain$nh)
for (dw in c("own_nonholders", "all")) {
  pdw <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), offer_two_way = TRUE, offer_gain_dw = dw)
  ex <- run(pdw, en, cl, gain)
  ok(is.finite(ex$passes$gained_m) && ex$passes$gained_m >= 0 && all(ex$gainers$g >= 0 & ex$gainers$g <= 1), sprintf("offer_gain_dw = %s: offers gained %.3fM, probabilities in [0, 1]", dw, ex$passes$gained_m))
}
ok(errs(cm_params(offer_gain_dw = "bogus")), "a bad offer_gain_dw is an error")
cat(sprintf("info: contraction one-way offers lost %.3fM, two-way offers lost %.3fM, gained %.3fM; ESI %+.3fM, UN %+.3fM, MKT %+.3fM\n", e3$passes$offers_lost_m, e4$passes$offers_lost_m, e4$passes$gained_m,
            tot(e4, "ESI") - tot(e3, "ESI"), tot(e4, "UN") - tot(e3, "UN"), tot(e4, "MKT") - tot(e3, "MKT")))
cat("\nALL PASSED: test_offer_two_way\n")
