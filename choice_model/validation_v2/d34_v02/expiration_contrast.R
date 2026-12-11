# PORTED COPY for D34 wave 1 on v0.2. Source: choice_model/analysis/expiration_contrast.R at git tag archive/v0.1.10-d72 (commit 6aee801).
# Registered in docs/research/preregistrations/validation_scorecard_d34_wave1_decisions.md. Every changed line carries a "# PORT:" comment; all else is verbatim.
# =============================================================================
# expiration_contrast.R
# D34 expiration contrast, PY2025 -> PY2026 (enhanced credits expired after 2025).
# Protocol: docs/research/decisions/aca_expiration_contrast_decisions.md (cc155b2);
# expectations: docs/research/preregistrations/aca_expiration_contrast_expectations.md.
#
# Model side: proportional decline from the enhanced (scen) to the current-law (base)
# CY2026 on-exchange under-65 stock, from the existing trace unit file
# (choice_model/output/trace_aca_ptc_terms_units.rds); no new scenario. By PUF FPL band
# (projected income, PUF intervals) and own-age band; all people and positive-credit people.
#
# CMS side: recomputed from scratch from the PY2025 and PY2026 state-level OEP PUF zips in
# references/cms_oep_puf/, whose md5 must match references/MANIFEST.md; the CSV is read
# from inside the verified zip. 50 states + DC, all platforms. choice_model/output/
# oep_2025_2026_change.csv is NOT used.
#
# Endpoints (decline d = 1 - after/before; R = model decline / observed decline):
#   E1, 400%+ (FPL_400_500 + FPL_GT500). Model: all-people 400%+ decline.
#     Observed ends: reported-band decline (upper end, all exits real) and the decline net of
#     the full FPL_OTHR increase, max(OTHR26 - OTHR25, 0) added back to 2026 400%+ (lower end).
#     65+ widening at each end: 400%+ as published, or with Age_GE65 removed wholly from the
#     400%+ bands in both years (65+ cannot be located within FPL bands).
#     Pairing (a) = lower (OTHR-net) end, widened for 65+; pairing (b) = reported end, widened.
#     Addendum d54c592: the E1 VERDICT uses the full R1 interval across pairings (a) and (b) (row
#     governs = TRUE); pairing (a), 65+ as published, is the preferred point estimate (R_point).
#     The (a)-only and (b)-only rows are descriptive (governs = FALSE).
#   E2, total selections. Model: total decline. Observed: decline of Cnsmr; 65+ bound: Cnsmr and
#     Cnsmr - Age_GE65 (under 65, exact), interval across the two.
# Degenerate: an observed decline <= 2% at an end makes R undefined there; that end counts as fail
#   high (R set to +Inf, not reported as a number).
# Missing cells: a state with NR/missing in any column an endpoint uses, in either year, is dropped
#   from both years for that endpoint; dropped states and the share of selections dropped are
#   reported; > 5% dropped makes the endpoint inconclusive.
# Band [1, k], k = 3 (primary) and k = 2 (sensitivity). Pass: R interval inside [1, k]; fail high:
#   wholly above k; fail low: wholly below 1; else inconclusive.
#
# Secondary (descriptive): band and age-share changes; model positive-credit declines; effectuated
# Feb 2025 vs Feb 2026 national totals (data.cms.gov monthly file) as a non-payment bound.
#
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/expiration_contrast.R \
#   [--out-dir=results/aca_ptc_reconciliation/expiration_contrast]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
hit <- grep("^--out-dir=", args, value = TRUE)
out_dir <- if (length(hit)) sub("^--out-dir=", "", hit[1]) else "choice_model/output/d34_v02/expiration"   # PORT: default output folder (was results/aca_ptc_reconciliation/expiration_contrast)
# PORT: model input. Primary = v0.2 2026-base person table (base = current law, scen = enhanced). Sensitivity (--sens-2025-base, no verdict) =
# the 2025-base Backcast 1 person file, whose columns are labeled the other way round: mkt_base = enhanced (observed 2025), mkt_scen = current law.
SENS <- "--sens-2025-base" %in% args   # PORT
units_rds <- if (SENS) "choice_model/output/tier2-locked-personlevel-20261211/person_level_b1.csv" else "choice_model/output/d34_v02/person_level_2026.csv"   # PORT: name kept because the manifest block below reads it
K_PRIMARY <- 3; K_SENS <- 2; DEGEN <- 0.02; DROP_MAX <- 0.05
STATES <- c(state.abb, "DC")
stopifnot(length(STATES) == 51L)

