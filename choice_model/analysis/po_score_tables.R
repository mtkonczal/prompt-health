# Public option score tables (pre-registered, docs/research/decisions/public_option_score_decisions.md). Reads the run CSVs written by run_projection.R
# (choice_model/output/projection_aligned_<tag>.csv, one per registered call), writes curated tables to results/public_option/.
# Nothing here changes a model quantity: every number is a difference of run rows against the same pairing's no-option state in the same year.
#   Pairings:  current-law credits: po, po_offers  vs baseline;   enhanced credits: po_enh vs perm_hh, po_enh_offers vs perm_offers.
#   Arms:      no_offer = po / po_enh;  offers = po_offers / po_enh_offers (permanent employer offer response, ruling in the decisions file).
# Public enrollment sums persons in the separately reported on- and off-exchange rows.
# Sign: net cost increments are deficit-increasing positive (a saving is negative). Dollars are nominal billions.
#   convention net = PTC gross change + Medicaid/CHIP change + employer exclusion change (decline part + offer-drop part) + public plan backstop (+ start-up, zero)
#   BOUND net removes employer cash-out on voluntary declines and the Medicaid/CHIP change.
# Fiscal years: FY t = 0.75 CY t + 0.25 CY t-1 (ledger_fiscal); the plan starts in CY2028, so CY2027 and earlier are zero.
# No window total is written for a run with a non-converged year (blank, with the flag column).
# Transition layer (ruling 16, lambda 0.70): the layer's partial-adjustment path (R/15_transition.R, trans_path) applied to each net series with
#   D_ss = insured increment, D_fix = D_ss (no premium-response gate: the plan's premium effect is inside the static run), b_ss = 0, first year 2028 with v = 1.
#   Cost factor(t) = w_inc + (1 - w_inc) X(t)/D_ss (w_inc 0.13, the layer's incumbent share), applied to every line of the net. It does not slow switching to the
#   public plan, so the first years stay overstated (stated in the decisions file). If D_ss <= 0 in a year the factor is 1.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_score_tables.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
out_dir <- "results/public_option"; dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
runs <- data.table(tag = c(paste0("po_H", 1:6), "po_R0", "po_R5"),
                   statute = c("current_law", "current_law", rep("po_benchmark", 4), "current_law", "current_law"),
                   lambda = c(0.25, 0.5, 0.25, 0.5, 0.25, 0.5, 0.25, 0.25), rho = c(rep(0.25, 6), 0, 0.5), wedge = c(0, 0, 0, 0, 0.05, 0.05, 0, 0))
runs[, run := sub("^po_", "", tag)]
sens <- data.table(tag = c("po_S_lambda01", "po_S_dm600", "po_S_dp300", "po_S_rates100", "po_S_bl13", "po_S_bl17", "po_S_util100", "po_S_util110", "po_S_lpo05", "po_S_lpo12", "po_S_exit", "po_S_nogrowth"),
                   change = c("lambda 0.1", "delta -600", "delta +300", "rates_100_100", "blended private 1.3", "blended private 1.7", "util 1.00", "util 1.10", "public load 5%", "public load 12%", "exit bound", "rate-growth path off"))
pairs <- data.table(pairing = rep(c("current_law", "enhanced"), each = 2), arm = rep(c("no_offer", "offers"), 2),
                    scen = c("po", "po_offers", "po_enh", "po_enh_offers"), pair = c("baseline", "baseline", "perm_hh", "perm_offers"))
rd <- function(tag) { f <- sprintf("choice_model/output/projection_aligned_%s.csv", tag); if (file.exists(f)) fread(f) else NULL }
vec <- function(dt, sc, m, yrs) { x <- dt[scenario == sc & measure == m]; r <- setNames(rep(NA_real_, length(yrs)), yrs); r[as.character(x$year)] <- x$value; r }
z <- function(v, yrs, po_start = 2028L) { v[is.na(v) & yrs < po_start] <- 0; v }   # before the plan starts every increment is zero
fy <- function(cy) ledger_fiscal(cy, c(0, cy[-length(cy)]))

