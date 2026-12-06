# =============================================================================
# t4_transition.R   (session 15, task t4)
# Part A: complete PTC outlay change paths (proj_ptc_full) vs CBO 61734 / S.3385.
# Part B: transition layer (R/15_transition.R): fit lambda_c, lambda_p on S.3385,
#         hold out 61734 (and H.R. 1834's 2027+ is identical to S.3385's in CBO).
#
#   Rscript choice_model/analysis/t4_transition.R <static projection csv> [<csv> ...]
# The csvs come from run_projection.R aligned ... with HISIM_OFFERS=1
# HISIM_PROJ_PTC_FULL=1 HISIM_PROJ_FIXPREM=1 (tags s15t4a, s15t4b).
# Needs no model objects: it reads the static outputs only (seconds).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath("."); out_dir <- file.path(root, "choice_model/output")
for (f in c("R/00_params.R", "R/15_transition.R")) source(file.path(root, "choice_model", f))
Sys.setenv(HISIM_TRANSITION = "1")   # this analysis exercises the layer
prm <- cm_params_from_env()
fs <- commandArgs(trailingOnly = TRUE); stopifnot(length(fs) >= 1)
x <- rbindlist(lapply(fs, fread)); stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
W <- dcast(x[year %in% 2026:2035], year + scenario ~ measure, value.var = "value")
options(width = 200)

# ---- CBO targets ------------------------------------------------------------------------------
yrs <- 2026:2035
cbo <- list(
  perm_61734 = data.table(year = yrs, insured = c(2.0, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8),
                          bench = c(-2.4, rep(-7.6, 9)),
                          deficit_fy = c(23.417, 31.919, 30.382, 31.154, 32.814, 35.120, 38.754, 40.285, 42.044, 43.922),
                          outlays_fy = c(24.639, 26.266, 24.098, 26.598, 28.304, 29.869, 31.999, 33.470, 34.745, 35.714)),
  s3385 = data.table(year = yrs, insured = c(0.4, 3.0, 4.0, 1.1, rep(NA, 6)), bench = c(0, -5.7, -9.0, -3.3, rep(NA, 6)),
                     deficit_fy = c(16.768, 30.440, 29.566, 6.328, 0.316, -0.653, 0.177, -0.032, -0.009, -0.003),
                     outlays_fy = c(17.053, 27.533, 23.220, -2.812, 0.057, -0.546, 0.262, 0, 0, 0)),
  hr1834 = data.table(year = yrs, insured = c(0.1, 3.0, 4.0, 1.1, rep(NA, 6)), bench = c(0, -5.7, -9.0, -3.3, rep(NA, 6)),
                      deficit_fy = c(13.137, 31.788, 29.542, 6.330, 0.318, -0.687, 0.198, -0.032, -0.009, -0.003),
                      outlays_fy = c(13.192, 29.723, 23.196, -2.814, 0.057, -0.580, 0.283, 0, 0, 0)))
pol <- trans_policies()

# ---- Static tables per static scenario ----------------------------------------------------------------
static_for <- function(sc) {
  d <- W[scenario == sc][match(yrs, year)]
  data.table(year = yrs, D_ss = d$d_insured, D_fix = d$d_insured_fixprem, b_ss = d$bench_pct, c_ss = d$d_ptc_full_nominal_b,
             c_proj = if (!is.null(d$d_ptc_ownmkt_only_nominal_b)) d$d_ptc_ownmkt_only_nominal_b else d$d_ptc_nominal_b)   # own-marketplace-only figure (NewPath Phase 1 name; older files: d_ptc_nominal_b)
}
S_perm <- static_for("perm_offers"); S_temp <- static_for("s3385_offers")
S_temp[year > 2028, c("D_ss", "D_fix", "b_ss", "c_ss", "c_proj") := 0]   # S.3385 is current law from 2029: static effect 0
cat("\nStatic (steady-state) inputs, permanent offers:\n"); print(S_perm, digits = 4)
cat("\nStatic inputs, S.3385 (temporary kappa):\n"); print(S_temp, digits = 4)
stopifnot(!anyNA(S_perm[, .(D_ss, D_fix, b_ss, c_ss)]), !anyNA(S_temp[year <= 2028, .(D_ss, D_fix, b_ss, c_ss)]))

# ---- Part A: complete PTC change paths -----------------------------------------------------------------
fy <- function(cy) trans_fy(cy)
A <- rbind(
  data.table(policy = "perm_61734", S_perm[, .(year, c_proj, c_full = c_ss)]),
  data.table(policy = "s3385", S_temp[, .(year, c_proj, c_full = c_ss)]))
A[, `:=`(fy_proj = fy(c_proj), fy_full = fy(c_full)), by = policy]
cat("\nPart A: PTC outlay change, calendar year (nominal $B) and FY-converted (0.75 CY + 0.25 prior CY):\n"); print(A, digits = 4)
sumA <- A[, .(decade_cy_proj = sum(c_proj), decade_cy_full = sum(c_full), decade_fy_proj = sum(fy_proj), decade_fy_full = sum(fy_full)), by = policy]
cat("\nDecade sums (2026-2035; FY-converted columns drop the tail of the last year, see report):\n"); print(sumA, digits = 4)
fwrite(A, file.path(out_dir, sprintf("s15_t4_ptc_paths_%s.csv", stamp)))