bands <- c("FPL_LT100", "FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400", "FPL_400_500", "FPL_GT500")
hiset <- c("FPL_400_500", "FPL_GT500")
ages <- c("Age_0_17", "Age_18_25", "Age_26_34", "Age_35_44", "Age_45_54", "Age_55_64", "Age_GE65")
decline <- function(before, after) 1 - after / before

# ---- 1. Model side ----------------------------------------------------------------
# PORT: section 1 reads the person table instead of the v0.1.10 trace. Positive-credit columns are dropped (no v0.2 source; registered).
# The hard-coded v0.1.10 total guards are replaced by a check against market() (06_d34_person_level_2026.R, market_totals.csv).
puf_fpl <- function(f) fcase(is.na(f), "FPL_OTHR", f < 100, "FPL_LT100", f <= 150, "FPL_100_150", f <= 200, "FPL_150_200",
                             f <= 250, "FPL_200_250", f <= 300, "FPL_250_300", f <= 400, "FPL_300_400", f <= 500, "FPL_400_500",
                             default = "FPL_GT500")
puf_age <- function(a) fcase(a <= 17, "Age_0_17", a <= 25, "Age_18_25", a <= 34, "Age_26_34", a <= 44, "Age_35_44",
                             a <= 54, "Age_45_54", default = "Age_55_64")
pl <- fread(units_rds)   # PORT
if (SENS) {   # PORT: map the 2025-base file to base = current law (after), scen = enhanced (before); no age column in this file
  stopifnot(all(c("fpl_proj", "mkt_base", "mkt_scen") %in% names(pl)))
  pl <- pl[, .(fpl_proj, mkt_base_cl = mkt_scen, mkt_scen_enh = mkt_base)]
  setnames(pl, c("mkt_base_cl", "mkt_scen_enh"), c("mkt_base", "mkt_scen"))
} else stopifnot(all(c("age", "fpl_proj", "mkt_base", "mkt_scen") %in% names(pl)))   # PORT
pl[, puf_fpl := puf_fpl(fpl_proj)]
long <- rbindlist(lapply(c("base", "scen"), function(sd) pl[get(paste0("mkt_", sd)) > 0, .(people = get(paste0("mkt_", sd)), puf_fpl, side = sd)]))   # PORT
long[, grp := fifelse(puf_fpl %in% hiset, "GE400", puf_fpl)]
mfpl <- rbind(long[, .(people = sum(people)), keyby = .(side, band = grp)],
              long[, .(band = "TOTAL", people = sum(people)), keyby = side])
mfpl <- dcast(mfpl, band ~ side, value.var = "people")   # PORT: people only
setnames(mfpl, c("base", "scen"), c("people_base", "people_scen"))   # PORT
mfpl[, decline_all := decline(people_scen, people_base)]   # PORT
if (!SENS) {   # PORT
  mem <- rbindlist(lapply(c("base", "scen"), function(sd) pl[get(paste0("mkt_", sd)) > 0, .(people = get(paste0("mkt_", sd)), age_band = puf_age(age), side = sd)]))   # PORT
  mage <- dcast(mem[, .(people = sum(people)), keyby = .(side, age_band)], age_band ~ side, value.var = "people")   # PORT
  setnames(mage, c("base", "scen"), c("people_base", "people_scen"))   # PORT
  mage[, decline_all := decline(people_scen, people_base)]   # PORT
}
m_ge400 <- mfpl[band == "GE400", decline_all]
m_total <- mfpl[band == "TOTAL", decline_all]
# PORT: replaces the v0.1.10 hard-coded guards. The person-table totals must equal market() (relative 1e-9); in the sensitivity the
# 2025-base total must equal Backcast 1's person-level assertion value (market() of that run, backcast_1.csv "marketplace" baseline column).
mt <- if (!SENS) fread("choice_model/output/d34_v02/market_totals.csv") else NULL
if (!SENS) {
  stopifnot(abs(mfpl[band == "TOTAL", people_base] / 1e6 / mt[arm == "base_current_law", marketplace] - 1) < 1e-9,
            abs(mfpl[band == "TOTAL", people_scen] / 1e6 / mt[arm == "scen_enhanced", marketplace] - 1) < 1e-9,
            abs(mfpl[band == "GE400", people_scen] / 1e6 / mt[arm == "scen_enhanced", marketplace_gt400] - 1) < 1e-9,
            abs(mfpl[band == "GE400", people_base] / 1e6 / mt[arm == "base_current_law", marketplace_gt400] - 1) < 1e-9)
} else {
  b1 <- fread("choice_model/output/tier2-locked-personlevel-20261211/backcast_1.csv")
  stopifnot(abs(mfpl[band == "TOTAL", people_scen] / 1e6 / b1[metric == "marketplace", baseline] - 1) < 1e-9,
            abs(mfpl[band == "GE400", people_scen] / 1e6 / b1[metric == "marketplace_gt400", baseline] - 1) < 1e-9)
}

