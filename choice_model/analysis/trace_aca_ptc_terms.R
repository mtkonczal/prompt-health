# =============================================================================
# trace_aca_ptc_terms.R
# D34 credit-term trace of the committed d72 enhanced-PTC score.
# Protocol: docs/research/decisions/aca_ptc_trace_decisions.md (5807ee0);
# expectations: docs/research/preregistrations/aca_ptc_trace_expectations.md.
#
# Analysis only. Reruns exactly the calls of run_aca_ptc_reconciliation.R (v4,
# cm_params("d72"), current-law 2026 base, enhanced reform, perm offers), stops
# unless the committed totals and the five entrant bands reproduce at relative
# tolerance 1e-9, then records for every insurance unit x offer state x
# marketplace alternative, under both schedules:
#   B       age-rated benchmark of the credit-eligible covered members
#   RC      required contribution (applicable % x MAGI, x bench_share for singles)
#   floor   max(RC - B, 0)
#   capcut  max(B - RC - G, 0), G = eligible members' premium of the chosen tier
#   C       paid credit as the model computes it
# with an eligibility flag el. On eligible rows C = B - RC + floor - capcut is
# checked; on barred rows C = 0 is checked separately. Nothing here feeds back
# into choices, premiums or offers. The statutory diagnostic for singles with
# bench_share < 1 is a fixed-probability column only.
#
# Usage (repository root, one thread-pinned R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/trace_aca_ptc_terms.R \
#     [--out-dir=results/aca_ptc_reconciliation/trace] [--units-rds=choice_model/output/trace_aca_ptc_terms_units.rds]
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t_start <- Sys.time()
say <- function(...) cat(sprintf("[%6.0fs] ", as.numeric(difftime(Sys.time(), t_start, units = "secs"))), sprintf(...), "\n", sep = "")

args <- commandArgs(trailingOnly = TRUE)
opt <- function(name, default) {
  hit <- grep(paste0("^--", name, "="), args, value = TRUE)
  if (length(hit)) sub(paste0("^--", name, "="), "", hit[1]) else default
}
out_dir <- opt("out-dir", "results/aca_ptc_reconciliation/trace")
units_rds <- opt("units-rds", "choice_model/output/trace_aca_ptc_terms_units.rds")
ref_dir <- "results/aca_ptc_reconciliation"
base_path <- "data/processed/base_file/asec2026_persons_v4.rds"
account_path <- "choice_model/analysis/aca_ptc_accounting.R"
model_files <- sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))
ref_files <- file.path(ref_dir, c("totals.csv", "entrants_cbo.csv", "by_income.csv"))
if (!length(model_files) || any(!file.exists(c(base_path, account_path, ref_files)))) {
  stop("Run from the repository root with the v4 person file and the committed reconciliation tables available.")
}
for (path in model_files) source(path)

tiers <- c("B", "S", "G")
REL_TOL <- 1e-9
checks <- list()
add_check <- function(metric, actual, expected, rel_tol = REL_TOL, abs_floor = 0) {
  actual <- unname(as.numeric(actual)); expected <- unname(as.numeric(expected))
  stopifnot(length(actual) == length(expected))
  tol <- pmax(rel_tol * abs(expected), abs_floor)
  checks[[length(checks) + 1L]] <<- data.table(metric, actual, expected, difference = actual - expected, tolerance = tol,
                                               pass = is.finite(actual - expected) & abs(actual - expected) <= tol)
}
stop_if_failed <- function() {
  ch <- rbindlist(checks)
  bad <- ch[pass == FALSE]
  if (nrow(bad)) {
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
    fwrite(ch, file.path(out_dir, "checks.csv"))
    stop(paste(c("Trace guard failed:", bad[, sprintf("%s (actual %.15g, expected %.15g)", metric, actual, expected)]), collapse = "\n"), call. = FALSE)
  }
}
guard_model <- function(expr) {
  withCallingHandlers(expr, warning = function(w) {
    if (grepl("converg|iteration limit|iter limit|NaN|bracket", conditionMessage(w), ignore.case = TRUE)) stop(conditionMessage(w), call. = FALSE)
  })
}

# ---- 1. Reproduce the committed d72 score -------------------------------------------------
p_raw <- readRDS(base_path)
data.table::setDT(p_raw)
# Linkage columns, copied BEFORE the model touches the file (score_policy can mutate its input).
link <- data.table::copy(p_raw[, .(pid, hiu_id, tu_id, PH_SEQ = tu_id %/% 100, taxunit_ID = tu_id %% 100,
                                   tax_unit_size, A_AGE, GESTFIPS, wgt, pe_slcsp_tu, pe_aca_magi_2026, pe_aca_magi_fpl_pct)])
stopifnot(all(link$taxunit_ID >= 1 & link$taxunit_ID < 100))
params <- cm_params("d72")
schedules <- applicable_pct_schedules()
say("Calibrating d72 on v4 under the 2026 current-law schedule")
base <- guard_model(calibrate_baseline(p_raw, params, schedules$current_law_2026))
say("Scoring the permanent enhanced schedule with endogenous premiums and offers")
score <- guard_model(score_policy(base, list(label = "aca_ptc_trace", sched_scen = schedules$enhanced, offers = list(mode = "perm")),
                                  include = c("state", "eval")))
rm(p_raw); invisible(gc())

ref_tot <- fread(file.path(ref_dir, "totals.csv"))
ref_ent <- fread(file.path(ref_dir, "entrants_cbo.csv"))
ref_inc <- fread(file.path(ref_dir, "by_income.csv"))
ptc <- score$ptc$full
add_check("model_base_ptc_B", ptc$base_B, ref_tot$base_ptc_B)
add_check("model_scen_ptc_B", ptc$scen_B, ref_tot$scen_ptc_B)
add_check("model_dPTC_B", ptc$change_B, ref_tot$dPTC_B)
add_check("model_dPTC_B_vs_48.5505051706376", ptc$change_B, 48.5505051706376)
stop_if_failed()
say("Model score reproduces: base %.10f, reform %.10f, change %.10f $B", ptc$base_B, ptc$scen_B, ptc$change_B)

