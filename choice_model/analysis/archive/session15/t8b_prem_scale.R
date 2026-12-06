# =============================================================================
# t8b_prem_scale.R  (session 15c, task t8b: price-vintage test)
# ANALYSIS ONLY. A copy of t2_cost_match.R "base" mode with ONE addition: every
# nongroup base premium and benchmark is multiplied by HISIM_PREM_SCALE (default 1)
# by scaling PolicyEngine's tax-unit SLCSP (pe_slcsp_tu) in the person file before
# the model builds anything (person_benchmark() then scales the state base21,
# bench_own and the family base21 identically). No shared code is touched.
# Everything downstream is recalibrated at the scaled prices: shifters (setup_*),
# R0 (claims / premium revenue, claims unchanged), the premium loop and the offer
# response. NOT recalibrated: beta, theta, spend_scale, offer_kappa (defaults).
# Contributions (applicable % x income) are not scaled, so the credit falls by more
# than the benchmark in percent terms.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 HISIM_PREM_SCALE=0.9 Rscript choice_model/analysis/t8b_prem_scale.R
# Original t2 header follows.
# =============================================================================
# =============================================================================
# t2_cost_match.R   (session 15, task 2: match the cost side)
#
# Mode "base" (default): base-year (2026 dollars, annual) premium tax credit
# (PTC) outlays for the modeled pool under current law vs enhanced credits,
# with the permanent employer offer response (HISIM_OFFERS=1 kappa), split as
# CBO 60437 splits them:
#   - new marketplace enrollees (average credit, total, by FPL band),
#   - people enrolled under current law (incumbents: change in their credit),
#   - share of enrollees in fully subsidized plans (net premium = 0),
#   - share of the cost increase going to new enrollees and to < 400% FPL.
# Run at two premium paths: the model's solved path and CBO's (benchmark
# factor forced to 0.924, tier factors scaled as in premium_coverage_check.R).
#
# Decomposition (unit = single person or family HIU; all probability-weighted):
#   N_i = marketplace persons (sum of P over mB, mS, mG times persons on it),
#   D_i = credit dollars  = sum_t P_t * min(credit, gross premium of tier t).
#   new_i = max(0, N_enh_i - N_base_i): people in the marketplace under the
#   enhanced credits beyond the unit's current-law marketplace probability
#   (the net flow into the marketplace; gross entrants and leavers within a
#   unit are netted, so with offers dropping this slightly understates gross
#   entrants and leavers). New dollars = D_enh_i * new_i / N_enh_i (new
#   enrollees assumed to buy the same tier mix as the unit's enhanced
#   enrollees). Incumbent change = D_enh_i - new dollars - D_base_i.
# The offer response is applied by mixing four (families) or two (singles)
# offer states with the drop probabilities, each state with its own credit
# eligibility (dropped-offer people become credit-eligible). This is more
# complete than analysis/premium_coverage_check.R's ptc_outlay(), which uses
# the undropped state's credits only.
# Left out, as in the checker: worker-ESI plus family-marketplace (SMk)
# alternatives (credit not returned separately).
#
# Mode "proj <projection csv> [<csv> ...]": compare projection-year credit
# outlays with CBO 61734 (Table 1) and S.3385.
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 Rscript choice_model/analysis/t2_cost_match.R base
#   Rscript choice_model/analysis/t2_cost_match.R proj choice_model/output/projection_aligned_s15t2.csv
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
a <- commandArgs(trailingOnly = TRUE)
mode <- if (length(a) >= 1) a[1] else "base"
out_dir <- file.path(root, "choice_model/output")
stamp <- paste0(format(Sys.time(), "%Y%m%d_%H%M%S"), "_x", Sys.getenv("HISIM_PREM_SCALE", "1"))

# ---- CBO targets (references/score_matching_inventory.md, Rank 1) ---------------------------
cbo_bands <- data.table(band = c("400-499", "500-599", "600-749", "750+"),
                        cbo_enrollees_m = c(1.4, 1.0, 0.7, 0.4), cbo_avg = c(4190, 2980, 2560, 2030), cbo_cost_b = c(58.1, 29.0, 17.1, 8.9))
