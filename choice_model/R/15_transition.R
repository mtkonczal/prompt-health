# =============================================================================
# 15_transition.R   (session 15, task t4: transition layer for temporary policies)
#
# WHY. The projection years (13_projection.R) score every year as a steady
# state: the full coverage effect in the first scored year and none after a
# temporary policy expires. CBO's S.3385 path is +0.4M, +3.0M, +4.0M, +1.1M
# (2026-2029) and benchmark premiums 0%, -5.7%, -9.0%, -3.3%. The layer maps
# the static (steady-state) path of a policy into a realized path. It is a
# reduced-form filter on model outputs, not a new behavioral model.
#
# v0.2.5 (docs/v025_decisions.md, audit A1): the lambdas were fitted to CBO's S.3385 path, a CBO fit that the v0.2
# firewall forbids. They are now NA in cm_params(), and transition = TRUE stops until a sourced value is registered.
#
# SWITCH. cm_params()$transition (cm_params(transition = TRUE)). OFF by default:
# transition_apply() then returns the static path untouched; no other code
# reads these functions, so every model result is bit-identical with the
# layer off.
#
# THE LAYER (per policy; t = calendar year; "in force" = enhanced credits law)
#  Inputs from the static run (run_projection.R with HISIM_PROJ_FIXPREM=1,
#  HISIM_PROJ_PTC_FULL=1): D_ss(t) insured effect, D_fix(t) insured effect with
#  premiums held at the baseline factors (same offer drops), b_ss(t) benchmark
#  premium effect (%), c_ss(t) complete PTC outlay change (nominal $B).
#  Zero after expiry.
#
#  (1) PREMIUMS SET A YEAR AHEAD, AND PERSISTENCE. Realized benchmark effect
#        b(t) = b(t-1) + lambda_p * (b_ss(t) - b(t-1)),   t >= 2027
#      Insurers file premiums months before the plan year from the previous
#      year's pool, so the effect builds and fades with the pool. In the first
#      year, b(2026) = phi_2026 * b_ss(2026): CBO's 2026 premiums were already
#      set (phi 0 for S.3385 and H.R. 1834; 0.32 = 2.4/7.6 for 61734, which
#      assumed enactment on 9/30/2025 with a 50% chance premiums were re-set).
#  (2) COVERAGE TARGET AT REALIZED PREMIUMS. The steady-state effect splits
#      into the part that needs no premium response, D_fix, and the part the
#      premium decline adds, D_ss - D_fix. Realized fraction of the premium
#      response phi(t) = b(t)/b_ss(t), clipped to [0,1]:
#        T(t) = D_fix(t) + phi(t) * (D_ss(t) - D_fix(t));   T = 0 after expiry.
#  (3) ENROLLMENT INERTIA / PARTIAL ADJUSTMENT. Realized insured effect
#        X(t) = X(t-1) + lambda_c * (T(t) - X(t-1)),  X(2025) = 0.
#      The same speed governs entry (awareness, re-shopping, SEP-only entry)
#      and exit after expiry (people stay in plans, CBO: "some effects on
#      enrollment and premiums would persist"). In 2026 only a share v of the
#      year's enrollment decisions sees the policy: X(2026) = v * lambda_c * T(2026).
#      v is a TIMING INPUT: 1 when enactment precedes open enrollment (61734:
#      9/30/2025); for S.3385 (enacted by 12/15/2025, after most open
#      enrollment) and H.R. 1834 (January 2026) it is set so that 2026 equals
#      CBO's own 2026 (0.4M, 0.1M): 2026 is an input there, not a prediction.
#  (4) COST. Incumbents' credits rise as soon as the policy is in force;
#      entrants' credits follow X. c(t) = c_ss(t) * (w_inc + (1 - w_inc) * X(t)/D_ss(t)),
#      w_inc = incumbent share of the credit change (13% in the base year,
#      session 15 task 2). After expiry c = 0 (retained enrollees' current-law
#      credits and the reconciliation lag are not modeled; flagged).
#      trans_fy() converts a calendar-year path to fiscal years:
#      FY(t) = 0.75 CY(t) + 0.25 CY(t-1) (advance payments, Oct-Dec in the next FY).
#
# PARAMETERS. lambda_c, lambda_p: fitted to S.3385's path (2027-2029) in
# analysis/t4_transition.R; held out: 61734 and H.R. 1834. w_inc: model
# output. Timing inputs v, phi_2026: CBO's stated enactment dates and premium
# statements (above). The functional form is a judgment (nothing in CBO's
# documents gives the mechanism beyond the quoted statements).
# =============================================================================

trans_policies <- function() {
  data.table::data.table(
    policy = c("perm_61734", "s3385", "hr1834"),
    scenario = c("perm_offers", "s3385_offers", "s3385_offers"),   # static scenario in run_projection.R
    last_year = c(Inf, 2028, 2028),
    v2026 = c(1, NA, NA),                                         # NA: calibrate to CBO's 2026 insured effect
    phi2026 = c(0.32, 0, 0),
    cbo_2026_insured = c(2.0, 0.4, 0.1))
}

