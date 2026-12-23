# =============================================================================
# 08_family_utility.R
# Family (multiperson HIU) alternatives, pass 2: CBO's full set for HIUs with
# up to two offers (no HIU in the 2026 CPS has more). Spec s. 3.
#
#   UN          everyone uninsured                                         (UN)
#   PUB         public-eligible members on Medicaid/CHIP, rest uninsured   (public_HIU2p)
#   EF1/2       everyone on head k's employer family plan                  (ESI_F_k)
#   EPO1/2      family plan; public-eligible members on public             (ESI_Fpo_k)
#   ECD1/2      family plan; eligible children also on Medicaid/CHIP       (ESI_FpCD_k)
#   S1/S2/S12   offer holder(s) take self-only coverage, rest uninsured    (ESI_S_k_x)
#   SPO1/2/12   same, public-eligible non-takers on public                 (ESI_Spo_k_x)
#   mB/mS/mG    marketplace family plan; public-eligible on public; not
#               lawfully present uninsured                                 (onX_F)
#   oB/oS/oG    outside the marketplace; everyone not public-eligible on the plan (offX_F)
#   SMk_B/S/G   offer holder k on self-only employer coverage, the rest of the
#               family in a marketplace plan (public-eligible on public). NOT in
#               CBO's released 2019 code: added 2026-11-25 because the 2023
#               family-glitch fix (worker barred, family eligible) makes it a
#               real option, and 2.25M CPS family members are in such mixes.
#               It sits in both the employer and marketplace nests (GNL).
#
# Member coverage codes: F family (or own) plan, spending pooled; S self-only
# employer plan, own spending; D on the family plan with Medicaid as
# secondary payer (pays Medicaid cost sharing); M public; U uninsured.
#
# Utility at the HIU level, by prm$utility_form (00_params.R):
#   2019: V = -C - E[OOP_HIU] - rho/2 Var[OOP_HIU] + shifters
#   2021: V = mean over draws r of ln( max(Y - C - OOP_HIU(r), floor) ) + shifters
#         (2021 deck slide 30: expected log utility over the joint
#         distribution of members' health states, cost sharing applied to the
#         plan members' total spending; our draws are that distribution, with
#         members independent). Y is the HIU's disposable income.
# Shifters are per member by coverage type (see 09_family_calibrate.R), as in
# CBO: the HIU shifter is the sum of member shifters (2019 deck slide 25).
# =============================================================================

