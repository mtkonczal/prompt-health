# =============================================================================
# backcasts.R: does the model reproduce changes that already happened? Nothing here is used to set the model.
#   1. The enhanced credits expire at the end of 2025 (2025 population and premiums). Observed: KFF, Families USA.
#   2. Insurers load the cost of cost-sharing reductions onto silver premiums (2026 population). Drake et al., NBER w35955, pp. 14, 35, 38 and 40.
#      Graded from broad loading only, on two income groups that count as one test: it passes only if both do. The rest is ungraded.
#   3. People lose Medicaid. The model ends the Medicaid expansion; KFF surveyed people dropped in the 2023-24 reviews, so the two aren't
#      the same event and this one isn't graded.
# The bands for 1 were written down before the first run. The band for 2 was set on December 25, 2026, after we had seen the result: the study's
# border-county estimate plus or minus two standard errors.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/backcasts.R [OUT.csv]     about 10 minutes
# Needs the 2025 population file and data/processed/base_file/asec2025_hiu_wealth.rds (build_2025_wealth.R).
# =============================================================================
source("choice_model/calibration/gnl_kernel.R")
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
invisible(use_gnl_kernel())
args <- commandArgs(TRUE); out <- if (length(args)) args[1] else "choice_model/output/backcasts.csv"

