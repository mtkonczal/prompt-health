# D80 historical validation. Source the frozen model and verify the firewall
# before evaluating any historical experiment.
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
# Optional flags (Option A comparison, preregistered December 11, 2026):
#   --param-vector option_a  rerun under the original Option A beta, theta and offer slopes; outputs go to a fixed folder
#   --first-stage            also write first_stage.csv (implied by --param-vector option_a)
use_option_a <- FALSE
i <- which(args == "--param-vector")
if (length(i)) {
  if (length(i) != 1L || i == length(args) || args[i + 1L] != "option_a")
    stop("--param-vector takes exactly one value, option_a")
  use_option_a <- TRUE
  args <- args[-c(i, i + 1L)]
}
# --d89-arm ARM (D89 side-by-side, ungraded; preregistered in tier1_fit_decisions.md, December 12 addendum):
#   flags_off   D87 flags FALSE at the committed config (run under old L's config, it reproduced the graded record)
#   beta:VALUE  override both 2021 betas (used for the refit beta before the new L config was installed)
# With no --d89-arm the run uses the committed config. After D89 that is new L (beta 58.0942); to reproduce the
# graded Phase 3 record, run this script with old L's config from ccbdbc5 and --d89-arm flags_off. The arm is
# recorded only in the output folder name.
d89 <- list()
i <- which(args == "--d89-arm")
if (length(i)) {
  if (length(i) != 1L || i == length(args) || use_option_a) stop("--d89-arm takes one value and excludes --param-vector")
  arm <- args[i + 1L]
  args <- args[-c(i, i + 1L)]
  if (arm == "flags_off") {
    d89 <- list(fam_obs_tie2 = FALSE, fam_pub_dominance = FALSE)
  } else if (grepl("^beta:[0-9.]+$", arm)) {
    b <- as.numeric(sub("^beta:", "", arm))
    stopifnot(is.finite(b), b > 0)
    d89 <- list(beta_single_2021 = b, beta_family_2021 = b)
  } else stop("--d89-arm takes flags_off or beta:VALUE")
}
# --beta VALUE (Calibration A search, D85; calibration_a_decisions.md): override both 2021 betas, nothing else.
# --backcast1-only: stop after writing backcast_1.csv (the Calibration A target; Backcasts 2 and 4 are not run).
i <- which(args == "--beta")
if (length(i)) {
  if (length(i) != 1L || i == length(args) || use_option_a || length(d89)) stop("--beta takes one value and excludes --param-vector and --d89-arm")
  b <- as.numeric(args[i + 1L])
  stopifnot(is.finite(b), b > 0)
  d89 <- list(beta_single_2021 = b, beta_family_2021 = b)
  args <- args[-c(i, i + 1L)]
}
backcast1_only <- "--backcast1-only" %in% args
args <- setdiff(args, "--backcast1-only")
first_stage <- use_option_a || "--first-stage" %in% args
args <- setdiff(args, "--first-stage")
# --person-level: write per-person Backcast 1 mass for the v0.1.10 common-person diagnostic (533117c).
person_level_out <- "--person-level" %in% args
args <- setdiff(args, "--person-level")
if (use_option_a) {
  if (length(args)) stop("Usage: Rscript 02_backcast_real_world.R --param-vector option_a [--first-stage] (output folder is fixed)")
  out <- "choice_model/output/tier2-option-a"
} else {
  if (length(args) != 1L) stop("Usage: Rscript 02_backcast_real_world.R OUTPUT_DIR [--first-stage]")
  out <- args[1]
}
config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
records <- file.path("docs/research/preregistrations", c(
  "tier2_backcasts_decisions.md", "tier2_backcasts_expectations.md",
  "prospective_2027_decisions.md", "prospective_2027_expectations.md",
  "tier2_option_a_comparison_decisions.md", "tier2_option_a_comparison_expectations.md"))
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

# Option A overrides (--param-vector option_a only). Empty in the default run, so
# every cm_params_from_config() call below is the same call as before.
option_a <- list()
if (use_option_a) {
  t1 <- fread("results/validation_v2/option_a_d28c70a/tier1_parameters.csv", colClasses = "character")
  stopifnot(nrow(t1) == 1L, all(c("beta", "theta", "kappa_lt100", "kappa_100_999", "kappa_1000p") %in% names(t1)))
  # The decisions file fixes beta and theta as literals; the CSV only guards against a typo.
  stopifnot(isTRUE(all.equal(c(57.5808701096981, 0.00805932559326952),
                             as.numeric(c(t1$beta, t1$theta)), tolerance = 1e-12)))
  # Same map as the locked config: the <100 slope covers both small-firm bins.
  k1 <- as.numeric(t1$kappa_lt100); k2 <- as.numeric(t1$kappa_100_999); k3 <- as.numeric(t1$kappa_1000p)
  option_a <- list(beta_single_2021 = 57.5808701096981, beta_family_2021 = 57.5808701096981,
                   un_debt_theta_2021 = 0.00805932559326952, un_debt_theta = 0.00805932559326952,
                   offer_kappa_size = c(lt25 = k1, s25_99 = k1, s100_999 = k2, s1000p = k3))
}
# use_option_a is an argument so the pre-run check can build both vectors.
build_params <- function(..., use_option_a = length(option_a) > 0L) {
  do.call(cm_params_from_config, c(list(config), list(...), if (use_option_a) option_a, d89))
}