fm_alts <- c("UN", "PUB", "EF1", "EF2", "EPO1", "EPO2", "ECD1", "ECD2", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12",
             "mB", "mS", "mG", "oB", "oS", "oG", "SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
fm_tier <- c(mB = "B", mS = "S", mG = "G", oB = "B", oS = "S", oG = "G",
             SM1B = "B", SM1S = "S", SM1G = "G", SM2B = "B", SM2S = "S", SM2G = "G")[fm_alts]
names(fm_tier) <- fm_alts
fm_types <- c("ESI", "MCD", "MKT", "OFF", "UN")

fm_member_cover <- function(mem, alt) {
  pub <- mem$pub; kid_pub <- pub & mem$A_AGE < 19
  taker <- switch(alt, S1 = , SPO1 = , SM1B = , SM1S = , SM1G = mem$is_o1, S2 = , SPO2 = , SM2B = , SM2S = , SM2G = mem$is_o2,
                  S12 = , SPO12 = mem$is_o1 | mem$is_o2, NULL)
  switch(alt,
         UN = rep("U", nrow(mem)),
         PUB = ifelse(pub, "M", "U"),
         EF1 = , EF2 = rep("F", nrow(mem)),
         EPO1 = , EPO2 = ifelse(pub, "M", "F"),
         ECD1 = , ECD2 = ifelse(kid_pub, "D", "F"),
         S1 = , S2 = , S12 = ifelse(taker, "S", "U"),
         SPO1 = , SPO2 = , SPO12 = ifelse(taker, "S", ifelse(pub, "M", "U")),
         mB = , mS = , mG = ifelse(pub, "M", ifelse(mem$lawful, "F", "U")),
         oB = , oS = , oG = ifelse(pub, "M", "F"),
         SM1B = , SM1S = , SM1G = , SM2B = , SM2S = , SM2G = ifelse(taker, "S", ifelse(pub, "M", ifelse(mem$lawful, "F", "U"))))
}

# Coverage type each member gets under an alternative (for enrollment and shifters).
fm_member_type <- function(alt, cover) {
  if (substr(alt, 1, 2) == "SM") return(data.table::fcase(cover == "S", "ESI", cover == "F", "MKT", cover == "M", "MCD", default = "UN"))
  plan <- if (substr(alt, 1, 1) %in% c("E", "S")) "ESI" else if (substr(alt, 1, 1) == "m") "MKT" else "OFF"
  data.table::fcase(cover %in% c("F", "S", "D"), plan, cover == "M", "MCD", default = "UN")
}

# E and Var of HIU out-of-pocket cost for one coverage assignment.
# plan: design for F members (family deductible and max when 2+ are on it);
# esi_single: design for S members (each on their own self-only plan).
fm_oop_moments <- function(fam, cover, plan, prm, esi_single = NULL) {
  mem <- fam$mem; Sp <- fam$Sp; h <- mem$h
  isF <- cover == "F"; isS <- cover == "S"; isMD <- cover %in% c("M", "D"); isU <- cover == "U"
  H <- nrow(fam$hiu)
  O <- matrix(0, H, ncol(Sp))
  if (any(isF)) {
    nF <- c(rowsum(as.numeric(isF), h, reorder = TRUE))
    mult <- ifelse(nF >= 2, prm$family_multiplier, 1)
    gmo <- if (is.null(plan$gen_m_oop)) 1 else plan$gen_m_oop   # session 15: 1 unless scope "both"
    O <- O + oop(rowsum(Sp * isF, h, reorder = TRUE) * gmo, D = plan$D * mult, c0 = 1, c1 = plan$c1, M = plan$M * mult)
  }
  if (any(isS)) O <- O + rowsum(oop(Sp * (if (is.null(esi_single$gen_m_oop)) 1 else esi_single$gen_m_oop), D = esi_single$D, c0 = 1, c1 = esi_single$c1, M = esi_single$M) * isS, h, reorder = TRUE)
  O <- O + prm$mcd_oop_share * rowsum(Sp * isMD, h, reorder = TRUE)
  if (any(isU)) {
    hu <- fam$hiu
    if (identical(prm$utility_form, "2021") && isTRUE(prm$un_wealth)) {
      # An HIU shares one budget and one stock of liquid assets per draw.
      uninsured_spend <- rowsum(Sp * isU, h, reorder = TRUE)
      O <- O + uninsured_cost(uninsured_spend, hu$fpl, hu$income, prm, liq = hu$liq, nw = hu$networth)
    } else {
      O <- O + rowsum(uninsured_cost(Sp, hu$fpl[h], hu$income[h], prm,
                                    liq = hu$liq[h], nw = hu$networth[h]) * isU, h, reorder = TRUE)
    }
  }
  e <- rowMeans(O)
  out <- list(e = e, v = pmax(rowMeans(O^2) - e^2, 0) * ncol(O) / (ncol(O) - 1))
  # 2021 form: keep the cost in every draw (H x draws); the log utility needs it.
  if (identical(prm$utility_form, "2021")) out$O <- O
  out
}

# Policy-independent moments, computed once. Silver in the marketplace has a
# version for each cost-sharing-reduction level.
fm_all_moments <- function(fam, plans, prm) {
  pl <- function(x) plans[plan == x]
  esi <- pl("ESI")
  out <- list()
  for (a in c("UN", "PUB", "EF1", "EPO1", "ECD1", "S1", "S2", "S12", "SPO1", "SPO2", "SPO12"))
    out[[a]] <- fm_oop_moments(fam, fm_member_cover(fam$mem, a), esi, prm, esi)
  cvm <- fm_member_cover(fam$mem, "mB"); cvo <- fm_member_cover(fam$mem, "oB")
  for (t in c("B", "S", "G", "S73", "S87", "S94")) out[[paste0("m", t)]] <- fm_oop_moments(fam, cvm, pl(t), prm)
  for (t in c("B", "S", "G")) out[[paste0("o", t)]] <- fm_oop_moments(fam, cvo, pl(t), prm)
  for (k in 1:2) {
    cvk <- fm_member_cover(fam$mem, paste0("SM", k, "S"))
    for (t in c("B", "S", "G", "S73", "S87", "S94")) out[[paste0("SM", k, t)]] <- fm_oop_moments(fam, cvk, pl(t), prm, esi)
  }
  out
}

# Policy-dependent premiums (H x J), credit and CSR level.
# The credit covers the benchmark for eligible members only (barred workers pay
# full price for their own coverage); the household's required contribution is
# the full applicable percentage of income.
fm_premiums <- function(fam, prm, sched, factor = 1, bench_fac = NULL) {   # bench_fac: public-option module only (R/28), the credit-benchmark factor per HIU; NULL = fv[["S"]] as always
  hu <- fam$hiu
  # Premium-loop factor: one number scales all nongroup premiums and the
  # benchmark; c(B, S, G) prices tiers separately (silver-only CSR load, D11).
  fv <- tier_factor(factor)
  bf <- if (is.null(bench_fac)) fv[["S"]] else bench_fac
  b21 <- hu$base21
  elig <- hu$ptc_base_elig & hu$fpl_proj <= sched$max_fpl
  ptc <- ptc_amount(elig, hu$fpl_proj, hu$magi_proj, b21 * bf * hu$rate_elig, 1, sched)
  rat <- tier_ratio(hu$GESTFIPS, prm, hu)                                # national c(B, S, G) or state matrix (real_plans)
  g1_on <- tier_mult(b21 * hu$rate_on, rat); g1_off <- tier_mult(b21 * hu$rate_off, rat)
  g1_elig <- tier_mult(b21 * hu$rate_elig, rat)
  gross_on <- tier_gross(b21, fv, rat, hu$rate_on)     # same order as before (see cm_premiums)
  gross_off <- tier_gross(b21, fv, rat, hu$rate_off)
  gross_elig <- tier_gross(b21, fv, rat, hu$rate_elig)
  # IRC s. 36B(b)(2)(A): PTC is capped at the enrollment premium of the PTC-eligible coverage family,
  # so excess Bronze PTC cannot spill over to subsidize a barred worker / ptc_barred member.
  ptc_on <- gross_elig
  for (t in c("B", "S", "G")) ptc_on[, t] <- pmin(ptc, gross_elig[, t])
  net_on <- pmax(gross_on - ptc_on, 0)
  csr <- data.table::fcase(elig & ptc > 0 & hu$fpl_proj <= 150, "S94",
                           elig & ptc > 0 & hu$fpl_proj <= 200, "S87",
                           elig & ptc > 0 & hu$fpl_proj <= 250, "S73", default = "S")
  # Worker contribution of offer k: flat scalars, or (T2b) the offer holder's own firm-size value (cm_esi_ee_fam).
  # Default (esi_ee1_tier = FALSE): 2-tier single (n=1) vs family (n>=2).
  # MediKids Phase B (esi_ee1_tier = TRUE): 3-tier MEPS-IC single (n=1), employee-plus-one (n=2, ratio esi_ee1_contrib_ratio), family (n>=3).
  ee <- cm_esi_ee_fam(hu, prm)
  cf <- if (isTRUE(prm$esi_ee1_tier)) {
    function(n, k) ifelse(n >= 3, ee[[paste0("f", k)]], ifelse(n == 2, ee[[paste0("f", k)]] * prm$esi_ee1_contrib_ratio, ee[[paste0("s", k)]]))
  } else {
    function(n, k) ifelse(n >= 2, ee[[paste0("f", k)]], ee[[paste0("s", k)]])
  }
  s1 <- ee$s1 * (1 - hu$mtr1); s2 <- ee$s2 * (1 - hu$mtr2)
  C <- cbind(UN = 0, PUB = 0,
             EF1 = cf(hu$n_mod, 1) * (1 - hu$mtr1), EF2 = cf(hu$n_mod, 2) * (1 - hu$mtr2),
             EPO1 = cf(hu$n_off, 1) * (1 - hu$mtr1), EPO2 = cf(hu$n_off, 2) * (1 - hu$mtr2),
             ECD1 = cf(hu$n_mod, 1) * (1 - hu$mtr1), ECD2 = cf(hu$n_mod, 2) * (1 - hu$mtr2),
             S1 = s1, S2 = s2, S12 = s1 + s2, SPO1 = s1, SPO2 = s2, SPO12 = s1 + s2,
             mB = net_on[, "B"], mS = net_on[, "S"], mG = net_on[, "G"],
             oB = gross_off[, "B"], oS = gross_off[, "S"], oG = gross_off[, "G"])
  # SMk: taker's self-only contribution plus the marketplace premium for the
  # rest, net of a credit on the benchmark of the eligible non-takers.
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, b21 * bf * hu[[paste0("rate_elig_x", k)]], 1, sched)
    g1_k <- tier_mult(b21 * hu[[paste0("rate_on_x", k)]], rat)
    g1_ek <- tier_mult(b21 * hu[[paste0("rate_elig_x", k)]], rat)
    gross_k <- tier_gross(b21, fv, rat, hu[[paste0("rate_on_x", k)]])
    gross_ek <- tier_gross(b21, fv, rat, hu[[paste0("rate_elig_x", k)]])
    ptc_k_used <- gross_ek
    for (t in c("B", "S", "G")) ptc_k_used[, t] <- pmin(ptc_k, gross_ek[, t])
    net_k <- pmax(gross_k - ptc_k_used, 0)
    if (k == 1) { g_sm1 <- g1_k; ge_sm1 <- g1_ek } else { g_sm2 <- g1_k; ge_sm2 <- g1_ek }
    sk <- if (k == 1) s1 else s2
    for (t in c("B", "S", "G")) C <- cbind(C, sk + net_k[, t])
    colnames(C)[ncol(C) - 2:0] <- paste0("SM", k, c("B", "S", "G"))
    csr_k <- data.table::fcase(el_k & ptc_k > 0 & hu$fpl_proj <= 150, "S94", el_k & ptc_k > 0 & hu$fpl_proj <= 200, "S87",
                               el_k & ptc_k > 0 & hu$fpl_proj <= 250, "S73", default = "S")
    if (k == 1) csr1 <- csr_k else csr2 <- csr_k
  }
  # Gross (pre-credit) nongroup premium per alternative at factor 1, for the pool (all enrolled)
  # and for the PTC-eligible coverage family (IRC s. 36B(b)(2)(A) credit cap).
  G1 <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))
  G1[, c("mB", "mS", "mG")] <- g1_on; G1[, c("oB", "oS", "oG")] <- g1_off
  G1[, c("SM1B", "SM1S", "SM1G")] <- g_sm1; G1[, c("SM2B", "SM2S", "SM2G")] <- g_sm2
  G1e <- matrix(0, nrow(hu), length(fm_alts), dimnames = list(NULL, fm_alts))
  G1e[, c("mB", "mS", "mG")] <- g1_elig
  G1e[, c("SM1B", "SM1S", "SM1G")] <- ge_sm1; G1e[, c("SM2B", "SM2S", "SM2G")] <- ge_sm2
  out <- list(C = C[, fm_alts], ptc = ptc, elig_ptc = elig, csr = csr, csr_sm = list(csr1, csr2), gross1 = G1, gross1_elig = G1e)
  if (mand_on(sched)) out$pen <- mand_pen_families(hu, prm, sched, pmax(g1_on[, "B"] - pmin(ptc_amount(elig, hu$fpl_proj, hu$magi_proj, b21 * hu$rate_elig, 1, sched), g1_elig[, "B"]), 0))
  out
}

