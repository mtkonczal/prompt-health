# =============================================================================
# meps_m4a_services.R: MEPS inputs for the Medicare for America public plan (choice_model/R/32_m4a.R, stage 2).
#   1. Service shares of spending by age (0-20, 21-44, 45-64) and the model's 16 spending groups, people with any private coverage (the CPS states describe a typical
#      private plan). Same reading and pooling as meps_55_64_service_shares.R, with emergency facility and dental split out, but aligned to total personal health care (nhea_phc), as the CPS
#      spending states are. That alignment spreads nursing-home and residential care over everyone, payer by payer; the column "nursing" is that part.
#   2. The same shares for people on Medicaid, at the prices Medicaid paid.
#   3. Average spending by coverage, disability and age, actual payers and prices: a check on spending states that were estimated on privately insured people.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/data_build/meps_m4a_services.R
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
cats <- c("inpatient", "outpatient", "er", "er_prof", "prof", "home", "rx", "dental", "other")

one_year <- function(yy, align) {
  yr <- 2000L + as.integer(yy)
  raw <- env$read_meps_fyc(inp$fyc[[yy]], yy)
  al <- env$align_meps_year(raw, env$hs_benchmarks(align, nhe, yr, inp$bsp))$d
  # Share of each payer's aligned dollars that is for services MEPS covers (the rest is nursing-home and residential care).
  grp <- function(b) { b <- data.table::copy(b); b[, pg := names(env$bsp_payer_groups)[match(payer, sapply(env$bsp_payer_groups, function(z) z$bsp[1]))]][payer %in% env$bsp_payer_groups$other$bsp, pg := "other"]; b[, .(v = sum(bench_b)), keyby = pg] }
  keep <- if (align == "nhea_phc") { f <- grp(env$hs_benchmarks("nhea_full", nhe, yr, inp$bsp)); t <- grp(env$hs_benchmarks("nhea_phc", nhe, yr, inp$bsp)); stats::setNames(f$v / t$v, f$pg) } else NULL
  # raw event-type payments for the inpatient vs outpatient/ER facility split (all payers)
  pay <- env$meps_payers
  vars <- c("DUPERSID", as.vector(outer(c("IPF", "OPF", "ERF", "OBD", "IPD", "OPD", "ERD"), pay, function(s, p) paste0(s, p, yy))))
  ev <- data.table::as.data.table(haven::zap_labels(haven::read_dta(inp$fyc[[yy]], col_select = dplyr::any_of(vars))))
  sum_svc <- function(s) { v <- intersect(paste0(s, pay, yy), names(ev)); if (length(v)) rowSums(ev[, ..v]) else 0 }
  ev <- ev[, .(DUPERSID, ipf = sum_svc("IPF"), opf = sum_svc("OPF"), erf = sum_svc("ERF"), erd = sum_svc("ERD"), phys = sum_svc("OBD") + sum_svc("IPD") + sum_svc("OPD") + sum_svc("ERD"))][, fac := ipf + opf + erf]
  al <- merge(al, ev, by = "DUPERSID", all.x = TRUE, sort = FALSE)
  if (anyNA(al$ipf)) stop("Event-type merge failed for MEPS ", yy, call. = FALSE)
  svc <- function(s) { cl <- grep(paste0("^", s, "__"), names(al), value = TRUE); m <- as.matrix(al[, cl, with = FALSE]); if (is.null(keep)) return(rowSums(m)); k <- keep[sub("^.*__", "", cl)]; if (anyNA(k)) stop("Payer not matched: ", paste(cl, collapse = " "), call. = FALSE); as.vector(m %*% k) }
  hosp <- svc("hospital")
  sh <- function(v) ifelse(al$fac > 0, al[[v]] / al$fac, as.numeric(v == "opf"))
  tb <- to_base[[yy]]; ed <- ifelse(al$phys > 0, al$erd / al$phys, 0)
  # home health is short-term care here (long-term care is left out of the estimate); emergency doctors are split from other physicians with raw MEPS payments; vision sits in "other" with equipment and hearing aids (MEPS doesn't separate them after alignment)
  x <- data.table::data.table(year = yr, age = al$age, any_private = al$any_private, cov = al$cov_group, disabled = al$disabled == 1, w = al$w_al,
                              inpatient = hosp * sh("ipf") * tb, outpatient = hosp * sh("opf") * tb, er = hosp * sh("erf") * tb,
                              er_prof = svc("physician") * ed * tb, prof = (svc("physician") * (1 - ed) + svc("other_providers")) * tb, home = svc("home_health") * tb, rx = svc("prescription_drugs") * tb, dental = svc("dental") * tb,
                              other = svc("other_medical_equipment") * tb, tot = al$tot_al * tb)
  x[, nursing := tot - (inpatient + outpatient + er + er_prof + prof + home + rx + dental + other)]; if (align == "nhea_phc" && x[, min(nursing)] < -1) stop("Negative nursing-home part.", call. = FALSE)
  gap <- if (align == "nhea_phc") 0 else x[, max(abs(inpatient + outpatient + er + er_prof + prof + home + rx + dental + other - tot))]
  if (gap > 1) stop(sprintf("MEPS %s: categories do not add to aligned total (max gap $%.2f).", yy, gap), call. = FALSE)
  x[age <= 64]
}

