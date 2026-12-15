# Tier 2 comparison: archived v0.1.10 (tag archive/v0.1.10-d72, preset d72) against the real-world
# D80 targets. Spec: docs/research/preregistrations/tier2_v0110_comparison_decisions.md (commit 533117c).
# Held-out comparison under D28/D74: nothing here may change a v0.2 parameter, band or status, and
# nothing is refit.
#
# Usage (from the repo root; no worktree, no checkout of the tag):
#   mkdir -p EXTRACT && git archive archive/v0.1.10-d72 | tar -x -C EXTRACT && ln -s "$PWD/data" EXTRACT/data
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/03_v0110_comparison.R \
#     EXTRACT STAGE OUT_DIR
# STAGE: smoke (2025 baseline calibration only), b1 (Backcast 1), b2 (Backcast 2), fallback (2026 diagnostic).
#
# Only the extracted archive's choice_model/R files are sourced, in the archived entry point's order
# (run_combined.R: sorted list.files of choice_model/R/[0-9]*.R). No live choice_model/R file and not
# tier1_gnl.R is sourced. The market metric functions below are copied from v0.2's driver.
#
# Plumbing is limited to argument names and file paths. No input column is renamed, built or recoded.
# If the archive needs a column the file lacks, the error is the result (INFEASIBLE_UNMODIFIED).
#
# Person IDs: `pid` is read as-is from the person file. The base-file pipeline forms it as
# PH_SEQ * 100 + A_LINENO (base_file/R/01_read_asec.R:66 in the archive). The modeled IDs are the
# singles table S$d$pid plus the family members F$fam$mem$pid, i.e. everyone not held constant.
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

args <- commandArgs(TRUE)
if (length(args) != 3L) stop("Usage: Rscript choice_model/validation_v2/03_v0110_comparison.R EXTRACT_DIR STAGE OUT_DIR")
stage <- args[2]
stopifnot(stage %in% c("smoke", "b1", "b2", "fallback"))
extract <- normalizePath(args[1], mustWork = TRUE)
dir.create(args[3], recursive = TRUE, showWarnings = FALSE)
out <- normalizePath(args[3], mustWork = TRUE)
repo <- normalizePath(".")
stopifnot(file.exists(file.path(repo, "choice_model/validation_v2/03_v0110_comparison.R")),
          file.exists(file.path(extract, "choice_model/R/00_params.R")),
          file.exists(file.path(extract, "data")))

write_status <- function(status, message = "", call = "") {
  fwrite(data.table(stage = stage, status = status, message = message, call = call,
                    time = format(Sys.time(), "%Y-%m-%d %H:%M:%S")), file.path(out, "status.csv"))
}
# The pre-registered feasibility rule: any error in calibration or the premium solve is
# INFEASIBLE_UNMODIFIED, whatever the message. The archive is not patched. Used as a tryCatch error
# handler, so it must not return. The fallback is not under that rule: it records the error and fails.
as_infeasible <- function(e) {
  msg <- conditionMessage(e)
  cl <- paste(deparse(conditionCall(e), nlines = 1L), collapse = " ")
  if (stage == "fallback") {
    message("FALLBACK_ERROR: ", msg)
    write_status("FALLBACK_ERROR", msg, cl)
    quit(save = "no", status = 1L)
  }
  cat("INFEASIBLE_UNMODIFIED:", msg, "\n")
  write_status("INFEASIBLE_UNMODIFIED", msg, cl)
  quit(save = "no", status = 0L)
}

# ---- Source the archived model, unmodified ---------------------------------------------------
for (f in sort(list.files(file.path(extract, "choice_model/R"), "^[0-9].*[.]R$", full.names = TRUE))) source(f)
schedules <- applicable_pct_schedules()   # archive 00_params.R:753; names current_law_2026 (statutory) and enhanced
metals <- c("B", "S", "G")

