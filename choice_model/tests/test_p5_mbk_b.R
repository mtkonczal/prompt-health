# =============================================================================
# DRAFT test (parse-checked only, NEVER RUN) for mBk STAGE B: the composite through the credit outlay (proj_ptc_full), the ledger PTC split and member probabilities, p2_ptc_own_mkt, and
# the score_policy refusals. Design: p5_medikids_design.md v9 (stage B). Eval level (no score_policy run, no premium loop): about two minutes plus three state builds.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p5_mbk_b.R
# The score_policy-level checks (OFF identity of the outputs, mask identity) are in check_mbk_stageb_identity.R (not a gate test: full premium loops).
# Header TODO when moved to tests/: record measured wall time here.
# =============================================================================
.t_start <- proc.time()[["elapsed"]]
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr, pattern = NULL) { r <- tryCatch({ force(expr); NULL }, error = function(e) conditionMessage(e)); !is.null(r) && (is.null(pattern) || grepl(pattern, r, fixed = TRUE)) }
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
p <- readRDS(bf); prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
cat("calibrating the base (one time)...\n")
bc <- calibrate_baseline(p, prm, cl, p_file = bf); prm <- bc$prm; sched <- bc$sched_base
mod <- p5_medikids(credit = "enrolled_only")   # the AS-WRITTEN credit rule (36B(c)(2)(D)); mBk refuses "bar"

outs <- function(ss) {              # everything stage B touches, at eval level (factor 1, no offers)
  e <- eval_both(ss$S, ss$F, prm, sched, 1)
  pf <- proj_ptc_full(ss$S, ss$F, prm, ss$V0, sched, 1, NULL)
  ls <- ledger_liability(ss$S, ss$F); sp <- ledger_ptc_split(ss$S, ss$F, prm, ss$V0, sched, 1, NULL, ls$s, ls$h)
  own <- p2_ptc_own_mkt(ss$S, ss$F, e, 1)
  mp <- sapply(fm_types, function(t) ledger_member_prob(ss$F, e$fP, t, e$fk))
  ee <- if (is.null(ss$F$k)) NULL else eo_f_eval(ss$F, ss$F$fam, prm, sched, 1, character(0))
  list(e = e, pf = pf, sp = sp, own = own, mp = mp, ee = ee, k = ss$F$k, fam_fpl = ss$F$fam$hiu$fpl_proj)
}
ss <- build_scenario_state(bc, mod); o_off <- outs(ss); rm(ss); invisible(gc())
ss <- build_scenario_state(bc, mod, mk_family_alt = TRUE, mk_test_mask_k = TRUE); o_mask <- outs(ss); rm(ss); invisible(gc())
ss <- build_scenario_state(bc, mod, mk_family_alt = TRUE); o_on <- outs(ss); F_on <- ss$F; rm(ss); invisible(gc())

# ---- S1: zero-policy identity with mBk ON (every k variant unavailable): bit-identical to the OFF path at every consumer ----
ok(!is.null(o_mask$e$fk) && isTRUE(o_mask$k$mask_K) && all(o_mask$e$fk$Pi == 0), "S1: the masked state carries F$k with every k variant unavailable (pi = 0)")
ok(identical(o_mask$e$fP, o_off$e$fP) && identical(o_mask$e$R, o_off$e$R) && identical(o_mask$e$claims, o_off$e$claims) && identical(o_mask$e$prem1, o_off$e$prem1) && identical(as.data.frame(o_mask$e$f_enr), as.data.frame(o_off$e$f_enr)),
   "S1: eval_both (probabilities, R, claims, premium pool, enrollment) is bit-identical to the OFF path")
ok(identical(o_mask$pf, o_off$pf) && identical(o_mask$sp, o_off$sp) && identical(o_mask$own, o_off$own) && identical(o_mask$mp, o_off$mp),
   "S1: proj_ptc_full, the ledger PTC split, p2_ptc_own_mkt and the member probabilities are bit-identical to the OFF path")