cbo_lt400 <- data.table(band = "<400", cbo_enrollees_m = 3.4, cbo_avg = 7510, cbo_cost_b = 255.4)
cbo_tbl <- rbind(cbo_lt400, cbo_bands)
cbo_61734 <- data.table(fy = 2026:2035, outlays_b = c(24.639, 26.266, 24.098, 26.598, 28.304, 29.869, 31.999, 33.470, 34.745, 35.714),
                        deficit_b = c(23.417, 31.919, 30.382, 31.154, 32.814, 35.120, 38.754, 40.285, 42.044, 43.922))
cbo_s3385 <- data.table(fy = 2026:2028, outlays_b = c(17.053, 27.533, 23.220))

if (mode == "proj") {
  # Projection-year comparison (calendar-year model outputs vs fiscal-year CBO lines).
  fs <- a[-1]; stopifnot(length(fs) >= 1)
  x <- rbindlist(lapply(fs, fread))
  # NewPath Phase 1: run_projection.R now writes the COMPLETE credit outlay (ptc_full_*) as the headline and the
  # own-marketplace-alternatives-only figure as ptc_ownmkt_only_* (older files: ptc_outlay_nominal_b etc., own-marketplace only).
  # Use the complete figure when the file has it; label which one is used. Columns are renamed to the generic names below.
  legacy <- c(ptc_outlay_nominal_b = "ptc_ownmkt_only_outlay_nominal_b", d_ptc_nominal_b = "d_ptc_ownmkt_only_nominal_b",
              ptc_outlay_2026inc_b = "ptc_ownmkt_only_outlay_2026inc_b")
  x[measure %in% names(legacy), measure := legacy[measure]]
  kind <- if (any(x$measure == "ptc_full_outlay_nominal_b")) "ptc_full" else "ptc_ownmkt_only"
  cat(sprintf("PTC figure used: %s (%s)\n", kind, if (kind == "ptc_full") "complete outlay, proj_ptc_full()" else "own-marketplace alternatives only; excludes SM1/SM2 and offer-dropped states"))
  gen <- c(setNames(c("ptc_outlay_nominal_b", "d_ptc_nominal_b", "ptc_outlay_2026inc_b"),
                    c(sprintf("%s_outlay_nominal_b", kind), sprintf("d_%s_nominal_b", kind), sprintf("%s_outlay_2026inc_b", kind))))
  x <- x[measure %in% names(gen)][, measure := gen[measure]]
  w <- dcast(x, year + scenario ~ measure, value.var = "value")
  base <- w[scenario == "baseline", .(year, base_ptc_nominal_b = ptc_outlay_nominal_b)]
  w <- merge(w[scenario != "baseline"], base, by = "year")
  w[, d_ptc_calc := ptc_outlay_nominal_b - base_ptc_nominal_b]
  setorder(w, scenario, year)
  print(w, digits = 4)
  fwrite(w, file.path(out_dir, sprintf("s15_t2_projection_ptc_%s.csv", stamp)))
  cat("Wrote projection summary. CBO 61734 outlays (FY):\n"); print(cbo_61734)
  quit(save = "no")
}

