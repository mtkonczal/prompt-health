# Gross PTC decomposition for the ACA schedule comparison. Offer states and capped
# credits follow proj_ptc_full(); marketplace person weights follow p2_coverage().
# The probability term uses joint probability (offer state and plan alternative).
aca_ptc_alternatives <- function(ev, unit, sched, factors, hiu = NULL) {
  tiers <- c("B", "S", "G")
  own <- paste0("m", tiers)
  if (unit == "single") {
    return(list(prob = ev$P[, own, drop = FALSE],
                credit = pmin(ev$sp$gross[, tiers, drop = FALSE], ev$sp$ptc)))
  }
  splits <- lapply(1:2, function(k) paste0("SM", k, tiers))
  alts <- c(own, unlist(splits))
  tier <- unlist(tier_factor(factors)[tiers])
  fp <- ev$fp
  credit <- pmin(sweep(fp$gross1_elig[, own, drop = FALSE], 2, tier, "*"), fp$ptc)
  for (k in 1:2) {
    eligible <- hiu[[paste0("elig_x", k)]] & hiu$fpl_proj <= sched$max_fpl
    benchmark <- hiu$base21 * tier[2] * hiu[[paste0("rate_elig_x", k)]]
    maximum <- ptc_amount(eligible, hiu$fpl_proj, hiu$magi_proj, benchmark, 1, sched)
    gross <- sweep(fp$gross1_elig[, splits[[k]], drop = FALSE], 2, tier, "*")
    credit <- cbind(credit, pmin(gross, maximum))
  }
  list(prob = ev$P[, alts, drop = FALSE], credit = credit)
}

aca_ptc_bands <- function(fpl, definition) {
  band <- if (definition == "fpl") ifelse(fpl <= 400, "le400", "gt400") else
    ifelse(fpl < 400, "lt400", "ge400")
  fifelse(is.na(band), "missing", band)
}