# ---- The one function override (2025-base stages only) ----------------------------------------
# The 2025 file's poverty percentages use the 2024 HHS guideline. The archive hard-wires the 2025
# guideline in poverty_line_2025() (archive 00_params.R:741) and has no pov_guideline_year. Defined
# after sourcing and before any calibration; signature kept, including pov_scale. Not applied to the
# 2026 file (stages b2, fallback), whose percentages use the 2025 guideline the archive already has.
if (stage %in% c("smoke", "b1")) {
  poverty_line_2025 <- function(size, state_fips, pov_scale = 1) {
    size <- pmax(as.integer(size), 1L)
    data.table::fcase(state_fips == 2L, 18810 + 6730 * (size - 1L),
                      state_fips == 15L, 17310 + 6190 * (size - 1L),
                      default = 15060 + 5380 * (size - 1L)) * pov_scale
  }
}
# Load-time size-1 check, the same as v0.2's cm_check_pov_guideline() (533117c:choice_model/R/00_params.R:790-808):
# the weighted median size-1 poverty line implied by the file (magi / (fpl / 100), size-1 tax units
# outside AK and HI with fpl in (50, 600)) must be within tol of expected_base * pov_scale.
# The archive lacks this check; matrixStats_wmedian() is archive 03_singles_data.R:62.
check_pov_guideline <- function(p, prm, expected_base, tol = 0.005) {
  ok <- p$tax_unit_size == 1L & !(p$GESTFIPS %in% c(2L, 15L)) & is.finite(p$pe_aca_magi_fpl_pct) & p$pe_aca_magi_fpl_pct > 50 &
    p$pe_aca_magi_fpl_pct < 600 & is.finite(p$pe_aca_magi_2026) & p$wgt > 0
  ok[is.na(ok)] <- FALSE
  if (sum(ok) < 200L) return(invisible(NULL))
  implied <- matrixStats_wmedian(p$pe_aca_magi_2026[ok] / (p$pe_aca_magi_fpl_pct[ok] / 100), p$wgt[ok])
  expect <- expected_base * prm$pov_scale
  gap <- implied / expect - 1
  if (abs(gap) > tol)
    stop(sprintf("Poverty guideline vintage: the person file implies a size-1 poverty line of %.0f but the guideline in use gives %.0f (gap %.2f%%).",
                 implied, expect, 100 * gap), call. = FALSE)
  invisible(c(implied = implied, expected = expect, rel_gap = gap))
}

# ---- Inputs ----------------------------------------------------------------------------------
input <- file.path(repo, "choice_model/output/phase3-inputs")
oep <- file.path(repo, "data/raw/cms_oep_2025_2026-11-25/unzipped")
files_2025 <- c(person = file.path(repo, "data/processed/base_file/asec2025_persons_v6.rds"),
                wealth = file.path(input, "wealth_2025.rds"),
                tiers = file.path(input, "exchange_py2025_state_tiers.csv"),
                designs = file.path(input, "exchange_py2025_designs.csv"),
                metal_shares = file.path(oep, "2025 OEP State, Metal Level, and Enrollment Status Public Use File.csv"),
                platforms = file.path(oep, "2025 OEP State-Level Public Use File.csv"))
file_2026 <- file.path(repo, "data/processed/base_file/asec2026_persons_v6_areas.rds")
plan_dir <- file.path(extract, "choice_model/data")   # archive's own plan CSVs, by absolute path (the CLI runs from the repo root)
stopifnot(all(file.exists(if (stage %in% c("smoke", "b1")) files_2025 else file_2026)))

# ---- GAPS: what the archive cannot accept, recorded and not invented -------------------------
GAPS <- character()
known <- names(cm_params("d72", real_plans = FALSE))   # archive 00_params.R:37; real_plans = FALSE avoids reading plan files
accept <- function(overrides) {   # keep the overrides the archive has a field for; record the rest as gaps
  miss <- setdiff(names(overrides), known)
  if (length(miss)) GAPS <<- c(GAPS, paste0("field absent in archive, input not supplied: ", miss))
  overrides[setdiff(names(overrides), miss)]
}
if (!"pov_guideline_year" %in% known)
  GAPS <- c(GAPS, "pov_guideline_year absent in archive (v0.2 addition): handled by the poverty_line_2025() override and the driver size-1 check")
if (!"tier_ratio_state" %in% all.names(body(tier_ratio)))
  GAPS <- c(GAPS, "tier_ratio_state is not consumed by archived tier_ratio(): state tier ratios not supplied")
GAPS <- c(GAPS, paste("esi_prem_growth_2026 = 1 is accepted but has no effect under esi_contrib_mode = 'flat' (archive 18_esi_contrib.R:96 is the",
                      "non-flat path only): the flat ESI contribution constants stay in 2026 dollars (disclosed shared-input caveat)"),
          "wealth_file accepted but inert: d72 has un_wealth = FALSE",
          "note: tier_ratio_state is not a cm_params() field; assigned directly after cm_params(), as archive cm_apply_real_plans() does (00_params.R:713)")