# ---- Part B: fit on S.3385 ---------------------------------------------------------------------------------------
cb <- cbo$s3385
layer <- function(sc, lam_c, lam_p, pol_row, v = pol_row$v2026) {
  S <- if (sc == "perm_offers") S_perm else S_temp
  if (is.na(v)) {               # calibrate the 2026 timing input to CBO's own 2026 insured effect (an input, not a prediction)
    t1 <- trans_path(S[1], pol_row$last_year, 1, pol_row$phi2026, lam_c, lam_p)
    v <- pol_row$cbo_2026_insured / t1$X
  }
  r <- trans_path(S, pol_row$last_year, v, pol_row$phi2026, lam_c, lam_p)
  r[, `:=`(v2026 = v, cost_fy = trans_fy(cost))]
  r[]
}
obj <- function(lc, lp) {
  r <- layer("s3385_offers", lc, lp, pol[policy == "s3385"])
  ins <- sum((r$X[2:4] - cb$insured[2:4])^2)
  # premium: compare SHAPE relative to the 2028 peak (the model's steady-state premium effect is 15% smaller than CBO's, a separate gap)
  sh <- sum((r$b[c(2, 4)] / r$b[3] - cb$bench[c(2, 4)] / cb$bench[3])^2)
  ins + sh
}
grid <- CJ(lc = seq(0.30, 1.00, 0.01), lp = seq(0.30, 1.00, 0.01))
grid[, o := mapply(obj, lc, lp)]
best <- grid[which.min(o)]
cat(sprintf("\nFit on S.3385 (2027-2029 insured, premium shape): lambda_c %.2f, lambda_p %.2f, objective %.4f\n", best$lc, best$lp, best$o))
# Profile: how flat is the objective?
cat("Profile, objective within 0.01 of best:\n"); print(grid[o < best$o + 0.01][, .(lc_range = paste(range(lc), collapse = "-"), lp_range = paste(range(lp), collapse = "-"), n = .N)])
fwrite(grid, file.path(out_dir, sprintf("s15_t4_fit_grid_%s.csv", stamp)))
lc <- best$lc; lp <- best$lp

# ---- Compare all three policies with CBO -----------------------------------------------------------------------------------
res <- rbindlist(lapply(c("s3385", "hr1834", "perm_61734"), function(p) {
  pr <- pol[policy == p]; r <- layer(pr$scenario, lc, lp, pr)
  S <- if (pr$scenario == "perm_offers") S_perm else S_temp
  cb <- cbo[[p]]
  data.table(policy = p, year = yrs, insured_static = S$D_ss, insured_layer = r$X, insured_cbo = cb$insured,
             bench_static = S$b_ss, bench_layer = r$b, bench_cbo = cb$bench,
             cost_cy_static = S$c_ss, cost_cy_layer = r$cost, cost_fy_static = fy(S$c_ss), cost_fy_layer = r$cost_fy,
             cbo_deficit_fy = cb$deficit_fy, cbo_outlays_fy = cb$outlays_fy, v2026 = r$v2026)
}))
cat(sprintf("\nlambda_c %.2f, lambda_p %.2f. Fitted on s3385 (2027-2029); 61734 held out; hr1834 2027+ identical to s3385 in CBO.\n", lc, lp))
for (p in c("s3385", "hr1834", "perm_61734")) { cat("\n==", p, "\n"); print(res[policy == p, -"policy"], digits = 3) }
tot <- res[, .(model_fy_static = sum(cost_fy_static), model_fy_layer = sum(cost_fy_layer), cbo_deficit_fy = sum(cbo_deficit_fy), cbo_outlays_fy = sum(cbo_outlays_fy)), by = policy]
cat("\nDecade cost, 2026-2035 FY ($B):\n"); print(tot, digits = 4)
mae <- function(a, b) mean(abs(a - b), na.rm = TRUE)
cat("\nHold-out scoring, 61734 insured 2026-2035: mean abs error layer", sprintf("%.2f", res[policy == "perm_61734", mae(insured_layer, insured_cbo)]),
    "vs static", sprintf("%.2f", res[policy == "perm_61734", mae(insured_static, insured_cbo)]), "M\n")
cat("S.3385 insured 2026-2029 MAE layer", sprintf("%.2f", res[policy == "s3385" & year <= 2029, mae(insured_layer, insured_cbo)]),
    "vs static", sprintf("%.2f", res[policy == "s3385" & year <= 2029, mae(insured_static, insured_cbo)]), "M\n")
fwrite(res, file.path(out_dir, sprintf("s15_t4_transition_paths_%s.csv", stamp)))
cat("Wrote outputs stamped", stamp, "\n")