fm_base_utility <- function(fam, prm, prem, mom, A = NULL) {
  if (identical(prm$utility_form, "2021")) return(fm_log_utility(fam, prm, prem, mom, A))
  ev <- function(x, rho) -(x$e + rho / 2 * x$v)
  H <- nrow(fam$hiu)
  ms_e <- ms_v <- numeric(H)
  for (pl in unique(prem$csr)) {
    i <- prem$csr == pl; k <- paste0("m", pl)
    ms_e[i] <- mom[[k]]$e[i]; ms_v[i] <- mom[[k]]$v[i]
  }
  # Risk aversion: rho_un for the all-uninsured alternative, rho otherwise.
  V <- cbind(UN = ev(mom$UN, prm$rho_un), PUB = ev(mom$PUB, prm$rho),
             EF1 = ev(mom$EF1, prm$rho), EF2 = ev(mom$EF1, prm$rho),
             EPO1 = ev(mom$EPO1, prm$rho), EPO2 = ev(mom$EPO1, prm$rho),
             ECD1 = ev(mom$ECD1, prm$rho), ECD2 = ev(mom$ECD1, prm$rho),
             S1 = ev(mom$S1, prm$rho), S2 = ev(mom$S2, prm$rho), S12 = ev(mom$S12, prm$rho),
             SPO1 = ev(mom$SPO1, prm$rho), SPO2 = ev(mom$SPO2, prm$rho), SPO12 = ev(mom$SPO12, prm$rho),
             mB = ev(mom$mB, prm$rho), mS = -(ms_e + prm$rho / 2 * ms_v), mG = ev(mom$mG, prm$rho),
             oB = ev(mom$oB, prm$rho), oS = ev(mom$oS, prm$rho), oG = ev(mom$oG, prm$rho))
  for (k in 1:2) {
    se <- sv <- numeric(H)
    for (pl in unique(prem$csr_sm[[k]])) {
      i <- prem$csr_sm[[k]] == pl; key <- paste0("SM", k, pl)
      se[i] <- mom[[key]]$e[i]; sv[i] <- mom[[key]]$v[i]
    }
    V <- cbind(V, ev(mom[[paste0("SM", k, "B")]], prm$rho), -(se + prm$rho / 2 * sv), ev(mom[[paste0("SM", k, "G")]], prm$rho))
    colnames(V)[ncol(V) - 2:0] <- paste0("SM", k, c("B", "S", "G"))
  }
  V[, fm_alts] - prem$C[, fm_alts]
}