# ---- Base-year setup -------------------------------------------------------------------------
rdir <- Sys.getenv("CM_R_DIR", file.path(root, "choice_model/R"))
for (f in sort(list.files(rdir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_env(); sch <- applicable_pct_schedules()
stopifnot(Sys.getenv("HISIM_OFFERS") == "1")
prog <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
t0 <- Sys.time()
prog("defaults: beta %.3g theta %.3f spend_scale %.4f kappa %.3e silver_load %s mcd_credit_bar %s off_dominance %s", prm$beta, prm$un_debt_theta,
     prm$spend_scale, prm$offer_kappa, isTRUE(prm$silver_load), isTRUE(prm$mcd_credit_bar), isTRUE(prm$off_dominance))
p <- readRDS(cm_base_file_from_env(root))
pscale <- as.numeric(Sys.getenv("HISIM_PREM_SCALE", "1")); stopifnot(is.finite(pscale), pscale > 0)
p <- data.table::copy(p); p[, pe_slcsp_tu := pe_slcsp_tu * pscale]
prog("PREMIUM SCALE %.3f applied to pe_slcsp_tu (all base premiums and benchmark)", pscale)
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
prog("setup done (%.1f min); R0 %.4f", as.numeric(difftime(Sys.time(), t0, units = "mins")), b$R)
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
kap <- prm$offer_kappa
e <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, kap, V0 = V0, h = h, base = b)
prog("model scenario solved: benchmark factor %.4f, offers lost %.2fM (%.1f min elapsed)", e$phi, e$passes[.N, offers_lost_m],
     as.numeric(difftime(Sys.time(), t0, units = "mins")))


# ---- t8b extras: coverage, premium response, R0 ------------------------------------------------
grp_tot <- function(x) rbind(x$s_enr[, .(group, n = predicted)], x$f_enr[, .(group, n = predicted)])[, .(m = sum(n) / 1e6), by = group]
gb <- grp_tot(b); ge <- grp_tot(e)
cov_tab <- merge(gb, ge, by = "group", suffixes = c("_base", "_enh"))[, `:=`(scale = pscale, chg = m_enh - m_base)]
print(cov_tab)
ext <- data.table(scale = pscale, R0 = b$R, phi = e$phi, offers_lost_m = e$passes[.N, offers_lost_m],
                  insured_base_m = sum(gb[group != "UN", m]), insured_enh_m = sum(ge[group != "UN", m]),
                  un_base_m = gb[group == "UN", m], un_enh_m = ge[group == "UN", m],
                  mkt_base_m = gb[group == "MKT", m], mkt_enh_m = ge[group == "MKT", m])
print(ext)
fwrite(cov_tab, file.path(out_dir, sprintf("s15_t8b_coverage_%s.csv", stamp)))
fwrite(ext, file.path(out_dir, sprintf("s15_t8b_extras_%s.csv", stamp)))

mk <- c("mB", "mS", "mG"); tn <- c("B", "S", "G")

# Unit-level marketplace persons (N), credit dollars (D), fully subsidized persons (FS) in one offer state.
# Singles: one row per person. Families: one row per HIU; persons = members on the marketplace alternative.
s_state <- function(ev, wt) {
  d <- S$d; sp <- ev$sp
  cred <- sapply(tn, function(t) pmin(sp$ptc, sp$gross[, t]))
  list(N = wt * d$wgt * rowSums(ev$P[, mk]), D = wt * d$wgt * rowSums(ev$P[, mk] * cred),
       FS = wt * d$wgt * rowSums(ev$P[, mk] * (sp$C[, mk] <= 0)),
       BM = wt * d$wgt * rowSums(ev$P[, mk]) * sp$gross[, "S"],            # benchmark (silver) gross premium dollars, same weights as D
       AGE = wt * d$wgt * rowSums(ev$P[, mk]) * d$A_AGE)                   # age-weighted persons (singles only)
}
# Families include the worker-ESI + family-marketplace alternatives (SM1*, SM2*): the non-takers buy a marketplace
# plan with a credit on their own benchmark (ptc_k, recomputed here exactly as fm_premiums() does, since it does not return it).
f_state <- function(ev, fam, fac, wt, sched) {
  fv <- tier_factor(fac); fw <- fam$hiu$W / fam$hiu$n_mod; fp <- ev$fp; hu <- fam$hiu
  mem <- if (is.null(fam$mem)) F$fam$mem else fam$mem   # offer-state variants carry hiu only (memory cut); member covers do not depend on the offer state
  npers <- function(al) { ty <- fm_member_type(al, fm_member_cover(mem, al)); c(rowsum(mem$wgt * (ty == "MKT"), mem$h, reorder = TRUE)) }
  acc <- list(N = 0, D = 0, FS = 0, BM = 0, AGE = 0)
  add_alt <- function(al, pt, gr, tier) {          # al: alternative name; pt: credit; gr: gross premium (this tier)
    pr <- ev$P[, al]; np <- npers(al); net <- pmax(gr - pt, 0)
    acc$N <<- acc$N + wt * pr * np; acc$D <<- acc$D + wt * fw * pr * pmin(pt, gr)
    acc$FS <<- acc$FS + wt * pr * np * (net <= 0); acc$BM <<- acc$BM + wt * fw * pr * (if (tier == "S") gr else 0)
  }
  g_on <- sweep(fp$gross1[, mk], 2, unlist(fv[tn]), "*")
  for (j in 1:3) add_alt(mk[j], fp$ptc, g_on[, j], tn[j])
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * fv[["S"]] * hu[[paste0("rate_elig_x", k)]], 1, sched)
    for (j in 1:3) add_alt(paste0("SM", k, tn[j]), ptc_k, fp$gross1[, paste0("SM", k, tn[j])] * fv[[tn[j]]], tn[j])
  }
  acc
}
addl <- function(x, y) Map(`+`, x, y)