# ---- S0: credit-setting refusal: mBk is consistent only with the as-written credit rule ----
ok(errs(build_scenario_state(bc, p5_medikids(credit = "bar"), mk_family_alt = TRUE), "enrolled_only"), "S0: mk_family_alt stops under credit = \"bar\" (the k variant gives the reverted children the base credit, consistent only with enrolled_only)")
ok(all(mod(data.table::copy(p))$ptc_mk_keep[mod(data.table::copy(p))$mk_new %in% TRUE]), "S0: the as-written modifier sets ptc_mk_keep on every newly eligible child")

# ---- S2: member-level conservation with mBk ON ----
ok(max(abs(rowSums(o_on$mp) - 1)) < 1e-9 && max(abs(rowSums(o_off$mp) - 1)) < 1e-9, sprintf("S2: every member's type probabilities sum to 1 with mBk ON (max abs dev %.2e) and OFF", max(abs(rowSums(o_on$mp) - 1))))
kk <- o_on$k$kk; km <- F_on$fam$mem; im <- which(km$h %in% kk)
ok(abs(sum(km$wgt[im] * o_on$mp[im, "MKT"]) - sum(km$wgt[im] * o_off$mp[im, "MKT"])) > 0, "S2: the member probabilities on k-eligible HIUs differ between ON and OFF (the k variant moves mass; non-vacuous)")

# ---- S2b: under the k covers no member of the six composite columns has an ESI type (so ledger_esi_state needs no k term), and the M covers likewise ----
for (a_k in FM_ALTS_K) {
  tyk <- fm_member_type(a_k, fm_member_cover(o_on$k$fam$mem, a_k)); tym <- fm_member_type(a_k, fm_member_cover(F_on$fam$mem, a_k))
  ok(!any(tyk == "ESI") && !any(tym == "ESI"), sprintf("S2b: column %s has no ESI-type member under the k covers or the M covers", a_k))
}

# ---- S3: the credit outlay paths agree and the k term is only at or below max_fpl ----
ok(abs(o_on$sp$total_B - o_on$pf$B) < 1e-9 && abs(o_off$sp$total_B - o_off$pf$B) < 1e-9, sprintf("S3: ledger PTC split total equals proj_ptc_full with mBk ON (diff %.2e $B) and OFF", abs(o_on$sp$total_B - o_on$pf$B)))
ok(o_on$own <= o_on$pf$B + 1e-9, "S3: the own-marketplace credit does not exceed the full credit (mBk ON)")
fk <- o_on$e$fk; fplk <- o_on$k$fam$hiu$fpl_proj
ok(sum(fplk > sched$max_fpl) > 0 && any(fk$fp$ptc > 0) && all(fk$fp$ptc[fplk > sched$max_fpl] == 0),
   sprintf("S3: the k variant's credit is zero in all %d k-eligible HIUs above max_fpl (%d) and positive somewhere at or below it (non-vacuous)", sum(fplk > sched$max_fpl), sched$max_fpl))