# ---- 2. Objects and offer states (as aca_ptc_accounting) ----------------------------------
prm <- base$prm
Sb <- base$S; Fb <- base$F; ss <- score$state; Ss <- ss$S; Fs <- ss$F
db <- Sb$d; ds <- Ss$d; hb <- Fb$fam$hiu; hs <- Fs$fam$hiu
stopifnot(is.null(Fb$k), is.null(Fs$k), identical(db$pid, ds$pid), identical(hb$hiu_id, hs$hiu_id),
          identical(db$wgt, ds$wgt), identical(hb$W, hs$W), identical(hb$n_mod, hs$n_mod),
          identical(db$fpl_proj, ds$fpl_proj), identical(hb$fpl_proj, hs$fpl_proj),
          identical(Fb$fam$mem$pid, Fs$fam$mem$pid), identical(Fb$fam$mem$is_o1, Fs$fam$mem$is_o1),
          identical(Fb$fam$mem$is_o2, Fs$fam$mem$is_o2), identical(Fb$fam$mem$on_plan, Fs$fam$mem$on_plan),
          cm_esi_is_flat(prm))
fb <- base$factors_base; fs <- score$premiums$factors_scen
fvb <- unlist(tier_factor(fb)[tiers]); fvs <- unlist(tier_factor(fs)[tiers])
stopifnot(length(fvb) == 3, length(fvs) == 3)
sched_b <- base$sched_base; sched_s <- schedules$enhanced
dv <- score$offers$drop_vectors
if (is.null(dv)) dv <- list(ds = numeric(nrow(ds)), d1 = numeric(nrow(hs)), d2 = numeric(nrow(hs)))
base_absent_s <- ds$elig_esi & !db$elig_esi
base_absent_1 <- hs$offer1 & !hb$offer1
base_absent_2 <- hs$offer2 & !hb$offer2
s_states <- list(list(lab = "none", drop = FALSE, data = ds, w0 = as.numeric(!base_absent_s), w1 = 1 - dv$ds),
                 list(lab = "d1", drop = TRUE, data = ss$V0$d0, w0 = as.numeric(base_absent_s), w1 = dv$ds))
f_states <- list(
  list(lab = "none", drop = character(), fam = Fs$fam, w0 = as.numeric(!base_absent_1 & !base_absent_2), w1 = (1 - dv$d1) * (1 - dv$d2)),
  list(lab = "d1", drop = "1", fam = ss$V0$f01, w0 = as.numeric(base_absent_1 & !base_absent_2), w1 = dv$d1 * (1 - dv$d2)),
  list(lab = "d2", drop = "2", fam = ss$V0$f10, w0 = as.numeric(!base_absent_1 & base_absent_2), w1 = (1 - dv$d1) * dv$d2),
  list(lab = "d12", drop = c("1", "2"), fam = ss$V0$f00, w0 = as.numeric(base_absent_1 & base_absent_2), w1 = dv$d1 * dv$d2))
# Each unit's baseline sits in exactly one state.
stopifnot(all(Reduce(`+`, lapply(s_states, `[[`, "w0")) == 1), all(Reduce(`+`, lapply(f_states, `[[`, "w0")) == 1))

# ---- 3. Credit terms --------------------------------------------------------------------
# Products are formed in the same order as ptc_amount() / cm_premiums() / fm_premiums(), so
# the model's credit must be reproduced exactly; any difference beyond 1e-6 dollars stops the run.
term_fail <- function(what, x) if (length(x) && max(abs(x)) > 1e-6) stop("Term reconstruction failed: ", what, " (max |diff| ", max(abs(x)), ")", call. = FALSE)

single_terms <- function(d, ev, sched, fv) {
  sp <- ev$sp
  ap <- applicable_pct(d$fpl_proj, sched)
  el <- sp$elig_ptc & !is.na(ap)
  magi <- pmax(d$magi_proj, 0)
  # Direct PolicyEngine branch: bench_own is pe_slcsp_tu (rating-area dollars); else base21 x age curve.
  B <- ifelse(el, d$bench_own * fv[["S"]], 0)
  RC <- ifelse(el, ap / 100 * magi * d$bench_share, 0)
  RCf <- ifelse(el, ap / 100 * magi, 0)                     # full tax-unit contribution (statutory diagnostic)
  M <- pmax(B - RC, 0)
  term_fail("single uncapped credit vs model ptc", M - sp$ptc)
  G <- sp$gross[, tiers, drop = FALSE]
  C <- sapply(tiers, function(t) pmin(sp$ptc, G[, t]))
  if (!is.matrix(C)) C <- matrix(C, nrow = nrow(d), dimnames = list(NULL, tiers))
  list(g = list(own = list(alts = paste0("m", tiers), el = el, ap = ap, B = B, RC = RC, RCf = RCf, G = G, C = C,
                           P = ev$P[, paste0("m", tiers), drop = FALSE],
                           price21 = d$base21 * fv[["S"]], rate = d$bench_own / d$base21)))
}

family_terms <- function(fam, ev, sched, fv) {
  hu <- fam$hiu; fp <- ev$fp
  ap <- applicable_pct(hu$fpl_proj, sched)
  magi <- pmax(hu$magi_proj, 0)
  out <- list()
  for (g in c("own", "SM1", "SM2")) {
    alts <- if (g == "own") paste0("m", tiers) else paste0(g, tiers)
    k <- if (g == "own") NA else substr(g, 3, 3)
    elg <- if (g == "own") fp$elig_ptc else hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    rate <- if (g == "own") hu$rate_elig else hu[[paste0("rate_elig_x", k)]]
    el <- elg & !is.na(ap)
    B <- ifelse(el, hu$base21 * fv[["S"]] * rate, 0)
    RC <- ifelse(el, ap / 100 * magi, 0)
    M <- pmax(B - RC, 0)
    ref <- if (g == "own") fp$ptc else ptc_amount(elg, hu$fpl_proj, hu$magi_proj, hu$base21 * fv[["S"]] * rate, 1, sched)
    term_fail(paste("family uncapped credit vs model,", g), M - ref)
    G <- sweep(fp$gross1_elig[, alts, drop = FALSE], 2, fv, "*")
    colnames(G) <- tiers
    C <- pmin(G, ref)                                         # as proj_ptc_full / aca_ptc_alternatives
    out[[g]] <- list(alts = alts, el = el, ap = ap, B = B, RC = RC, RCf = RC, G = G, C = C,
                     P = ev$P[, alts, drop = FALSE], price21 = hu$base21 * fv[["S"]], rate = rate)
  }
  list(g = out)
}