# ---- 2. CMS side: verified inputs ----------------------------------------------------
manifest <- readLines("references/MANIFEST.md", warn = FALSE)
manifest_md5 <- function(rel) {
  ln <- grep(paste0("`", rel, "`"), manifest, fixed = TRUE, value = TRUE)
  if (length(ln) < 1L) stop("No MANIFEST.md entry for ", rel, call. = FALSE)
  m <- unique(regmatches(ln, regexpr("[0-9a-f]{32}", ln)))
  if (length(m) != 1L) stop("Ambiguous MANIFEST.md md5 for ", rel, call. = FALSE)
  m
}
num <- function(v) {
  v <- trimws(gsub("[\",$ ]", "", as.character(v)))
  miss <- is.na(v) | v %in% c("NR", "N/A", "NA", "*", "")
  pct <- grepl("%$", v)
  out <- suppressWarnings(as.numeric(sub("%$", "", v)))
  out[pct] <- NA_real_                                   # state-level columns are counts; a percent string is treated as missing
  out[miss] <- NA_real_
  out
}
read_state_level <- function(y) {
  rel <- sprintf("cms_oep_puf/%d/%d-oep-state-level-public-use-file.zip", y, y)
  zf <- file.path("references", rel)
  got <- unname(tools::md5sum(zf)); want <- manifest_md5(rel)
  if (!identical(got, want)) stop(sprintf("md5 mismatch for %s: %s vs MANIFEST %s", zf, got, want), call. = FALSE)
  lst <- utils::unzip(zf, list = TRUE)$Name
  csv <- grep("State-Level Public Use File\\.csv$", lst, value = TRUE)
  if (length(csv) != 1L) stop("Expected one state-level CSV in ", zf, call. = FALSE)
  td <- tempfile("puf"); dir.create(td); on.exit(unlink(td, recursive = TRUE))
  utils::unzip(zf, files = csv, exdir = td)
  f <- file.path(td, csv)
  hl <- grep("State_Abrvtn", readLines(f, n = 10, warn = FALSE))[1]
  x <- fread(f, skip = hl - 1L, colClasses = "character", header = TRUE, encoding = "UTF-8")
  setnames(x, 1, "State_Abrvtn")
  x[, `:=`(State_Abrvtn = trimws(State_Abrvtn), Pltfrm = trimws(Pltfrm))]
  x <- x[State_Abrvtn %in% STATES & Pltfrm %in% c("HC.gov", "SBM", "SBE")]
  if (anyDuplicated(x$State_Abrvtn)) stop(sprintf("PY%d: duplicate state rows.", y), call. = FALSE)
  if (!setequal(x$State_Abrvtn, STATES)) stop(sprintf("PY%d: states missing: %s", y, paste(setdiff(STATES, x$State_Abrvtn), collapse = ",")), call. = FALSE)
  cols <- c("Cnsmr", bands, "FPL_OTHR", ages)
  stopifnot(all(cols %in% names(x)))
  out <- x[, c("State_Abrvtn", "Pltfrm", cols), with = FALSE]
  for (c in cols) set(out, j = c, value = num(out[[c]]))
  list(data = out, md5 = got, zip = zf, csv = csv)
}
p25 <- read_state_level(2025L); p26 <- read_state_level(2026L)
d <- merge(p25$data, p26$data, by = "State_Abrvtn", suffixes = c("_25", "_26"))
stopifnot(nrow(d) == 51L)