# ss: data.frame with year, D_ss, D_fix, b_ss, c_ss for the years of the path
# (static values while the policy is in force; 0 or absent after expiry).
trans_path <- function(ss, last_year, v2026, phi2026, lam_c, lam_p, w_inc = 0.13) {
  ss <- data.table::as.data.table(ss)[order(year)]
  out <- data.table::data.table(year = ss$year, Tgt = NA_real_, X = NA_real_, b = NA_real_, phi = NA_real_, cost = NA_real_)
  bprev <- 0; xprev <- 0
  for (i in seq_len(nrow(ss))) {
    inforce <- ss$year[i] <= last_year
    Dss <- if (inforce) ss$D_ss[i] else 0; Dfx <- if (inforce) ss$D_fix[i] else 0
    bss <- if (inforce) ss$b_ss[i] else 0;  css <- if (inforce) ss$c_ss[i] else 0
    first <- i == 1
    b <- if (first) phi2026 * bss else bprev + lam_p * (bss - bprev)
    phi <- if (bss < 0) min(max(b / bss, 0), 1) else 0
    Tt <- Dfx + phi * (Dss - Dfx)
    X <- if (first) v2026 * lam_c * Tt else xprev + lam_c * (Tt - xprev)
    cost <- if (inforce && Dss > 0) css * (w_inc + (1 - w_inc) * min(max(X / Dss, 0), 1.2)) else 0
    data.table::set(out, i, c("Tgt", "X", "b", "phi", "cost"), list(Tt, X, b, phi, cost))
    bprev <- b; xprev <- X
  }
  out[]
}

trans_fy <- function(cy) 0.75 * cy + 0.25 * c(0, cy[-length(cy)])

# Switchable entry point. static: data.table year, D_ss, D_fix, b_ss, c_ss.
transition_apply <- function(static, last_year, v2026, phi2026, prm = cm_params(), w_inc = 0.13) {
  if (!isTRUE(prm$transition)) return(data.table::as.data.table(static))   # layer OFF: static path unchanged
  if (!is.finite(prm$trans_lambda_cov) || !is.finite(prm$trans_lambda_prem))
    stop("transition_apply(): trans_lambda_* are NA in v0.2.5 (the former values were a CBO fit); register a sourced value first.", call. = FALSE)
  trans_path(static, last_year, v2026, phi2026, prm$trans_lambda_cov, prm$trans_lambda_prem, w_inc)
}

# =============================================================================
# Public option take-up ramp (Step 6 G4; prereg docs/research/preregistrations/public_option_v02_score_decisions.md and its
# December 12 addendum). A reduced-form filter on the static steady state, like the layer above.
#
# SWITCH. cm_params()$po_inertia_y1 (share of the steady-state effect reached in program year 1). At the default 1 the filter is OFF:
# po_ramp_apply() returns the static path untouched, so no result changes.
#
# THE RAMP. Program year k = year - start_year + 1 (the plan starts January 2028). Weight
#   w(k) = 0 for k < 1;   w(k) = min(1, y1 + (1 - y1) (k - 1) / 2) for k >= 1,
# so y1 = 0.40 gives 0.40, 0.70, 1.00 and 1 from year 3 on. Every effect column (a change against the paired no-plan state: public
# enrollment, coverage, leavers, dollars) is multiplied by w(k); the realized level is the pairing plus the scaled change. The year-3
# score is the static steady state exactly. Shares (share_col) are carried, not scaled, and checked: a public share of nongroup above
# 50 percent warns (prereg), whether or not the ramp is on.
# =============================================================================
po_ramp_weight <- function(program_year, y1) ifelse(program_year < 1, 0, pmin(1, y1 + (1 - y1) * (program_year - 1) / 2))

# A one-row steady state (columns = effects) repeated for program years 1 to n_years.
po_ramp_years <- function(steady, start_year = 2028L, n_years = 3L) {
  st <- data.table::as.data.table(steady)
  if (nrow(st) != 1L) stop("po_ramp_years: steady must have one row.", call. = FALSE)
  cbind(data.table::data.table(year = start_year + seq_len(n_years) - 1L), st[rep(1L, n_years)])
}

# static: data.table with `year` and effect columns. cols: the effect columns to scale (required: a level column scaled by mistake
# would be wrong silently, so no default).
po_ramp_apply <- function(static, prm = cm_params(), start_year = 2028L, cols, share_col = "public_share_ng") {
  st <- data.table::as.data.table(static)
  if (!"year" %in% names(st)) stop("po_ramp_apply: static needs a year column.", call. = FALSE)
  if (missing(cols) || !is.character(cols) || !length(cols) || !all(cols %in% names(st)) || any(cols %in% c("year", share_col)))
    stop("po_ramp_apply: cols must name the effect columns of static (not year or the share column).", call. = FALSE)
  if (share_col %in% names(st) && any(st[[share_col]] > 0.5, na.rm = TRUE))
    warning(sprintf("po_ramp_apply: public share of nongroup above 50 percent (max %.1f percent, years %s).", 100 * max(st[[share_col]], na.rm = TRUE),
                    paste(st$year[st[[share_col]] > 0.5 & !is.na(st[[share_col]])], collapse = ", ")), call. = FALSE)
  y1 <- prm$po_inertia_y1
  if (is.null(y1) || y1 == 1) return(st)                                   # ramp OFF: static path unchanged
  out <- data.table::copy(st)
  k <- out$year - start_year + 1L; w <- po_ramp_weight(k, y1)
  for (j in cols) data.table::set(out, j = j, value = out[[j]] * w)
  out[, `:=`(program_year = k, ramp_w = w)]
  out[]
}
