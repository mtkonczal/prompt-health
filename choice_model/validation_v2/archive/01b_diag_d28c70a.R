# Reproduce the owner-ruling diagnostic packet using the d28c70a model.
# From the repository root, with one thread-pinned R process:
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/01b_diag_d28c70a.R OUTPUT_DIR
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
stopifnot(length(args) == 1L || (length(args) == 2L && args[2] == "--resume"))
resume <- length(args) == 2L
out <- args[1]
dir.create(out, recursive = TRUE, showWarnings = FALSE)
commit <- "d28c70aea999510a5e43cfc1531c0c8ffac027c3"
paths <- c("choice_model/R", "choice_model/config", "choice_model/validation_v2")
changed <- system2("git", c("diff", "--name-only", commit, "--", paths), stdout = TRUE)
stopifnot(identical(system2("git", c("rev-parse", "HEAD"), stdout = TRUE), commit), !length(changed))
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_household.R")
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

# Reuse the two original diagnostic functions without running the fit runner
# or its employer-cost experiment. All referenced definitions are from HEAD.
prior <- parse("choice_model/validation_v2/tier1_diagnostics.R")
for (e in prior) {
  if (is.call(e) && identical(e[[1]], as.name("<-")) && is.symbol(e[[2]]) &&
      as.character(e[[2]]) %in% c("worker_takeup", "child_destinations", "child_crowdout")) eval(e)
}
run <- file.path(out, "scratch")
dir.create(run, showWarnings = FALSE)
limits_file <- "choice_model/validation_v2/child_income_limits_2026.csv"
stopifnot(startsWith(system2("shasum", c("-a", "256", limits_file), stdout = TRUE),
                     "df55a7faa283ce5624e79c9181378749fc43d19a6b876b4e6a71d1d0fa82ecb8"))
writeLines(c(commit, system2("shasum", c("-a", "256", limits_file), stdout = TRUE)),
           file.path(out, "provenance.txt"))

cms_audit <- function() {
  root <- "data/raw/cms_urr_puf_2026-11-25/unzipped"
  f <- sprintf("PUF_WKSH%d_2026_Annual_wPriorYearQuarterlyFilings_20260324.csv", 1:2)
  w1 <- fread(file.path(root, f[1]), encoding = "Latin-1")
  w2 <- fread(file.path(root, f[2]), encoding = "Latin-1")
  names1 <- c("EXP_CLM", "EXP_CLM_IN", "EXP_PRM", "EXP_REINS_WK1", "EXP_RSK_ADJ_WK1")
  names2 <- c("EXP_TAC", "EXP_MMBR_CST_SHR", "EXP_CSR", "EXP_INC_CLM", "EXP_TP", "EXP_REINS", "EXP_RSK_ADJ")
  a <- w1[MARKET == "Individual" & EFF_DT == "01/01/2026" &
            EXP_BEG_DT == "01/01/2024" & EXP_END_DT == "12/31/2024" & EXP_PRM > 0]
  b <- w2[a[, .(SUB_TRK_NUM, ISSUER_ID, STATE, EFF_DT, MARKET)],
          on = .(SUB_TRK_NUM, ISSUER_ID, STATE, EFF_DT, MARKET), nomatch = 0L]
  stopifnot(nrow(a) == 320L, uniqueN(a, by = c("ISSUER_ID", "STATE")) == 320L,
            uniqueN(a$SUB_TRK_NUM) == 320L, setequal(b$SUB_TRK_NUM, a$SUB_TRK_NUM),
            !anyDuplicated(b, by = c("SUB_TRK_NUM", "PLAN_ID")))
  totals <- function(data, fields, worksheet) {
    rbindlist(lapply(fields, function(field) {
      x <- data[[field]]
      data.table(worksheet, field, rows = length(x), missing = sum(is.na(x)),
                 nonzero = sum(x != 0, na.rm = TRUE), dollars = sum(x, na.rm = TRUE))
    }))
  }
  fwrite(rbind(totals(a, names1, 1), totals(b, names2, 2)), file.path(out, "urrt_fields.csv"))
  residual <- b[, EXP_TAC - EXP_MMBR_CST_SHR - EXP_CSR - EXP_REINS - EXP_INC_CLM]
  ratios <- data.table(
    worksheet = 1:2, filings = c(nrow(a), uniqueN(b$SUB_TRK_NUM)), rows = c(nrow(a), nrow(b)),
    allowed_premium = c(sum(a$EXP_CLM) / sum(a$EXP_PRM), sum(b$EXP_TAC) / sum(b$EXP_TP)),
    incurred_premium = c(sum(a$EXP_CLM_IN) / sum(a$EXP_PRM), sum(b$EXP_INC_CLM) / sum(b$EXP_TP)),
    csr_premium = c(NA_real_, sum(b$EXP_CSR) / sum(b$EXP_TP)),
    claims_identity_residual = c(NA_real_, sum(residual)),
    max_abs_plan_residual = c(NA_real_, max(abs(residual))),
    plan_residual_gt_1_dollar = c(NA_integer_, sum(abs(residual) > 1)))
  fwrite(ratios, file.path(out, "urrt_ratios.csv"))
  csr <- b[EXP_CSR != 0, .(rows = .N, filings = uniqueN(SUB_TRK_NUM), csr = sum(EXP_CSR)),
           by = .(STATE, EXCHANGE)][order(-abs(csr))]
  fwrite(csr, file.path(out, "urrt_csr_by_state_exchange.csv"))
}
cms_audit()
exact_code <- function(name) {
  path <- file.path("choice_model/validation_v2", name)
  c(paste0("### ", path), readLines(path), "")
}
writeLines(c(exact_code("01_fit_literature_elasticities.R"), exact_code("tier1_household.R")),
           file.path(out, "tebaldi_exact_code.txt"))

