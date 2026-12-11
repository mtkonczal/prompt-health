# D80 historical validation. Source the frozen model and verify the firewall
# before evaluating any historical experiment.
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
if (length(args) != 1L) stop("Usage: Rscript 02_backcast_real_world.R OUTPUT_DIR")
out <- args[1]
config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
records <- file.path("docs/research/preregistrations", c(
  "tier2_backcasts_decisions.md", "tier2_backcasts_expectations.md",
  "prospective_2027_decisions.md", "prospective_2027_expectations.md"))
frozen <- c(config, hash_file, records)
stopifnot(all(file.exists(frozen)))
committed <- system2("git", c("ls-files", "--", frozen), stdout = TRUE)
stopifnot(setequal(committed, frozen),
          !length(system2("git", c("status", "--porcelain", "--", frozen), stdout = TRUE)),
          system2("shasum", c("-a", "256", "-c", hash_file), stdout = FALSE) == 0L)
stopifnot(!dir.exists(out))
dir.create(out, recursive = TRUE)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

input <- "choice_model/output/phase3-inputs"
schedules <- applicable_pct_schedules()
metals <- c("B", "S", "G")
files_2025 <- c(person = "data/processed/base_file/asec2025_persons_v6.rds",
                wealth = file.path(input, "wealth_2025.rds"),
                tiers = file.path(input, "exchange_py2025_state_tiers.csv"),
                designs = file.path(input, "exchange_py2025_designs.csv"),
                metal_shares = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv",
                platforms = "data/raw/cms_oep_2025_2026-11-25/unzipped/2025 OEP State-Level Public Use File.csv")
stopifnot(all(file.exists(files_2025)))

settings_2025 <- function() {
  p <- cm_params_from_config(config, real_plans = FALSE, wealth_file = files_2025[["wealth"]],
                            affordability_pct = 9.02, esi_prem_growth_2026 = 1,
                            base_align_mkt_u65 = NA_real_,
                            # Addendum 1 (December 11, 2026): the 2025 file's poverty percentages use the 2024 HHS guideline; calibrate_baseline() checks it.
                            pov_guideline_year = 2024L)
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

silver_loading <- function(bc) {
  # Hold standard-claims financing at the uniform-load baseline ratio and
  # apply the repository's silver-specific fixed point with no base silver surcharge.
  prm <- bc$prm
  prm$silver_load <- TRUE
  loaded <- solve_premiums_silver(bc$S, bc$F, prm, bc$sched_base, bc$base_eval,
                                  b0 = list(Rstd = bc$R0, L = 0), verbose = FALSE)
  a <- market(bc$S, bc$F, bc$base_eval)
  b <- market(bc$S, bc$F, loaded)
  bc2 <- "2_silver_loading"
  bronze <- market_metric(bc2, "bronze", a, b, pp = TRUE, note = "Expected positive")
  silver <- market_metric(bc2, "silver", a, b, pp = TRUE, note = "Expected negative")
  gold <- market_metric(bc2, "gold", a, b, pp = TRUE, note = "Expected positive")
  bronze[, status := fifelse(value > 0, "direction_matches", "direction_misses")]
  silver[, status := fifelse(value < 0, "direction_matches", "direction_misses")]
  gold[, status := fifelse(value > 0, "direction_matches", "direction_misses")]
  # Direct appropriation reimburses the incremental CSR claims, holding
  # members' CSR benefits fixed. Use the same standard-pool anchor.
  funded_eval <- function(S, F, prm, sched, phi) {
    e <- eval_both(S, F, prm, sched, phi)
    e$R <- silver_components(S, F, e)$Rstd
    e
  }
  prm$silver_load <- FALSE
  funded <- solve_premiums(bc$S, bc$F, prm, bc$sched_base, bc$R0, verbose = FALSE,
                           eval_fun = funded_eval)
  reverse <- market(bc$S, bc$F, funded)
  rev_mkt <- market_metric(bc2, "marketplace", b, reverse,
                            note = "Direct-CSR-financing reverse diagnostic; relative to loaded arm")
  rev_mkt[, metric := "reverse_marketplace"]
  gross <- 100 * (loaded$factors[["S"]] - 1)
  gross_check <- metric(bc2, "gross_silver_premium", 1, loaded$factors[["S"]], gross,
                         reference = 11.4, note = "Memo mechanical reference ±3 pp; not a behavioral grade",
                         status = if (abs(gross - 11.4) <= 3) "mechanical_in_range" else "mechanical_outside_range")
  rbind(
    gross_check,
    bronze, silver, gold,
    metric(bc2, "reverse_gross_silver_premium", loaded$factors[["S"]], funded$phi,
           100 * (funded$phi / loaded$factors[["S"]] - 1), note = "Direct-CSR-financing reverse diagnostic"),
    rev_mkt,
    market_metric(bc2, "marketplace_250_300", a, b),
    market_metric(bc2, "marketplace_300_400", a, b),
    market_metric(bc2, "marketplace_250_400", a, b, lower = 8, upper = 14,
                  note = "Transported band from Drake et al. NBER w35955 abstract"))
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
  repeal <- p3_switch_a()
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
      metric("4_unwinding", paste(group, band, sep = "_"), scenario = n / 1e6,
             value = dt[, 100 * sum(wgt * get(group)) / n],
             reference = if (band == "all") unname(kff[group]) else NA_real_,
             status = status, note = "scenario column is conditional denominator in millions")
    }))
  }
  rbind(summary(d, "all"),
        rbindlist(lapply(sort(unique(d$bin)), function(b) summary(d[bin == b], b))))
}

message("Backcast 1. Enhanced-credit expiration")
one <- expiration()
fwrite(one, file.path(out, "backcast_1.csv"))
prm <- cm_params_from_config(config)
people <- readRDS(cm_base_file(file = prm$base_file))
bc <- calibrate_baseline(people, prm, schedules$current_law_2026)
message("Backcast 2. Silver loading with 2026 vintage")
two <- silver_loading(bc)
fwrite(two, file.path(out, "backcast_2.csv"))
three <- metric("3_ARPA", "enrollment", status = "DEFERRED_BY_D80", units = "",
                note = "Pre-ARPA model-ready vintage is deferred")
message("Backcast 4. Conditional Medicaid eligibility-loss destinations")
four <- unwinding(people, bc)
scorecard <- rbind(one, two, three, four)
fwrite(scorecard, file.path(out, "tier2_real_world_scorecard.csv"))
print(scorecard)
