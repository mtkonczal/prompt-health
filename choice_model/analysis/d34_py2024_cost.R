# Run from the repository root, with one thread-pinned R process.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/d34_py2024_cost.R
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L || (length(args) && !grepl("^--out-dir=.+", args))) {
  stop("Usage: Rscript choice_model/analysis/d34_py2024_cost.R [--out-dir=PATH]")
}
out_dir <- if (length(args)) sub("^--out-dir=", "", args) else "results/aca_ptc_reconciliation/py2024_cost"
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
cms_path <- file.path("references/cms_effectuated/data_cms_gov",
                     "Health_Insurance_Exchanges_Annual_Effectuated_Enrollment_Data_asof_20260421.csv")
kff_path <- file.path("references/kff_marketplace_premiums",
                     "kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv")
account_path <- "choice_model/analysis/aca_ptc_accounting.R"
model_files <- sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))
stopifnot(length(model_files) > 0L, all(file.exists(c(base_path, cms_path, kff_path, account_path))))
pinned_md5 <- c("4a78cb4d15cf3dc6435104f9e494b1a1", "7a63ab3ab06e6205e4e0f13d8e777e3a")
if (!identical(unname(tools::md5sum(c(cms_path, kff_path))), pinned_md5)) {
  stop("CMS or KFF input does not match its registered edition.")
}
for (path in model_files) source(path)
source(account_path)

check <- function(metric, actual, expected, tolerance = 1e-6) {
  stopifnot(length(metric) == length(actual), length(actual) == length(expected))
  failed <- !is.finite(actual) | !is.finite(expected) | abs(actual - expected) > tolerance
  if (any(failed)) {
    stop(paste(sprintf("%s (actual %.12g, expected %.12g, tolerance %g)",
                       metric[failed], actual[failed], expected[failed], tolerance), collapse = "\n"), call. = FALSE)
  }
  data.table(metric, actual = unname(actual), expected = unname(expected), tolerance)
}

guard_model <- function(expr) {
  withCallingHandlers(expr, warning = function(w) {
    if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) {
      stop(conditionMessage(w), call. = FALSE)
    }
  })
}

fips <- p3_state_fips()
geographies <- data.table(state = names(fips), GESTFIPS = unname(fips))
names_by_abbr <- setNames(c(state.name, "District of Columbia"), c(state.abb, "DC"))
geographies[, location := unname(names_by_abbr[state])]

cms <- fread(cms_path)[Year == 2024 & (State %chin% names(fips) | (State == "Total" & Platform == "All")),
                      .(state = State, platform = Platform, cms_mkt = Effectuated_Enr,
                        cms_recipients = APTC_Enr, cms_monthly_recip = Avg_APTC)]
stopifnot(nrow(cms) == 52L, setequal(cms$state, c("Total", geographies$state)),
          all(cms$cms_mkt > 0), all(cms$cms_recipients > 0 & cms$cms_recipients <= cms$cms_mkt),
          all(cms$cms_monthly_recip > 0))
cms[, `:=`(cms_member_months = 12 * cms_mkt,
           cms_recipient_months = 12 * cms_recipients,
           cms_monthly_all = cms_monthly_recip * cms_recipients / cms_mkt,
           cms_annual_B = 12 * cms_recipients * cms_monthly_recip / 1e9,
           cms_recipient_share = cms_recipients / cms_mkt)]
cms_national <- cms[state == "Total"]
checks <- list(check(c("CMS all enrollees", "CMS APTC recipients", "CMS average APTC"),
                     unlist(cms_national[, .(cms_mkt, cms_recipients, cms_monthly_recip)]),
                     c(20968847, 19531827, 527.64)))

kff <- fread(kff_path, select = c("timeframe", "location", "Average Benchmark Premium"))[
  timeframe %in% c(2024, 2026), .(timeframe, location, premium = get("Average Benchmark Premium"))]
stopifnot(nrow(kff) == 104L, !anyDuplicated(kff[, .(timeframe, location)]),
          setequal(kff$location, c("United States", geographies$location)), all(kff$premium > 0))
prices <- dcast(kff, location ~ timeframe, value.var = "premium")
setnames(prices, c("2024", "2026"), c("kff_2024", "kff_2026"))
us_prices <- prices[location == "United States"]
checks[[2L]] <- check(c("KFF US PY2024 price", "KFF US PY2026 price"),
                      unlist(us_prices[, .(kff_2024, kff_2026)]), c(477, 625))