# Unit metrics under a schedule and premium factor, mixing offer states by drop vectors dv (NULL: no drops).
metrics <- function(sched, fac, dv = NULL) {
  ds <- if (is.null(dv)) 0 * S$d$wgt else dv$ds
  d1 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d1
  d2 <- if (is.null(dv)) numeric(nrow(F$fam$hiu)) else dv$d2
  s1 <- eo_s_eval(S, S$d, prm, sched, fac, FALSE)
  sm <- s_state(s1, 1 - ds)
  if (any(ds > 0)) sm <- addl(sm, s_state(eo_s_eval(S, V0$d0, prm, sched, fac, TRUE), ds))
  states <- list(list(f = F$fam, k = character(0), w = (1 - d1) * (1 - d2)), list(f = V0$f01, k = "1", w = d1 * (1 - d2)),
                 list(f = V0$f10, k = "2", w = (1 - d1) * d2), list(f = V0$f00, k = c("1", "2"), w = d1 * d2))
  fm <- NULL
  for (st in states) {
    if (!any(st$w > 0)) next
    r <- f_state(eo_f_eval(F, st$f, prm, sched, fac, st$k), st$f, fac, st$w, sched)
    fm <- if (is.null(fm)) r else addl(fm, r)
  }
  list(s = sm, f = fm)
}

# Band by projected FPL (the income the model uses for credits).
band_of <- function(f) cut(f, c(-Inf, 100, 150, 200, 250, 300, 400, 500, 600, 750, Inf), right = FALSE,
                           labels = c("<100", "100-149", "150-199", "200-249", "250-299", "300-399", "400-499", "500-599", "600-749", "750+"))
fpl_s <- S$d$fpl_proj; fpl_f <- F$fam$hiu$fpl_proj

decompose <- function(enh, base, label) {
  one <- function(en, bs, fpl) {
    new <- pmax(0, en$N - bs$N); share <- ifelse(en$N > 0, pmin(new / en$N, 1), 0)
    data.table(band = band_of(fpl), N_base = bs$N, N_enh = en$N, D_base = bs$D, D_enh = en$D, FS_enh = en$FS, FS_base = bs$FS,
               new_N = new, new_D = en$D * share, new_FS = en$FS * share, new_BM = en$BM * share)
  }
  x <- rbind(one(enh$s, base$s, fpl_s), one(enh$f, base$f, fpl_f))
  x[, inc_D_change := D_enh - new_D - D_base]
  g <- x[, lapply(.SD, sum), by = band, .SDcols = setdiff(names(x), "band")]
  tot <- g[, lapply(.SD, sum), .SDcols = setdiff(names(g), "band")][, band := "ALL"]
  g <- rbind(g[order(band)], tot, fill = TRUE)
  g[, `:=`(path = label, new_enrollees_m = new_N / 1e6, avg_new_credit = new_D / new_N, new_cost_b = new_D / 1e9,
           incumbent_change_b = inc_D_change / 1e9, total_change_b = (D_enh - D_base) / 1e9, base_outlay_b = D_base / 1e9, enh_outlay_b = D_enh / 1e9,
           mkt_base_m = N_base / 1e6, mkt_enh_m = N_enh / 1e6, fs_share_enh = FS_enh / N_enh, fs_share_new = new_FS / new_N,
           avg_new_benchmark = new_BM / new_N)]
  g[, .(path, band, new_enrollees_m, avg_new_credit, new_cost_b, incumbent_change_b, total_change_b, base_outlay_b, enh_outlay_b, mkt_base_m, mkt_enh_m,
        fs_share_enh, fs_share_new, avg_new_benchmark)]
}

base_m <- metrics(sch$current_law_2026, 1)
chk_base <- (sum(base_m$s$N) + sum(base_m$f$N)) / 1e6
prog("base marketplace persons (modeled, credit alts only): %.2fM vs eval_both MKT %.2fM; base credit outlay $%.2fB (checker: $88.6B)", chk_base,
     sum(b$s_enr[group == "MKT", predicted]) + sum(b$f_enr[group == "MKT", predicted]), (sum(base_m$s$D) + sum(base_m$f$D)) / 1e9)

