# =============================================================================
# t7a_units.R   (session 15b, task t7a: who are the new marketplace enrollees?)
# ANALYSIS ONLY. No shared model code is changed; defaults as of commit fdf94ff,
# HISIM_OFFERS=1 (permanent offer response, kappa 2.45e-4).
#
# Builds per-unit (single person or family HIU) tables for the base year
# (current law 2026) and for the enhanced credits at the model's solved premium
# path with the solved employer-offer drops, STATE BY OFFER STATE (singles: offer
# kept / dropped; families: 4 states), so that t7a_tables.R can mix the states
# and split entrants by origin (coverage type before), channel (household
# switching vs employer offer loss), age, FPL band and credit size.
# Per state and unit, quantities are weighted by the population weights but NOT
# by the offer-state weight:
#   UN MCD ESI MKT OFF : persons by coverage type (probability x persons)
#   D    : credit dollars  = sum_alt P x min(credit, gross premium)   (as t2)
#   PTCU : uncapped credit dollars on marketplace choices (credit > 0 only)
#   BMK  : benchmark (SLCSP) premium dollars of the same choices
#   CL, PR: insurer claims and factor-1 premiums on nongroup choices (premium loop)
# One R process; ~5 minutes.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_OFFERS=1 Rscript choice_model/analysis/t7a_units.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
out_dir <- file.path(root, "choice_model/output")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_env(); sch <- applicable_pct_schedules()
stopifnot(Sys.getenv("HISIM_OFFERS") == "1")
prog <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
t0 <- Sys.time()
p <- readRDS(cm_base_file_from_env(root))
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
prog("setup done (%.1f min); R0 %.4f", as.numeric(difftime(Sys.time(), t0, units = "mins")), b$R)
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
e <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, prm$offer_kappa, V0 = V0, h = h, base = b)
prog("scenario solved: benchmark factor %.4f, offers lost %.2fM", e$phi, e$passes[.N, offers_lost_m])
dv <- eo_drop_vectors(e$holders, S, F)

mk <- c("mB", "mS", "mG"); of <- c("oB", "oS", "oG"); ng <- c(mk, of); tn <- c("B", "S", "G")
types <- c("UN", "MCD", "ESI", "MKT", "OFF")

# ---- singles: one state ----
s_out <- function(ev, d, fac) {
  P <- ev$P; sp <- ev$sp; w <- d$wgt; fv <- tier_factor(fac)
  cred <- sapply(tn, function(t) pmin(sp$ptc, sp$gross[, t]))
  N <- w * rowSums(P[, mk])
  data.table(UN = w * P[, "UN"], MCD = w * P[, "MCD"], ESI = w * P[, "ESI"], MKT = N, OFF = w * rowSums(P[, of]),
             D = w * rowSums(P[, mk] * cred), PTCU = N * sp$ptc, BMK = N * (sp$ptc > 0) * d$bench_own * fv[["S"]],
             CL = w * rowSums(P[, ng] * ev$Cl), PR = w * rowSums(P[, ng] * sp$gross1), ELIG = (sp$ptc > 0) * 1)
}
# ---- families: persons by type per alternative (cached) ----
mem <- F$fam$mem; nh <- nrow(F$fam$hiu)
tcnt <- lapply(setNames(fm_alts, fm_alts), function(al) {
  ty <- fm_member_type(al, fm_member_cover(mem, al))
  sapply(types, function(t) c(rowsum(mem$wgt * (ty == t), mem$h, reorder = TRUE)))
})
f_out <- function(ev, fam, fac, sched) {
  P <- ev$P; fp <- ev$fp; hu <- fam$hiu; fv <- tier_factor(fac); fw <- hu$W / hu$n_mod
  ty <- sapply(types, function(t) Reduce(`+`, lapply(fm_alts, function(al) P[, al] * tcnt[[al]][, t])))
  cred_main <- sapply(1:3, function(j) pmin(fp$ptc, fp$gross1[, mk[j]] * fv[[tn[j]]]))
  bm_main <- hu$base21 * fv[["S"]] * hu$rate_elig
  D <- fw * rowSums(P[, mk] * cred_main); PTCU <- fw * rowSums(P[, mk]) * fp$ptc; BMK <- fw * rowSums(P[, mk]) * (fp$ptc > 0) * bm_main
  elig <- (fp$ptc > 0) * 1
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    bk <- hu$base21 * fv[["S"]] * hu[[paste0("rate_elig_x", k)]]
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, bk, 1, sched)
    nm <- paste0("SM", k, tn)
    for (j in 1:3) D <- D + fw * P[, nm[j]] * pmin(ptc_k, fp$gross1[, nm[j]] * fv[[tn[j]]])
    pk <- rowSums(P[, nm]); PTCU <- PTCU + fw * pk * ptc_k; BMK <- BMK + fw * pk * (ptc_k > 0) * bk
    elig <- pmax(elig, (ptc_k > 0) * 1)
  }
  data.table(UN = ty[, "UN"], MCD = ty[, "MCD"], ESI = ty[, "ESI"], MKT = ty[, "MKT"], OFF = ty[, "OFF"], D = D, PTCU = PTCU, BMK = BMK,
             CL = fw * rowSums(P * ev$Cl), PR = fw * rowSums(P * fp$gross1), ELIG = elig)
}