uniform_scale <- us_prices$kff_2024 / us_prices$kff_2026
prices <- merge(geographies, prices, by = "location")

# Match the state's imputed age-40 benchmark. The same multiplier applies to
# direct singleton premiums and to all family, split and other nongroup prices.
p <- readRDS(cm_base_file(file = base_path))
benchmark_data <- p[, .(A_AGE, tax_unit_size, pe_slcsp_tu, wgt, GESTFIPS, tu_id)]
model_prices <- person_benchmark(benchmark_data)[, .(GESTFIPS, model_2026_age40 = base21 * aca_age_curve(40) / 12)]
rm(benchmark_data)
prices <- merge(prices, model_prices, by = "GESTFIPS")
stopifnot(nrow(prices) == 51L, all(is.finite(prices$model_2026_age40) & prices$model_2026_age40 > 0))
prices[, state_anchor_scale := kff_2024 / model_2026_age40]

fixed_offer_response <- function(base, sched) {
  h <- base$holders
  holder_wtp <- function(schedule) {
    w <- eo_wtp(base$S, base$F, base$V0, base$prm, schedule, base$factors_base)
    out <- numeric(nrow(h))
    for (src in names(w)) {
      i <- which(h$src == src)
      out[i] <- w[[src]][h$row[i]]
    }
    out
  }
  dW <- holder_wtp(sched) - holder_wtp(base$sched_base)
  hd <- eo_drop_probs(h, dW, base$prm$offer_kappa)
  list(vectors = eo_drop_vectors(hd, base$S, base$F), offers_lost_m = sum(hd$wgt * hd$d) / 1e6)
}

stock_by_state <- function(S, F, V0, prm, sched, factors, dv) {
  # The legacy proxy treats every market member on a positive-credit plan as a
  # recipient. For the narrower proxy, count only the plan's eligible members.
  aggregate_alts <- function(unit, p, credit, all_weight, eligible_weight, unit_weight, state) {
    positive <- p * (credit > 0)
    data.table(GESTFIPS = state, unit,
               mkt = rowSums(p * all_weight),
               recipients_legacy = rowSums(positive * all_weight),
               recipients = rowSums(positive * eligible_weight),
               annual_B = unit_weight * rowSums(p * credit) / 1e9)[
                 , lapply(.SD, sum), by = .(GESTFIPS, unit)]
  }
  singles <- function(d, dropped, weight) {
    ev <- eo_s_eval(S, d, prm, sched, factors, dropped, need_L = FALSE)
    a <- aca_ptc_alternatives(ev, "single", sched, factors)
    aggregate_alts("single", a$prob * weight, a$credit, d$wgt, d$wgt, d$wgt, d$GESTFIPS)
  }
  result <- list(singles(S$d, FALSE, 1 - dv$ds))
  if (any(dv$ds > 0)) result[[2L]] <- singles(V0$d0, TRUE, dv$ds)

  states <- list(list(fam = F$fam, lost = character(), weight = (1 - dv$d1) * (1 - dv$d2)),
                 list(fam = V0$f01, lost = "1", weight = dv$d1 * (1 - dv$d2)),
                 list(fam = V0$f10, lost = "2", weight = (1 - dv$d1) * dv$d2),
                 list(fam = V0$f00, lost = c("1", "2"), weight = dv$d1 * dv$d2))
  earlier_members <- F$fam$mem
  mem_cols <- c("h", "on_plan", "is_o1", "is_o2", "rate_w", "ptc_barred", "wgt")
  for (st in states) {
    if (!any(st$weight > 0)) next
    h <- st$fam$hiu
    members <- earlier_members[, ..mem_cols]
    if (length(st$lost)) fm_ptc_eligibility(copy(h), members, prm)
    else members[, ptc_elig_m := earlier_members$ptc_elig_m]
    eligible <- members$wgt * members$ptc_elig_m
    eligible_by_coverage <- rowsum(cbind(eligible, eligible * !members$is_o1, eligible * !members$is_o2),
                                  members$h, reorder = TRUE)
    ev <- eo_f_eval(F, st$fam, prm, sched, factors, st$lost, need_L = FALSE)
    a <- aca_ptc_alternatives(ev, "family", sched, factors, h)
    all_weight <- F$tc$W$MKT[, colnames(a$prob), drop = FALSE]
    eligible_weight <- eligible_by_coverage[, rep(1:3, each = 3), drop = FALSE]
    stopifnot(all(eligible_weight <= all_weight + 1e-8))
    result[[length(result) + 1L]] <- aggregate_alts("family", a$prob * st$weight, a$credit,
                                                  all_weight, eligible_weight, h$W / h$n_mod, h$GESTFIPS)
  }
  rbindlist(result)[, lapply(.SD, sum), by = .(GESTFIPS, unit)]
}