# 2025 inputs, assigned to the archive's fields the way v0.2's settings_2025() does (533117c, 02_backcast_real_world.R:36-59).
settings_2025 <- function() {
  ov <- accept(list(real_plans = FALSE, wealth_file = files_2025[["wealth"]], affordability_pct = 9.02,
                    esi_prem_growth_2026 = 1, base_align_mkt_u65 = NA_real_, plan_data_dir = plan_dir))
  p <- do.call(cm_params, c(list(preset = "d72"), ov))
  stopifnot(all(c("tier_ded", "tier_c1", "tier_moop", "tier_share_target") %in% names(p)))
  prices <- fread(files_2025[["tiers"]])
  designs <- fread(files_2025[["designs"]])
  stopifnot(nrow(prices) == 51L, !anyDuplicated(prices$GESTFIPS),
            all(is.finite(prices$ratio_B)), all(is.finite(prices$ratio_G)),
            setequal(designs$plan, names(p$tier_ded)))
  p$tier_ratio_state <- prices[, .(GESTFIPS, B = ratio_B, S = 1, G = ratio_G)]
  p$tier_ded <- setNames(designs$D, designs$plan)[names(p$tier_ded)]
  p$tier_c1 <- setNames(designs$c1, designs$plan)[names(p$tier_c1)]
  p$tier_moop <- setNames(designs$M, designs$plan)[names(p$tier_moop)]
  o <- fread(files_2025[["metal_shares"]])
  counts <- o[State_Abrvtn %in% names(p3_state_fips()) & Enrlmt_Stus == "All" & Metal_Lvl %in% metals,
              .(selections = sum(as.numeric(gsub(",", "", Cnsmr)), na.rm = TRUE)), by = Metal_Lvl]
  shares <- setNames(counts$selections, counts$Metal_Lvl)[metals]
  stopifnot(all(is.finite(shares)), all(shares > 0))
  p$tier_share_target <- shares / sum(shares)
  p
}
# 2026 settings: archived d72 defaults, real PY2026 plans from the archive's own data directory.
settings_2026 <- function() cm_params("d72", plan_data_dir = plan_dir)

message("GAPS:")
for (g in GAPS) message("  - ", g)
fwrite(data.table(gap = GAPS), file.path(out, "gaps.csv"))

# ---- Copied from v0.2 (no edits) ---------------------------------------------------------------
# SOURCE: git show 533117c:choice_model/validation_v2/02_backcast_real_world.R, lines 61-118
# (market(), with its inner group_count(); metric(); market_metric()). `metals` is defined above.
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

# ---- End of the block copied from v0.2 ---------------------------------------------------------

# Baseline Marketplace (or Marketplace + off-exchange) mass in persons by unit, singles and family
# HIUs, using market()'s own definitions (members' weights by type under each alternative).
unit_mass <- function(bc, e, kind = c("MKT", "MKT+OFF")) {
  kind <- match.arg(kind)
  s <- bc$S$d; F <- bc$F
  mass_s <- rowSums(e$sP[, paste0("m", metals)]) * s$wgt
  mass_f <- Reduce(`+`, lapply(metals, function(tier) {
    a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
    rowSums(F$tc$W$MKT[, a] * e$fP[, a])
  }))
  if (kind == "MKT+OFF") {
    mass_s <- mass_s + s$wgt * rowSums(e$sP[, c("oB", "oS", "oG")])
    mass_f <- mass_f + rowSums(F$tc$W$OFF * e$fP)
  }
  list(s = mass_s, f = mass_f)
}