# ---- unit attributes ----
d <- S$d; hu <- F$fam$hiu
sa <- d[, .(unit = "single", wgt, fpl, fpl_proj, magi_proj, income, state = GESTFIPS, obs, age = A_AGE, n_mod = 1L, n_on = as.integer(elig_mkt),
            has_offer = elig_esi, esi_affordable = affordable_esi, reporter = ptc_reporter, ptc_base_elig, bench_own, ds = dv$ds)]
mem[, ageb := cut(A_AGE, c(-1, 17, 34, 49, 64), labels = c("a0_17", "a18_34", "a35_49", "a50_64"))]
agesh <- sapply(levels(mem$ageb), function(a) c(rowsum(mem$wgt * mem$on_plan * (mem$ageb == a), mem$h, reorder = TRUE)))
onw <- c(rowsum(mem$wgt * mem$on_plan, mem$h, reorder = TRUE)); agesh <- agesh / pmax(onw, 1e-9)
fa <- hu[, .(unit = "family", wgt = W, fpl, fpl_proj, magi_proj, income, state = GESTFIPS, obs, age = head_age, n_mod, n_on,
             has_offer = offer1 | offer2, esi_affordable = affordable_family, reporter = ptc_reporter, ptc_base_elig, bench_own = base21 * rate_elig,
             d1 = dv$d1, d2 = dv$d2)]
fa <- cbind(fa, as.data.table(agesh))

# ---- base: current law, no drops ----
sb <- s_out(eo_s_eval(S, S$d, prm, sch$current_law_2026, 1, FALSE), S$d, 1)
fb <- f_out(eo_f_eval(F, F$fam, prm, sch$current_law_2026, 1, character(0)), F$fam, 1, sch$current_law_2026)
prog("base done; marketplace persons %.2fM, D $%.1fB", (sum(sb$MKT) + sum(fb$MKT)) / 1e6, (sum(sb$D) + sum(fb$D)) / 1e9)

# ---- enhanced at the model's path, by offer state ----
fac <- e$factors
sk <- s_out(eo_s_eval(S, S$d, prm, sch$enhanced, fac, FALSE), S$d, fac)
sd <- s_out(eo_s_eval(S, V0$d0, prm, sch$enhanced, fac, TRUE), V0$d0, fac)
prog("enhanced singles done")
fs <- list(list(f = F$fam, k = character(0), nm = "00"), list(f = V0$f01, k = "1", nm = "10"),
           list(f = V0$f10, k = "2", nm = "01"), list(f = V0$f00, k = c("1", "2"), nm = "11"))
fst <- lapply(fs, function(st) { r <- f_out(eo_f_eval(F, st$f, prm, sch$enhanced, fac, st$k), st$f, fac, sch$enhanced); prog("family state %s done", st$nm); r })
names(fst) <- sapply(fs, `[[`, "nm")
res <- list(singles_attr = sa, fam_attr = fa, s_base = sb, f_base = fb, s_keep = sk, s_drop = sd, f_state = fst,
            phi = e$phi, factors = fac, R0 = b$R, prem_scale = fac, offers_lost_m = e$passes[.N, offers_lost_m])
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
saveRDS(res, file.path(out_dir, sprintf("s15_t7a_units_%s.rds", stamp)))
prog("saved units rds; total %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