summarize_arm <- function(name, base, sched, score = NULL) {
  S <- base$S
  F <- base$F
  V0 <- base$V0
  prm <- base$prm
  if (is.null(score)) {
    factors <- base$factors_base
    response <- fixed_offer_response(base, sched)
    dv <- response$vectors
    offers_lost <- response$offers_lost_m
    e <- eval_both_offers(S, F, prm, sched, factors, V0, dv)
    ptc <- proj_ptc_full(S, F, prm, V0, sched, factors, dv)
  } else {
    factors <- score$premiums$factors_scen
    offers_lost <- score$offers$offers_lost_m
    dv <- score$offers$drop_vectors
    e <- score$eval
    ptc <- list(B = score$ptc$full$scen_B, singles_B = score$ptc$full$singles_B,
                families_B = score$ptc$full$families_B)
  }
  stopifnot(is.null(F$k))
  by_unit <- stock_by_state(S, F, V0, prm, sched, factors, dv)
  native_mkt_m <- sum(S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG")])) / 1e6 +
    sum(p2_family_groups(F, e$fP, e$fk)$esi_priority[, "MKT"])
  checks <- check(c("gross credits B", "single credits B", "family credits B", "marketplace people M"),
                  c(sum(by_unit$annual_B), by_unit[unit == "single", sum(annual_B)],
                    by_unit[unit == "family", sum(annual_B)], sum(by_unit$mkt) / 1e6),
                  c(ptc$B, ptc$singles_B, ptc$families_B, native_mkt_m))
  state_totals <- by_unit[, .(mkt = sum(mkt), recipients = sum(recipients),
                             recipients_legacy = sum(recipients_legacy), annual_B = sum(annual_B)), by = GESTFIPS]
  stopifnot(all(state_totals$recipients > 0), all(state_totals$recipients <= state_totals$recipients_legacy + 1e-8),
            all(state_totals$recipients_legacy <= state_totals$mkt + 1e-8),
            setequal(state_totals$GESTFIPS, geographies$GESTFIPS))
  national <- state_totals[, lapply(.SD, sum), .SDcols = setdiff(names(state_totals), "GESTFIPS")]
  national[, state := "Total"]
  state_totals <- merge(state_totals, geographies[, .(GESTFIPS, state)], by = "GESTFIPS")
  counts <- rbind(state_totals[, setdiff(names(state_totals), "GESTFIPS"), with = FALSE],
                  national, use.names = TRUE)
  counts[, arm := name]
  list(counts = counts, checks = checks[, arm := name],
       diagnostics = data.table(arm = name, R0 = base$R0, reform_claim_to_premium = e$R,
                                bronze_factor = factors[["B"]], silver_factor = factors[["S"]],
                                gold_factor = factors[["G"]], offers_lost_m = offers_lost,
                                baseline_ptc_B = base$base_ptc_full$B, enhanced_ptc_B = ptc$B))
}

params <- cm_params("d72")
schedules <- applicable_pct_schedules()
sched <- schedules$enhanced
cat("Calibrating d72 with 2026 prices\n")
base <- guard_model(calibrate_baseline(p, params, schedules$current_law_2026))
cat("Scoring standard 2026 enhanced credits\n")
score <- guard_model(score_policy(base, list(label = "py2024_cost_reference", sched_scen = sched,
                                            offers = list(mode = "perm")), include = c("eval")))
checks[[3L]] <- check(c("d72 enhanced gross B", "d72 enhancement difference B"),
                      c(score$ptc$full$scen_B, score$ptc$full$change_B),
                      c(150.662859476251, 48.5505051706376))
arms <- list(summarize_arm("2026_standard", base, sched, score))
legacy <- arms[[1L]]$counts[state == "Total"]
checks[[4L]] <- check("d72 enhanced legacy monthly mean credit",
                      legacy$annual_B * 1e9 / (12 * legacy$recipients_legacy), 652.006314666112)
rm(score)
cat("Scoring the 2026 fixed-price control\n")
arms[[2L]] <- guard_model(summarize_arm("2026_fixed", base, sched))
rm(base, p)
invisible(gc())

cat("Calibrating and scoring the 2024 state-anchored fixed prices\n")
p <- readRDS(cm_base_file(file = base_path))
p[prices, on = "GESTFIPS", pe_slcsp_tu := pe_slcsp_tu * i.state_anchor_scale]
base <- guard_model(calibrate_baseline(p, params, schedules$current_law_2026))
anchor_check <- merge(prices, unique(base$F$fam$hiu[, .(GESTFIPS, base21)]), by = "GESTFIPS",
                      all.x = TRUE)
stopifnot(nrow(anchor_check) == 51L)
checks[[5L]] <- check(paste("PY2024 age-40 benchmark", anchor_check$state),
                      anchor_check$base21 * aca_age_curve(40) / 12, anchor_check$kff_2024)
arms[[3L]] <- guard_model(summarize_arm("2024_state_anchor", base, sched))
rm(base, p)
invisible(gc())

cat("Calibrating and scoring the 2024 uniform price-change sensitivity\n")
p <- readRDS(cm_base_file(file = base_path))
base <- guard_model(calibrate_baseline(p, cm_params("d72", prem_scale = uniform_scale), schedules$current_law_2026))
arms[[4L]] <- guard_model(summarize_arm("2024_national_change", base, sched))
rm(base, p)

comparison <- merge(rbindlist(lapply(arms, "[[", "counts")), cms, by = "state", all.x = TRUE)
comparison[, `:=`(member_months = 12 * mkt, recipient_months = 12 * recipients,
                  recipient_months_legacy = 12 * recipients_legacy, recipient_share = recipients / mkt,
                  recipient_share_legacy = recipients_legacy / mkt,
                  monthly_all = annual_B * 1e9 / (12 * mkt),
                  monthly_recip = annual_B * 1e9 / (12 * recipients),
                  monthly_recip_legacy = annual_B * 1e9 / (12 * recipients_legacy))]
comparison[, `:=`(recipient_ratio = recipient_months / cms_recipient_months,
                  monthly_recip_ratio = monthly_recip / cms_monthly_recip,
                  gross_ratio = annual_B / cms_annual_B,
                  gross_gap_B = annual_B - cms_annual_B,
                  exposure_gap_B = (recipient_months - cms_recipient_months) *
                    (monthly_recip + cms_monthly_recip) / 2e9,
                  monthly_credit_gap_B = (monthly_recip - cms_monthly_recip) *
                    (recipient_months + cms_recipient_months) / 2e9)]
checks[[6L]] <- check("exposure and monthly credit reproduce gross gap B",
                      max(abs(comparison$gross_gap_B - comparison$exposure_gap_B -
                              comparison$monthly_credit_gap_B)), 0)
national <- comparison[state == "Total"]
national[, gap_closed_share := 1 - gross_gap_B / gross_gap_B[arm == "2026_standard"]]
national[, change_vs_2026_fixed_B := annual_B - annual_B[arm == "2026_fixed"]]
cms_state_sum <- cms[state != "Total", .(cms_member_months = sum(cms_member_months),
                                         cms_recipient_months = sum(cms_recipient_months),
                                         cms_annual_B = sum(cms_annual_B))]
state_sum_difference <- data.table(metric = names(cms_state_sum),
                                   state_sum_minus_published_national = unlist(cms_state_sum) -
                                     unlist(cms_national[, names(cms_state_sum), with = FALSE]))

diagnostics <- rbindlist(lapply(arms, "[[", "diagnostics"))
prices[, `:=`(model_2026_fixed = model_2026_age40,
              model_2026_standard = model_2026_age40 * diagnostics[arm == "2026_standard", silver_factor],
              model_2024_national_change = model_2026_age40 * uniform_scale,
              model_2024_state_anchor = model_2026_age40 * state_anchor_scale)]
inputs <- c(base_path, cms_path, kff_path, account_path, model_files)
manifest <- data.table(file = inputs, md5 = unname(tools::md5sum(inputs)))
tables <- list(national = national, states = comparison[state != "Total"], prices = prices,
               diagnostics = diagnostics, cms_state_sum_difference = state_sum_difference,
               checks = rbindlist(c(checks, lapply(arms, "[[", "checks")), fill = TRUE),
               manifest = manifest)

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
for (table in names(tables)) fwrite(tables[[table]], file.path(out_dir, paste0(table, ".csv")))
print(national[, .(arm, recipients, recipients_legacy, monthly_recip, monthly_recip_legacy,
                   annual_B, gross_gap_B, gap_closed_share)])
