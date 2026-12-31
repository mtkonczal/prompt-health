# =============================================================================
# v05_stage3_cbo_paths.R
# Runs frozen v0.4.4 aligned projections (2026-2035) on alternative nongroup
# benchmark premium paths from choice_model/data/cbo_todays_premiums_inputs.csv
# (B = CBO Feb 2026 baseline, A_best = CBO Sep 2025 reading 1, A_fast = reading 2,
# C = actual 2026+2027 KFF then CBO Feb 2026 growth), under full or gradual
# employer response.
#
# Preserves choice_model/R/ and choice_model/settings.R completely untouched.
# Scales only nongroup benchmark dollars (and anchors base R0, b0 by 1/ng_scale)
# so ESI premiums and worker contributions remain on CBO's PGM private path.
#
# Usage:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/comparisons/v05_stage3_cbo_paths.R --path=B --employers=full --tag=v05_pathB_full
# =============================================================================

suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)

opts <- commandArgs(trailingOnly = TRUE)
opt <- function(key, default = NULL) {
  h <- opts[startsWith(opts, paste0("--", key, "="))]
  if (length(h)) sub("^[^=]*=", "", h[1]) else default
}
path_name <- opt("path", "B")
employers <- opt("employers", "full")
align_mkt <- opt("align-mkt", NA_character_)
align_mkt_u65 <- if (!is.na(align_mkt)) as.numeric(align_mkt) else NA_real_
tag <- opt("tag", paste0("v05_path", path_name, "_", employers))
stopifnot(path_name %in% c("B", "A_best", "A_fast", "C", "PROMPT"),
          employers %in% c("full", "gradual"))

# ---- Construct benchmark premium paths identically to cbo_todays_premiums.R ----
inp_csv <- fread(file.path(root, "choice_model/data/cbo_todays_premiums_inputs.csv"),
                 colClasses = list(character = "key"))
v_item <- function(i) { d <- inp_csv[item == i]; setNames(d$value, d$key) }
Y <- 2026:2035
byyear <- function(i) unname(v_item(i)[as.character(Y)])
chain <- function(start, growth) start * cumprod(1 + growth / 100)
k <- function(y) v_item("kff_benchmark")[[as.character(y)]]
g <- function(y) v_item("cbo_feb2026_benchmark_growth")[as.character(y)]
sp25 <- byyear("cbo_private_growth_b2025")
sp24 <- byyear("cbo_private_growth_b2024")
ratio25 <- cumprod(1 + sp25 / 100) / cumprod(1 + sp24 / 100)
ratio25[is.na(ratio25)] <- tail(ratio25[!is.na(ratio25)], 1)

P_paths <- list(
  PROMPT = k(2026) * byyear("prompt_bench_factor") * byyear("prompt_idx_H"),
  B      = chain(k(2026), c(0, g(2027:2035))),
  C      = c(k(2026), chain(k(2027), c(0, g(2028:2035)))),
  A_best = byyear("path_best"),
  A_fast = byyear("path_best") * ratio25
)
P_paths <- lapply(P_paths, unname)
target_p <- setNames(P_paths[[path_name]], as.character(Y))
prompt_p <- setNames(P_paths[["PROMPT"]], as.character(Y))
ng_scales <- target_p / prompt_p

cat(sprintf("=== v05_stage3_cbo_paths: path=%s, employers=%s, tag=%s ===\n", path_name, employers, tag))
cat("Year-by-year target benchmark ($/mo age 40) and nongroup scale vs PROMPT:\n")
for (yr in Y) cat(sprintf("  %d: target=$%.2f, PROMPT=$%.2f, ng_scale=%.5f\n",
                          yr, target_p[[as.character(yr)]], prompt_p[[as.character(yr)]], ng_scales[[as.character(yr)]]))