drop_rule <- function(cols) {
  need <- c(paste0(cols, "_25"), paste0(cols, "_26"))
  bad <- d[, Reduce(`|`, lapply(.SD, is.na)), .SDcols = need]
  dropped <- d$State_Abrvtn[bad]
  share25 <- d[bad, sum(Cnsmr_25, na.rm = TRUE)] / d[, sum(Cnsmr_25, na.rm = TRUE)]
  share26 <- d[bad, sum(Cnsmr_26, na.rm = TRUE)] / d[, sum(Cnsmr_26, na.rm = TRUE)]
  list(keep = !bad, dropped = paste(dropped, collapse = ","), share = max(share25, share26), share25 = share25, share26 = share26)
}
ratio_interval <- function(model_decline, obs_lo, obs_hi) {
  # R = model / observed; an observed end <= DEGEN -> undefined, counts as fail high (+Inf).
  r_at <- function(o) if (o <= DEGEN) Inf else model_decline / o
  r <- c(r_at(obs_lo), r_at(obs_hi))
  c(lo = min(r), hi = max(r))
}
verdict <- function(R, k, too_many_dropped) {
  if (too_many_dropped) return("inconclusive (>5% of selections dropped)")
  if (R[["lo"]] >= 1 && R[["hi"]] <= k) "pass" else if (R[["lo"]] > k) "fail high" else if (R[["hi"]] < 1) "fail low" else "inconclusive"
}
fmt_r <- function(x) ifelse(is.infinite(x), NA_real_, x)

# ---- 3. E1 -----------------------------------------------------------------------------
dr1 <- drop_rule(c(bands, "FPL_OTHR", "Age_GE65"))
e1d <- d[dr1$keep]
H25 <- e1d[, sum(FPL_400_500_25 + FPL_GT500_25)]; H26 <- e1d[, sum(FPL_400_500_26 + FPL_GT500_26)]
O25 <- e1d[, sum(FPL_OTHR_25)]; O26 <- e1d[, sum(FPL_OTHR_26)]
G25 <- e1d[, sum(Age_GE65_25)]; G26 <- e1d[, sum(Age_GE65_26)]
dO <- max(O26 - O25, 0)
# Each end with the 65+ widening (as published, or 65+ removed wholly from the 400%+ bands in both years).
rep_end <- c(asis = decline(H25, H26), no65 = decline(H25 - G25, H26 - G26))
net_end <- c(asis = decline(H25, H26 + dO), no65 = decline(H25 - G25, H26 - G26 + dO))
obs_a <- range(net_end); obs_b <- range(rep_end); obs_full <- range(c(net_end, rep_end))
R1a <- ratio_interval(m_ge400, obs_a[1], obs_a[2]); R1b <- ratio_interval(m_ge400, obs_b[1], obs_b[2]); R1f <- ratio_interval(m_ge400, obs_full[1], obs_full[2])
tm1 <- dr1$share > DROP_MAX

# ---- 4. E2 -----------------------------------------------------------------------------
dr2 <- drop_rule(c("Cnsmr", "Age_GE65"))
e2d <- d[dr2$keep]
T25 <- e2d[, sum(Cnsmr_25)]; T26 <- e2d[, sum(Cnsmr_26)]; G25b <- e2d[, sum(Age_GE65_25)]; G26b <- e2d[, sum(Age_GE65_26)]
e2_end <- c(all_ages = decline(T25, T26), under65 = decline(T25 - G25b, T26 - G26b))
R2 <- ratio_interval(m_total, min(e2_end), max(e2_end))
tm2 <- dr2$share > DROP_MAX

