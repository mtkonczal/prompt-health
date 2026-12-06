# =============================================================================
# meps_55_64_service_shares.R   (Wave 4, Medicare Buy-In at 55; feeds choice_model/R/26_medicare_buyin.R)
# Service-category shares of total spending for MEPS-HC adults aged 55-64, by the model's 16 spending groups g.
#
# Why: the base file gives each person 16 spending states (hs_spend_g, total spending in a typical private plan). Medicare cost sharing
# differs by Part (A inpatient deductible, B 20% coinsurance, D Rx cap, dental/vision uncovered), so the Buy-In OOP engine needs the
# service mix of spending in each state. The mix shifts with spending level (inpatient dominates the top groups), so shares are by g.
#
# Method (no change to the base file or to base_file/R/06_taxes_eligibility.R):
#   1. MEPS-HC 2024 (HC-256) and 2023 (HC-251) full-year consolidated files, read and aligned to NHEA exactly as the base file does
#      (base_file/R/health_spending: read_meps_fyc() + align_meps_year(), BSP method). Aligned service cells keep the base file's scale.
#   2. The BSP "hospital" cell is facility only (inpatient + outpatient + ER facility). It is split into inpatient vs outpatient/ER with
#      each person's raw MEPS event-type payments (IPF vs OPF + ERF, all payers). Physicians in every setting stay in "physician".
#   3. Categories (Medicare mapping):
#        A_inp  = inpatient facility + home health            (Part A; home health has no Medicare cost sharing, small, flagged)
#        B_fac  = outpatient + ER facility                     (Part B, priced at hospital rates)
#        B_prof = physician (all settings) + other providers   (Part B, priced at physician rates)
#        D_rx   = prescription drugs                           (Part D)
#        other  = dental + vision + other medical equipment    (not covered by Medicare FFS)
#   4. Group g = assign_group(aligned total spending in 2024 dollars, spending_group_edges(16)): the same edges the CPS imputation uses.
#   5. Sample: ages 55-64 with any private coverage in the year (the CPS distribution is a typical private plan). Each year's weights are
#      normalized to sum to 1 so both years count equally (as the base file's donor pool). Shares are ratios of weighted sums.
#      Groups with fewer than 40 sample persons pool with the adjacent group(s) until they reach 40 (recorded in pooled_with).
#
# Run from the repository root (about 1 minute; reads the MEPS Stata files):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/data_build/meps_55_64_service_shares.R
# Writes: choice_model/data/meps_55_64_service_shares.csv (tracked, small).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
stopifnot(file.exists(file.path(root, "base_file/R/health_spending/02_meps_read.R")))