# one HAND-COMPUTED k-eligible HIU (credit window, positive credit): recompute the k variant's credit from the formula and compare with the code's k term in ptcf_f_state
hk <- o_on$k$fam$hiu; fvS <- tier_factor(1); cand <- which(hk$fpl_proj >= 100 & hk$fpl_proj <= sched$max_fpl & fk$fp$ptc > 0)
ok(length(cand) > 0, sprintf("S3: %d k-eligible HIUs in the credit window with a positive k credit (non-vacuous)", length(cand)))
# the HIU with the LARGEST k term (the first candidate had a k term of cents)
mk3 <- c("mB", "mS", "mG")
gk <- sweep(fk$fp$gross1[cand, mk3, drop = FALSE], 2, unlist(fvS[c("B", "S", "G")]), "*")
k_all <- (F_on$fam$hiu$W / F_on$fam$hiu$n_mod)[kk[cand]] * rowSums(fk$Pk[cand, mk3, drop = FALSE] * pmin(fk$fp$ptc[cand], gk))
i <- cand[which.max(k_all)]; hh <- kk[i]
ptc_hand <- ptc_amount(hk$ptc_base_elig[i] & hk$fpl_proj[i] <= sched$max_fpl, hk$fpl_proj[i], hk$magi_proj[i], hk$base21[i] * fvS[["S"]] * hk$rate_elig[i], 1, sched)
mk3 <- c("mB", "mS", "mG"); g_hand <- fk$fp$gross1[i, mk3] * unlist(fvS[c("B", "S", "G")])
k_hand <- (F_on$fam$hiu$W / F_on$fam$hiu$n_mod)[hh] * sum(fk$Pk[i, mk3] * pmin(ptc_hand, g_hand))
ev0 <- list(P = o_on$e$fP * (1 - fk$Pi), fp = o_on$e$fp); ev1 <- list(P = o_on$e$fP, fp = o_on$e$fp, fk = fk)
a1 <- ptcf_f_state(ev1, F_on$fam, 1, rep(1, nrow(F_on$fam$hiu)), sched); a0 <- ptcf_f_state(ev0, F_on$fam, 1, rep(1, nrow(F_on$fam$hiu)), sched)
ok(abs(ptc_hand - fk$fp$ptc[i]) < 1e-9 && abs((a1 - a0)[hh] - k_hand) < 1e-6 * max(1, abs(k_hand)) && k_hand > 1,
   sprintf("S3: hand-computed k credit for HIU %d (largest k term): credit $%.2f, k-term $%.2f equals ptcf_f_state(with fk) minus (without) at that HIU", hh, ptc_hand, k_hand))
k_term <- o_on$pf$B - o_off$pf$B
cat(sprintf("     (informational, not asserted: full credit ON minus OFF at the scenario's own choices = %+.4f $B)\n", k_term))

# ---- S4: eo_f_eval on the undropped state is the composite eval_both uses ----
ok(identical(o_on$ee$P, o_on$e$fP) && !is.null(o_on$ee$fk), "S4: eo_f_eval (undropped state) returns the same composite probabilities and an fk element")
# Step 6 G5 registered the mBk offer evaluator (R/21, test_medikids_v02.R): an offer-drop state now goes to it; the stage-B refusals hold only
# without that entry, and are checked that way.
ed <- eo_f_eval(F_on, eo_family_variant(F_on$fam, prm, TRUE, FALSE), prm, sched, 1, "1")
ok(!is.null(ed$fk) && max(abs(rowSums(ed$P) - 1)) < 1e-10, "S4 (G5): eo_f_eval on an offer-drop state returns the composite through the mbk entry")
mbk_e <- as.list(eo_composite_get("mbk"))[c("s_on", "f_on", "mix_on", "s_eval", "f_eval", "mix", "gain_universe")]; eo_unregister_composite("mbk")
ok(errs(eo_f_eval(F_on, F_on$fam, prm, sched, 1, "1"), "offer-drop"), "S4: without the mbk entry eo_f_eval stops with mBk ON for an offer-drop state")

# ---- S5: score_policy refusals without the G5 mbk entry, for offers and the two-way offer path (before any heavy work) ----
ok(errs(score_policy(bc, list(sched_scen = cl, elig_modifier = mod, mk_family_alt = TRUE, offers = list(mode = "perm"))), "offer response"), "S5: score_policy stops with mk_family_alt and offers != none")
bc2 <- bc; bc2$prm$offer_two_way <- TRUE
ok(errs(score_policy(bc2, list(sched_scen = cl, elig_modifier = mod, mk_family_alt = TRUE)), "offer_two_way"), "S5: score_policy stops with mk_family_alt and offer_two_way")
do.call(eo_register_composite, c(list(name = "mbk"), mbk_e))

cat(sprintf("All p5 mBk stage B tests passed. Wall time %.1f min (thread-pinned, one R process).\n", (proc.time()[["elapsed"]] - .t_start) / 60))