# transition factor path for one pairing and arm
trans_factor <- function(yrs, dss, w_inc = 0.13) {
  i <- yrs >= 2028; y <- yrs[i]; d <- dss[i]
  tp <- trans_path(data.table(year = y, D_ss = d, D_fix = d, b_ss = 0, c_ss = 1), Inf, 1, 0, 0.70, 0.70, w_inc)
  f <- rep(NA_real_, length(yrs)); f[!i] <- 0; f[i] <- ifelse(d > 0, tp$cost, 1); f
}

lines_for <- function(dt, s, p, yrs) {
  g <- function(sc, m) if (sc == "baseline") setNames(rep(0, length(yrs)), yrs) else z(vec(dt, sc, m, yrs), yrs)
  ptc <- g(s, "d_ptc_full_nominal_b") - g(p, "d_ptc_full_nominal_b")
  mcd <- g(s, "led_medicaid_change_nominal_b") - g(p, "led_medicaid_change_nominal_b")
  bhp <- g(s, "led_bhp_change_nominal_b") - g(p, "led_bhp_change_nominal_b")
  waiver <- g(s, "led_section1332_change_nominal_b") - g(p, "led_section1332_change_nominal_b")
  esi <- z(vec(dt, s, "po_excl_total_vs_pair_nominal_b", yrs), yrs); dec <- z(vec(dt, s, "po_excl_decline_vs_pair_nominal_b", yrs), yrs); drp <- z(vec(dt, s, "po_excl_drops_vs_pair_nominal_b", yrs), yrs)
  dec_employer_row <- "po_excl_decline_employer_vs_pair_nominal_b"
  dec_employer <- if (any(dt$measure == dec_employer_row)) z(vec(dt, s, dec_employer_row, yrs), yrs) else dec
  gain_chk <- -(g(s, "led_esi_revenue_gain_nominal_b") - g(p, "led_esi_revenue_gain_nominal_b"))
  stopifnot(all(abs(esi - gain_chk) < 1e-6, na.rm = TRUE))                    # exclusion change = difference of the two states' ledger lines
  bk <- z(vec(dt, s, "po_backstop_nominal_b", yrs), yrs); su <- 0 * bk
  conv <- ptc + mcd + esi + bk + su + bhp + waiver
  nf <- g(s, "net_federal_nominal_b") - g(p, "net_federal_nominal_b") + bk
  stopifnot(all(abs(conv - nf) < 1e-6, na.rm = TRUE))                         # ledger identity against the run's own net_federal row
  list(ptc = ptc, medicaid = mcd, bhp = bhp, section1332 = waiver, excl_total = esi, excl_decline = dec, excl_drops = drp, backstop = bk, startup = su, convention = conv, bound = conv - dec_employer - mcd,
       receipts_memo = z(vec(dt, s, "po_receipts_nominal_b", yrs), yrs))
}

