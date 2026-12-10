# Run after choosing the best registered Tier 1 vector. This program reads
# neither Tier 2 inputs nor outside scores and never changes the fit.
library(data.table)
setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R")) {
  source(file.path("choice_model", "validation_v2", f))
}

args <- commandArgs(TRUE)
if (length(args) != 1L) stop("Usage: Rscript tier1_diagnostics.R FIT_DIR")
run <- args[1]
x <- fread(file.path(run, "tier1_parameters.csv"))
stopifnot(nrow(x) == 1L)
prm <- cm_params_from_config("choice_model/config/rebaseline_phase2.R",
                             beta_single_2021 = x$beta, beta_family_2021 = x$beta,
                             un_debt_theta_2021 = x$theta)
prm$mu["MKT"] <- prm$mu_family["MKT"] <- 0.50
people <- readRDS(cm_base_file(file = prm$base_file))
sched <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(people, prm, sched)
S <- bc$S
F <- bc$F
base <- bc$base_eval

worker_takeup <- function(S, F, base, prm) {
  sA <- cm_availability(S$d, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) {
    fA[base$fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  }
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
  totals <- colSums(sc[singles, , drop = FALSE] * S$d$wgt[singles])
  for (a in fm_alts) {
    cv <- fm_member_cover(m, a)
    type <- fm_member_type(a, cv)
    w <- m$wgt * e$fP[m$h, a]
    for (cat in categories) totals[cat] <- totals[cat] + sum(w[type == cat | (cat == "MCD" & cv == "D")])
  }
  totals
}

child_crowdout <- function(bc, people) {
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
  stopifnot(changes[["MCD"]] > 0)
  fwrite(data.table(coverage = names(changes), change_people = as.numeric(changes)),
         file.path(run, "tier1_child_coverage.csv"))
  -sum(changes[c("ESI", "MKT", "OFF")]) / changes[["MCD"]]
}

gross_cost_offers <- function(people, prm, x) {
  firms <- readRDS(prm$synthetic_firms_file)
  crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
  workers <- firms$workers
  ranks <- cm_esi_u_of(people$pid, prm$esi_contrib_seed)
  noemp <- people$NOEMP[match(workers$pid, people$pid)]
  stopifnot(!anyNA(noemp))
  contributions <- cm_esi_contrib(prm, noemp, ranks(workers$pid))
  signal <- eo_firm_changes(firms, workers$pid, -0.1 * (contributions$s_tot - contributions$s_ee))
  kappa <- c(x$kappa_lt100, x$kappa_100_999, x$kappa_1000p)
  tier1_offer_moments(signal, kappa, firms, crosswalk)
}

# The child diagnostic requires the exact external threshold input. The other
# diagnostic outputs are saved first so they survive an unavailable input.
results <- data.table(moment = c("worker_esi_takeup", paste0("gross_cost_", names(gross <- gross_cost_offers(people, prm, x)))),
                      value = c(worker_takeup(S, F, base, prm), unname(gross)),
                      lower = c(-0.10, NA_real_, NA_real_, NA_real_),
                      upper = c(-0.03, NA_real_, NA_real_, NA_real_))
path <- file.path(run, "tier1_diagnostics.csv")
fwrite(results, path)
child <- child_crowdout(bc, people)
fwrite(rbind(results, data.table(moment = "child_chip_crowdout", value = child,
                               lower = 0.25, upper = 0.55)), path)