params_2025 <- function(use_option_a = length(option_a) > 0L) {
  build_params(real_plans = FALSE, wealth_file = files_2025[["wealth"]],
               affordability_pct = 9.02, esi_prem_growth_2026 = 1,
               base_align_mkt_u65 = NA_real_,
               # Addendum 1 (December 11, 2026): the 2025 file's poverty percentages use the 2024 HHS guideline; calibrate_baseline() checks it.
               pov_guideline_year = 2024L, use_option_a = use_option_a)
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

# First stage of Backcast 1: how much the benchmark net premium rises between the
# enhanced (baseline) and statutory arms for people who are baseline enrollees.
# Benchmark net premium = max(credit benchmark - credit, 0), built from the same
# inputs the credit uses: singles bench_own * phi_S, families base21 * phi_S * rate_elig
# (the credit-eligible coverage family's benchmark). The baseline arm has phi = 1.
# Singles are persons; families are households, weighted by modeled member mass. The two units are
# reported separately and never pooled.
net_benchmark <- function(S, F, e) {
  phi <- if (is.null(e$phi)) 1 else e$phi
  stopifnot(length(phi) == 1L, is.finite(phi))
  hu <- F$fam$hiu
  list(s = pmax(S$d$bench_own * phi - e$sp$ptc, 0),
       f = pmax(hu$base21 * phi * hu$rate_elig - e$fp$ptc, 0))
}

first_stage_table <- function(S, F, base, after) {
  s <- S$d
  # Baseline enrollment mass, built as in market(), split into Marketplace and off-exchange.
  mkt_s <- rowSums(base$sP[, paste0("m", metals)]) * s$wgt
  off_s <- rowSums(base$sP[, c("oB", "oS", "oG")]) * s$wgt
  mkt_f <- Reduce(`+`, lapply(metals, function(tier) {
    a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
    rowSums(F$tc$W$MKT[, a] * base$fP[, a])
  }))
  off_f <- rowSums(F$tc$W$OFF * base$fP)
  gt400_s <- s$fpl_proj > 400
  gt400_f <- F$fam$hiu$fpl_proj > 400
  nb0 <- net_benchmark(S, F, base)
  nb1 <- net_benchmark(S, F, after)
  stopifnot(all(is.finite(c(nb0$s, nb0$f, nb1$s, nb1$f))))
  cohorts <- list(individual_market = list(s = mkt_s + off_s, f = mkt_f + off_f),
                  marketplace_gt400 = list(s = mkt_s * gt400_s, f = mkt_f * gt400_f))
  # C[, "mS"] is the silver net premium the choice model sees; the v0.1.10 comparison driver reports the same field.
  ms0 <- list(s = base$sp$C[, "mS"], f = base$fp$C[, "mS"])
  ms1 <- list(s = after$sp$C[, "mS"], f = after$fp$C[, "mS"])
  row <- function(cohort, unit, w, before, statutory, m0, m1) {
    stopifnot(sum(w) > 0)
    data.table(cohort, unit, enrollees_m = sum(w) / 1e6,
               mean_net_benchmark_enhanced = sum(w * before) / sum(w),
               mean_net_benchmark_statutory = sum(w * statutory) / sum(w),
               mean_annual_change = sum(w * (statutory - before)) / sum(w),
               mean_silver_net_enhanced = sum(w * m0) / sum(w),
               mean_silver_net_statutory = sum(w * m1) / sum(w),
               mean_silver_net_change = sum(w * (m1 - m0)) / sum(w))
  }
  rbindlist(lapply(names(cohorts), function(n) {
    w <- cohorts[[n]]
    rbind(row(n, "singles", w$s, nb0$s, nb1$s, ms0$s, ms1$s),
          row(n, "families", w$f, nb0$f, nb1$f, ms0$f, ms1$f))
  }))
}

# Option A rows carry a label; the default run adds no column, so its files stay byte-identical.
labelled <- function(dt) {
  if (!use_option_a) return(dt)
  dt <- copy(dt)
  dt[, param_vector := "option_a_counterfactual"]
}


# Per-person Backcast 1 mass, copied without edits from 03_v0110_comparison.R so both models use one definition.
person_level <- function(bc, before, after) {
  s <- bc$S$d; mem <- bc$F$fam$mem; h <- bc$F$fam$hiu
  sing <- data.table(pid = s$pid, source = "single", wgt = s$wgt, fpl_proj = s$fpl_proj,
                     mkt_base = s$wgt * rowSums(before$sP[, paste0("m", metals)]),
                     off_base = s$wgt * rowSums(before$sP[, c("oB", "oS", "oG")]),
                     mkt_scen = s$wgt * rowSums(after$sP[, paste0("m", metals)]),
                     off_scen = s$wgt * rowSums(after$sP[, c("oB", "oS", "oG")]))
  fam_mass <- function(e) {
    m <- matrix(0, nrow(mem), 2L, dimnames = list(NULL, c("MKT", "OFF")))
    for (a in fm_alts) {
      kind <- fm_member_type(a, fm_member_cover(mem, a))
      pr <- mem$wgt * e$fP[mem$h, a]
      m[, "MKT"] <- m[, "MKT"] + pr * (kind == "MKT")
      m[, "OFF"] <- m[, "OFF"] + pr * (kind == "OFF")
    }
    m
  }
  fb <- fam_mass(before); fs <- fam_mass(after)
  fam <- data.table(pid = mem$pid, source = "family", wgt = mem$wgt, fpl_proj = h$fpl_proj[mem$h],
                    mkt_base = fb[, "MKT"], off_base = fb[, "OFF"], mkt_scen = fs[, "MKT"], off_scen = fs[, "OFF"])
  d <- rbind(sing, fam)
  stopifnot(!anyDuplicated(d$pid))
  d
}
expiration <- function() {
  prm <- settings_2025()
  people <- readRDS(files_2025[["person"]])
  bc <- calibrate_baseline(people, prm, schedules$enhanced)
  after <- solve_premiums(bc$S, bc$F, prm, schedules$current_law_2026, bc$R0,
                         verbose = FALSE, base = bc$base_eval, b0 = bc$b0)
  if (first_stage) {
    fs <- first_stage_table(bc$S, bc$F, bc$base_eval, after)
    fs[, param_vector := if (use_option_a) "option_a_counterfactual" else "locked"]
    fwrite(fs, file.path(out, "first_stage.csv"))
    print(fs)
  }
  if (person_level_out) {
    pl <- person_level(bc, bc$base_eval, after)
    stopifnot(isTRUE(all.equal(sum(pl$mkt_base) / 1e6, market(bc$S, bc$F, bc$base_eval)[["marketplace"]], tolerance = 1e-9)))
    fwrite(pl, file.path(out, "person_level_b1.csv"))
  }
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

# Option A pre-run check: the two vectors may differ only in the preregistered fields.
# Compared for both parameter builds the script uses (2025 settings and the 2026 base).
if (use_option_a) {
  expected <- c("beta", "beta_single_2021", "beta_family_2021", "un_debt_theta",
                "un_debt_theta_2021", "offer_kappa_size")
  builds <- list(`2025 settings` = params_2025, `2026 base` = function(use_option_a) build_params(use_option_a = use_option_a))
  for (nm_build in names(builds)) {
    locked <- builds[[nm_build]](use_option_a = FALSE)
    cand <- builds[[nm_build]](use_option_a = TRUE)
    # ignore.environment: closures built inside cm_params() carry per-call environments; their code is compared.
    differ <- Filter(function(n) !identical(locked[n], cand[n], ignore.environment = TRUE),
                     union(names(locked), names(cand)))
    message("Option A vs locked parameters, ", nm_build, ": differing fields = ", paste(differ, collapse = ", "))
    for (n in differ) {
      message("  ", n, " locked:"); print(locked[[n]], digits = 15)
      message("  ", n, " option_a:"); print(cand[[n]], digits = 15)
    }
    message("  differing set equals expected set: ", setequal(differ, expected))
    if (!all(differ %in% expected)) {
      # Remove only the still-empty folder this run created, so the run can be repeated.
      if (!length(list.files(out, all.files = TRUE, no.. = TRUE))) unlink(out, recursive = TRUE)
      stop("Option A vector differs from the locked vector outside the preregistered fields: ",
           paste(setdiff(differ, expected), collapse = ", "))
    }
  }
}

message("Backcast 1. Enhanced-credit expiration")
one <- expiration()
fwrite(labelled(one), file.path(out, "backcast_1.csv"))
if (backcast1_only) quit(save = "no", status = 0L)
prm <- build_params()
people <- readRDS(cm_base_file(file = prm$base_file))
bc <- calibrate_baseline(people, prm, schedules$current_law_2026)
message("Backcast 2. Silver loading with 2026 vintage")
two <- silver_loading(bc)
fwrite(labelled(two), file.path(out, "backcast_2.csv"))
three <- metric("3_ARPA", "enrollment", status = "DEFERRED_BY_D80", units = "",
                note = "Pre-ARPA model-ready vintage is deferred")
message("Backcast 4. Conditional Medicaid eligibility-loss destinations")
four <- unwinding(people, bc)
scorecard <- rbind(one, two, three, four)
fwrite(labelled(scorecard), file.path(out, "tier2_real_world_scorecard.csv"))
print(scorecard)