# Path 1: the model's solved premium path (drops from the solved scenario).
dv_m <- eo_drop_vectors(e$holders, S, F)
enh_m <- metrics(sch$enhanced, e$factors, dv_m)
res <- decompose(enh_m, base_m, "model_path")
chk_enh <- (sum(enh_m$s$N) + sum(enh_m$f$N)) / 1e6
prog("model path: enhanced marketplace persons %.2fM vs scenario MKT %.2fM; elapsed %.1f min", chk_enh,
     sum(e$s_enr[group == "MKT", predicted]) + sum(e$f_enr[group == "MKT", predicted]), as.numeric(difftime(Sys.time(), t0, units = "mins")))

# Path 2: CBO's benchmark premium (-7.6%): tier factors scaled so the benchmark (silver) factor is 0.924, drops recomputed at that factor.
fac_for <- function(lp, phi_b) if (is.null(lp$factors)) phi_b else lp$factors * (phi_b / lp$factors[["S"]])
fac_c <- fac_for(e, 0.924)
wb <- eo_wtp(S, F, V0, prm, sch$current_law_2026, 1)
pick <- function(w) { out <- numeric(nrow(h)); for (s in c("s", "f1", "f2")) out[h$src == s] <- w[[s]][h[src == s, row]]; out }
ws <- eo_wtp(S, F, V0, prm, sch$enhanced, fac_c)
hd_c <- eo_drop_probs(h, pick(ws) - pick(wb), kap)
dv_c <- eo_drop_vectors(hd_c, S, F)
enh_c <- metrics(sch$enhanced, fac_c, dv_c)
res <- rbind(res, decompose(enh_c, base_m, "cbo_premium_path"))
prog("CBO path: offers lost %.2fM; elapsed %.1f min", sum(hd_c$wgt * hd_c$d) / 1e6, as.numeric(difftime(Sys.time(), t0, units = "mins")))

# Fixed premium (static: factor 1, no drops) as a reference row.
enh_s <- metrics(sch$enhanced, 1, NULL)
res <- rbind(res, decompose(enh_s, base_m, "static_no_response"))

fwrite(res, file.path(out_dir, sprintf("s15_t8b_bands_%s.csv", stamp)))

# ---- Summary vs CBO -------------------------------------------------------------------------
all <- res[band == "ALL"]
lt <- res[, .(grp = ifelse(band %in% c("400-499", "500-599", "600-749", "750+"), "ge400", "lt400"), band, path, new_cost_b, total_change_b, new_enrollees_m)]
sm <- lt[band != "ALL", .(new_cost_b = sum(new_cost_b), total_change_b = sum(total_change_b), new_m = sum(new_enrollees_m)), by = .(path, grp)]
summ <- merge(all[, .(path, new_enrollees_m, avg_new_credit, new_cost_b, incumbent_change_b, total_change_b, base_outlay_b, enh_outlay_b, fs_share_enh, fs_share_new)],
              dcast(sm, path ~ grp, value.var = c("new_cost_b", "total_change_b")), by = "path")
summ[, `:=`(new_share_of_increase = new_cost_b / total_change_b, lt400_share_of_new_cost = new_cost_b_lt400 / new_cost_b,
            lt400_share_of_total_increase = total_change_b_lt400 / total_change_b)]
# Unit scaling: CBO averages are nominal, 2025-2034 (calendar 2026-2034 for the model's index). Premium index H and income index I (R/13_projection.R).
ix <- proj_indices(root)
scale_H <- ix[year %in% 2026:2034, mean(H)]; scale_I <- ix[year %in% 2026:2034, mean(I)]
summ[, `:=`(avg_new_credit_scaled_H = avg_new_credit * scale_H, avg_new_credit_scaled_I = avg_new_credit * scale_I,
            scale_H = scale_H, scale_I = scale_I)]
fwrite(summ, file.path(out_dir, sprintf("s15_t8b_summary_%s.csv", stamp)))
options(width = 220)
cat("\nSummary (annual, 2026 dollars unless scaled):\n"); print(summ, digits = 4)
cat("\nBy FPL band, model path:\n"); print(res[path == "model_path"], digits = 4)
cat("\nBy FPL band, CBO premium path:\n"); print(res[path == "cbo_premium_path"], digits = 4)
cat("\nCBO 60437 Table 3:\n"); print(cbo_tbl)
prog("done; total %.1f min. Outputs stamped %s", as.numeric(difftime(Sys.time(), t0, units = "mins")), stamp)