# 2021 form: expected log utility over the family spending draws (equal weights).
# Marketplace silver (and SMk silver) use the HIU's CSR variant, as in the 2019 form.
fm_log_costs <- function(fam, prem, mom) {
  if (is.null(mom$UN$O)) stop("2021 form needs draw costs: build moments with utility_form = \"2021\".", call. = FALSE)
  H <- nrow(fam$hiu)
  R <- ncol(mom$UN$O)
  pick <- function(prefix, csr) {
    O <- matrix(0, H, R)
    for (pl in unique(csr)) { i <- csr == pl; O[i, ] <- mom[[paste0(prefix, pl)]]$O[i, ] }
    O
  }
  key <- c(UN = "UN", PUB = "PUB", EF1 = "EF1", EF2 = "EF1", EPO1 = "EPO1", EPO2 = "EPO1", ECD1 = "ECD1", ECD2 = "ECD1",
           S1 = "S1", S2 = "S2", S12 = "S12", SPO1 = "SPO1", SPO2 = "SPO2", SPO12 = "SPO12",
           mB = "mB", mG = "mG", oB = "oB", oS = "oS", oG = "oG", SM1B = "SM1B", SM1G = "SM1G", SM2B = "SM2B", SM2G = "SM2G")
  costs <- lapply(key, function(a) mom[[a]]$O)
  costs$mS <- pick("m", prem$csr)
  costs$SM1S <- pick("SM1", prem$csr_sm[[1]])
  costs$SM2S <- pick("SM2", prem$csr_sm[[2]])
  costs[fm_alts]
}