# Long rows: unit x state x alternative, base (suffix 0) and reform (suffix 1) side by side.
build_rows <- function(type, st, T0, T1, pw0, pw1, wd, loss) {
  rbindlist(lapply(names(T1$g), function(g) {
    a0 <- T0$g[[g]]; a1 <- T1$g[[g]]
    rbindlist(lapply(seq_along(tiers), function(j) {
      p0 <- a0$P[, j] * st$w0; p1 <- a1$P[, j] * st$w1
      keep <- which(p0 > 0 | p1 > 0)
      if (!length(keep)) return(NULL)
      x <- data.table(type = type, u = keep, state = st$lab, group = g, alt = a1$alts[j], tier = tiers[j],
                      offer_loss = loss[keep], wd = wd[keep],
                      p0 = p0[keep], pw0 = pw0[[g]][keep, j], p1 = p1[keep], pw1 = pw1[[g]][keep, j])
      for (s in 0:1) {
        a <- if (s == 0) a0 else a1
        set(x, j = paste0("el", s), value = a$el[keep])
        set(x, j = paste0("ap", s), value = a$ap[keep])
        set(x, j = paste0("B", s), value = a$B[keep])
        set(x, j = paste0("RC", s), value = a$RC[keep])
        set(x, j = paste0("RCf", s), value = a$RCf[keep])
        set(x, j = paste0("G", s), value = a$G[keep, j])
        set(x, j = paste0("C", s), value = a$C[keep, j])
        set(x, j = paste0("price21_", s), value = a$price21[keep])
        set(x, j = paste0("rate", s), value = a$rate[keep])
      }
      x
    }))
  }))
}

say("Tracing singles")
sb_terms <- single_terms(db, eo_s_eval(Sb, db, prm, sched_b, fb, FALSE, need_L = FALSE), sched_b, fvb)
s_pw <- list(own = matrix(db$wgt, nrow(db), 3))
rows_s <- rbindlist(lapply(s_states, function(st) {
  if (!any(st$w0 > 0 | st$w1 > 0)) return(NULL)
  t1 <- single_terms(st$data, eo_s_eval(Ss, st$data, prm, sched_s, fs, st$drop, need_L = FALSE), sched_s, fvs)
  build_rows("single", st, sb_terms, t1, s_pw, s_pw, db$wgt, st$drop & db$elig_esi)
}))

say("Tracing families")
fb_terms <- family_terms(Fb$fam, eo_f_eval(Fb, Fb$fam, prm, sched_b, fb, character(), need_L = FALSE), sched_b, fvb)
fam_pw <- function(F) lapply(list(own = paste0("m", tiers), SM1 = paste0("SM1", tiers), SM2 = paste0("SM2", tiers)),
                             function(a) F$tc$W$MKT[, a, drop = FALSE])
f_pw0 <- fam_pw(Fb); f_pw1 <- fam_pw(Fs)
fw <- hb$W / hb$n_mod
rows_f <- rbindlist(lapply(f_states, function(st) {
  if (!any(st$w0 > 0 | st$w1 > 0)) return(NULL)
  t1 <- family_terms(st$fam, eo_f_eval(Fs, st$fam, prm, sched_s, fs, st$drop, need_L = FALSE), sched_s, fvs)
  loss <- ("1" %in% st$drop & hb$offer1) | ("2" %in% st$drop & hb$offer2)
  build_rows("family", st, fb_terms, t1, f_pw0, f_pw1, fw, loss)
}))
rows <- rbind(rows_s, rows_f)
rm(rows_s, rows_f); invisible(gc())
rows[, coverage := fifelse(type == "single", "single_mkt", fifelse(group == "own", "family_mkt", "split_esi_mkt"))]
for (s in 0:1) {
  B <- rows[[paste0("B", s)]]; RC <- rows[[paste0("RC", s)]]; G <- rows[[paste0("G", s)]]
  set(rows, j = paste0("floor", s), value = pmax(RC - B, 0))
  set(rows, j = paste0("capcut", s), value = pmax(B - RC - G, 0))
}
say("Rows: %d (singles %d, families %d)", nrow(rows), rows[type == "single", .N], rows[type == "family", .N])

# Row identities: eligible rows reproduce the credit from the terms; barred rows pay nothing.
for (s in 0:1) {
  el <- rows[[paste0("el", s)]]
  idn <- rows[[paste0("B", s)]] - rows[[paste0("RC", s)]] + rows[[paste0("floor", s)]] - rows[[paste0("capcut", s)]] - rows[[paste0("C", s)]]
  add_check(sprintf("identity_max_abs_dollars_side%d_eligible_rows", s), max(abs(idn[el]), 0), 0, abs_floor = 1e-6)
  add_check(sprintf("barred_rows_credit_max_side%d", s), max(abs(rows[[paste0("C", s)]][!el]), 0), 0, abs_floor = 0)
  add_check(sprintf("barred_rows_n_side%d_info", s), sum(!el), sum(!el))
}
stop_if_failed()

# ---- 4. Unit attributes, membership and entrant allocation ----------------------------------
mem <- Fs$fam$mem
elig_base <- Fb$fam$mem$ptc_elig_m
elig_scen <- list(none = mem$ptc_elig_m)
chk_rate <- function(e, hu, lab) {
  r <- c(rowsum(mem$rate_w * e, mem$h, reorder = TRUE))
  term_fail(paste("member eligibility vs rate_elig,", lab), r - hu$rate_elig)
}
chk_rate(elig_base, hb, "base"); chk_rate(elig_scen$none, hs, "reform none")
for (st in f_states[-1]) {
  m <- data.table::copy(mem[, c("h", "on_plan", "is_o1", "is_o2", "rate_w", "ptc_barred"), with = FALSE])
  hh <- data.table::copy(st$fam$hiu)
  fm_ptc_eligibility(hh, m, prm)
  elig_scen[[st$lab]] <- m$ptc_elig_m
  chk_rate(m$ptc_elig_m, st$fam$hiu, paste("reform", st$lab))
}
E1 <- do.call(cbind, elig_scen[c("none", "d1", "d2", "d12")])

age_band <- function(a) fcase(is.na(a), "none", a < 19, "child_lt19", a < 35, "a19_34", a < 50, "a35_49", a < 60, "a50_59", default = "a60_64")
cbo_band <- function(x) fifelse(is.na(x), "missing", as.character(cut(x, c(-Inf, 400, 500, 600, 750, Inf),
                                labels = c("lt400", "400_499", "500_599", "600_749", "750_plus"), right = FALSE)))
fine_band <- function(x) fifelse(is.na(x), "missing", as.character(cut(x, c(-Inf, 100, 150, 200, 250, 300, 400, 500, 600, 750, Inf),
                                 labels = c("lt100", "100_149", "150_199", "200_249", "250_299", "300_399", "400_499", "500_599", "600_749", "750_plus"),
                                 right = FALSE)))
