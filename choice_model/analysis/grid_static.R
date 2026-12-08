# =============================================================================
# grid_static.R: scenario grid, static 2026, PROMPT v0.1.10 (d72), nothing refit.
# Registration: docs/research/decisions/grid_decisions.md, docs/research/preregistrations/grid_expectations.md
# Arms: grid_schedules() low / mid / high (high = enhanced), permanent offer response, premium loop solved.
# Outputs (results/grid/): grid_static_totals.csv, grid_static_bands.csv, grid_static_ledger.csv, grid_static_log.txt
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/grid_static.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
out_dir <- file.path(root, "results/grid"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
logf <- file.path(out_dir, "grid_static_log.txt"); cat("", file = logf)
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = logf, append = TRUE) }

prm <- cm_params()   # d72
say("preset d72: beta %.4e, theta %.5f, kappa %.4e; git HEAD %s", prm$beta, prm$un_debt_theta, prm$offer_kappa,
    system2("git", c("rev-parse", "--short", "HEAD"), stdout = TRUE))
cl <- applicable_pct_schedules()$current_law_2026
arms <- grid_schedules()
stopifnot(identical(arms$high, applicable_pct_schedules()$enhanced))
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, cl)
say("calibrated base R0 %.4f; base gross credit %.2fB", bc$R0, bc$base_ptc_full$B)

# Grid bands on annual MAGI FPL (the coverage table's primary measure). Credit eligibility itself uses projected income (fpl_proj).
gband <- function(x) data.table::fcase(is.na(x), "NA", x < 138, "0-138", x < 200, "138-200", x <= 400, "200-400", x <= 600, "400-600", default = "600+")
BANDS <- c("0-138", "138-200", "200-400", "400-600", "600+", "NA")
grp <- c("UN", "MCD", "ESI", "MKT", "OFF")

# Coverage by band, esi_priority, modeled population (same construction as p2_coverage()).
cov_band <- function(S, F, e) {
  gs <- cbind(UN = e$sP[, "UN"], MCD = e$sP[, "MCD"], ESI = e$sP[, "ESI"], MKT = rowSums(e$sP[, c("mB", "mS", "mG")]), OFF = rowSums(e$sP[, c("oB", "oS", "oG")])) * (S$d$wgt / 1e6)
  gf <- p2_family_groups(F, e$fP, e$fk)$esi_priority
  b <- c(gband(S$d$fpl), gband(F$fam$hiu$fpl))
  G <- rbind(gs[, grp], gf[, grp])
  r <- data.table::rbindlist(lapply(grp, function(g) data.table::data.table(band = b, group = g, m = G[, g])))[, .(millions = sum(m)), by = .(band, group)]
  r[data.table::CJ(band = BANDS, group = grp), on = c("band", "group")][is.na(millions), millions := 0][]
}

# Complete credit outlay by band (proj_ptc_full() with per-unit vectors kept). $B a year, 2026 dollars.
ptc_band <- function(S, F, V0, sched, fac, dv = NULL) {
  ds <- if (is.null(dv)) 0 * S$d$wgt else dv$ds
  d1 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d1
  d2 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d2
  if (any(ds > 0) && nrow(V0$d0) != nrow(S$d)) stop("ptc_band: V0$d0 is not aligned with S$d (row counts differ).", call. = FALSE)
  vs <- ptcf_s_state(S, eo_s_eval(S, S$d, prm, sched, fac, FALSE), 1 - ds)
  if (any(ds > 0)) vs <- vs + ptcf_s_state(S, eo_s_eval(S, V0$d0, prm, sched, fac, TRUE), ds)
  states <- list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)), list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
                 list(f = V0$f10, k = "2", w = (1 - d1) * d2), list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  vf <- numeric(nrow(F$fam$hiu))
  for (st in states) { if (!any(st$w > 0)) next
    if (!identical(st$f$hiu$fpl, F$fam$hiu$fpl)) stop("ptc_band: offer-state HIU rows are not aligned with F.", call. = FALSE)
    vf <- vf + ptcf_f_state(eo_f_eval(F, st$f, prm, sched, fac, st$k), st$f, fac, st$w, sched) }
  r <- data.table::data.table(band = c(gband(S$d$fpl), gband(F$fam$hiu$fpl)), v = c(vs, vf))[, .(ptc_B = sum(v) / 1e9), by = band]
  r[data.table::data.table(band = BANDS), on = "band"][is.na(ptc_B), ptc_B := 0][]
}

cb0 <- cov_band(bc$S, bc$F, bc$base_eval)
pb0 <- ptc_band(bc$S, bc$F, bc$V0, cl, tier_factor(1))
if (abs(sum(pb0$ptc_B) - bc$base_ptc_full$B) > 1e-6) stop("base credit by band does not sum to base_ptc_full", call. = FALSE)