fm_log_scale <- function(hu) sqrt(if (is.null(hu$hiu_size)) hu$n_mod else hu$hiu_size)

fm_log_utility <- function(fam, prm, prem, mom, A = NULL) {
  R <- ncol(mom$UN$O)
  log_choice_utility(1 / R, fm_log_costs(fam, prem, mom), fam$hiu$income, cm_utility_cost(prem),
                     prm$log_cons_floor, fm_log_scale(fam$hiu), fm_beta_hiu(fam, prm), A)
}

fm_availability <- function(fam, prm, prem) {
  hu <- fam$hiu
  multi <- hu$n_mod >= 2      # with one modeled member, ESI_S duplicates ESI_F
  A <- cbind(UN = TRUE, PUB = hu$n_pub > 0, EF1 = hu$offer1, EF2 = hu$offer2,
             EPO1 = hu$offer1 & hu$split_ok, EPO2 = hu$offer2 & hu$split_ok,
             ECD1 = hu$offer1 & hu$split_ok & hu$has_pubkid, ECD2 = hu$offer2 & hu$split_ok & hu$has_pubkid,
             S1 = hu$offer1 & multi, S2 = hu$offer2 & multi, S12 = hu$offer1 & hu$offer2 & multi,
             SPO1 = hu$offer1 & multi & hu$pub_not_o1, SPO2 = hu$offer2 & multi & hu$pub_not_o2,
             SPO12 = hu$offer1 & hu$offer2 & multi & hu$pub_not_o12,
             mB = hu$n_on > 0, mS = hu$n_on > 0, mG = hu$n_on > 0,
             oB = hu$n_off > 0, oS = hu$n_off > 0, oG = hu$n_off > 0,
             SM1B = hu$offer1 & multi & hu$n_on_x1 > 0, SM1S = hu$offer1 & multi & hu$n_on_x1 > 0, SM1G = hu$offer1 & multi & hu$n_on_x1 > 0,
             SM2B = hu$offer2 & multi & hu$n_on_x2 > 0, SM2S = hu$offer2 & multi & hu$n_on_x2 > 0, SM2G = hu$offer2 & multi & hu$n_on_x2 > 0)
  if (isTRUE(prm$fam_split_dedupe)) { A[, "EPO1"] <- A[, "EPO1"] & hu$epo_ok1; A[, "EPO2"] <- A[, "EPO2"] & hu$epo_ok2 }
  # FALSE treats every imputed offer as a child's own job, which the head cannot take alone. That is rarely true (see 00_params.R).
  if (isFALSE(prm$fam_imputed_offer_real)) A[hu$offer_imputed %in% TRUE, c("S1", "S12", "SPO1", "SPO12", "SM1B", "SM1S", "SM1G")] <- FALSE
  if (is.finite(prm$budget_frac)) A <- A & !(prem$C >= cm_budget_cut(prm, hu$hiu_id) * hu$income & prem$C > 0)
  A[, "UN"] <- TRUE
  # Session 14 (O4): off-exchange dominance. A family whose plan members can all
  # buy on the exchange (n_on == n_off) and that has a positive credit buys the
  # same plan there. In the base year fm_observed_alt() then matches such HIUs to
  # a marketplace alternative (moving their observed outside probability onto the
  # marketplace); in scenarios, a newly credit-eligible family cannot buy
  # off-exchange. Callers that force the observed alternative available
  # (eval_both, eo_f_eval) re-apply the rule after that forcing.
  if (isTRUE(prm$off_dominance)) A[prem$ptc > 0 & hu$n_on == hu$n_off, c("oB", "oS", "oG")] <- FALSE
  # Observed-choice reachability is handled by fm_observed_alt() (09), which
  # assigns each HIU the best-matching alternative and makes it available.
  A
}