state_group <- function(f) fcase(f %in% c(36L, 50L), "NY_VT", f %in% c(11L, 25L, 27L, 28L, 41L, 49L), "state_age_curve", default = "federal_curve")

# Tax-unit linkage (PH_SEQ, taxunit_ID) and HIU structure.
tu_hiu <- link[, .(n_hiu = uniqueN(hiu_id), tu_persons = .N), by = tu_id]
hiu_tu <- link[, .(n_tu = uniqueN(tu_id)), by = hiu_id]
head_tu <- mem[!duplicated(h), .(h, tu_id)]
u_s <- data.table(type = "single", u = seq_len(nrow(db)), id = db$pid, tu_id = db$tu_id, GESTFIPS = db$GESTFIPS,
                  fpl = db$fpl, fpl_proj = db$fpl_proj, magi_proj = db$magi_proj,
                  income_src = fifelse(db$fpl_proj == db$fpl, "annual", "projected"),
                  tax_unit_size = db$tax_unit_size, bench_share = db$bench_share,
                  bench_src = fifelse(db$tax_unit_size == 1 & db$pe_slcsp_tu > 0, "pe_rating_area", "state_imputed"),
                  head_age = db$A_AGE, n_mod = 1L, base_offer = db$elig_esi, wd = db$wgt, hiu_id = db$hiu_id)
u_f <- data.table(type = "family", u = seq_len(nrow(hb)), id = hb$hiu_id, tu_id = head_tu$tu_id[match(seq_len(nrow(hb)), head_tu$h)],
                  GESTFIPS = hb$GESTFIPS, fpl = hb$fpl, fpl_proj = hb$fpl_proj, magi_proj = hb$magi_proj,
                  income_src = fifelse(hb$fpl_proj == hb$fpl, "annual", "projected"),
                  tax_unit_size = hb$tax_unit_size, bench_share = 1, bench_src = "state_imputed",
                  head_age = hb$head_age, n_mod = hb$n_mod, base_offer = hb$offer1 | hb$offer2, wd = fw, hiu_id = hb$hiu_id)
units <- rbind(u_s, u_f)
units[, `:=`(PH_SEQ = tu_id %/% 100, taxunit_ID = tu_id %% 100)]
units[tu_hiu, on = "tu_id", tu_spans_hiu := i.n_hiu > 1]
units[hiu_tu, on = "hiu_id", hiu_spans_tu := i.n_tu > 1]
units[, `:=`(cbo_band = cbo_band(fpl_proj), fine_band = fine_band(fpl_proj), annual_band = fine_band(fpl),
             band2 = fifelse(is.na(fpl_proj), "missing", fifelse(fpl_proj < 400, "lt400", "ge400")),
             state_group = state_group(GESTFIPS), share_lt1 = type == "single" & bench_share < 1 - 1e-12,
             head_age_band = age_band(head_age))]
mk <- rows[, .(base_mkt = sum(p0 * pw0), scen_mkt = sum(p1 * pw1)), by = .(type, u)]
units[mk, on = c("type", "u"), `:=`(base_mkt = i.base_mkt, scen_mkt = i.scen_mkt)]
units[is.na(base_mkt), `:=`(base_mkt = 0, scen_mkt = 0)]
units[, new := pmax(0, scen_mkt - base_mkt)]
units[, share := new / fifelse(scen_mkt > 0, scen_mkt, 1)]        # the registered proportional entrant allocation
rows[units, on = c("type", "u"), share := i.share]

# Covered members by unit x state x alternative group.
mg <- rbindlist(lapply(c("own", "SM1", "SM2"), function(g) {
  inm <- switch(g, own = mem$on_plan, SM1 = mem$on_plan & !mem$is_o1, SM2 = mem$on_plan & !mem$is_o2)
  data.table(mrow = which(inm), u = mem$h[inm], group = g)
}))
grp_keys <- unique(rows[type == "family", .(u, state, group)])
mm <- merge(grp_keys, mg, by = c("u", "group"), allow.cartesian = TRUE)
mm[, `:=`(age = mem$A_AGE[mrow], wgt = mem$wgt[mrow], rate_w = mem$rate_w[mrow], elig0 = elig_base[mrow],
          elig1 = E1[cbind(mrow, match(state, colnames(E1)))])]
cov_f <- mm[, .(n_mkt = .N, n_kids = sum(age < 19), oldest = max(age), n_elig0 = sum(elig0), n_elig1 = sum(elig1)), by = .(u, state, group)]
cov_f[, type := "family"]
rows[cov_f, on = c("type", "u", "state", "group"), `:=`(n_mkt = i.n_mkt, n_kids = i.n_kids, oldest = i.oldest, n_elig0 = i.n_elig0, n_elig1 = i.n_elig1)]
rows[type == "single", `:=`(n_mkt = 1L, n_kids = as.integer(db$A_AGE[u] < 19), oldest = db$A_AGE[u],
                            n_elig0 = as.integer(el0), n_elig1 = as.integer(el1))]
rows[is.na(n_mkt), `:=`(n_mkt = 0L, n_kids = 0L, n_elig0 = 0L, n_elig1 = 0L)]
rows[, `:=`(n_mkt_cat = fifelse(n_mkt >= 5, "5plus", as.character(n_mkt)), n_kids_cat = fifelse(n_kids >= 3, "3plus", as.character(n_kids)),
            oldest_band = age_band(oldest))]
# Families: covered-member person weights equal the tc counts used in the reconciliation.
pw_check <- mm[, .(w = sum(wgt)), by = .(u, state, group)]
pw_rows <- rows[type == "family", .(pw1 = pw1[1]), by = .(u, state, group)]
pw_cmp <- merge(pw_check, pw_rows, by = c("u", "state", "group"))
term_fail("family covered-member weights vs tc$W$MKT", pw_cmp$w - pw_cmp$pw1)

