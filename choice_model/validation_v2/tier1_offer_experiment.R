# In CV states, change only after-tax utility inputs. Gross ESI and wage pass-
# through, PTC, and the budget/eligibility decisions used to build the states
# stay at the baseline values.
tier1_offer_changes <- function(S, F, V0, prm, sched, targets) {
  states <- list(
    s = list(with = eo_s_eval(S, S$d, prm, sched, 1, FALSE, cv = TRUE),
             without = eo_s_eval(S, V0$d0, prm, sched, 1, TRUE, cv = TRUE)),
    f1 = list(without = eo_f_eval(F, V0$f01, prm, sched, 1, "1", cv = TRUE)),
    f2 = list(without = eo_f_eval(F, V0$f10, prm, sched, 1, "2", cv = TRUE))
  )
  family <- eo_f_eval(F, F$fam, prm, sched, 1, character(), cv = TRUE)
  states$f1$with <- family
  states$f2$with <- family
  solve <- function(source) {
    rows <- targets$row[targets$src == source]
    with <- states[[source]]$with
    without <- states[[source]]$without
    base_cv <- eo_log_cv(with, without, rows, prm$log_cons_floor)

    if (source == "s") {
      cost <- with$C * 0
      cost[, "ESI"] <- with$C[, "ESI"]
      gross_wage <- cm_esi_pt_singles_w(S$d, prm)
      expect_wage <- gross_wage * (1 - S$d$mtr)
    } else {
      cost <- tier1_esi_f_cost(with)
      k <- as.integer(substring(source, 2))
      gross_wage <- cm_esi_pt_hiu_w(F$fam, prm, k)
      expect_wage <- gross_wage * (1 - F$fam$hiu[[paste0("mtr", k)]])
    }
    net_wage <- without$income - with$income
    stopifnot(max(abs(net_wage - expect_wage)) < 1e-7)
    with$C <- with$C + 0.1 * cost
    without$income <- without$income + 0.1 * expect_wage
    if (source != "s") without$C <- without$C + 0.1 * tier1_esi_f_cost(without)

    # A family without one offer can still use its other offer. Only test
    # monotonicity of no-offer utility for workers without that alternative.
    no_other <- if (source == "s") rep(TRUE, length(rows)) else {
      !F$fam$hiu[[if (source == "f1") "offer2" else "offer1"]][rows]
    }
    original <- states[[source]]
    value <- function(st, i) eo_log_value(st, i, 0, prm$log_cons_floor, derivative = FALSE)$L
    before <- value(original$with, rows)
    after <- value(with, rows)
    stopifnot(all(after <= before + 1e-10))
    positive <- which(no_other & expect_wage[rows] > 0)
    if (length(positive)) {
      i <- rows[positive]
      stopifnot(all(value(without, i) >= value(original$without, i) - 1e-10))
    }
    eo_log_cv(with, without, rows, prm$log_cons_floor) - base_cv
  }
  change <- numeric(nrow(targets))
  for (source in names(states)) change[targets$src == source] <- solve(source)
  stopifnot(all(is.finite(change)), any(change < 0))
  change
}

tier1_firm_signal <- function(p, S, F, prm, sched, firms) {
  V0 <- eo_setup(S, F, prm)
  holders <- eo_holders(p, S, F, prm)
  gain <- eo_gain_universe(S, F, p, prm, build_plan_designs(p, prm))
  changes <- c(tier1_offer_changes(S, F, V0, prm, sched, holders),
               tier1_offer_changes(gain$S, gain$F, gain$V0, prm, sched, gain$nh))
  ids <- c(holders$pid, gain$nh$pid)
  stopifnot(!anyDuplicated(ids))
  out <- eo_firm_changes(firms, ids, changes)
  signal <- numeric(nrow(firms$workers))
  matched <- match(ids, firms$workers$pid)
  signal[na.omit(matched)] <- out[!is.na(matched)]
  signal
}

tier1_offer_moments <- function(signal, kappa, firms, crosswalk) {
  workers <- firms$workers
  size <- match(workers$size, c("lt25", "s25_99", "s100_999", "s1000p"))
  stopifnot(!anyNA(size))
  p1 <- plogis(qlogis(workers$P0) + kappa[c(1L, 1L, 2L, 3L)[size]] * signal)
  stopifnot(all(sign(p1 - workers$P0) == sign(signal) | abs(p1 - workers$P0) < 1e-12))
  tier1_offer_elasticities(workers, workers$P0, p1, crosswalk)
}