out_dir <- file.path(root, "choice_model/output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
fn <- file.path(out_dir, sprintf("projection_aligned_%s.csv", tag))
if (file.exists(fn)) file.remove(fn)

# ---- Setup 2026 baseline once (frozen v0.4.4 projection tolerances) ----
prm <- cm_params(employer_response = employers, prem_joint_stall_tol = 1e-4, offer_outer_tol = 5e-4)
sch <- applicable_pct_schedules()
p26 <- readRDS(cm_base_file(root, prm$base_file))
plans26 <- build_plan_designs(p26, prm)
S26 <- setup_singles(p26, prm, sch$current_law_2026, plans26)
F26 <- setup_families(p26, prm, sch$current_law_2026, plans26)
if (!is.na(align_mkt_u65)) {
  al26 <- cm_base_align_mkt(S26, F26, prm, sch$current_law_2026, align_mkt_u65)
  S26 <- al26$S; F26 <- al26$F
  cat(sprintf("Applied cm_base_align_mkt(target=%.2fM): MKT=%.4fM, shift=%.5f\n",
              align_mkt_u65, al26$info$level_after, al26$info$c))
}
S26$cal0 <- S26$cal; F26$cal0 <- F26$cal
b26 <- eval_both(S26, F26, prm, sch$current_law_2026, 1)
R0 <- b26$R
b0 <- silver_components(S26, F26, b26)
held26 <- proj_held(S26, F26)
tot26 <- proj_modeled(b26) + held26[c("ESI", "MCD", "MKT", "OFF", "UN")]
ix <- proj_indices(root)
pop <- proj_pop_ratios(root)
cbo <- proj_cbo_baseline(file.path(root, "targets/coverage_targets_long.csv"))
groups <- c("ESI", "MCD", "MKT", "OFF", "UN")
align_groups <- c("MCD", "MKT")
persist_on <- employers == "gradual"

rows_fn <- function(yr, scenario, tot, extra) {
  data.table(year = yr, mode = "aligned", scenario = scenario,
             measure = c(paste0("level_", groups), names(extra)),
             value = c(unname(tot[groups]), unname(unlist(extra))))
}

scale_ng_state <- function(S, F, p, sc) {
  if (abs(sc - 1) < 1e-12) return(list(S = S, F = F, p = p))
  S$d[, bench_own := bench_own * sc]
  F$fam$hiu[, base21 := base21 * sc]
  p[, pe_slcsp_tu := pe_slcsp_tu * sc]
  for (nm in intersect(c("ra_bench21", "ra_s_min"), names(p))) {
    data.table::set(p, j = nm, value = p[[nm]] * sc)
  }
  list(S = S, F = F, p = p)
}

offer_state <- NULL
for (yr in Y) {
  t_yr <- proc.time()[["elapsed"]]
  ixy <- ix[year == yr]
  sc <- ng_scales[[as.character(yr)]]
  inp <- proj_inputs(p26, prm, sch, ixy, pop)
  ob <- proj_build(inp, S26, F26)
  scaled <- scale_ng_state(ob$S, ob$F, inp$p, sc)
  S <- scaled$S; F <- scaled$F; inp$p <- scaled$p
  prm_t <- inp$prm; cl <- inp$sched$current_law; enh <- inp$sched$enhanced
  held <- proj_held(S, F)

  # Anchor base insurer claim/premium ratio and base CSR load to the rescaled nongroup benchmark
  R0_t <- R0 / sc
  b0_t <- list(Rstd = b0$Rstd / sc, L = b0$L / sc)
  cst <- c(MCD = 0, MKT = 0, ESI = 0, OFF = 0)[align_groups]

  if (yr > 2026L) {
    tgt <- tot26[align_groups] + unlist(cbo[year == yr, ..align_groups]) - unlist(cbo[year == 2026, ..align_groups])
    n_mod <- sum(S$d$wgt) / 1e6 + sum(F$fam$mem$wgt) / 1e6
    settled <- FALSE
    for (outer in 1:12) {
      al <- proj_align(S, F, cst)
      bl <- proj_baseline(yr, al$S, al$F, prm_t, cl, R0_t, b0_t)
      e <- bl
      for (inner in 1:12) {
        mod <- proj_modeled(e)[align_groups]; gap <- tgt - (mod + held[align_groups])
        if (max(abs(gap)) < 0.005) break
        cst[align_groups] <- cst[align_groups] + (log(mod + gap) - log(mod)) / (1 - mod / n_mod)
        al <- proj_align(S, F, cst)
        e <- eval_both(al$S, al$F, prm_t, cl, bl$factors)
      }
      if (inner == 1L) { settled <- TRUE; break }
    }
    if (!settled) stop(sprintf("%d: alignment did not settle", yr), call. = FALSE)
    S <- al$S; F <- al$F
  } else {
    # In 2026, if sc != 1 (A_best / A_fast), align 2026 MCD/MKT to observed 2026 baseline levels at the rescaled benchmark
    if (abs(sc - 1) < 1e-12) {
      bl <- proj_baseline(yr, S, F, prm_t, cl, R0_t, b0_t)
    } else {
      tgt <- tot26[align_groups]
      n_mod <- sum(S$d$wgt) / 1e6 + sum(F$fam$mem$wgt) / 1e6
      settled <- FALSE
      for (outer in 1:12) {
        al <- proj_align(S, F, cst)
        bl <- solve_premiums(al$S, al$F, prm_t, cl, R0_t, verbose = FALSE, b0 = b0_t)
        if (is.null(bl$factors)) bl$factors <- c(B = bl$phi, S = bl$phi, G = bl$phi)
        e <- bl
        for (inner in 1:12) {
          mod <- proj_modeled(e)[align_groups]; gap <- tgt - (mod + held[align_groups])
          if (max(abs(gap)) < 0.005) break
          cst[align_groups] <- cst[align_groups] + (log(mod + gap) - log(mod)) / (1 - mod / n_mod)
          al <- proj_align(S, F, cst)
          e <- eval_both(al$S, al$F, prm_t, cl, bl$factors)
        }
        if (inner == 1L) { settled <- TRUE; break }
      }
      if (!settled) stop("2026 rescaled alignment did not settle", call. = FALSE)
      S <- al$S; F <- al$F
    }
  }

  tot_b <- proj_modeled(bl) + held[groups]
  bhp_people <- ledger_bhp_people(S, F)
  state_program_base <- ledger_bhp_1332(S, F, bl, bl$factors, cl, yr, bhp_people)
  V0f <- eo_setup(S, F, prm_t)
  ptcf_b <- proj_ptc_full(S, F, prm_t, V0f, cl, bl$factors)$B
  Wd <- fm_dual_weights(F$fam); dual_b <- sum(bl$fP * Wd) / 1e6

  eoh <- list(V0 = V0f, h = eo_holders(inp$p, S, F, prm_t))
  gain <- if (isTRUE(prm_t$offer_two_way)) eo_gain_universe(S, F, inp$p, prm_t, ob$plans)
  e <- eo_scenario(S, F, prm_t, cl, enh, R0_t, eo_kappa(prm_t, "perm"),
                   V0 = eoh$V0, h = eoh$h, phi_base = bl$factors, b0 = b0_t, gain = gain,
                   verbose = FALSE, P_prev = offer_state$P_prev, P0_override = offer_state$P0)
  if (persist_on) {
    offer_state <- list(P_prev = e$P_state,
                        P0 = if (is.null(offer_state)) e$P0_state else offer_state$P0)
  }
  fac <- if (is.null(e$factors)) e$phi else e$factors
  dv <- if (is.null(gain)) eo_drop_vectors(e$holders, S, F) else e$dv
  e_nd <- if (is.null(gain)) ledger_fixed_offer_eval(S, F, prm_t, enh, fac, e, dv) else eval_both(S, F, prm_t, enh, fac)

  Sx <- if (is.null(gain)) S else gain$S
  Fx <- if (is.null(gain)) F else gain$F
  variants <- if (is.null(e$V0)) V0f else e$V0
  dual_weights <- if (is.null(gain)) Wd else fm_dual_weights(Fx$fam)
  tot <- proj_modeled(e) + held[groups]
  pf <- proj_ptc_full(Sx, Fx, prm_t, variants, enh, fac, dv)$B
  dual <- sum(e$fP * dual_weights) / 1e6
  lp <- ledger_path_lines(Sx, Fx, bl, e, yr, prm, e_nd = e_nd, income_index = ixy$I, esi_index = ixy$H)
  dif <- proj_state_program_nominal(ledger_bhp_1332(Sx, Fx, e, fac, enh, yr, bhp_people) - state_program_base, ixy)
  net <- (pf - ptcf_b) * ixy$I + lp$medicaid_change_B - lp$esi_revenue_gain_B + sum(dif)

  out_b <- rows_fn(yr, "baseline", tot_b, list(
    ng_scale = sc, target_bench_mo40 = target_p[[as.character(yr)]],
    actual_bench_mo40 = 625 * sc * bl$factors[["S"]] * ixy$H,
    bench_factor = bl$factors[["S"]], ptc_full_outlay_nominal_b = ptcf_b * ixy$I,
    dual_esi_mcd_modeled = dual_b, level_MCD_any_source = tot_b[["MCD"]] + dual_b,
    idx_I = ixy$I, idx_H = ixy$H))
  out_p <- rows_fn(yr, "perm_offers", tot, list(
    ng_scale = sc,
    bench_factor = tier_factor(fac)[["S"]],
    bench_pct = 100 * (tier_factor(fac)[["S"]] / bl$factors[["S"]] - 1),
    d_insured = -(tot[["UN"]] - tot_b[["UN"]]),
    d_marketplace = tot[["MKT"]] - tot_b[["MKT"]],
    d_medicaid = tot[["MCD"]] - tot_b[["MCD"]],
    d_outside = tot[["OFF"]] - tot_b[["OFF"]],
    d_employer = tot[["ESI"]] - tot_b[["ESI"]],
    dual_esi_mcd_modeled = dual,
    d_medicaid_any_source = (tot[["MCD"]] + dual) - (tot_b[["MCD"]] + dual_b),
    offers_lost_m = e$passes[.N, offers_lost_m],
    d_ptc_full_nominal_b = (pf - ptcf_b) * ixy$I,
    led_medicaid_change_nominal_b = lp$medicaid_change_B,
    led_esi_revenue_gain_nominal_b = lp$esi_revenue_gain_B,
    led_bhp_change_nominal_b = dif[["bhp"]],
    led_section1332_change_nominal_b = dif[["section1332"]],
    net_federal_nominal_b = net))

  fwrite(rbind(out_b, out_p), fn, append = file.exists(fn))
  cat(sprintf("  %d (%.1fs): actual_bench=$%.1f (target $%.1f) | ins=%+.3fM, mkt=%+.3fM, esi=%+.3fM, bench=%+.2f%%, net=$%.2fB\n",
              yr, proc.time()[["elapsed"]] - t_yr,
              625 * sc * bl$factors[["S"]] * ixy$H, target_p[[as.character(yr)]],
              -(tot[["UN"]] - tot_b[["UN"]]), tot[["MKT"]] - tot_b[["MKT"]],
              tot[["ESI"]] - tot_b[["ESI"]],
              100 * (tier_factor(fac)[["S"]] / bl$factors[["S"]] - 1), net))
  rm(ob, scaled, S, F, Sx, Fx, inp, eoh, gain, e, e_nd); invisible(gc())
}

res_all <- fread(fn)
p <- dcast(res_all[scenario == "perm_offers"], year ~ measure, value.var = "value")[order(year)]
fy <- 0.25 * shift(p$net_federal_nominal_b) + 0.75 * p$net_federal_nominal_b
cat(sprintf("\nDONE %s (%s): CY2026 ins=%+.3fM, net=$%.2fB | FY2027-35 net=$%.2fB\n",
            path_name, employers, p[year == 2026, d_insured], p[year == 2026, net_federal_nominal_b],
            sum(fy[p$year %in% 2027:2035])))