aca_ptc_accounting <- function(bc, res, sched_sc) {
  ss <- res$state
  if (is.null(ss) || is.null(res$ptc$full$base_B)) {
    stop("ACA credit accounting requires score_policy() with state and complete PTC output.", call. = FALSE)
  }
  Sb <- bc$S
  Fb <- bc$F
  Ss <- ss$S
  Fs <- ss$F
  hb <- Fb$fam$hiu
  hs <- Fs$fam$hiu
  db <- Sb$d
  ds <- Ss$d
  stopifnot(is.null(Fb$k), is.null(Fs$k), identical(db$pid, ds$pid),
            identical(hb$hiu_id, hs$hiu_id), identical(db$wgt, ds$wgt),
            identical(hb$W, hs$W), identical(hb$n_mod, hs$n_mod))
  prm <- bc$prm
  fb <- bc$factors_base
  fs <- res$premiums$factors_scen
  sched_b <- bc$sched_base
  dv <- res$offers$drop_vectors
  if (is.null(dv)) dv <- list(ds = numeric(nrow(ds)), d1 = numeric(nrow(hs)), d2 = numeric(nrow(hs)))
  # In the two-way full-offer universe, an offer added for a potential gainer is
  # absent in current law. Put their baseline choice in the state's absent-offer
  # branch while retaining their actual baseline choices, premiums, and credits.
  base_absent_s <- ds$elig_esi & !db$elig_esi
  base_absent_1 <- hs$offer1 & !hb$offer1
  base_absent_2 <- hs$offer2 & !hb$offer2
  stopifnot(all(!db$elig_esi | ds$elig_esi), all(!hb$offer1 | hs$offer1), all(!hb$offer2 | hs$offer2))
  s_states <- list(list(drop = FALSE, data = ds, w0 = !base_absent_s, w1 = 1 - dv$ds),
                   list(drop = TRUE, data = ss$V0$d0, w0 = base_absent_s, w1 = dv$ds))
  f_states <- list(
    list(drop = character(), fam = Fs$fam, w0 = !base_absent_1 & !base_absent_2, w1 = (1 - dv$d1) * (1 - dv$d2)),
    list(drop = "1", fam = ss$V0$f01, w0 = base_absent_1 & !base_absent_2, w1 = dv$d1 * (1 - dv$d2)),
    list(drop = "2", fam = ss$V0$f10, w0 = !base_absent_1 & base_absent_2, w1 = (1 - dv$d1) * dv$d2),
    list(drop = c("1", "2"), fam = ss$V0$f00, w0 = base_absent_1 & base_absent_2, w1 = dv$d1 * dv$d2)
  )
  definitions <- c("fpl", "fpl_proj")
  fields <- c("base_ptc_B", "scen_ptc_B", "probability_B", "credit_B", "base_mkt_m", "scen_mkt_m")
  account_unit <- function(unit, base, states, w, mkt0, mkt1, base_offer, data) {
    annual <- aca_ptc_bands(data$fpl, "fpl")
    projected <- aca_ptc_bands(data$fpl_proj, "fpl_proj")
    membership <- data.table(fpl = annual, fpl_proj = projected,
                             base_offer = ifelse(base_offer, "baseline_offer", "no_baseline_offer"),
                             observed_base_alt = as.character(data$obs))
    by_unit <- matrix(0, nrow(data), length(fields), dimnames = list(NULL, fields))
    cells <- list()
    for (st in states) {
      if (!any(st$w0 > 0 | st$w1 > 0)) next
      if (unit == "single") {
        ev <- eo_s_eval(Ss, st$data, prm, sched_sc, fs, st$drop, need_L = FALSE)
        scen <- aca_ptc_alternatives(ev, unit, sched_sc, fs)
        loss <- st$drop & db$elig_esi
        categories <- list(single_mkt = 1:3)
      } else {
        ev <- eo_f_eval(Fs, st$fam, prm, sched_sc, fs, st$drop, need_L = FALSE)
        scen <- aca_ptc_alternatives(ev, unit, sched_sc, fs, st$fam$hiu)
        loss <- ("1" %in% st$drop & hb$offer1) | ("2" %in% st$drop & hb$offer2)
        categories <- list(family_mkt = 1:3, split_esi_mkt = 4:9)
      }
      p0 <- base$prob * st$w0
      p1 <- scen$prob * st$w1
      membership[, offer_state := ifelse(loss, "baseline_offer_loss", "no_baseline_offer_loss")]
      for (coverage_type in names(categories)) {
        j <- categories[[coverage_type]]
        q0 <- p0[, j, drop = FALSE]
        q1 <- p1[, j, drop = FALSE]
        c0 <- base$credit[, j, drop = FALSE]
        c1 <- scen$credit[, j, drop = FALSE]
        value <- cbind(
          base_ptc_B = w * rowSums(q0 * c0) / 1e9,
          scen_ptc_B = w * rowSums(q1 * c1) / 1e9,
          probability_B = w * rowSums((q1 - q0) * c1) / 1e9,
          credit_B = w * rowSums(q0 * (c1 - c0)) / 1e9,
          base_mkt_m = rowSums(q0 * mkt0[, j, drop = FALSE]) / 1e6,
          scen_mkt_m = rowSums(q1 * mkt1[, j, drop = FALSE]) / 1e6
        )
        by_unit <- by_unit + value
        for (definition in definitions) {
          tab <- cbind(membership[, .(fpl_band = get(definition), base_offer, offer_state, observed_base_alt)], as.data.table(value))
          cells[[length(cells) + 1L]] <- tab[, lapply(.SD, sum), by = .(fpl_band, base_offer, offer_state, observed_base_alt),
                                                           .SDcols = fields][, `:=`(fpl_def = definition, coverage = coverage_type)]
        }
      }
    }
    # Historical diagnostic allocates scenario credit to positive modeled HIU
    # enrollment changes proportionally, with within-HIU entry and exit netted.
    new <- pmax(0, by_unit[, "scen_mkt_m"] - by_unit[, "base_mkt_m"])
    share <- new / ifelse(by_unit[, "scen_mkt_m"] > 0, by_unit[, "scen_mkt_m"], 1)
    entrant_value <- share * by_unit[, "scen_ptc_B"]
    cbo_band <- cut(data$fpl_proj, breaks = c(-Inf, 400, 500, 600, 750, Inf),
                    labels = c("lt400", "400_499", "500_599", "600_749", "750_plus"),
                    right = FALSE)
    entrants_cbo <- data.table(fpl_band = as.character(cbo_band), positive_mkt_gain_m = new,
                               proportional_ptc_B = entrant_value)[, lapply(.SD, sum), by = fpl_band]
    entrants <- rbindlist(lapply(definitions, function(definition) {
      tab <- data.table(fpl_band = membership[[definition]], positive_mkt_gain_m = new,
                        proportional_ptc_B = entrant_value)
      tab[, lapply(.SD, sum), by = fpl_band][, fpl_def := definition]
    }))
    boundary <- rbindlist(lapply(definitions, function(definition) {
      i <- which(data[[definition]] == 400)
      person_weight <- if (unit == "single") w[i] else data$W[i]
      as.data.table(as.list(colSums(by_unit[i, , drop = FALSE])))[
        , `:=`(fpl_def = definition, n_hiu = length(i), person_m = sum(person_weight) / 1e6,
               positive_mkt_gain_m = sum(new[i]), proportional_ptc_B = sum(entrant_value[i]))]
    }))
    list(cells = rbindlist(cells), entrants = entrants, entrants_cbo = entrants_cbo, boundary = boundary)
  }
  single_base <- aca_ptc_alternatives(eo_s_eval(Sb, db, prm, sched_b, fb, FALSE, need_L = FALSE), "single", sched_b, fb)
  single_weights <- matrix(db$wgt, nrow(db), 3L)
  singles <- account_unit("single", single_base, s_states, db$wgt, single_weights, single_weights, db$elig_esi, db)
  family_base <- aca_ptc_alternatives(eo_f_eval(Fb, Fb$fam, prm, sched_b, fb, character(), need_L = FALSE),
                                     "family", sched_b, fb, hb)
  mk <- colnames(family_base$prob)
  families <- account_unit("family", family_base, f_states, hb$W / hb$n_mod,
                           Fb$tc$W$MKT[, mk, drop = FALSE], Fs$tc$W$MKT[, mk, drop = FALSE], hb$offer1 | hb$offer2, hb)

  add_delta <- function(x) x[, `:=`(dPTC_B = scen_ptc_B - base_ptc_B, dMKT_m = scen_mkt_m - base_mkt_m)][]
  cells <- add_delta(rbind(singles$cells, families$cells))
  totals <- add_delta(cells[fpl_def == "fpl", lapply(.SD, sum), .SDcols = fields])
  entrants <- rbind(singles$entrants, families$entrants)[
    , .(positive_mkt_gain_m = sum(positive_mkt_gain_m), proportional_ptc_B = sum(proportional_ptc_B)), by = .(fpl_def, fpl_band)]
  boundary <- add_delta(rbind(singles$boundary, families$boundary)[, lapply(.SD, sum), by = fpl_def])
  entrants_cbo <- rbind(singles$entrants_cbo, families$entrants_cbo)[, lapply(.SD, sum), by = fpl_band]
  cov <- res$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" &
                        convention == "esi_priority" & band == "ALL" & group == "MKT"]
  ledger <- res$ledger$ptc
  full <- res$ptc$full
  checks <- data.table(
    identity = c("ptc_base", "ptc_scen", "ptc_delta", "ledger_base", "ledger_scen",
                 "mkt_base", "mkt_scen", "max_cell_decomposition_residual",
                 "max_projected_vs_annual_total_residual"),
    difference = c(totals$base_ptc_B - full$base_B, totals$scen_ptc_B - full$scen_B,
                   totals$dPTC_B - full$change_B, totals$base_ptc_B - ledger$base$total_B,
                   totals$scen_ptc_B - ledger$scen$total_B, totals$base_mkt_m - cov$base,
                   totals$scen_mkt_m - cov$scen, max(abs(cells$dPTC_B - cells$credit_B - cells$probability_B)),
                   max(abs(unlist(totals[, ..fields]) - unlist(cells[fpl_def == "fpl_proj", lapply(.SD, sum), .SDcols = fields]))))
  )
  if (any(!is.finite(checks$difference) | abs(checks$difference) > 1e-6)) {
    stop("ACA credit accounting failed reconciliation: ",
         paste(checks[!is.finite(difference) | abs(difference) > 1e-6, paste0(identity, "=", difference)], collapse = ", "),
         call. = FALSE)
  }
  list(cells = cells, totals = totals, entrants = entrants, entrants_cbo = entrants_cbo,
       boundary = boundary, checks = checks)
}
