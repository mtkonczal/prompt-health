# =============================================================================
# test_d88_hold.R: Step 6 G1, the D88 hold-at-base sensitivity (R/30_d88_hold.R; prereg eptc_extension_score_decisions.md, D88 sensitivity
# and its December 12 addendum). Real data, default preset (D87 flags on). One base calibration, the extension's arm P (enhanced schedule,
# permanent offer response) scored with the flag off and on. Checks:
#   1. arm-P lines untouched: with the flag on, every element of the score but $d88 equals the flag-off score (timing and spec aside);
#   2. hold-off identity: an empty held set reproduces arm P's coverage and Medicaid/CHIP line;
#   3. gated families unaffected: no held member sits in a gated HIU, and the held coverage moves only by held members' mass;
#   4. held mass equals base for ungated eligible children (and all held members), checked against the coverage table;
#   5. conservation of total persons in every scope, band, unit set and convention;
#   6. the Medicaid/CHIP line equals ledger pricing of the held persons; the net swaps only that line; other lines carry and are labeled.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_d88_hold.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
options(datatable.auto.index = FALSE)   # subsets like tab[scope == "x"] would otherwise add index attributes and break identical() below
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pat) tryCatch({ force(expr); FALSE }, error = function(err) grepl(pat, conditionMessage(err), fixed = TRUE))
# v0.2.5 (W20): run on the locked L config. Bare cm_params() defaults leave the v0.1 scalar offer_kappa NA, so the offer
# response failed there (also on main, v0.2.4); L uses synthetic firms and offer_kappa_size.
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
bf <- cm_base_file(normalizePath("."), prm$base_file)
if (!file.exists(bf)) stop("Base person file not found: ", bf, call. = FALSE)
ok(isTRUE(prm$fam_pub_dominance), "L has the D87 gate on")
sch <- applicable_pct_schedules(); cl <- sch$current_law_2026; enh <- sch$enhanced
p <- readRDS(bf)
bc <- calibrate_baseline(p, prm, cl); rm(p); invisible(gc())

spec <- list(label = "arm_P", sched_scen = enh, offers = list(mode = "perm"))
t_off <- system.time(off <- score_policy(bc, spec))
t_on <- system.time(on <- score_policy(bc, c(spec, list(d88_hold_ungated = TRUE)), include = c("state", "eval")))
cat(sprintf("MEASURED score_policy arm P: flag off %.0fs, flag on %.0fs\n", t_off[["elapsed"]], t_on[["elapsed"]]))
ok(is.null(off$d88) && is.list(on$d88), "out$d88 exists only with the flag on")

# ---- 1. arm-P lines untouched ----------------------------------------------------------------------------------------------------
strip <- function(x) { x <- unclass(x); x$d88 <- NULL; x$state <- NULL; x$eval <- NULL; x$spec$d88_hold_ungated <- NULL; x$diagnostics$timing_s <- NULL; x }
ok(identical(strip(on), strip(off)), "1: every arm-P element of the score is identical with the flag on and off")

# ---- held set and gate ---------------------------------------------------------------------------------------------------------------
ss <- on$state; e <- on$eval; Fs <- ss$F; Fb <- bc$F; mem <- Fs$fam$mem
gated <- d88_gated_hiu(Fs); held <- d88_held_members(Fs, Fb)
ok(any(gated) && any(!gated), sprintf("both gated (%d) and ungated (%d) families exist", sum(gated), sum(!gated)))
ok(sum(held) == on$d88$held$n_members && sum(held) > 0, sprintf("held members: %d (%.3fM persons, %.3fM under 19)", sum(held), on$d88$held$persons_m, on$d88$held$persons_under19_m))
ok(!any(held & gated[mem$h]), "3: no held member is in a gated family")
ok(all(mem$pub[held]) && all(!held[!gated[mem$h] & !mem$pub]), "held = public-eligible members of ungated families")