# ---- 5. Reproduction of the committed totals and entrant bands from the trace rows --------------
add_check("trace_base_ptc_B", rows[, sum(p0 * wd * C0)] / 1e9, ref_tot$base_ptc_B)
add_check("trace_scen_ptc_B", rows[, sum(p1 * wd * C1)] / 1e9, ref_tot$scen_ptc_B)
add_check("trace_dPTC_B", rows[, sum(p1 * wd * C1) - sum(p0 * wd * C0)] / 1e9, ref_tot$dPTC_B)
add_check("trace_dPTC_B_vs_48.5505051706376", rows[, sum(p1 * wd * C1) - sum(p0 * wd * C0)] / 1e9, 48.5505051706376)
add_check("trace_probability_B", rows[, sum((p1 - p0) * wd * C1)] / 1e9, ref_tot$probability_B)
add_check("trace_credit_B", rows[, sum(p0 * wd * (C1 - C0))] / 1e9, ref_tot$credit_B)
add_check("trace_base_mkt_m", units[, sum(base_mkt)] / 1e6, ref_tot$base_mkt_m)
add_check("trace_scen_mkt_m", units[, sum(scen_mkt)] / 1e6, ref_tot$scen_mkt_m)
ent <- rows[units, on = c("type", "u"), cbo_band := i.cbo_band][, .(dollars_B = sum(share * p1 * wd * C1) / 1e9), by = cbo_band]
ent_n <- units[, .(people_m = sum(new) / 1e6), by = cbo_band]
ent <- merge(ent, ent_n, by = "cbo_band", all = TRUE)
ent <- merge(ref_ent, ent, by.x = "fpl_band", by.y = "cbo_band", all = TRUE)
if (anyNA(ent)) stop("Entrant band sets differ from the committed entrants_cbo.csv.", call. = FALSE)
for (i in seq_len(nrow(ent))) {
  add_check(paste0("entrant_people_m_", ent$fpl_band[i]), ent$people_m[i], ent$positive_mkt_gain_m[i])
  add_check(paste0("entrant_dollars_B_", ent$fpl_band[i]), ent$dollars_B[i], ent$proportional_ptc_B[i])
}
inc <- ref_inc[fpl_def == "fpl_proj" & fpl_band != "all"]
rows[units, on = c("type", "u"), band2 := i.band2]
tr_inc <- rows[, .(probability_B = sum((p1 - p0) * wd * C1) / 1e9, credit_B = sum(p0 * wd * (C1 - C0)) / 1e9), by = band2]
tr_inc <- merge(inc, tr_inc, by.x = "fpl_band", by.y = "band2", suffixes = c("_ref", "_trace"))
for (i in seq_len(nrow(tr_inc))) {
  add_check(paste0("probability_B_", tr_inc$fpl_band[i]), tr_inc$probability_B_trace[i], tr_inc$probability_B_ref[i])
  add_check(paste0("credit_B_", tr_inc$fpl_band[i]), tr_inc$credit_B_trace[i], tr_inc$credit_B_ref[i])
}
stop_if_failed()
say("All reproduction guards pass")

# ---- 6. Tables ----------------------------------------------------------------------------
attr_cols <- c("fine_band", "annual_band", "state_group", "share_lt1", "bench_src", "income_src", "head_age_band",
               "tu_spans_hiu", "hiu_spans_tu", "base_offer", "GESTFIPS")
rows[units, on = c("type", "u"), (attr_cols) := mget(paste0("i.", attr_cols))]

# Side views. pp = people weight x probability; pd = unit dollar weight x probability.
side_view <- function(side) {
  s <- if (side == "base") 0 else 1
  v <- rows[, c("type", "u", "state", "group", "coverage", "tier", "offer_loss", "n_mkt_cat", "n_kids_cat", "oldest_band",
                "cbo_band", "band2", attr_cols), with = FALSE]
  p <- rows[[paste0("p", s)]] * (if (side == "entrant") rows$share else 1)
  v[, `:=`(pp = p * rows[[paste0("pw", s)]], pd = p * rows$wd, el = rows[[paste0("el", s)]],
           B = rows[[paste0("B", s)]], RC = rows[[paste0("RC", s)]], floor = rows[[paste0("floor", s)]],
           capcut = rows[[paste0("capcut", s)]], C = rows[[paste0("C", s)]], price21 = rows[[paste0("price21_", s)]],
           rate = rows[[paste0("rate", s)]], n_elig = rows[[paste0("n_elig", s)]])]
  v[pp > 0 | pd > 0]
}
summ <- function(v, by) {
  s <- v[, .(people = sum(pp), elig_people = sum(pp * el), pos_people = sum(pp * (C > 0)), inelig_people = sum(pp * !el),
             floor_zero_people = sum(pp * (el & B - RC <= 0)), capped_people = sum(pp * (capcut > 0)),
             dollars = sum(pd * C), B_d = sum(pd * B), RC_d = sum(pd * RC), floor_d = sum(pd * floor), capcut_d = sum(pd * capcut),
             units = sum(pd), elig_units = sum(pd * el), price21_d = sum(pd * el * price21), rate_d = sum(pd * el * rate),
             nelig_d = sum(pd * n_elig)), keyby = by]
  s[, `:=`(people_m = people / 1e6, dollars_B = dollars / 1e9,
           mean_credit = dollars / people, share_pos = pos_people / people, cond_mean_pos = dollars / pos_people,
           B_pp = B_d / people, RC_pp = RC_d / people, floor_pp = floor_d / people, capcut_pp = capcut_d / people,
           B_per_elig_person = B_d / elig_people,
           price21_per_elig_unit = price21_d / elig_units, agefac_per_elig_member = rate_d / nelig_d,
           elig_members_per_unit = nelig_d / units, units_per_person = units / people)]
  s[, identity_gap := mean_credit - (B_pp - RC_pp + floor_pp - capcut_pp)]
  s[]
}
sides <- c("base", "scen", "entrant")
views <- lapply(setNames(sides, sides), side_view)
say("Summarizing")

band_terms <- rbindlist(lapply(sides, function(sd) {
  v <- views[[sd]]
  rbind(summ(v, "cbo_band")[, `:=`(band_set = "cbo", band = cbo_band, cbo_band = NULL)],
        summ(v, "fine_band")[, `:=`(band_set = "fine", band = fine_band, fine_band = NULL)],
        summ(v, "band2")[, `:=`(band_set = "two", band = band2, band2 = NULL)],
        summ(v[, all := "all"], "all")[, `:=`(band_set = "all", band = "all", all = NULL)], use.names = TRUE)[, side := sd]
}))
add_check("band_terms_max_identity_gap_dollars", band_terms[is.finite(identity_gap), max(abs(identity_gap))], 0, abs_floor = 1e-6)

dims <- c("coverage", "tier", "base_offer", "offer_loss", "n_mkt_cat", "n_kids_cat", "oldest_band", "head_age_band",
          "bench_src", "state_group", "income_src", "share_lt1", "tu_spans_hiu", "hiu_spans_tu", "annual_band")