config <- "choice_model/config/rebaseline_phase2.R"
params <- function(beta, theta, family_beta = beta) {
  prm <- cm_params_from_config(config, beta_single_2021 = beta, beta_family_2021 = family_beta,
                               un_debt_theta_2021 = theta)
  prm$mu["MKT"] <- prm$mu_family["MKT"] <- 0.50
  prm
}
beta_fit <- 57.58087
theta_fit <- 0.00805933
defaults <- params(beta_fit, theta_fit)
people <- readRDS(cm_base_file(file = defaults$base_file))
sched <- applicable_pct_schedules()$current_law_2026
plans <- build_plan_designs(people, defaults)
make_base <- function(beta, theta) calibrate_baseline(people, params(beta, theta), sched, plans)
pool <- function(bc) {
  S <- bc$S; F <- bc$F; e <- bc$base_eval
  stopifnot(is.null(e$fk), is.null(S$mom$gen_claims), is.null(plans$gen_m))
  ng <- c(tier1_market_s, "oB", "oS", "oG")
  fm <- c(tier1_market_f, "oB", "oS", "oG")
  sw <- S$d$wgt
  fw <- F$fam$hiu$W / F$fam$hiu$n_mod
  s_spend <- rowSums(S$sg$P * S$sg$S)
  f_spend <- vapply(fm, function(a) {
    m <- F$fam$mem
    rowMeans(rowsum(F$fam$Sp * (fm_member_cover(m, a) == "F"), m$h))
  }, numeric(nrow(F$fam$hiu)))
  aggregate <- function(s, f, s_cols, f_cols) {
    sum(sw * e$sP[, s_cols, drop = FALSE] * s) + sum(fw * e$fP[, f_cols, drop = FALSE] * f)
  }
  spend <- aggregate(s_spend, f_spend, ng, fm)
  mkt_spend <- aggregate(s_spend, f_spend[, tier1_market_f], tier1_market_s, tier1_market_f)
  s_claim <- cm_claims(S$sg, S$mom, e$sp)
  f_claim <- fm_claims(F$fam, F$ca, e$fp)
  mkt_claim <- aggregate(s_claim[, tier1_market_s], f_claim[, tier1_market_f], tier1_market_s, tier1_market_f)
  stopifnot(abs(aggregate(s_claim, f_claim[, fm], ng, fm) / e$claims - 1) < 1e-12)
  c(R0 = e$R, unlist(silver_components(S, F, e)), allowed_premium = spend / e$prem1,
    implied_av_full_pool = e$claims / spend, implied_av_marketplace_only = mkt_claim / mkt_spend,
    allowed_dollars = spend, claims_dollars = e$claims, premium_dollars = e$prem1)
}