# D87 Change 2 (fam_pub_dominance; design docs/research/designs/d86_family_medicaid_fix_design.md): enrolled children stay enrolled.
# pubdom_m (member-level, computed ONCE in the base by fm_pubdom_members() and carried on F into scenarios): a public-eligible child
# under 19 whose HIU's observed alternative covers them by Medicaid (cover M or D). An HIU with such a member who is still
# public-eligible loses UN, which PUB dominates (same private coverage, zero premium, the child stays on Medicaid); 12-month
# continuous eligibility (CAA 2023 s. 5112) means a parent's Marketplace choice does not disenroll the child. HIUs observed on UN
# never qualify (their children are U), newly eligible children are not gated (base flag), and a child who loses eligibility
# releases the gate. Applied AFTER the observed-alternative forcing at every evaluation site, never inside fm_availability(),
# which also builds the matching set and the scenario reachability check (F$force).
fm_pubdom_members <- function(mem, obs_idx) {
  cv <- character(nrow(mem))
  for (j in unique(obs_idx)) { r <- obs_idx[mem$h] == j; cv[r] <- fm_member_cover(mem[r], fm_alts[j]) }
  mem$pub & mem$A_AGE < 19 & cv %in% c("M", "D")
}
fm_pub_dominance <- function(A, F, prm) {
  if (!isTRUE(prm$fam_pub_dominance) || is.null(F$pubdom_m)) return(A)
  mem <- F$fam$mem
  stopifnot(length(F$pubdom_m) == nrow(mem))
  g <- c(rowsum(as.numeric(F$pubdom_m & mem$pub), mem$h, reorder = TRUE)) > 0
  stopifnot(length(g) == nrow(A))
  A[g, "UN"] <- FALSE
  # Self-only alternatives leave public-eligible non-takers uninsured; SPOk is the same choice with them on Medicaid. Removed in
  # gated HIUs where SPOk is available after the budget test (design: added because the decomposition showed eligible members'
  # mass through S1/S2/S12 rising 0.028M under expiration, above the 0.01M trigger).
  for (k in c("1", "2", "12")) { r <- g & A[, paste0("SPO", k)]; A[r, paste0("S", k)] <- FALSE }
  A
}