cuts <- rbindlist(lapply(sides, function(sd) {
  v <- views[[sd]]
  rbindlist(lapply(dims, function(dm) rbindlist(lapply(c("cbo_band", "band2"), function(bc) {
    s <- summ(v, c(bc, dm))
    setnames(s, c(bc, dm), c("band", "level"))
    s[, `:=`(level = as.character(level), dim = dm, band_set = bc)]
  }))))[, side := sd]
}), use.names = TRUE)

fpl_xtab <- rbindlist(lapply(sides, function(sd) views[[sd]][, .(people_m = sum(pp) / 1e6, dollars_B = sum(pd * C) / 1e9),
                                                           keyby = .(annual_band, projected_band = fine_band)][, side := sd]))

# Enrollment response vs credit by fine band (registered count and credit terms).
rows[units, on = c("type", "u"), fine_band := i.fine_band]
decomp <- rows[, .(base_B = sum(p0 * wd * C0) / 1e9, scen_B = sum(p1 * wd * C1) / 1e9,
                   probability_B = sum((p1 - p0) * wd * C1) / 1e9, credit_B = sum(p0 * wd * (C1 - C0)) / 1e9,
                   base_mkt_m = sum(p0 * pw0) / 1e6, scen_mkt_m = sum(p1 * pw1) / 1e6,
                   entrant_dollars_B = sum(share * p1 * wd * C1) / 1e9), keyby = .(fine_band)]
decomp[units[, .(entrant_people_m = sum(new) / 1e6), by = fine_band], on = "fine_band", entrant_people_m := i.entrant_people_m]
decomp[, `:=`(dMKT_m = scen_mkt_m - base_mkt_m, entrant_mean_credit = 1e3 * entrant_dollars_B / entrant_people_m)]

# Covered-member ages: each unit's dollars allocated once across its eligible covered members in
# proportion to their own age-rated benchmark (rate_w); people are every covered member.
grp_s <- function(s) rows[type == "family", .(P = sum(get(paste0("p", s))), Ppos = sum(get(paste0("p", s)) * (get(paste0("C", s)) > 0)),
                                                D = sum(get(paste0("p", s)) * get(paste0("C", s))), DB = sum(get(paste0("p", s)) * get(paste0("B", s))),
                                                DRC = sum(get(paste0("p", s)) * get(paste0("RC", s))), Dfl = sum(get(paste0("p", s)) * get(paste0("floor", s))),
                                                Dcap = sum(get(paste0("p", s)) * get(paste0("capcut", s))), wd = wd[1], share = share[1]),
                          by = .(u, state, group, coverage)]
member_rows <- function(side) {
  s <- if (side == "base") 0 else 1
  gs <- grp_s(s)
  x <- merge(mm[, .(u, state, group, mrow, age, wgt, rate_w, el = if (s == 0) elig0 else elig1)], gs, by = c("u", "state", "group"))
  x[, ew := rate_w * el]
  x[, cs := { tot <- sum(ew); if (tot > 0) ew / tot else 0 }, by = .(u, state, group)]
  f <- if (side == "entrant") x$share else 1
  fam <- x[, .(u, state, group, coverage, age, people = P * wgt * f, pos_people = Ppos * wgt * f, dollars = wd * D * cs * f,
               B_d = wd * DB * cs * f, RC_d = wd * DRC * cs * f, floor_d = wd * Dfl * cs * f, capcut_d = wd * Dcap * cs * f)]
  sv <- views[[side]][type == "single"]
  sng <- sv[, .(u, state, group, coverage, age = db$A_AGE[u], people = pp, pos_people = pp * (C > 0), dollars = pd * C,
                B_d = pd * B, RC_d = pd * RC, floor_d = pd * floor, capcut_d = pd * capcut)]
  out <- rbind(fam[, type := "family"], sng[, type := "single"])
  out[units, on = c("type", "u"), `:=`(cbo_band = i.cbo_band, band2 = i.band2, GESTFIPS = i.GESTFIPS)]
  out[, age_band := age_band(age)]
  out[, side := side][]
}
members <- rbindlist(lapply(sides, member_rows))
for (sd in sides) {
  v <- views[[sd]]
  add_check(paste0("member_people_sum_", sd), members[side == sd, sum(people)], v[, sum(pp)])
  add_check(paste0("member_dollars_sum_", sd), members[side == sd, sum(dollars)], v[, sum(pd * C)])
}
age_sum <- function(x, by) x[, .(people_m = sum(people) / 1e6, pos_people_m = sum(pos_people) / 1e6, dollars_B = sum(dollars) / 1e9,
                                 mean_credit = sum(dollars) / sum(people), B_pp = sum(B_d) / sum(people), RC_pp = sum(RC_d) / sum(people),
                                 floor_pp = sum(floor_d) / sum(people), capcut_pp = sum(capcut_d) / sum(people)), keyby = by]
member_age <- rbind(age_sum(members, c("side", "cbo_band", "coverage", "age_band"))[, band_set := "cbo"],
                    age_sum(members, c("side", "band2", "coverage", "age_band"))[, band_set := "two"], fill = TRUE)
member_age_state <- age_sum(members, c("side", "cbo_band", "age_band", "GESTFIPS"))

# ---- 7. Statutory diagnostic: singles charged only a benchmark share of the contribution ----------
# Statute (IRC 36B(b)(2), Treas. Reg. 1.36B-3): one full contribution (ap x household income) is netted
# against the benchmark of the tax family's enrolled, eligible members. Determinate: no other member of the
# tax unit can be on the marketplace with positive probability (side-specific). Ambiguous: bound the expected
# incremental credit over joint states with the Frechet range of the joint probability.
sx <- units[share_lt1 == TRUE, .(u, pid = id, tu_id)]
q_single <- rows[type == "single", .(q0 = sum(p0), q1 = sum(p1)), by = u]
q_mem <- {
  g0 <- rows[type == "family", .(P0 = sum(p0), P1 = sum(p1)), by = .(u, state, group)]
  x <- merge(mm[, .(u, state, group, mrow)], g0, by = c("u", "state", "group"))
  x[, .(q0 = sum(P0), q1 = sum(P1)), by = mrow]
}
# Others' eligible benchmark at each side's silver factor (undropped state eligibility).
cand_s <- data.table(tu_id = db$tu_id, pid = db$pid, can = db$elig_mkt,
                     Bo0 = ifelse(sb_terms$g$own$el, sb_terms$g$own$B, 0))