tots <- list(); bands <- list(); leds <- list()
for (a in names(arms)) {
  say("arm %s: score_policy (permanent offers)", a)
  out <- score_policy(bc, list(label = a, sched_scen = arms[[a]], offers = list(mode = "perm")), include = c("state", "eval"))
  ss <- out$state; e <- out$eval; fac <- out$premiums$factors_scen; dv <- out$offers$drop_vectors
  cb <- cov_band(ss$S, ss$F, e); pb <- ptc_band(ss$S, ss$F, ss$V0, arms[[a]], fac, dv)
  # Checks: band sums against score_policy's own totals.
  cv <- out$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL"]
  chk_cov <- max(abs(cb[, .(m = sum(millions)), by = group][cv[group %in% grp], on = "group"][, m - scen]))
  chk_ptc <- abs(sum(pb$ptc_B) - out$ptc$full$scen_B)
  say("  checks: coverage band sums vs score_policy max |diff| %.2e; credit band sum vs ptc_full %.2e", chk_cov, chk_ptc)
  if (chk_cov > 1e-9 || chk_ptc > 1e-6) stop("band sums do not reproduce the totals", call. = FALSE)
  d <- merge(cb, cb0, by = c("band", "group"), suffixes = c("_scen", "_base"))[, d := millions_scen - millions_base]
  w <- data.table::dcast(d, band ~ group, value.var = "d")
  w <- merge(w, merge(pb, pb0, by = "band", suffixes = c("_scen", "_base"))[, .(band, d_ptc_B = ptc_B_scen - ptc_B_base)], by = "band")
  w[, `:=`(arm = a, d_insured = -UN)]
  # Net federal cost by band (apportioned, registered after review): band credit change + Medicaid line x band share of dMCD
  # - exclusion revenue gain x band share of the employer loss. Sums to the total.
  med_B <- out$ledger$medicaid$change_B; exc_B <- out$ledger$esi$revenue_gain_B
  w[, net_B := d_ptc_B + med_B * MCD / sum(MCD) - exc_B * ESI / sum(ESI)]
  if (abs(sum(w$net_B) - (sum(w$d_ptc_B) + med_B - exc_B)) > 1e-6) stop("apportioned net does not sum", call. = FALSE)
  if (abs(sum(w$d_ptc_B) - out$ledger$ptc$change$total_B) > 1e-3) say("  note: ledger PTC gross %.3fB differs from ptc_full %.3fB", out$ledger$ptc$change$total_B, sum(w$d_ptc_B))
  bands[[a]] <- w
  tt <- w[, lapply(.SD, sum), .SDcols = c(grp, "d_ptc_B", "d_insured")][, `:=`(arm = a, bench_pct = out$premiums$bench_pct,
                                                                               offers_lost_m = out$offers$offers_lost_m, ptc_scen_B = out$ptc$full$scen_B)]
  tots[[a]] <- tt
  led <- as.data.table(out$ledger$cy)[, arm := a]; leds[[a]] <- led
  say("  %s: insured %+.3f MKT %+.3f MCD %+.3f ESI %+.3f OFF %+.3f | bench %+.2f%% | gross credit %+.2fB | net federal %+.2fB | offers lost %.3fM",
      a, tt$d_insured, tt$MKT, tt$MCD, tt$ESI, tt$OFF, tt$bench_pct, tt$d_ptc_B, out$ledger$net_change_B, tt$offers_lost_m)
  for (i in seq_len(nrow(w))) say("    %-8s insured %+.3f MKT %+.3f MCD %+.3f ESI %+.3f credit %+.2fB net %+.2fB", w$band[i], w$d_insured[i], w$MKT[i], w$MCD[i], w$ESI[i], w$d_ptc_B[i], w$net_B[i])
  for (i in seq_len(nrow(led))) say("    ledger %-60s %+.2fB", led$line[i], led$change_B[i])
  rm(out, ss, e); invisible(gc())
}
T <- rbindlist(tots); B <- rbindlist(bands); L <- rbindlist(leds, fill = TRUE)
# Registered check: high reproduces the d72 static enhanced run (insured +3.39M, employer -3.50M, gross $48.6B).
hi <- T[arm == "high"]
say("CHECK high vs d72 static enhanced: insured %.2f (3.39), employer %.2f (-3.50), gross %.1f (48.6) -> %s", hi$d_insured, hi$ESI, hi$d_ptc_B,
    if (abs(hi$d_insured - 3.39) < 0.01 && abs(hi$ESI + 3.50) < 0.01 && abs(hi$d_ptc_B - 48.6) < 0.1) "PASS" else "FAIL")
hi_net <- L[arm == "high" & line == "Net federal cost", change_B]
ok <- abs(hi$d_insured - 3.39) < 0.01 && abs(hi$ESI + 3.50) < 0.01 && abs(hi$d_ptc_B - 48.6) < 0.1 && abs(hi_net - 40.8) < 0.1
say("CHECK high net federal %.2f (40.8)", hi_net)
if (!ok) stop("registered high-arm check FAILED: the grid is not reported (grid_decisions.md)", call. = FALSE)
fwrite(T, file.path(out_dir, "grid_static_totals.csv")); fwrite(B, file.path(out_dir, "grid_static_bands.csv")); fwrite(L, file.path(out_dir, "grid_static_ledger.csv"))
say("done")