net_cy <- list(); net_fy <- list(); win <- list(); cov <- list(); bench <- list(); diag <- list(); head28 <- list()
all_runs <- rbind(runs[, .(tag, kind = "window")], sens[, .(tag, kind = "sens")])
for (k in seq_len(nrow(all_runs))) {
  tag <- all_runs$tag[k]; dt <- rd(tag)
  if (is.null(dt)) { cat("missing run:", tag, "\n"); next }
  yrs <- sort(unique(dt$year)); lab <- sub("^po_", "", tag)
  for (j in seq_len(nrow(pairs))) {
    s <- pairs$scen[j]; p <- pairs$pair[j]; pg <- pairs$pairing[j]; arm <- pairs$arm[j]
    if (!nrow(dt[scenario == s])) next
    key <- list(run = lab, pairing = pg, arm = arm)
    L <- lines_for(dt, s, p, yrs); conv_ok <- all(vec(dt, s, "po_converged", yrs)[yrs >= 2028] == 1, na.rm = TRUE)
    cyl <- rbindlist(lapply(names(L), function(n) data.table(run = lab, pairing = pg, arm = arm, line = n, year = yrs, cy_B = unname(L[[n]]))))
    cyl[, fy_B := fy(cy_B), by = line]
    net_cy[[length(net_cy) + 1]] <- cyl
    # window totals (windows runs only): static and transition layer
    if (all_runs$kind[k] == "window") {
      dins <- z(vec(dt, s, "d_insured", yrs), yrs) - (if (p == "baseline") 0 else z(vec(dt, p, "d_insured", yrs), yrs))
      tf <- trans_factor(yrs, dins)
      for (n in c("convention", "bound")) {
        st <- fy(L[[n]]); tr <- fy(L[[n]] * tf)
        w <- function(sel, v) if (conv_ok) sum(v[sel]) else NA_real_
        win[[length(win) + 1]] <- data.table(run = lab, pairing = pg, arm = arm, net = n, converged_all_years = conv_ok,
                                              FY2026_35_static = w(yrs %in% 2026:2035, st), FY2028_35_static = w(yrs %in% 2028:2035, st),
                                              FY2026_35_transition = w(yrs %in% 2026:2035, tr), FY2028_35_transition = w(yrs %in% 2028:2035, tr),
                                              CY2028_static = w(yrs == 2028, L[[n]]))
      }
    }
    # coverage: increments against the pairing, the leakage counts, insured by FPL band and credit status
    inc <- function(m) z(vec(dt, s, m, yrs), yrs) - (if (p == "baseline") 0 else z(vec(dt, p, m, yrs), yrs))
    cm <- c(insured = "d_insured", marketplace = "d_marketplace", medicaid = "d_medicaid", outside_marketplace = "d_outside", employer = "d_employer")
    cv <- rbindlist(c(lapply(names(cm), function(n) data.table(measure = n, year = yrs, value = unname(inc(cm[[n]])))),
                      lapply(grep("^po_(public|leave|dins)", unique(dt[scenario == s, measure]), value = TRUE), function(m) data.table(measure = sub("^po_", "", m), year = yrs, value = unname(vec(dt, s, m, yrs)))),
                      list(data.table(measure = "public_total_m", year = yrs, value = unname(vec(dt, s, "po_public_on_m", yrs) + vec(dt, s, "po_public_off_m", yrs))))))
    cov[[length(cov) + 1]] <- cbind(data.table(run = lab, pairing = pg, arm = arm), cv)
    bm <- rbindlist(lapply(c("bench_pct", "po_bench_eff_pct_vs_pair", "po_private_silver_pct_vs_pair"), function(m) data.table(measure = m, year = yrs, value = unname(vec(dt, s, m, yrs)))))
    bench[[length(bench) + 1]] <- cbind(data.table(run = lab, pairing = pg, arm = arm), bm)
    dg <- rbindlist(lapply(c(grep("^po_(pubshare|price_ratio)", unique(dt[scenario == s, measure]), value = TRUE), "po_silver_load_private", "po_silver_load_public", "po_relative_risk", "po_converged", "po_q", "po_pi", "offers_lost_m"),
                           function(m) data.table(measure = m, year = yrs, value = unname(vec(dt, s, m, yrs)))))
    diag[[length(diag) + 1]] <- cbind(data.table(run = lab, pairing = pg, arm = arm), dg)
    cy <- 2028L; hl <- c(convention_B = L$convention[yrs == cy], bound_B = L$bound[yrs == cy], insured_M = unname(inc("d_insured")[yrs == cy]), public_total_M = unname((vec(dt, s, "po_public_on_m", yrs) + vec(dt, s, "po_public_off_m", yrs))[yrs == cy]),
                         bench_eff_pct = unname(vec(dt, s, "po_bench_eff_pct_vs_pair", yrs)[yrs == cy]), leave_esi_offered_M = unname(vec(dt, s, "po_leave_esi_offered_m", yrs)[yrs == cy]),
                         leave_mcd_to_public_M = unname(vec(dt, s, "po_leave_mcd_to_public_m", yrs)[yrs == cy]), pubshare_tier_S = unname(vec(dt, s, "po_pubshare_tier_S", yrs)[yrs == cy]),
                         relative_risk = unname(vec(dt, s, "po_relative_risk", yrs)[yrs == cy]), backstop_B = L$backstop[yrs == cy], converged = as.numeric(conv_ok))
    if (all_runs$kind[k] == "window" && length(hl)) head28[[length(head28) + 1]] <- data.table(run = lab, pairing = pg, arm = arm, measure = names(hl), value = unname(hl))
  }
}
wr <- function(l, nm) { x <- rbindlist(l, fill = TRUE); if (nrow(x)) fwrite(x, file.path(out_dir, nm)); invisible(x) }
ncy <- wr(net_cy, "net_cost_by_year.csv"); wn <- wr(win, "window_totals.csv"); cv <- wr(cov, "coverage_by_year.csv"); bm <- wr(bench, "benchmark_by_year.csv"); dg <- wr(diag, "diagnostics_by_year.csv"); h28 <- wr(head28, "cy2028_headline.csv")