cand_s[, u := .I]
sc1 <- single_terms(ds, eo_s_eval(Ss, ds, prm, sched_s, fs, FALSE, need_L = FALSE), sched_s, fvs)$g$own
cand_s[, Bo1 := sc1$B]
cand_s[q_single, on = "u", `:=`(q0 = i.q0, q1 = i.q1)]
cand_f <- data.table(tu_id = mem$tu_id, pid = mem$pid, can = mem$on_plan, mrow = seq_len(nrow(mem)),
                     Bo0 = hb$base21[mem$h] * fvb[["S"]] * mem$rate_w * elig_base,
                     Bo1 = hs$base21[mem$h] * fvs[["S"]] * mem$rate_w * elig_scen$none)
cand_f[q_mem, on = "mrow", `:=`(q0 = i.q0, q1 = i.q1)]
cand <- rbind(cand_s[, .(tu_id, pid, can, Bo0, Bo1, q0, q1, kind = "single")],
              cand_f[, .(tu_id, pid, can, Bo0, Bo1, q0, q1, kind = "family")])
cand[is.na(q0), q0 := 0][is.na(q1), q1 := 0]
oth <- merge(sx, cand[can == TRUE], by = "tu_id", allow.cartesian = TRUE, suffixes = c("", ".o"))[pid != pid.o]
oth_agg <- oth[, .(Bo0 = sum(Bo0 * (q0 > 0)), Bo1 = sum(Bo1 * (q1 > 0)), qo0 = max(q0), qo1 = max(q1),
                   other_single = any(kind == "single" & (q0 > 0 | q1 > 0)), other_family = any(kind == "family" & (q0 > 0 | q1 > 0))), by = u]
sxr <- rows[type == "single" & u %in% sx$u]
sxr[oth_agg, on = "u", `:=`(Bo0 = i.Bo0, Bo1 = i.Bo1, qo0 = i.qo0, qo1 = i.qo1, other_single = i.other_single, other_family = i.other_family)]
for (cc in c("Bo0", "Bo1", "qo0", "qo1")) set(sxr, which(is.na(sxr[[cc]])), cc, 0)
sxr[is.na(other_single), other_single := FALSE][is.na(other_family), other_family := FALSE]
stat_side <- function(side) {
  s <- if (side == "base") 0 else 1
  p <- sxr[[paste0("p", s)]] * (if (side == "entrant") sxr$share else 1)
  pm <- sxr[[paste0("p", s)]]                                      # the probability that enters the Frechet range
  B <- sxr[[paste0("B", s)]]; RCf <- sxr[[paste0("RCf", s)]]; G <- sxr[[paste0("G", s)]]; C <- sxr[[paste0("C", s)]]
  Bo <- sxr[[paste0("Bo", s)]]; q <- sxr[[paste0("qo", s)]]
  Cs <- pmin(pmax(B - RCf, 0), G)                                  # sole enrollee, one full contribution
  # Joint state with all other eligible, enrolling tax-unit members on silver (G_o = B_o): incremental credit of the single.
  Dj <- pmin(pmax(B + Bo - RCf, 0), G + Bo) - pmin(pmax(Bo - RCf, 0), Bo)
  det <- q <= 0
  pi_lo <- pmax(0, pm + q - 1); pi_hi <- pmin(pm, q)
  f <- ifelse(pm > 0, p / pm, 0)                                   # entrant share or 1
  e_lo <- f * ((pm - pi_lo) * Cs + pi_lo * Dj); e_hi <- f * ((pm - pi_hi) * Cs + pi_hi * Dj)
  sxr[, .(u, cbo_band, band2, determinate = det, other_single, other_family,
          people = p * pw1, model = p * wd * C, blanket_full_rc = p * wd * Cs,
          stat_lower = wd * pmin(e_lo, e_hi), stat_upper = wd * pmax(e_lo, e_hi))][, side := side][]
}
stat_rows <- rbindlist(lapply(sides, stat_side))
stat_rows[determinate == TRUE, `:=`(stat_lower = blanket_full_rc, stat_upper = blanket_full_rc)]
stat_sum <- function(by) stat_rows[, .(people_m = sum(people) / 1e6, model_B = sum(model) / 1e9, blanket_full_rc_B = sum(blanket_full_rc) / 1e9,
                                       stat_lower_B = sum(stat_lower) / 1e9, stat_upper_B = sum(stat_upper) / 1e9), keyby = by][
  , `:=`(diff_lower_B = stat_lower_B - model_B, diff_upper_B = stat_upper_B - model_B)][]
statutory <- rbind(stat_sum(c("side", "cbo_band", "determinate"))[, band_set := "cbo"],
                   stat_sum(c("side", "band2", "determinate"))[, band_set := "two"],
                   stat_sum(c("side", "determinate"))[, band_set := "all"], fill = TRUE)
# Linked family HIUs: family units whose members share a tax unit with a share-discounted single.
linked_h <- unique(mem[tu_id %in% sx$tu_id, h])
linked <- rbindlist(lapply(sides, function(sd) views[[sd]][type == "family" & u %in% linked_h,
  .(people_m = sum(pp) / 1e6, dollars_B = sum(pd * C) / 1e9), keyby = .(cbo_band)][, side := sd]))
statutory_meta <- data.table(
  metric = c("share_discounted_single_units", "share_discounted_singles_with_other_enrollable_single", "share_discounted_singles_with_other_enrollable_family",
             "tax_units_with_2plus_share_discounted_singles", "linked_family_hius"),
  value = c(nrow(sx), oth_agg[, sum(other_single)], oth_agg[, sum(other_family)], sx[, .N, by = tu_id][N >= 2, .N], length(linked_h)))

# Structure inventory (person weights, all modeled and held-constant persons on the file).
structure <- rbind(
  link[, .(what = "persons_in_tax_units_spanning_hius", persons_m = sum(wgt[tu_id %in% tu_hiu[n_hiu > 1, tu_id]]) / 1e6)],
  link[, .(what = "persons_in_hius_spanning_tax_units", persons_m = sum(wgt[hiu_id %in% hiu_tu[n_tu > 1, hiu_id]]) / 1e6)],
  link[, .(what = "all_persons", persons_m = sum(wgt) / 1e6)])