endpoints <- rbindlist(list(
  data.table(endpoint = "E1", pairing = "a (OTHR-net end; descriptive)", governs = FALSE, model_decline = m_ge400, obs_decline_lo = obs_a[1], obs_decline_hi = obs_a[2],
             R_lo = fmt_r(R1a[["lo"]]), R_hi = fmt_r(R1a[["hi"]]), R_hi_undefined = is.infinite(R1a[["hi"]]), R_lo_undefined = is.infinite(R1a[["lo"]]),
             verdict_k3 = verdict(R1a, K_PRIMARY, tm1), verdict_k2_sensitivity = verdict(R1a, K_SENS, tm1),
             dropped_states = dr1$dropped, dropped_share = dr1$share),
  data.table(endpoint = "E1", pairing = "b (reported-band end; descriptive)", governs = FALSE, model_decline = m_ge400, obs_decline_lo = obs_b[1], obs_decline_hi = obs_b[2],
             R_lo = fmt_r(R1b[["lo"]]), R_hi = fmt_r(R1b[["hi"]]), R_hi_undefined = is.infinite(R1b[["hi"]]), R_lo_undefined = is.infinite(R1b[["lo"]]),
             verdict_k3 = verdict(R1b, K_PRIMARY, tm1), verdict_k2_sensitivity = verdict(R1b, K_SENS, tm1),
             dropped_states = dr1$dropped, dropped_share = dr1$share),
  data.table(endpoint = "E1", pairing = "full interval across (a) and (b); governs verdict", governs = TRUE, model_decline = m_ge400, obs_decline_lo = obs_full[1], obs_decline_hi = obs_full[2],
             R_lo = fmt_r(R1f[["lo"]]), R_hi = fmt_r(R1f[["hi"]]), R_hi_undefined = is.infinite(R1f[["hi"]]), R_lo_undefined = is.infinite(R1f[["lo"]]),
             verdict_k3 = verdict(R1f, K_PRIMARY, tm1), verdict_k2_sensitivity = verdict(R1f, K_SENS, tm1),
             dropped_states = dr1$dropped, dropped_share = dr1$share),
  data.table(endpoint = "E2", pairing = "total selections; 65+ bound (all ages / under 65)", governs = TRUE, model_decline = m_total, obs_decline_lo = min(e2_end), obs_decline_hi = max(e2_end),
             R_lo = fmt_r(R2[["lo"]]), R_hi = fmt_r(R2[["hi"]]), R_hi_undefined = is.infinite(R2[["hi"]]), R_lo_undefined = is.infinite(R2[["lo"]]),
             verdict_k3 = verdict(R2, K_PRIMARY, tm2), verdict_k2_sensitivity = verdict(R2, K_SENS, tm2),
             dropped_states = dr2$dropped, dropped_share = dr2$share)))
r_pt <- function(m, o) if (o <= DEGEN) NA_real_ else m / o      # NA = undefined (observed decline <= 2%)
endpoints[, R_point := c(r_pt(m_ge400, net_end[["asis"]]), r_pt(m_ge400, rep_end[["asis"]]), r_pt(m_ge400, net_end[["asis"]]),
                         r_pt(m_total, e2_end[["all_ages"]]))]
e1_detail <- data.table(quantity = c("H25_ge400", "H26_ge400", "OTHR25", "OTHR26", "OTHR_increase_used", "GE65_25", "GE65_26",
                                     "decline_reported_asis", "decline_reported_no65", "decline_othrnet_asis", "decline_othrnet_no65"),
                        value = c(H25, H26, O25, O26, dO, G25, G26, rep_end[["asis"]], rep_end[["no65"]], net_end[["asis"]], net_end[["no65"]]))
e2_detail <- data.table(quantity = c("Cnsmr25", "Cnsmr26", "GE65_25", "GE65_26", "decline_all_ages", "decline_under65"),
                        value = c(T25, T26, G25b, G26b, e2_end[["all_ages"]], e2_end[["under65"]]))

# ---- 5. Secondary (descriptive) --------------------------------------------------------------
drs <- drop_rule(c(bands, "FPL_OTHR", ages, "Cnsmr"))
sd <- d[drs$keep]
cms_band <- rbindlist(lapply(c(bands, "FPL_OTHR"), function(b) data.table(band = b, sel25 = sum(sd[[paste0(b, "_25")]]), sel26 = sum(sd[[paste0(b, "_26")]]))))
cms_band <- rbind(cms_band, data.table(band = "GE400", sel25 = cms_band[band %in% hiset, sum(sel25)], sel26 = cms_band[band %in% hiset, sum(sel26)]))
rep25 <- cms_band[band %in% bands, sum(sel25)]; rep26 <- cms_band[band %in% bands, sum(sel26)]
cms_band[, `:=`(decline = decline(sel25, sel26),
                share_of_reported25 = fifelse(band == "FPL_OTHR", NA_real_, sel25 / rep25), share_of_reported26 = fifelse(band == "FPL_OTHR", NA_real_, sel26 / rep26))]