env <- new.env(parent = globalenv())
for (f in sort(list.files(file.path(root, "base_file/R/health_spending"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) sys.source(f, envir = env)

inp <- env$hs_inputs(root)
nhe <- env$read_nhe_service_source(inp$nhe)
prem <- env$pgm_level(inp$pgm, 2023:2024)
to_base <- c(`24` = 1, `23` = unname(prem["2024"] / prem["2023"]))
edges <- env$spending_group_edges(16)
min_n <- 40L

one_year <- function(yy) {
  yr <- 2000L + as.integer(yy)
  raw <- env$read_meps_fyc(inp$fyc[[yy]], yy)
  al <- env$align_meps_year(raw, env$hs_benchmarks("bsp", nhe, yr, inp$bsp))$d
  # raw event-type payments for the inpatient vs outpatient/ER facility split (all payers)
  pay <- env$meps_payers
  vars <- c("DUPERSID", as.vector(outer(c("IPF", "OPF", "ERF"), pay, function(s, p) paste0(s, p, yy))))
  ev <- data.table::as.data.table(haven::zap_labels(haven::read_dta(inp$fyc[[yy]], col_select = dplyr::any_of(vars))))
  sum_svc <- function(s) { v <- intersect(paste0(s, pay, yy), names(ev)); if (length(v)) rowSums(ev[, ..v]) else 0 }
  ev <- ev[, .(DUPERSID, ipf = sum_svc("IPF"), opf_erf = sum_svc("OPF") + sum_svc("ERF"))]
  al <- merge(al, ev, by = "DUPERSID", all.x = TRUE, sort = FALSE)
  if (anyNA(al$ipf)) stop("Event-type merge failed for MEPS ", yy, call. = FALSE)
  svc <- function(s) rowSums(al[, grep(paste0("^", s, "__"), names(al), value = TRUE), with = FALSE])
  hosp <- svc("hospital")
  inp_sh <- ifelse(al$ipf + al$opf_erf > 0, al$ipf / (al$ipf + al$opf_erf), 0)
  tb <- to_base[[yy]]
  x <- data.table::data.table(year = yr, age = al$age, any_private = al$any_private, w = al$w_al,
                              A_inp = (hosp * inp_sh + svc("home_health")) * tb,
                              B_fac = hosp * (1 - inp_sh) * tb,
                              B_prof = (svc("physician") + svc("other_providers")) * tb,
                              D_rx = svc("prescription_drugs") * tb,
                              other = (svc("dental") + svc("other_medical_equipment")) * tb,
                              tot = al$tot_al * tb)
  gap <- x[, max(abs(A_inp + B_fac + B_prof + D_rx + other - tot))]
  if (gap > 1) stop(sprintf("MEPS %s: categories do not add to aligned total (max gap $%.2f).", yy, gap), call. = FALSE)
  x <- x[age >= 55 & age <= 64 & any_private == TRUE]
  x[, w := w / sum(w)]
  x
}

d <- rbind(one_year("24"), one_year("23"))
d[, g := env$assign_group(tot, edges)]
cats <- c("A_inp", "B_fac", "B_prof", "D_rx", "other")

# Pool thin groups with neighbours (upward first, then downward) until each pooled set has min_n persons.
n_g <- d[, .N, keyby = g]
n_g <- merge(data.table::data.table(g = 1:16), n_g, all.x = TRUE); n_g[is.na(N), N := 0L]
pool_of <- lapply(1:16, function(k) {
  s <- k
  while (sum(n_g$N[s]) < min_n && length(s) < 16) {
    up <- max(s) + 1L; dn <- min(s) - 1L
    s <- sort(c(s, if (up <= 16) up else dn))
  }
  s
})
out <- data.table::rbindlist(lapply(1:16, function(k) {
  s <- pool_of[[k]]; x <- d[g %in% s]
  tw <- sum(x$w * x$tot)
  sh <- if (tw > 0) sapply(cats, function(cc) sum(x$w * x[[cc]]) / tw) else stats::setNames(rep(NA_real_, length(cats)), cats)
  data.table::data.table(g = k, n_obs = sum(d$g == k), n_pooled = nrow(x), pooled_with = paste(s, collapse = "+"),
                         mean_spend_2024 = if (sum(d$g == k)) d[g == k, sum(w * tot) / sum(w)] else NA_real_,
                         share_A_inp = sh[["A_inp"]], share_B_fac = sh[["B_fac"]], share_B_prof = sh[["B_prof"]],
                         share_D_rx = sh[["D_rx"]], share_other = sh[["other"]])
}))
# Group 1 is exactly zero spending: shares are irrelevant (spending 0); use group 2's so the table has no NA.
for (cc in grep("^share_", names(out), value = TRUE)) if (is.na(out[[cc]][1])) out[1, (cc) := out[[cc]][2]]
stopifnot(!anyNA(out[, grep("^share_", names(out)), with = FALSE]), all(abs(rowSums(out[, grep("^share_", names(out)), with = FALSE]) - 1) < 1e-9))

pooled_all <- sapply(cats, function(cc) sum(d$w * d[[cc]]) / sum(d$w * d$tot))
cat(sprintf("MEPS 2023-24, ages 55-64 with any private coverage: %d persons. Pooled shares: %s\n", nrow(d),
            paste(sprintf("%s %.3f", cats, pooled_all), collapse = ", ")))
print(out[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)])
dir.create(file.path(root, "choice_model/data"), showWarnings = FALSE)
data.table::fwrite(out, file.path(root, "choice_model/data/meps_55_64_service_shares.csv"))
cat("Wrote choice_model/data/meps_55_64_service_shares.csv\n")