band_start <- c(26, 32, 38, 56, 62)
band_end <- c(31, 37, 43, 61, 64)
age_columns <- paste("tebaldi", band_start, band_end, sep = "_")
age_audit <- function(bc, price = 120, scope = "all", charge = "member") {
  S <- bc$S; F <- bc$F; prm <- bc$prm; base <- bc$base_eval
  s <- S$d; m <- F$fam$mem; h <- F$fam$hiu
  sA <- cm_availability(s, prm, base$sp)
  fA <- fm_availability(F$fam, prm, base$fp)
  fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) {
    fA[base$fp$ptc > 0 & h$n_on == h$n_off, c("oB", "oS", "oG")] <- FALSE
  }
  member <- vapply(tier1_market_f, function(a) fm_member_cover(m, a) == "F", logical(nrow(m)))
  eligible <- function(fpl) is.finite(fpl) & fpl >= 138 & fpl <= 400
  s_keep <- rep(TRUE, nrow(s))
  f_keep <- rep(TRUE, nrow(m))
  if (scope != "all") {
    s_keep <- eligible(s$fpl_proj) & s$ptc_base_elig
    f_keep <- eligible(h$fpl_proj[m$h]) & m$ptc_elig_m
    if (scope == "no_minor") {
      stopifnot(!is.unsorted(m$h))
      minors <- drop(rowsum(as.integer(m$A_AGE < 19), m$h, reorder = FALSE))
      f_keep <- f_keep & minors[m$h] == 0
    }
  }
  bands <- function(age, w, keep) vapply(seq_along(band_start), function(i) {
    w * keep * (age >= band_start[i] & age <= band_end[i])
  }, numeric(length(age)))
  s_weights <- bands(s$A_AGE, s$wgt, s_keep)
  f_weights <- bands(m$A_AGE, m$wgt, f_keep)
  f_weights <- lapply(seq_along(tier1_market_f), function(i) {
    rowsum(f_weights * member[, i], m$h, reorder = FALSE)
  })
  members <- rowsum(member * if (charge == "adult") (m$A_AGE >= 19) else 1,
                     m$h, reorder = FALSE)
  if (charge == "HIU") members <- 1 * (members > 0)
  s_charge <- base$sp$C * 0; f_charge <- base$fp$C * 0
  s_charge[, tier1_market_s] <- price
  f_charge[, tier1_market_f] <- price * members
  policy <- tier1_choice_after_charge(S, F, prm, base, sA, fA, s_charge, f_charge)
  enrolled <- function(e) {
    single <- colSums(s_weights * rowSums(e$sP[, tier1_market_s]))
    family <- Reduce(`+`, lapply(seq_along(tier1_market_f), function(j) {
      colSums(f_weights[[j]] * e$fP[, tier1_market_f[j]])
    }))
    rbind(all = single + family, singles = single, families = family)
  }
  before <- enrolled(base); after <- enrolled(policy)
  stopifnot(all(before > 0))
  data.table(HIU = rep(rownames(before), times = length(band_start)),
             age = rep(age_columns, each = nrow(before)), base_enrollment = as.numeric(before),
             shock_enrollment = as.numeric(after), change_percent = as.numeric(100 * (after / before - 1)))
}

if (!resume) {
fit <- make_base(beta_fit, theta_fit)
recorded <- fread("results/validation_v2/tier1_elasticities.csv")
old <- setNames(recorded$value, recorded$moment)
actual <- tier1_household_moments(fit$S, fit$F, fit$prm, sched, fit$base_eval)
stopifnot(max(abs(actual - old[names(actual)])) < 1e-6)
base_audit <- age_audit(fit)
stopifnot(max(abs(base_audit[HIU == "all", change_percent] - actual[age_columns])) < 1e-9)
row_for <- function(data, variant, family_beta = beta_fit, dollars = 120) {
  data[, `:=`(variant = variant, beta_single = beta_fit, beta_family = family_beta, shock = dollars)][]
}
cpi <- 120 * 330.724 / mean(c(236.736, 237.017, 240.007, 245.120))
audit <- rbindlist(list(row_for(base_audit, "as_run"),
  row_for(age_audit(fit, scope = "eligible"), "fpl_138_400_subsidy_eligible"),
  row_for(age_audit(fit, scope = "no_minor"), "eligible_no_modeled_minor"),
  row_for(age_audit(fit, price = cpi), "CPI_U_2026_H1", dollars = cpi),
  row_for(age_audit(fit, charge = "adult"), "per_marketplace_adult"),
  row_for(age_audit(fit, charge = "HIU"), "per_HIU")))
fwrite(audit, file.path(out, "tebaldi_estimand.csv"))

for (b in c(35, 45, 65, 75, 85, 105, 128)) {
  message("Separate family beta ", b)
  split <- fit
  split$prm <- params(beta_fit, theta_fit, b)
  split$F <- setup_families(people, split$prm, sched, plans)
  split$base_eval <- eval_both(split$S, split$F, split$prm, sched, 1)
  result <- age_audit(split)
  stopifnot(max(abs(result[HIU == "singles", change_percent] -
                      base_audit[HIU == "singles", change_percent])) < 1e-9)
  audit <- rbind(audit, row_for(result, "family_beta_only", b))
  fwrite(audit, file.path(out, "tebaldi_estimand.csv"))
}

decomp <- rbindlist(lapply(c(0, 0.00806, 0.025, 0.050), function(theta) {
  message("Pool decomposition theta ", theta)
  as.data.table(as.list(c(beta = beta_fit, theta = theta, pool(make_base(beta_fit, theta)))))
}))
fwrite(decomp, file.path(out, "pool_decomposition.csv"))
rm(fit, split)
gc()
} else {
  stopifnot(nrow(fread(file.path(out, "pool_decomposition.csv"))) == 4L,
            nrow(fread(file.path(out, "tebaldi_estimand.csv"))) == 195L)
}