# Member counts (unweighted N, for shifters) and weights (W, for enrollment)
# by coverage type for every HIU and alternative: lists by type of H x J matrices.
# dual = TRUE (Phase 4 T3d only): also returns ND, the H x J count of "D" members (a child on the employer plan with Medicaid secondary), the regressor of
# the ECD shifter. dual = FALSE (default) returns exactly list(N, W) as before (no ND element).
fm_type_counts <- function(fam, dual = FALSE, split_mcd = FALSE) {
  mem <- fam$mem; H <- nrow(fam$hiu)
  ND <- if (dual) matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts)) else NULL
  types <- if (split_mcd) c(fm_types, "MCD_elig", "MCD_rep") else fm_types
  N <- W <- lapply(stats::setNames(types, types), function(t) matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts)))
  eligible <- mem$medicaid_chip_elig_rules %in% TRUE
  for (a in fm_alts) {
    cv <- fm_member_cover(mem, a); ty <- fm_member_type(a, cv)
    if (dual) ND[, a] <- c(rowsum(as.numeric(cv == "D"), mem$h, reorder = TRUE))
    for (t in types) {
      has <- switch(t, MCD_elig = ty == "MCD" & eligible, MCD_rep = ty == "MCD" & !eligible, ty == t)
      N[[t]][, a] <- c(rowsum(as.numeric(has), mem$h, reorder = TRUE))
      W[[t]][, a] <- c(rowsum(mem$wgt * has, mem$h, reorder = TRUE))
    }
  }
  if (dual) list(N = N, W = W, ND = ND) else list(N = N, W = W)
}

# DUAL-COVERAGE REPORTING (NewPath Phase 3 prep; reporting only; the model reads it only when fam_ecd_shifter is TRUE, as the ECD calibration targets in calibrate_member_shifters): weight (persons) of members with
# cover code "D" (a child on the employer family plan with Medicaid as secondary payer; alternatives ECD1 / ECD2) per HIU and
# alternative, H x J. fm_member_type() counts a D member as ESI only (the model's convention, "esi_priority"); CBO counts a person
# with several sources in EACH source (51298 Table 1 fn i; the base file imputes Medicaid on top of employer coverage,
# base_file/R/09_medicaid_adjust.R), the "any_source" convention: D members count in ESI and in MCD, and the memo line
# dual_esi_mcd = their persons, so ESI + MCD + MKT + OFF + UN - dual_esi_mcd = population.
fm_dual_weights <- function(fam) {
  mem <- fam$mem; W <- matrix(0, nrow(fam$hiu), length(fm_alts), dimnames = list(NULL, fm_alts))
  for (a in fm_alts) { d <- fm_member_cover(mem, a) == "D"; if (any(d)) W[, a] <- c(rowsum(mem$wgt * d, mem$h, reorder = TRUE)) }
  W
}