# ---- member masses, and their identity with the arm-P coverage table -------------------------------------------------------------
ms <- d88_member_mass(Fs, e$fP); mb <- d88_member_mass(Fb, bc$base_eval$fP); ib <- match(mem$pid, Fb$fam$mem$pid)
fg <- p2_family_groups(Fs, e$fP, e$fk)$esi_priority
agg <- rowsum(ms[, D88_KINDS], mem$h, reorder = TRUE) / 1e6
ok(max(abs(agg - fg[, D88_KINDS])) < 1e-12, "member masses aggregate to p2_family_groups (esi_priority) per HIU")
ok(max(abs(rowSums(ms[, D88_KINDS]) - mem$wgt)) < 1e-6 * max(mem$wgt), "each member's mass sums to their weight")
mh <- ms; mh[held, ] <- mb[ib[held], ]                                    # the held member-level state
cv <- on$d88$coverage; cp <- on$coverage
fam_all <- function(tab, col) tab[scope == "families" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"][order(group)][match(D88_KINDS, group), get(col)]
ok(max(abs(fam_all(cv, "scen") - colSums(mh[, D88_KINDS]) / 1e6)) < 1e-9, "the held coverage table equals the member-level held state (families, ALL)")
ok(max(abs(fam_all(cv, "base") - fam_all(cp, "base"))) == 0, "the base column is arm P's base column")

# ---- 3. gated families unaffected (per HIU) ------------------------------------------------------------------------------------------
gh <- rowsum(mh[, D88_KINDS], mem$h, reorder = TRUE) / 1e6
ok(max(abs(gh[gated, ] - agg[gated, ])) == 0, "3: gated families' held group masses equal arm P exactly")
ok(max(abs(mh[!held, ] - ms[!held, ])) == 0, "3: non-held members (gated families and ineligible members) stay at arm P")

# ---- 4. held mass equals base ---------------------------------------------------------------------------------------------------------
kid <- mem$A_AGE < 19
for (sel in list(list(held & kid, "ungated eligible children"), list(held, "all held members"))) {
  ok(max(abs(colSums(mh[sel[[1]], , drop = FALSE]) - colSums(mb[ib[sel[[1]]], , drop = FALSE]))) < 1e-6, paste("4: held mass equals base by type for", sel[[2]]))
}
hm <- on$d88$held$mass
ok(max(abs(hm[members == "held under 19", held_m] - colSums(mb[ib[held & kid], ]) / 1e6)) < 1e-12, "4: reported held mass (under 19) equals base")
ok(max(abs(hm[members == "all held", arm_p_m] - colSums(ms[held, ]) / 1e6)) < 1e-12, "4: reported arm-P mass of held members is arm P's")
cat(sprintf("MEASURED hold effect, held members (M): %s\n", paste(sprintf("%s %+.4f", hm[members == "all held", type], hm[members == "all held", hold_effect_m]), collapse = ", ")))

# ---- 5. conservation of total persons -------------------------------------------------------------------------------------------------
tot <- function(tab) tab[convention == "esi_priority", .(p = sum(scen)), by = .(scope, fpl_def, unit_set, band)]
tot2 <- function(tab) tab[convention == "any_source", .(p = sum(scen[group != "DUAL_ESI_MCD"]) - sum(scen[group == "DUAL_ESI_MCD"])), by = .(scope, fpl_def, unit_set, band)]
for (f in list(tot, tot2)) {
  a <- merge(f(cv), f(cp), by = c("scope", "fpl_def", "unit_set", "band"), all = TRUE)
  ok(!anyNA(a) && max(abs(a$p.x - a$p.y)) < 1e-9, "5: total persons unchanged in every scope, band and unit set (both conventions)")
}
ok(identical(cv[scope == "singles"], cp[scope == "singles"]), "5: singles rows are untouched")

# ---- 2. hold-off identity ---------------------------------------------------------------------------------------------------------------
z <- d88_hold_apply(on, bc, ss, e, bc$prm, held = rep(FALSE, nrow(mem)))
ok(identical(z$coverage, on$coverage), "2: an empty held set reproduces arm P's coverage table exactly")
ok(isTRUE(all.equal(z$medicaid$scen$fed_B, on$ledger$medicaid$scen$fed_B, tolerance = 1e-14)) && isTRUE(all.equal(z$ledger$net_change_B, on$ledger$net_change_B, tolerance = 1e-14)),
   "2: an empty held set reproduces arm P's Medicaid/CHIP line and net")
zc <- z$ledger$cy[z$ledger$cy$line %in% on$ledger$cy$line, ]
ok(identical(zc$line, on$ledger$cy$line) && identical(zc$change_B[zc$line != "Medicaid/CHIP federal" & zc$line != "Net federal cost"],
             on$ledger$cy$change_B[on$ledger$cy$line != "Medicaid/CHIP federal" & on$ledger$cy$line != "Net federal cost"]), "2: carried lines are arm P's")

# ---- 6. Medicaid/CHIP line and ledger labels ----------------------------------------------------------------------------------------------
gf <- ledger_member_group(mem$A_AGE, mem$pe_medicaid_group, mem$pe_chip_eligible)
pers <- tapply(mh[, "MCD"], gf, sum); pers[is.na(pers)] <- 0
mod_f <- as.numeric(pers[LEDGER_A1$group]) / 1e6
mod_s <- tapply(ss$S$d$wgt * e$sP[, "MCD"], ledger_member_group(ss$S$d$A_AGE, ss$S$d$pe_medicaid_group, ss$S$d$pe_chip_eligible), sum)
mod_s <- as.numeric(mod_s[LEDGER_A1$group]); mod_s[is.na(mod_s)] <- 0; mod_s <- mod_s / 1e6
ok(max(abs(on$d88$medicaid$scen$modeled_m - (mod_s + mod_f))) < 1e-9, "6: held Medicaid/CHIP persons by group = singles + held family MCD mass")
ok(isTRUE(all.equal(on$d88$medicaid$base, on$ledger$medicaid$base)), "6: the Medicaid/CHIP base is arm P's base")
cy <- on$d88$ledger$cy; cyp <- on$ledger$cy
# Independent recomputation of the held Medicaid/CHIP dollars, member by member (ledger_medicaid pricing; R/18_ledger.R).
pz <- bc$prm; fm <- if (isTRUE(pz$ledger_state_fmap)) ledger_state_fmap() else NULL
ar <- if (is.null(pz$ledger_age_19_25_ratio)) NA_real_ else pz$ledger_age_19_25_ratio; dsh <- if (is.null(pz$ledger_dual_cost_share)) 0 else pz$ledger_dual_cost_share
price <- ledger_medicaid_fed_price(gf, mem$GESTFIPS, on$ledger$medicaid$per_enrollee, fm) * ledger_age_mult(mem$A_AGE, gf, ar)
price_d <- ledger_medicaid_fed_price(gf, mem$GESTFIPS, on$ledger$medicaid$per_enrollee, fm)
exp_dB <- sum(((mh[, "MCD"] - ms[, "MCD"]) * price + dsh * (mh[, "DUAL_ESI_MCD"] - ms[, "DUAL_ESI_MCD"]) * price_d)[held]) / 1e9
got_dB <- on$d88$medicaid$change_B - on$ledger$medicaid$change_B
ok(abs(got_dB - exp_dB) < 1e-9 * max(1, abs(exp_dB)), sprintf("6: held Medicaid/CHIP dollars equal member-level ledger pricing (%+.4fB vs arm P; dual share %.2f)", got_dB, dsh))
memo <- grepl("^Memo: held members'", cy$line)
ok(sum(memo) == 2L && identical(cy$line[!memo], cyp$line) && all(is.na(cy$carried_gap_persons_m[!memo])) && all(is.na(cy$change_B[memo])),
   "6: the ledger table keeps arm P's lines and adds two person-level memo rows")
ok(isTRUE(all.equal(cy$carried_gap_persons_m[memo], c(hm[members == "all held" & type == "ESI", hold_effect_m], hm[members == "all held" & type == "MKT", hold_effect_m]), tolerance = 0)),
   sprintf("6: memo rows give the carried ESI (%+.3fM) and Marketplace (%+.3fM) person gaps", cy$carried_gap_persons_m[memo][1], cy$carried_gap_persons_m[memo][2]))
ok(grepl("^PARTIAL", cy$source[cy$line == "Net federal cost"]) && isTRUE(on$d88$ledger$net_partial), "6: the net line is labeled partial")
cy <- cy[!memo, ]
im <- cy$line == "Medicaid/CHIP federal"; inet <- cy$line == "Net federal cost"
ok(isTRUE(all.equal(cy$change_B[inet], on$ledger$net_change_B - on$ledger$medicaid$change_B + on$d88$medicaid$change_B, tolerance = 1e-14)), "6: net = arm-P net with the Medicaid/CHIP change swapped")
ok(identical(cy$change_B[!im & !inet], cyp$change_B[!im & !inet]) && all(grepl("carried from arm P", cy$source[!im & !inet])) && grepl("D88 hold", cy$source[im]),
   "6: PTC, ESI and other lines are carried from arm P and labeled")
cat(sprintf("MEASURED Medicaid/CHIP change: arm P %+.3fB, D88 %+.3fB; net arm P %+.2fB, D88 %+.2fB\n",
            on$ledger$medicaid$change_B, on$d88$medicaid$change_B, on$ledger$net_change_B, on$d88$ledger$net_change_B))

# ---- refusals -----------------------------------------------------------------------------------------------------------------------------
prm_off <- bc$prm; prm_off$fam_pub_dominance <- FALSE
ok(errs(d88_hold_apply(on, bc, ss, e, prm_off), "defined on the D87 code"), "refuses without the D87 gate")
ok(errs(score_policy(bc, list(sched_scen = enh, d88_hold_ungated = "yes")), "TRUE or FALSE"), "refuses a non-logical flag")
cat("All D88 hold tests passed.\n")