cms_age <- rbindlist(lapply(ages, function(a) data.table(age_band = a, sel25 = sum(sd[[paste0(a, "_25")]]), sel26 = sum(sd[[paste0(a, "_26")]]))))
cms_age[, `:=`(decline = decline(sel25, sel26), share25 = sel25 / sum(sel25), share26 = sel26 / sum(sel26))]
secondary_meta <- data.table(item = c("secondary_dropped_states", "secondary_dropped_share"), value = c(drs$dropped, sprintf("%.6f", drs$share)))

eff <- NULL
ef_path <- Sys.glob("references/cms_effectuated/data_cms_gov/Health_Insurance_Exchanges_Monthly_Effectuated_Enrollment_Data_asof_*.csv")[1]
if (!is.na(ef_path)) {
  ef_rel <- sub("^references/", "", ef_path)
  if (identical(unname(tools::md5sum(ef_path)), manifest_md5(ef_rel))) {
    ef <- fread(ef_path)
    pick <- function(y) {
      r <- ef[Year == y & Month %in% c(2, "2", "February", "Feb") & Platform == "All"]
      if (nrow(r) == 0L) return(NA_real_)
      if (any(r$State %in% c("All", "Total"))) r[State %in% c("All", "Total"), sum(Effectuated_Enr)] else r[State %in% STATES, sum(Effectuated_Enr)]
    }
    eff <- data.table(item = c("effectuated_feb2025", "effectuated_feb2026", "decline_effectuated_feb"),
                      value = { a <- pick(2025); b <- pick(2026); c(a, b, decline(a, b)) },
                      note = "descriptive non-payment bound; no FPL margin; from data.cms.gov monthly file (md5 checked)")
  }
}

report_notes <- data.table(note = c(
  "E1 verdict: full R1 interval across pairings (a) and (b) (addendum d54c592); R_point = pairing (a), 65+ as published, is the preferred point estimate.",
  "E2 observed decline bounded between all-ages Cnsmr and under-65 (Cnsmr - Age_GE65); the decisions file names 'total selections' and a general 65+ bound.",
  "65+ at E1: 400%+ as published vs 65+ removed wholly from 400%+ in both years; removing 65+ wholly from lower bands leaves the 400%+ count as published.",
  "Missing-cell rule applied per endpoint over the columns that endpoint uses (E1: eight bands, FPL_OTHR, Age_GE65; E2: Cnsmr, Age_GE65)."))

# ---- 6. Write -------------------------------------------------------------------------
if (SENS) endpoints[, c("verdict_k3", "verdict_k2_sensitivity") := "no verdict (sensitivity)"]   # PORT: sensitivity carries no verdict
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
fwrite(endpoints, file.path(out_dir, "endpoints.csv"))
fwrite(e1_detail, file.path(out_dir, "e1_detail.csv"))
fwrite(e2_detail, file.path(out_dir, "e2_detail.csv"))
fwrite(mfpl, file.path(out_dir, "model_by_fpl.csv"))
if (!SENS) fwrite(mage, file.path(out_dir, "model_by_age.csv"))   # PORT: no age in the 2025-base file
fwrite(cms_band, file.path(out_dir, "cms_by_fpl.csv"))
fwrite(cms_age, file.path(out_dir, "cms_by_age.csv"))
fwrite(secondary_meta, file.path(out_dir, "secondary_meta.csv"))
if (!is.null(eff)) fwrite(eff, file.path(out_dir, "effectuated_descriptive.csv"))
fwrite(report_notes, file.path(out_dir, "report_notes.csv"))
fwrite(data.table(file = c(units_rds, p25$zip, p26$zip), md5 = c(unname(tools::md5sum(units_rds)), p25$md5, p26$md5),
                  inner_csv = c(NA, p25$csv, p26$csv)), file.path(out_dir, "manifest.csv"))
print(endpoints[, .(endpoint, pairing, governs, R_point, model_decline, obs_decline_lo, obs_decline_hi, R_lo, R_hi, verdict_k3, verdict_k2_sensitivity, dropped_share)])
