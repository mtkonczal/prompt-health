worker_takeup <- function(S, F, base, prm) {
  sA <- cm_availability(S$d, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) {
    fA[base$fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  }
  fA <- fm_pub_dominance(fA, F, prm)   # D87 Change 2, as in eval_both (unchanged when the flag is off)
  s_charge <- base$sp$C * 0
  s_charge[, "ESI"] <- 0.1 * base$sp$C[, "ESI"]
  shock <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, 0.1 * tier1_esi_f_cost(base$fp))
  enrolled <- function(e) {
    m <- F$fam$mem
    h <- F$fam$hiu
    family <- vapply(1:2, function(k) {
      w <- m$wgt[match(h[[paste0("pid", k)]], m$pid)]
      w[!h[[paste0("offer", k)]]] <- 0
      sum(w * rowSums(e$fP[, eo_alts_offer[[k]], drop = FALSE]))
    }, numeric(1))
    sum(S$d$wgt * e$sP[, "ESI"]) + sum(family)
  }
  (enrolled(shock) / enrolled(base) - 1) / 0.1
}

child_destinations <- function(S, F, e, pids) {
  singles <- which(S$d$pid %in% pids)
  m <- F$fam$mem[pid %in% pids]
  categories <- c("MCD", "ESI", "MKT", "OFF", "UN")
  sc <- cbind(e$sP[, c("MCD", "ESI")], MKT = rowSums(e$sP[, tier1_market_s]),
              OFF = rowSums(e$sP[, c("oB", "oS", "oG")]), UN = e$sP[, "UN"])
  totals <- c(colSums(sc[singles, , drop = FALSE] * S$d$wgt[singles]), DUAL = 0)
  for (a in fm_alts) {
    cv <- fm_member_cover(m, a)
    type <- fm_member_type(a, cv)
    w <- m$wgt * e$fP[m$h, a]
    for (cat in categories) totals[cat] <- totals[cat] + sum(w[type == cat | (cat == "MCD" & cv == "D")])
    totals["DUAL"] <- totals["DUAL"] + sum(w[cv == "D"])
  }
  stopifnot(abs(sum(totals[categories]) - totals[["DUAL"]] -
                  sum(S$d$wgt[singles]) - sum(m$wgt)) < 1e-5)
  totals
}

child_crowdout <- function(bc, people, coverage_path) {
  # Keep nonfinancial eligibility fixed by using citizens. Use PolicyEngine
  # units (the threshold and income share are ratios, e.g. 2.5 for 250% FPL).
  limits <- fread("choice_model/validation_v2/child_income_limits_2026.csv")
  i <- match(people$GESTFIPS, limits$fips)
  age <- people$A_AGE
  threshold <- pmax(limits$chip[i], ifelse(age == 0, limits$infant[i],
                    ifelse(age < 6, limits$young_child[i], limits$older_child[i])))
  ratio <- people$pe_medicaid_income_level
  children <- people[which(age < 19 & PRCITSHP %in% 1:4 & !medicaid_chip_elig_hisim &
                           ratio > threshold & ratio <= threshold + 1), pid]
  stopifnot(length(children) > 0L)
  new_eligibility <- function(p) {
    p[pid %in% children, `:=`(medicaid_chip_elig_rules = TRUE, medicaid_chip_elig_hisim = TRUE)]
    p
  }
  scenario <- build_scenario_state(bc, elig_modifier = new_eligibility)
  e <- eval_both(scenario$S, scenario$F, bc$prm, bc$sched_base, 1)
  changes <- child_destinations(scenario$S, scenario$F, e, children) -
    child_destinations(bc$S, bc$F, bc$base_eval, children)
  stopifnot(changes[["MCD"]] > 0,
            abs(sum(changes[names(changes) != "DUAL"]) - changes[["DUAL"]]) < 1e-5)
  fwrite(data.table(coverage = names(changes), change_people = as.numeric(changes)),
         coverage_path)
  -sum(changes[c("ESI", "MKT", "OFF")]) / changes[["MCD"]]
}