# First stage: weighted mean change in the benchmark (silver) net premium, in dollars per year,
# for baseline modeled enrollees in each cohort. Net premium = benchmark gross premium less the
# credit, floored at zero, which is the archive's C[, "mS"] (04_utility.R:47 pmax(gross - ptc, 0);
# families 08_family_utility.R, net_on). Weights are baseline persons (members' weights for
# family HIUs, as market()). Units are the archive's annual dollars. Cohorts use projected FPL.
first_stage <- function(bc, before, after) {
  s <- bc$S$d; h <- bc$F$fam$hiu
  cohorts <- list(marketplace = list("MKT", -Inf, Inf), marketplace_gt400 = list("MKT", 400, Inf),
                  marketplace_250_400 = list("MKT", 250, 400),
                  individual_market = list("MKT+OFF", -Inf, Inf), individual_market_gt400 = list("MKT+OFF", 400, Inf))
  rbindlist(lapply(names(cohorts), function(nm) {
    k <- cohorts[[nm]]
    m <- unit_mass(bc, before, k[[1]])
    ws <- m$s * (s$fpl_proj > k[[2]] & s$fpl_proj <= k[[3]])
    wf <- m$f * (h$fpl_proj > k[[2]] & h$fpl_proj <= k[[3]])
    # Singles are persons and family rows are HIU premiums, so the two units are reported separately, never pooled.
    one <- function(unit, w, b0, b1) {
      stopifnot(sum(w) > 0)
      data.table(model = "v0.1.10", cohort = nm, unit, baseline_persons_m = sum(w) / 1e6,
                 mean_net_premium_base = sum(w * b0) / sum(w), mean_net_premium_scen = sum(w * b1) / sum(w),
                 mean_annual_change = sum(w * (b1 - b0)) / sum(w),
                 units = "dollars per year; silver net premium C[, mS], floored at 0")
    }
    rbind(one("singles", ws, before$sp$C[, "mS"], after$sp$C[, "mS"]),
          one("families", wf, before$fp$C[, "mS"], after$fp$C[, "mS"]))
  }))
}

# Modeled persons and their baseline and scenario Marketplace and off-exchange mass, one row per
# person. Written so the modeled IDs can be intersected with v0.2's and the metrics recomputed.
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

universe_table <- function(bc, a, b, target = NA_real_) {
  s <- bc$S$d; mem <- bc$F$fam$mem
  rows <- list(
    c("baseline_marketplace_m", a[["marketplace"]]), c("baseline_individual_market_m", a[["individual_market"]]),
    c("scenario_marketplace_m", b[["marketplace"]]), c("scenario_individual_market_m", b[["individual_market"]]),
    c("modeled_persons_m", (sum(s$wgt) + sum(mem$wgt)) / 1e6),
    c("held_constant_persons_m", bc$held_constant$persons_m), c("held_constant_medicaid_m", bc$held_constant$medicaid_m))
  if (is.finite(target))
    rows <- c(rows, list(c("marketplace_target_m", target), c("baseline_marketplace_minus_target_m", a[["marketplace"]] - target),
                         c("baseline_marketplace_pct_of_target", 100 * a[["marketplace"]] / target)))
  data.table(model = "v0.1.10", quantity = vapply(rows, `[`, "", 1L), value = as.numeric(vapply(rows, `[`, "", 2L)))
}