# External price check input: model age-40 single benchmark by state (comparison only, not a target).
st21 <- unique(rbind(db[, .(GESTFIPS, base21)], hb[, .(GESTFIPS, base21)]))
stopifnot(!anyDuplicated(st21$GESTFIPS))
pop <- link[A_AGE <= 64, .(pop_u65_m = sum(wgt) / 1e6), by = GESTFIPS]
mkt0 <- views$base[, .(base_mkt_m = sum(pp) / 1e6), by = GESTFIPS]
pe40 <- link[tax_unit_size == 1 & A_AGE == 40 & pe_slcsp_tu > 0, .(pe_direct_age40_median = median(pe_slcsp_tu), pe_direct_age40_n = .N), by = GESTFIPS]
age40 <- Reduce(function(a, b) merge(a, b, by = "GESTFIPS", all.x = TRUE), list(st21, pop, mkt0, pe40))
age40[, `:=`(model_age40_base_annual = base21 * aca_age_curve(40) * fvb[["S"]], model_age40_reform_annual = base21 * aca_age_curve(40) * fvs[["S"]],
             state_group = state_group(GESTFIPS))]
setorder(age40, GESTFIPS)

# Hand-check cases: real units chosen deterministically (largest entrant people, then smallest id).
pick <- function(cand_u, type_) {
  x <- units[type == type_ & u %in% cand_u][order(-new, id)]
  if (nrow(x)) x$u[1] else NA_integer_
}
own_none <- rows[state == "none" & group == "own"]
kids21 <- mem[on_plan == TRUE & A_AGE < 21, .N, by = h][N >= 4, h]
couple <- hb[, which(n_mod == 2 & n_kids == 0 & !offer1 & !offer2 & fpl_proj >= 400 & n_on == 2)]
split_u <- hb[, which(offer1 & self_aff1 & !affordable_family & elig_x1)]
span <- units[type == "family" & hiu_spans_tu == TRUE, u]
dep <- units[type == "single" & share_lt1 == TRUE & fpl_proj >= 500 & head_age >= 19 & head_age <= 25, u]
case_pick <- data.table(case = c("couple", "split_worker", "four_kids_under21", "dependent_alone_500", "hiu_spans_tax_units"),
                        type = c("family", "family", "family", "single", "family"),
                        u = c(pick(couple, "family"), pick(split_u, "family"), pick(kids21, "family"), pick(dep, "single"), pick(span, "family")))
case_units <- merge(case_pick, units, by = c("type", "u"))
cr <- rows[state == "none" & tier %in% c("B", "S"), .(type, u, group, tier, el1, ap1, B1, RC1, RCf1, G1, C1, price21_1, rate1, n_elig1, p1)]
case_terms <- merge(case_pick, cr, by = c("type", "u"))
case_units[, `:=`(fv_S_reform = fvs[["S"]], fv_B_reform = fvs[["B"]], fv_G_reform = fvs[["G"]],
                  esi_ee_single = prm$esi_ee_contrib_single, esi_ee_family = prm$esi_ee_contrib_family, affordability_pct = prm$affordability_pct)]
rat <- if (is.null(prm$tier_ratio_state)) NULL else prm$tier_ratio_state
if (!is.null(rat)) case_units[rat, on = "GESTFIPS", `:=`(ratio_B = i.B, ratio_G = i.G)]
case_units[type == "family", `:=`(base21 = hb$base21[u], self_aff1 = hb$self_aff1[u], affordable_family = hb$affordable_family[u],
                                  ptc_reporter = hb$ptc_reporter[u])]
case_units[type == "single", `:=`(base21 = db$base21[u], bench_own = db$bench_own[u], ptc_reporter = db$ptc_reporter[u])]
fam_case_u <- case_units[type == "family", .(case, u)]
case_members <- rbind(
  merge(fam_case_u, data.table(u = mem$h, pid = mem$pid, A_AGE = mem$A_AGE, on_plan = mem$on_plan, pub = mem$pub, lawful = mem$lawful,
                               is_o1 = mem$is_o1, is_o2 = mem$is_o2, rate_w = mem$rate_w, ptc_elig_m = elig_scen$none, tu_id = mem$tu_id), by = "u"),
  fill = TRUE)
case_members[link, on = "pid", `:=`(tax_unit_size = i.tax_unit_size, tu_magi_annual = i.pe_aca_magi_2026, tu_fpl_annual = i.pe_aca_magi_fpl_pct)]
# The dependent's whole tax unit (all ages) for an independent bench_share and full-contribution check.
dep_tu <- case_units[case == "dependent_alone_500", tu_id]
case_taxunit <- link[tu_id %in% dep_tu, .(tu_id, pid, hiu_id, A_AGE, tax_unit_size, pe_aca_magi_2026, pe_aca_magi_fpl_pct)]

# ---- 8. Write -----------------------------------------------------------------------------
add_check("rows_total_info", nrow(rows), nrow(rows))
stop_if_failed()
ch <- rbindlist(checks)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(dirname(units_rds), recursive = TRUE, showWarnings = FALSE)
checksummed <- c(base_path, model_files, account_path, file.path(ref_dir, c("totals.csv", "entrants_cbo.csv", "by_income.csv")),
                 list.files("choice_model/data", pattern = "[.]csv$", full.names = TRUE), "choice_model/analysis/trace_aca_ptc_terms.R")
md5 <- tools::md5sum(checksummed)
manifest <- rbind(data.table(field = c("preset", "base_schedule", "scenario_schedule", "offer_mode", "fv_S_base", "fv_S_reform",
                                       "R", "data.table", "runtime_sec"),
                             value = c("d72", "current_law_2026", "enhanced", "perm", sprintf("%.15g", fvb[["S"]]), sprintf("%.15g", fvs[["S"]]),
                                       as.character(getRversion()), as.character(packageVersion("data.table")),
                                       sprintf("%.0f", as.numeric(difftime(Sys.time(), t_start, units = "secs")))))  ,
                  data.table(field = paste0("md5:", names(md5)), value = as.character(md5)))
outs <- list(checks = ch, band_terms = band_terms, cuts = cuts, fpl_crosstab = fpl_xtab, decomposition_by_band = decomp,
             member_age = member_age, member_age_state = member_age_state, statutory_share = statutory,
             statutory_linked_families = linked, statutory_meta = statutory_meta, structure = structure,
             age40_benchmark_by_state = age40, case_units = case_units, case_terms = case_terms,
             case_members = case_members, case_taxunit = case_taxunit, manifest = manifest)
for (nm in names(outs)) fwrite(outs[[nm]], file.path(out_dir, paste0(nm, ".csv")))
saveRDS(list(units = units, rows = rows, members = members, stat_rows = stat_rows, link = link, manifest = manifest), units_rds)
say("Checks: %d, all pass: %s", nrow(ch), all(ch$pass))
say("Wrote %s and %s", out_dir, units_rds)
