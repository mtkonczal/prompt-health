tier1_market_s <- c("mB", "mS", "mG")
tier1_market_f <- c(tier1_market_s, grep("^SM[12]", fm_alts, value = TRUE))

tier1_market_experiment <- function(S, F, sched) {
  ages <- c(26, 32, 38, 56, 62)
  ends <- c(31, 37, 43, 61, 64)
  bands <- function(age, fhs) {
    band <- vapply(seq_along(ages), function(i) age >= ages[i] & age <= ends[i],
                   logical(length(age)))
    colnames(band) <- paste("tebaldi", ages, ends, sep = "_")
    cbind(commcare_any_beta = fhs, band)
  }
  s <- S$d
  m <- F$fam$mem
  h <- F$fam$hiu
  s_eligible <- s$A_AGE >= 19 & s$A_AGE <= 64 & s$fpl < 200 &
    s$ptc_base_elig & s$fpl_proj <= sched$max_fpl
  f_eligible <- m$A_AGE >= 19 & m$A_AGE <= 64 & h$fpl[m$h] < 200 &
    m$ptc_elig_m & h$fpl_proj[m$h] <= sched$max_fpl
  stopifnot(!anyNA(s_eligible), !anyNA(f_eligible), !is.unsorted(m$h))
  s_bands <- bands(s$A_AGE, s_eligible)
  f_bands <- bands(m$A_AGE, f_eligible)
  mkt <- vapply(tier1_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  list(s_weights = s_bands * s$wgt,
       f_weights = lapply(seq_along(tier1_market_f), function(j) {
         rowsum(f_bands * m$wgt * mkt[, j], m$h, reorder = FALSE)
       }),
       fhs_s = 468 * s_eligible,
       fhs_f = 468 * rowsum(mkt * f_eligible, m$h, reorder = FALSE),
       tebaldi_s = 120,
       tebaldi_f = 120 * rowsum(mkt * 1, m$h, reorder = FALSE))
}

tier1_choice_after_charge <- function(S, F, prm, base, sA, fA, s_charge, f_charge) {
  sp <- base$sp
  fp <- base$fp
  sp$C <- sp$C + s_charge
  fp$C <- fp$C + f_charge
  list(sP = cm_predict(S$d, cm_base_utility(S$d, prm, sp, S$mom, sA), sA, S$cal, prm),
       fP = F$probs(fm_base_utility(F$fam, prm, fp, F$mom, fA) + F$cal$shift, fA))
}

tier1_esi_f_cost <- function(fp) {
  cost <- fp$C
  cost[, c(tier1_market_s, "oB", "oS", "oG")] <- 0
  for (k in 1:2) cost[, paste0("SM", k, c("B", "S", "G"))] <- fp$C[, paste0("S", k)]
  cost
}

tier1_household_moments <- function(S, F, prm, sched, base) {
  design <- tier1_market_experiment(S, F, sched)
  sA <- cm_availability(S$d, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) {
    fA[base$fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  }
  fA <- fm_pub_dominance(fA, F, prm)   # D87 Change 2, as in eval_both (unchanged when the flag is off); without it the experiments restore UN
  experiment <- function(s, f) {
    s_charge <- base$sp$C * 0
    f_charge <- base$fp$C * 0
    s_charge[, tier1_market_s] <- s
    f_charge[, tier1_market_f] <- f
    tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
  }
  enrollment <- function(e) {
    s <- colSums(design$s_weights * rowSums(e$sP[, tier1_market_s, drop = FALSE]))
    s + Reduce(`+`, lapply(seq_along(tier1_market_f), function(j) {
      colSums(design$f_weights[[j]] * e$fP[, tier1_market_f[j]])
    }))
  }
  initial <- enrollment(base)
  a <- enrollment(experiment(design$fhs_s, design$fhs_f))
  b <- enrollment(experiment(design$tebaldi_s, design$tebaldi_f))
  stopifnot(all(initial > 0))
  c(100 * (c(a[1], b[-1]) / initial - 1), market_loss_ratio = base$R)
}