# Backcast 1 metrics, as v0.2's expiration() (533117c, 02_backcast_real_world.R:120-155). graded = FALSE
# drops the D80 bands and the platform split (fallback diagnostic: no D80 grade).
expiration_metrics <- function(bc, after, graded = TRUE) {
  a <- market(bc$S, bc$F, bc$base_eval)
  b <- market(bc$S, bc$F, after)
  bc1 <- if (graded) "1_expiration" else "fallback_2026_expiration"
  band <- function(lo, hi) if (graded) list(lower = lo, upper = hi) else list()
  rows <- list(
    do.call(market_metric, c(list(bc1, "individual_market", a, b, reference = -18,
                                  note = "KFF June 2025 to June 2026; MKT + OFF"), band(-22, -10))),
    market_metric(bc1, "marketplace", a, b, reference = 100 * (19.2 / 21.8 - 1),
                  note = "KFF matched February effectuation; MKT"),
    do.call(market_metric, c(list(bc1, "marketplace_gt400", a, b, reference = -34.7,
                                  note = "Families USA OEP change; preregistered effectuation band"), band(-55, -35))),
    market_metric(bc1, "individual_market_gt400", a, b, note = "Tracks off-exchange substitution"),
    rbindlist(lapply(c("bronze", "silver", "gold", "csr"), function(x) {
      market_metric(bc1, x, a, b, pp = TRUE, note = "Confounded diagnostic")
    })))
  if (graded) {
    state <- fread(files_2025[["platforms"]], select = c("State_Abrvtn", "Pltfrm"))
    state <- state[State_Abrvtn %in% names(p3_state_fips())]
    stopifnot(nrow(state) == 51L, !anyDuplicated(state$State_Abrvtn),
              all(state$Pltfrm %in% c("HC.gov", "SBM", "SBE")))
    rows$platform <- rbindlist(lapply(c("HC.gov", "SBM"), function(group) {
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
  }
  list(metrics = rbindlist(rows), a = a, b = b)
}

# Backcast 2 logic copied from v0.2's silver_loading() (533117c, 02_backcast_real_world.R:157-201):
# standard-claims financing held at the baseline ratio (Rstd = R_base, L = 0), fixed offers, the
# statutory schedule as the base. One change in structure only: the direct-CSR-financing reverse
# diagnostic is wrapped so an error there is recorded as a diagnostic row and does not void the
# graded rows. Archive: solve_premiums_silver 10_premium_loop.R:228, silver_components :212.
silver_loading <- function(bc) {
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
  gross <- 100 * (loaded$factors[["S"]] - 1)
  gross_check <- metric(bc2, "gross_silver_premium", 1, loaded$factors[["S"]], gross,
                         reference = 11.4, note = "Memo mechanical reference +/-3 pp; not a behavioral grade",
                         status = if (abs(gross - 11.4) <= 3) "mechanical_in_range" else "mechanical_outside_range")
  graded <- rbind(
    gross_check, bronze, silver, gold,
    market_metric(bc2, "marketplace_250_300", a, b),
    market_metric(bc2, "marketplace_300_400", a, b),
    market_metric(bc2, "marketplace_250_400", a, b, lower = 8, upper = 14,
                  note = "Transported band from Drake et al. NBER w35955 abstract"))
  reverse <- tryCatch({
    funded_eval <- function(S, F, prm, sched, phi) {
      e <- eval_both(S, F, prm, sched, phi)
      e$R <- silver_components(S, F, e)$Rstd
      e
    }
    prm$silver_load <- FALSE
    funded <- solve_premiums(bc$S, bc$F, prm, bc$sched_base, bc$R0, verbose = FALSE, eval_fun = funded_eval)
    rev <- market(bc$S, bc$F, funded)
    rev_mkt <- market_metric(bc2, "marketplace", b, rev,
                              note = "Direct-CSR-financing reverse diagnostic; relative to loaded arm")
    rev_mkt[, metric := "reverse_marketplace"]
    rbind(metric(bc2, "reverse_gross_silver_premium", loaded$factors[["S"]], funded$phi,
                 100 * (funded$phi / loaded$factors[["S"]] - 1), note = "Direct-CSR-financing reverse diagnostic"),
          rev_mkt)
  }, error = function(e) metric(bc2, "reverse_diagnostic", status = "diagnostic_error", units = "", note = conditionMessage(e)))
  list(metrics = rbind(graded, reverse), a = a, b = b)
}

# ---- Stages ----------------------------------------------------------------------------------
t_start <- proc.time()[["elapsed"]]
elapsed_min <- function() round((proc.time()[["elapsed"]] - t_start) / 60, 1)

if (stage %in% c("smoke", "b1")) {
  # Feasibility part: inputs, calibration on the 2025 file (enhanced base schedule), and for b1 the premium solve.
  feas <- tryCatch({
    prm <- settings_2025()
    people <- readRDS(files_2025[["person"]])
    check_pov_guideline(people, prm, 15060)   # 2024 HHS guideline, size 1
    bc <- calibrate_baseline(people, prm, schedules$enhanced)
    after <- NULL
    if (stage == "b1")
      after <- solve_premiums(bc$S, bc$F, prm, schedules$current_law_2026, bc$R0,
                              verbose = FALSE, base = bc$base_eval, b0 = bc$b0)
    list(bc = bc, after = after)
  }, error = as_infeasible)
  bc <- feas$bc; after <- feas$after
  write_status("FEASIBLE", sprintf("%.1f min", elapsed_min()))
  message("FEASIBLE after ", elapsed_min(), " min")

  if (stage == "smoke") {
    # Non-fatal checks that the copied market() and the person-level builder run on the archive's objects.
    a <- tryCatch(market(bc$S, bc$F, bc$base_eval), error = function(e) { message("market() error: ", conditionMessage(e)); NULL })
    pl <- tryCatch(person_level(bc, bc$base_eval, bc$base_eval), error = function(e) { message("person_level() error: ", conditionMessage(e)); NULL })
    if (!is.null(a) && !is.null(pl))
      message(sprintf("person-level baseline Marketplace %.4fM vs market() %.4fM", sum(pl$mkt_base) / 1e6, a[["marketplace"]]))
    print(a)
    if (!is.null(a)) fwrite(universe_table(bc, a, a, 20.80), file.path(out, "universes.csv"))
    try(fwrite(data.table(step = names(bc$timing_s), seconds = unlist(bc$timing_s)), file.path(out, "timing.csv")), silent = TRUE)
    write_status("COMPLETE", sprintf("smoke: calibration feasible, %.1f min", elapsed_min()))
    quit(save = "no", status = 0L)
  }

  # b1: metrics. An error here is a driver or interface error, not the feasibility rule: stop and say so.
  res <- tryCatch({
    m <- expiration_metrics(bc, after, graded = TRUE)
    fwrite(m$metrics, file.path(out, "backcast_1.csv"))
    fwrite(universe_table(bc, m$a, m$b, 20.80), file.path(out, "universes.csv"))
    fwrite(first_stage(bc, bc$base_eval, after), file.path(out, "first_stage.csv"))
    pl <- person_level(bc, bc$base_eval, after)
    fwrite(pl[, .(pid, source)], file.path(out, "modeled_ids.csv"), scipen = 100)
    fwrite(pl, file.path(out, "person_level_b1.csv"), scipen = 100)
    stopifnot(abs(sum(pl$mkt_base) / 1e6 - m$a[["marketplace"]]) < 1e-6,
              abs(sum(pl$mkt_scen) / 1e6 - m$b[["marketplace"]]) < 1e-6)
    print(m$metrics)
    "ok"
  }, error = function(e) { write_status("METRICS_ERROR", conditionMessage(e)); message("METRICS_ERROR: ", conditionMessage(e)); quit(save = "no", status = 1L) })
  write_status("COMPLETE", sprintf("b1 done, %.1f min", elapsed_min()))
}

if (stage == "b2") {
  # Any error on this file (calibration or the silver solve) is INFEASIBLE_UNMODIFIED; no substitute file.
  feas <- tryCatch({
    prm <- settings_2026()
    people <- readRDS(file_2026)
    try(print(check_pov_guideline(people, prm, 15650)), silent = TRUE)   # informational: the 2026 file uses the 2025 guideline
    bc <- calibrate_baseline(people, prm, schedules$current_law_2026)
    list(bc = bc, two = silver_loading(bc))
  }, error = as_infeasible)
  write_status("FEASIBLE", sprintf("%.1f min", elapsed_min()))
  fwrite(feas$two$metrics, file.path(out, "backcast_2.csv"))
  fwrite(universe_table(feas$bc, feas$two$a, feas$two$b), file.path(out, "universes.csv"))
  print(feas$two$metrics)
  write_status("COMPLETE", sprintf("b2 done, %.1f min", elapsed_min()))
}

if (stage == "fallback") {
  # v0.1.10 side of the pre-declared fallback diagnostic: the 2026 v6_areas file, enhanced against the
  # statutory schedule (baseline calibrated at the enhanced schedule, scenario solved at current_law_2026,
  # the B1 direction), offers fixed, no D80 grade. State medians, since v0.1.10 cannot read rating areas.
  feas <- tryCatch({
    prm <- settings_2026()
    people <- readRDS(file_2026)
    try(print(check_pov_guideline(people, prm, 15650)), silent = TRUE)
    bc <- calibrate_baseline(people, prm, schedules$enhanced)
    after <- solve_premiums(bc$S, bc$F, prm, schedules$current_law_2026, bc$R0,
                            verbose = FALSE, base = bc$base_eval, b0 = bc$b0)
    list(bc = bc, after = after)
  }, error = as_infeasible)
  bc <- feas$bc; after <- feas$after
  m <- expiration_metrics(bc, after, graded = FALSE)
  fwrite(m$metrics, file.path(out, "fallback_metrics.csv"))
  fwrite(universe_table(bc, m$a, m$b), file.path(out, "universes.csv"))
  fwrite(first_stage(bc, bc$base_eval, after), file.path(out, "first_stage.csv"))
  print(m$metrics)
  write_status("COMPLETE", sprintf("fallback done, %.1f min", elapsed_min()))
}