# GNL allocations from the data (2021 deck slide 32): for each alternative
# family, the share of members (person weights) getting each kind of coverage,
# averaged over HIUs where it is available. Members with double coverage (D)
# count half to the employer nest and half to the public nest. Off-marketplace
# alternatives reuse the marketplace shares (CBO's code, multi-person HIUs, lines 289-300).
# fallback (NewPath Phase 2, alpha_rule "scenario"): a base-year alpha matrix; any entry that is not finite (an alternative
# available to no HIU in the scenario, den == 0, so 0 / 0) takes the base value. NULL = as always.
fm_alpha <- function(fam, A, fallback = NULL) {
  mem <- fam$mem; nests <- c("ESI", "MKT", "OFF", "PUB", "UN")
  al <- matrix(0, length(fm_alts), length(nests), dimnames = list(fm_alts, nests))
  pooled <- function(alts, plan_nest) {
    num <- stats::setNames(numeric(length(nests)), nests); den <- 0
    for (a in alts) {
      cv <- fm_member_cover(mem, a); av <- A[mem$h, a]; w <- mem$wgt[av]; cv <- cv[av]
      num[plan_nest] <- num[plan_nest] + sum(w * (cv %in% c("F", "S"))) + 0.5 * sum(w * (cv == "D"))
      num["PUB"] <- num["PUB"] + sum(w * (cv == "M")) + 0.5 * sum(w * (cv == "D"))
      num["UN"] <- num["UN"] + sum(w * (cv == "U"))
      den <- den + sum(w)
    }
    num / den
  }
  al["UN", "UN"] <- 1
  al["PUB", ] <- pooled("PUB", "ESI")
  al[c("EF1", "EF2"), "ESI"] <- 1
  for (g in list(c("EPO1", "EPO2"), c("ECD1", "ECD2"), c("S1", "S2", "S12"), c("SPO1", "SPO2", "SPO12")))
    al[g, ] <- matrix(pooled(g, "ESI"), length(g), length(nests), byrow = TRUE)
  s <- pooled(c("mB", "mS", "mG"), "MKT")
  al[c("mB", "mS", "mG"), ] <- matrix(s, 3, length(nests), byrow = TRUE)
  s_off <- s; s_off["OFF"] <- s["MKT"]; s_off["MKT"] <- 0
  al[c("oB", "oS", "oG"), ] <- matrix(s_off, 3, length(nests), byrow = TRUE)
  # SMk: taker in the employer nest, family in the marketplace nest.
  sm <- c("SM1B", "SM1S", "SM1G", "SM2B", "SM2S", "SM2G")
  num <- stats::setNames(numeric(length(nests)), nests); den <- 0
  for (a in sm) {
    cv <- fm_member_cover(mem, a); av <- A[mem$h, a]; w <- mem$wgt[av]; cv <- cv[av]
    num["ESI"] <- num["ESI"] + sum(w * (cv == "S")); num["MKT"] <- num["MKT"] + sum(w * (cv == "F"))
    num["PUB"] <- num["PUB"] + sum(w * (cv == "M")); num["UN"] <- num["UN"] + sum(w * (cv == "U")); den <- den + sum(w)
  }
  al[sm, ] <- matrix(num / den, length(sm), length(nests), byrow = TRUE)
  if (!is.null(fallback)) { bad <- !is.finite(al); al[bad] <- fallback[bad] }
  al
}

# Person-level enrollment (millions) by coverage type, and observed.
fm_enrollment <- function(fam, Pr, tc) {
  data.table::data.table(group = fm_types,
                         predicted = sapply(fm_types, function(t) sum(Pr * tc$W[[t]])) / 1e6,
                         observed = sapply(fm_types, function(t) sum(fam$mem$wgt[fam$mem$obs_type == t])) / 1e6)
}