jobs <- list(c("24", "bsp"), c("23", "bsp"), c("24", "nhea_phc"), c("23", "nhea_phc")); res <- parallel::mclapply(jobs, function(j) one_year(j[1], j[2]), mc.cores = 2L, mc.preschedule = FALSE)
if (any(vapply(res, inherits, TRUE, "try-error"))) stop(res[vapply(res, inherits, TRUE, "try-error")][[1]], call. = FALSE)
d <- rbind(res[[1]], res[[2]]); a <- rbind(res[[3]], res[[4]]); band <- function(a) cut(a, c(-Inf, 20, 44, 64), labels = c("0-20", "21-44", "45-64")); d[, ages := band(age)]; a[, ages := band(age)][, g := env$assign_group(tot, edges)]; priv <- c(cats, "nursing")
p <- a[any_private == TRUE][, w := w / sum(w), by = year]
out <- rbindlist(lapply(levels(p$ages), function(b) { q <- p[ages == b]; n <- q[, .N, keyby = g][.(1:16), N]; n[is.na(n)] <- 0
  rbindlist(lapply(1:16, function(k) { s <- k; while (sum(n[s]) < min_n && length(s) < 16) { up <- max(s) + 1L; s <- sort(c(s, if (up <= 16) up else min(s) - 1L)) }
    x <- q[g %in% s]; tw <- sum(x$w * x$tot); data.table(ages = b, g = k, n_obs = n[k], pooled_with = paste(s, collapse = "+"), t(sapply(priv, function(v) if (tw > 0) sum(x$w * x[[v]]) / tw else NA_real_))) })) }))
for (v in priv) out[, (v) := nafill(get(v), "nocb"), by = ages]                        # group 1 has no spending
stopifnot(!anyNA(out), all(abs(rowSums(out[, ..priv]) - 1) < 1e-9)); fwrite(out, "choice_model/data/meps_m4a_service_shares.csv")
lv <- d[, .(n_obs = .N, people_m = sum(w) / 2e6, mean_spend_2024 = sum(w * tot) / sum(w), dental_per_person = sum(w * dental) / sum(w), any_dental_pct = 100 * sum(w * (dental > 0)) / sum(w)), keyby = .(cov, disabled, ages)]
md <- d[cov == "medicaid", c(list(n_obs = .N), lapply(.SD, function(v) sum(w * v) / sum(w * tot))), .SDcols = cats, keyby = list(disabled, child = age <= 18)]; fwrite(md, "choice_model/data/meps_m4a_medicaid_shares.csv"); print(md, digits = 3)
fwrite(lv, "choice_model/data/meps_m4a_spending_levels.csv"); print(lv, digits = 4); print(p[, lapply(.SD, function(v) sum(w * v) / sum(w * tot)), .SDcols = priv, keyby = ages], digits = 3)