schedules <- applicable_pct_schedules()
metals <- c("B", "S", "G")
files_2025 <- c(person = "data/processed/base_file/asec2025_persons_v6.rds",
                wealth = "data/processed/base_file/asec2025_hiu_wealth.rds",
                tiers = "choice_model/data/exchange_py2025_state_tiers.csv",
                designs = "choice_model/data/exchange_py2025_designs.csv",
                metal_shares = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv",
                platforms = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State-Level Public Use File.csv")
stopifnot(all(file.exists(files_2025)))


params_2025 <- function() {
  cm_params(real_plans = FALSE, wealth_file = files_2025[["wealth"]],
               affordability_pct = 9.02, esi_prem_growth_2026 = 1,
               esi_contrib_growth_2026 = NULL,
               base_align_mkt_u65 = NA_real_,
               # The 2025 file's poverty percentages use the 2024 HHS guideline; calibrate_baseline() checks it.
               pov_guideline_year = 2024L)
}

settings_2025 <- function() {
  p <- params_2025()
  prices <- fread(files_2025[["tiers"]])
  designs <- fread(files_2025[["designs"]])
  stopifnot(nrow(prices) == 51L, !anyDuplicated(prices$GESTFIPS),
            all(is.finite(prices$ratio_B)), all(is.finite(prices$ratio_G)),
            setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1 <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  oep <- fread(files_2025[["metal_shares"]])
  counts <- oep[State_Abrvtn %in% names(p3_state_fips()) & Enrlmt_Stus == "All" &
                  Metal_Lvl %in% metals,
                .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  stopifnot(all(is.finite(shares)), all(shares > 0))
  p$tier_share_target <- shares / sum(shares)
  p
}

market <- function(S, F, e, states = NULL) {
  stopifnot(is.null(e$fk))
  s <- S$d
  h <- F$fam$hiu
  sw <- s$wgt
  fw <- rep(1, nrow(h))
  if (!is.null(states)) {
    sw <- sw * (s$GESTFIPS %in% states)
    fw <- fw * (h$GESTFIPS %in% states)
  }
  mass_s <- e$sP[, paste0("m", metals)] * sw
  market_family <- lapply(metals, function(tier) {
    a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
    F$tc$W$MKT[, a] * e$fP[, a] * fw
  })
  mkt_s <- rowSums(mass_s)
  mkt_f <- Reduce(`+`, lapply(market_family, rowSums))
  off_s <- sw * rowSums(e$sP[, c("oB", "oS", "oG")])
  off_f <- fw * rowSums(F$tc$W$OFF * e$fP)
  group_count <- function(s_pop, f_pop, s_mass = mkt_s, f_mass = mkt_f) {
    sum(s_mass[s_pop], f_mass[f_pop]) / 1e6
  }
  mkt <- (sum(mkt_s) + sum(mkt_f)) / 1e6
  off <- (sum(off_s) + sum(off_f)) / 1e6
  share <- (colSums(mass_s) + vapply(market_family, sum, numeric(1))) / (mkt * 1e6) * 100
  cs <- e$sp$csr != "S"
  cf <- cbind(e$fp$csr != "S", e$fp$csr_sm[[1]] != "S", e$fp$csr_sm[[2]] != "S")
  c(marketplace = mkt, individual_market = mkt + off,
    marketplace_gt400 = group_count(s$fpl_proj > 400, h$fpl_proj > 400),
    individual_market_gt400 = group_count(s$fpl_proj > 400, h$fpl_proj > 400,
                                           mkt_s + off_s, mkt_f + off_f),
    marketplace_250_300 = group_count(s$fpl_proj > 250 & s$fpl_proj <= 300,
                                       h$fpl_proj > 250 & h$fpl_proj <= 300),
    marketplace_300_400 = group_count(s$fpl_proj > 300 & s$fpl_proj <= 400,
                                       h$fpl_proj > 300 & h$fpl_proj <= 400),
    marketplace_250_400 = group_count(s$fpl_proj > 250 & s$fpl_proj <= 400,
                                       h$fpl_proj > 250 & h$fpl_proj <= 400),
    bronze = unname(share[1]), silver = unname(share[2]), gold = unname(share[3]),
    csr = 100 * (sum(mass_s[cs, 2]) + sum(market_family[[2]] * cf)) / (mkt * 1e6))
}

metric <- function(case, name, baseline = NA_real_, scenario = NA_real_,
                   value = NA_real_, reference = NA_real_, lower = NA_real_,
                   upper = NA_real_, units = "percent", note = "", status = "diagnostic") {
  if (!is.na(lower) && !is.na(upper)) {
    stopifnot(is.finite(value))
    status <- if (value >= lower && value <= upper) "pass" else "fail"
  }
  data.table(case, metric = name, baseline, scenario, value, reference,
             lower, upper, units, status, note)
}

market_metric <- function(case, name, before, after, pp = FALSE, ...) {
  a <- before[[name]]; b <- after[[name]]
  stopifnot(is.finite(a), is.finite(b))
  value <- if (pp) b - a else 100 * (b / a - 1)
  metric(case, name, a, b, value, units = if (pp) "percentage points" else "percent", ...)
}

expiration <- function() {
  prm <- settings_2025()
  people <- readRDS(files_2025[["person"]])
  bc <- calibrate_baseline(people, prm, schedules$enhanced)
  after <- solve_premiums(bc$S, bc$F, prm, schedules$current_law_2026, bc$R0,
                         verbose = FALSE, base = bc$base_eval, b0 = bc$b0)
  a <- market(bc$S, bc$F, bc$base_eval)
  b <- market(bc$S, bc$F, after)
  bc1 <- "1_expiration"
  state <- fread(files_2025[["platforms"]], select = c("State_Abrvtn", "Pltfrm"))
  state <- state[State_Abrvtn %in% names(p3_state_fips())]
  stopifnot(nrow(state) == 51L, !anyDuplicated(state$State_Abrvtn),
            all(state$Pltfrm %in% c("HC.gov", "SBM", "SBE")))
  platform <- rbindlist(lapply(c("HC.gov", "SBM"), function(group) {
    states <- state[if (group == "HC.gov") Pltfrm == "HC.gov" else Pltfrm != "HC.gov", State_Abrvtn]
    fips <- p3_state_fips()[states]
    a_group <- market(bc$S, bc$F, bc$base_eval, fips)
    b_group <- market(bc$S, bc$F, after, fips)
    rbindlist(lapply(c("marketplace", "marketplace_gt400", "individual_market"), function(name) {
      row <- market_metric(bc1, name, a_group, b_group, note = "2025 OEP platform grouping")
      row[, metric := paste(metric, group, sep = "_")]
      row
    }))
  }))
  rbind(
    market_metric(bc1, "individual_market", a, b, reference = -18, lower = -22, upper = -10,
                  note = "KFF June 2025 to June 2026; MKT + OFF"),
    market_metric(bc1, "marketplace", a, b, reference = 100 * (19.2 / 21.8 - 1),
                  note = "KFF matched February effectuation; MKT"),
    market_metric(bc1, "marketplace_gt400", a, b, reference = -34.7, lower = -55, upper = -35,
                  note = "Families USA OEP change; preregistered effectuation band"),
    market_metric(bc1, "individual_market_gt400", a, b, note = "Tracks off-exchange substitution"),
    rbindlist(lapply(c("bronze", "silver", "gold", "csr"), function(x) {
      market_metric(bc1, x, a, b, pp = TRUE, note = "Confounded diagnostic")
    })), platform)
}

# 2026 prices already carry a silver load, so each test ends there and starts from the same prices without it. Prices are set, not solved, and offers are fixed.
#   broad: the study's price effects taken back out (bronze x 1.161, silver x 1.014, gold x 1.099), the same cost spread over every tier.
#   none:  silver / 1.114, bronze and gold unchanged.
# The study counts subsidized enrollees in two income bands, so this counts people who can get a credit, in households of every kind.
# Its border-county estimates (standard errors) are the main design; the all-county ones are its second design. The pass mark is the border-county estimate plus or minus two standard errors (below), for broad loading only.
silver_loading <- function(bc) {
  S <- bc$S; F <- bc$F; prm <- bc$prm; h <- F$fam$hiu; after <- bc$base_eval
  starts <- list(broad = c(B = 1.161, S = 1.014, G = 1.099), none = c(B = 1, S = 1 / 1.114, G = 1))
  # Band: border-county estimate plus or minus two standard errors, set after the result was known. Broad loading only.
  graded <- function(k, x) if (k == "broad") x[1] + c(-2, 2) * x[2] else c(NA_real_, NA_real_)
  bands <- list(`250_300` = c(250, 300), `300_400` = c(300, 400))
  study <- list(broad = list(`250_300` = c(7.9, 3.5, 28.3, 10.5), `300_400` = c(16.5, 8.4, 38.9, 12.3)), none = list(`250_300` = c(7.6, 3.3), `300_400` = c(14.0, 7.1)))
  shares <- list(bronze = c(5.0, 3.5, 10.2, 2.9), silver = c(-7.2, 1.8, -13.4, 5.3), gold = c(4.2, 3.4, 6.9, 3.0))
  says <- function(x) paste0("Border counties ", x[1], " (SE ", x[2], ")", if (length(x) == 4L) paste0("; all counties ", x[3], " (", x[4], ")"))
  can_s <- S$d$ptc_base_elig %in% TRUE; can_h <- h$ptc_base_elig %in% TRUE | h$elig_x1 %in% TRUE | h$elig_x2 %in% TRUE
  enrolled <- function(e, b) {
    s <- can_s & S$d$fpl_proj > b[1] & S$d$fpl_proj <= b[2]; f <- can_h & h$fpl_proj > b[1] & h$fpl_proj <= b[2]
    a <- c(paste0("m", metals), paste0("SM1", metals), paste0("SM2", metals))
    (sum(S$d$wgt[s] * e$sP[s, paste0("m", metals)]) + sum(F$tc$W$MKT[f, a] * e$fP[f, a])) / 1e6
  }
  # Cheapest net premium a year for a single 40-year-old: each credit-eligible single in the band, priced at age 40.
  at_40 <- function(price, b) {
    d <- data.table::copy(S$d[can_s & S$d$fpl_proj > b[1] & S$d$fpl_proj <= b[2]]); d[, bench_own := bench_own * aca_age_curve(40) / aca_age_curve(A_AGE)]
    C <- cm_premiums(d, prm, bc$sched_base, factor = price)$C[, paste0("m", metals)]; weighted.mean(pmin(C[, 1], C[, 2], C[, 3]), d$wgt)
  }
  rbindlist(lapply(names(starts), function(k) {
    case <- paste0("2_silver_from_", k); before <- eval_both(S, F, prm, bc$sched_base, starts[[k]]); a <- market(S, F, before); z <- market(S, F, after)
    o <- rbind(
      rbindlist(lapply(names(bands), function(n) {
        x <- enrolled(before, bands[[n]]); y <- enrolled(after, bands[[n]]); u <- at_40(starts[[k]], bands[[n]]); v <- at_40(c(B = 1, S = 1, G = 1), bands[[n]])
        rbind(metric(case, paste0("credit_eligible_", n), x, y, 100 * (y / x - 1), reference = study[[k]][[n]][1], lower = graded(k, study[[k]][[n]])[1], upper = graded(k, study[[k]][[n]])[2], note = says(study[[k]][[n]])),
              metric(case, paste0("cheapest_net_premium_at_40_", n), u, v, v - u, units = "2026 dollars a year"))
      })),
      rbindlist(lapply(names(shares), function(n) market_metric(case, n, a, z, pp = TRUE, reference = if (k == "broad") shares[[n]][1] else NA_real_,
                                                               note = if (k == "broad") says(shares[[n]]) else "No study estimate"))))
    if (k != "broad") return(o)
    g <- o[metric %in% paste0("credit_eligible_", names(bands)), status]
    rbind(o, metric(case, "credit_eligible_both", value = sum(g == "pass"), reference = 2, units = "income groups inside the band", status = if (all(g == "pass")) "pass" else "fail", note = "The graded result: one test, and both groups must pass"))
  }))
}

destinations <- function(S, F, e, target) {
  groups <- c("UN", "ESI", "MKT", "OFF", "MCD")
  i <- match(S$d$pid, target$pid)
  s <- cbind(UN = e$sP[, "UN"], ESI = e$sP[, "ESI"], MKT = rowSums(e$sP[, c("mB", "mS", "mG")]),
             OFF = rowSums(e$sP[, c("oB", "oS", "oG")]), MCD = e$sP[, "MCD"])
  s <- as.data.table(s)
  s[, pid := S$d$pid]
  s <- s[!is.na(i)]
  m <- F$fam$mem[pid %in% target$pid]
  prob <- matrix(0, nrow(m), length(groups), dimnames = list(NULL, groups))
  for (a in fm_alts) {
    kind <- fm_member_type(a, fm_member_cover(m, a))
    prob[cbind(seq_len(nrow(m)), match(kind, groups))] <-
      prob[cbind(seq_len(nrow(m)), match(kind, groups))] + e$fP[m$h, a]
  }
  f <- as.data.table(prob)
  f[, pid := m$pid]
  dt <- merge(rbind(s, f), target, by = "pid")
  stopifnot(nrow(dt) > 0, !anyDuplicated(dt$pid), max(abs(rowSums(dt[, ..groups]) - 1)) < 1e-9)
  dt
}

unwinding <- function(people, bc) {
  # End the expansion in every state that has one; the held-constant people are untouched.
  repeal <- p3_end_expansion
  counterfactual <- repeal(copy(people))
  target <- people[which(A_AGE >= 19 & A_AGE <= 64 & cov_medicaid_adj %in% 1 &
                           medicaid_chip_elig_hisim %in% TRUE &
                           !counterfactual$medicaid_chip_elig_hisim),
                    .(pid, wgt, fpl = pe_aca_magi_fpl_pct)]
  ss <- build_scenario_state(bc, elig_modifier = repeal)
  e <- solve_premiums(ss$S, ss$F, bc$prm, bc$sched_base, bc$R0,
                      verbose = FALSE, base = bc$base_eval, b0 = bc$b0)
  d <- destinations(ss$S, ss$F, e, target)
  d[, bin := fcase(fpl < 100, "lt100", fpl < 138, "100_lt138", fpl < 200, "138_lt200", default = "200plus")]
  groups <- c("UN", "ESI", "MKT", "OFF")
  summary <- function(dt, band) {
    n <- dt[, sum(wgt * (1 - MCD))]
    stopifnot(n > 0)
    rbindlist(lapply(groups, function(group) {
      # KFF reports any current insurance type. Its non-Medicaid conditional
      # shares need their own survey variance estimates.
      kff <- c(UN = 100 * 23 / 53, ESI = 100 * 16 / 53, MKT = 100 * 8 / 53, OFF = NA_real_)
      status <- if (band == "all" && is.finite(kff[group])) "ungraded_pending_KFF_conditional_CI" else "diagnostic"
      metric("3_medicaid_losses", paste(group, band, sep = "_"), scenario = n / 1e6,
             value = dt[, 100 * sum(wgt * get(group)) / n],
             reference = if (band == "all") unname(kff[group]) else NA_real_,
             status = status, note = "scenario column is conditional denominator in millions")
    }))
  }
  rbind(summary(d, "all"),
        rbindlist(lapply(sort(unique(d$bin)), function(b) summary(d[bin == b], b))))
}

message("Credits expire")
one <- expiration()
bc <- policy_base(); people <- readRDS(bc$p_file)
message("Silver loading")
two <- silver_loading(bc)
message("Where people who lose Medicaid go")
four <- unwinding(people, bc)
scorecard <- rbind(one, two, four)
fwrite(scorecard, out)
print(scorecard)