fit_bands <- fread("choice_model/validation_v2/tier1_target_spec.csv")
fit_bands <- fit_bands[moment %in% c("commcare_any_beta", age_columns)]
summarize <- function(bc) {
  m <- tier1_household_moments(bc$S, bc$F, bc$prm, sched, bc$base_eval)
  n_pass <- sum(m[fit_bands$moment] >= fit_bands$lower & m[fit_bands$moment] <= fit_bands$upper)
  c(m, worker_esi_takeup = worker_takeup(bc$S, bc$F, bc$base_eval, bc$prm),
    child_crowdout = child_crowdout(bc, people),
    old_minus_young_mean_pp = m[[age_columns[5]]] - mean(m[age_columns[1:3]]),
    household_bands_passed = n_pass)
}
grid <- sort(c(seq(35, 85, 5), beta_fit))
pin <- 1.0267
root_tol <- 2e-7
profile_path <- file.path(out, "beta_profile.csv")
profiles <- if (resume && file.exists(profile_path)) fread(profile_path) else data.table()
for (b in grid) {
  if (nrow(profiles) && any(profiles$beta == b & profiles$arm == "A")) next
  point <- function(t) {
    message(sprintf("Profile beta %.5f theta %.9f", b, t))
    make_base(b, t)
  }
  record <- function(t, bc, arm, status, root_evals = NA_integer_) {
    row <- c(list(arm = arm, beta = b, theta = t, status = status, root_evals = root_evals),
             as.list(summarize(bc)))
    profiles <<- rbind(profiles, as.data.table(row), use.names = TRUE)
    fwrite(profiles, file.path(out, "beta_profile.csv"))
  }
  fixed <- c(0.008, 0.025, 0.050)
  pool_at <- vapply(fixed, function(t) {
    if (nrow(profiles)) {
      prior <- profiles[arm == "B" & beta == b & theta == t, market_loss_ratio]
      if (length(prior)) return(prior - pin)
    }
    bc <- point(t)
    record(t, bc, "B", "fixed_theta")
    bc$R0 - pin
  }, numeric(1))
  # Start with a local secant using the two nearest tested residuals.
  # Once a bracket exists, use a safeguarded root solver and stop as soon
  # as a freshly evaluated ratio is inside the stated tolerance.
  trial <- data.table(theta = fixed, residual = pool_at)
  last_theta <- NA_real_
  last_base <- NULL
  stop_on_pin <- FALSE
  residual <- function(t) {
    found <- match(t, trial$theta)
    if (!is.na(found)) return(trial$residual[found])
    last_base <<- NULL
    last_base <<- point(t)
    last_theta <<- t
    value <- last_base$R0 - pin
    trial <<- rbind(trial, data.table(theta = t, residual = value))
    if (stop_on_pin && abs(value) <= root_tol) {
      stop(structure(list(message = "Pin tolerance reached", theta = t),
                     class = c("diagnostic_pin", "condition")))
    }
    value
  }
  bracket_index <- function(z) which(head(z$residual, -1L) * tail(z$residual, -1L) < 0)
  root <- tryCatch({
    stop_on_pin <- TRUE
    nearest <- order(abs(trial$residual))[1:2]
    if (abs(trial$residual[nearest[1]]) <= root_tol) {
      trial$theta[nearest[1]]
    } else {
      estimate <- function() {
        close <- trial[order(abs(residual))][1:2]
        with(close, theta[1] - residual[1] * diff(theta) / diff(residual))
      }
      for (i in 1:3) {
        proposal <- estimate()
        if (!is.finite(proposal) || proposal < 0 || proposal > 1 ||
            min(abs(proposal - trial$theta)) < 1e-9) break
        residual(proposal)
      }
      setorder(trial, theta)
      bracket <- bracket_index(trial)
      if (!length(bracket)) {
        residual(0)
        residual(1)
        setorder(trial, theta)
        bracket <- bracket_index(trial)
      }
      if (!length(bracket)) {
        NA_real_
      } else {
        ix <- bracket[1] + 0:1
        uniroot(residual, trial$theta[ix], f.lower = trial$residual[ix[1]],
                f.upper = trial$residual[ix[2]], tol = 5e-9, maxiter = 30)$root
      }
    }
  }, diagnostic_pin = function(e) e$theta)
  if (is.na(root)) {
    profiles <- rbind(profiles, data.table(arm = "A", beta = b, status = "pin_not_bracketed",
                                           root_evals = nrow(trial)), fill = TRUE)
    fwrite(profiles, file.path(out, "beta_profile.csv"))
    next
  }
  bc <- if (isTRUE(last_theta == root)) last_base else point(root)
  stopifnot(abs(bc$R0 - pin) <= root_tol)
  record(root, bc, "A", if (root == 0) "pinned_at_theta_zero" else "pinned", nrow(trial))
}
stopifnot(nrow(profiles) == length(grid) * 4L)