# 2030 single-year sensitivities next to H1's own 2030 (single-year effects, never window totals)
sl <- list(); h1 <- rd("po_H1")
one <- function(dt, lab) rbindlist(lapply(seq_len(nrow(pairs)), function(j) {
  s <- pairs$scen[j]; p <- pairs$pair[j]; if (!nrow(dt[scenario == s & year == 2030])) return(NULL)
  yrs <- 2030L; L <- lines_for(dt[year == 2030], s, p, yrs); g <- function(m) unname(vec(dt, s, m, yrs)); gp <- function(m) if (p == "baseline") 0 else unname(vec(dt, p, m, yrs))
  data.table(run = lab, pairing = pairs$pairing[j], arm = pairs$arm[j], convention_B = unname(L$convention), bound_B = unname(L$bound), insured_M = g("d_insured") - gp("d_insured"),
             public_total_M = g("po_public_on_m") + g("po_public_off_m"), bench_eff_pct = g("po_bench_eff_pct_vs_pair"), converged = g("po_converged"))
}))
if (!is.null(h1)) sl[[1]] <- one(h1, "H1 (2030)")
for (k in seq_len(nrow(sens))) { dt <- rd(sens$tag[k]); if (!is.null(dt)) sl[[length(sl) + 1]] <- one(dt, sens$change[k]) }
sx <- rbindlist(sl, fill = TRUE); if (nrow(sx)) fwrite(sx, file.path(out_dir, "sensitivity_2030.csv"))
cat("wrote", out_dir, "\n")
if (nrow(wn)) { cat("\nWindow totals (FY, $B; + = cost):\n"); print(wn[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 1) else v)]) }

# ---- 2028 decomposition (H1 and H2, no-offer arm, both pairings; po_decompose steps a-d in both orders; e Medicaid and f exclusion are the ledger lines) ----
dl <- list()
for (lab in c("H1", "H2")) {
  dt <- rd(paste0("po_", lab)); if (is.null(dt) || !nrow(dt[measure == "po_decomp_fwd_a"])) next
  for (j in which(pairs$arm == "no_offer")) {
    s <- pairs$scen[j]; p <- pairs$pair[j]; yrs <- 2028L
    g <- function(m, sc = s) unname(vec(dt, sc, m, yrs)); L <- lines_for(dt[year == 2028], s, p, yrs)
    for (ord in c("fwd", "rev")) {
      pc <- c(a_benchmark_rule = g(paste0("po_decomp_", ord, "_a")), b_private_price_response = g(paste0("po_decomp_", ord, "_b")), c_plan_mix = g(paste0("po_decomp_", ord, "_c")),
              d_enrollment = g(paste0("po_decomp_", ord, "_d")), e_medicaid = unname(L$medicaid), f_esi_exclusion = unname(L$excl_total), backstop = unname(L$backstop))
      sav <- -sum(pc[pc < 0 & names(pc) != "backstop"])
      dl[[length(dl) + 1]] <- data.table(run = lab, pairing = pairs$pairing[j], order = ord, line = names(pc), cost_B = unname(pc), share_of_gross_savings = unname(-pc / sav),
                                         gross_savings_B = sav, net_B = sum(pc), net_ledger_B = unname(L$convention),
                                         ptc_start_check_B = g("po_decomp_ptc_start") - if (p == "baseline") g("ptc_full_outlay_nominal_b", "baseline") else g("ptc_full_outlay_nominal_b", p),
                                         ptc_end_check_B = g("po_decomp_ptc_end") - g("ptc_full_outlay_nominal_b"))
    }
  }
}
dx <- rbindlist(dl); if (nrow(dx)) { fwrite(dx, file.path(out_dir, "decomposition_2028.csv")); cat("\n2028 decomposition (cost, $B; shares of gross savings):\n"); print(dx[, lapply(.SD, function(v) if (is.numeric(v)) round(v, 3) else v)]) }
