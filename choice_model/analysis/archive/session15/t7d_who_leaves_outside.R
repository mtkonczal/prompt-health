# =============================================================================
# t7d_who_leaves_outside.R  (session 15, task t7d; ANALYSIS ONLY, no defaults changed)
# Who leaves outside-marketplace coverage in the model's DRIFT path (no alignment
# constants), 2026 -> 2036? One R process: 2026 base setup once, then two 2036
# baseline evaluations (premium loop at the 2026 loading, as run_projection.R):
#   full  = HISIM_PROJ_PARTS pop,price,income
#   price = pop,price  (income index k held at 1)
# Output: per-stratum change in modeled OFF, with destinations, singles + families.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7d_who_leaves_outside.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
pf <- file.path(root, "choice_model/output/s15_t7d_who_leaves.progress")
prog <- function(...) { m <- sprintf("%s %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = pf, append = TRUE) }
prm <- cm_params_from_env(); sch <- applicable_pct_schedules()
p26 <- readRDS(cm_base_file_from_env(root))
plans26 <- build_plan_designs(p26, prm)
S26 <- setup_singles(p26, prm, sch$current_law_2026, plans26)
F26 <- setup_families(p26, prm, sch$current_law_2026, plans26)
S26$cal0 <- S26$cal; F26$cal0 <- F26$cal
b26 <- eval_both(S26, F26, prm, sch$current_law_2026, 1)
R0 <- b26$R
b0 <- silver_components(S26, F26, b26)
prog("setup done, R0 %.4f", R0)
ix <- proj_indices(root); pop <- proj_pop_ratios(root)

# Unit-level table: weight (M people), group probabilities (people), credit flag, FPL, age band
unit_tab <- function(S, F, e, tag) {
  w <- S$d$wgt / 1e6; P <- e$sP
  s <- data.table(kind = "single", w = w, ESI = w * P[, "ESI"], MCD = w * P[, "MCD"], UN = w * P[, "UN"],
                  MKT = w * rowSums(P[, c("mB", "mS", "mG")]), OFF = w * rowSums(P[, c("oB", "oS", "oG")]),
                  credit = e$sp$ptc > 0, fpl = S$d$fpl_proj, age = S$d$age_band, elig = S$d$elig_mkt)
  tc <- F$tc; fP <- e$fP
  g <- function(t) rowSums(fP * tc$W[[t]]) / 1e6
  f <- data.table(kind = "family", w = rowSums(tc$W$ESI + tc$W$MCD + tc$W$MKT + tc$W$OFF + tc$W$UN) / ncol(tc$W$ESI) / 1e6 * NA_real_,
                  ESI = g("ESI"), MCD = g("MCD"), UN = g("UN"), MKT = g("MKT"), OFF = g("OFF"),
                  credit = e$fp$ptc > 0, fpl = F$fam$hiu$fpl_cell, age = F$fam$hiu$age_band, elig = NA)
  f[, w := NULL]
  rbind(s[, !"w"], f, fill = TRUE)[, tag := tag]
}
base_tab <- unit_tab(S26, F26, b26, "y2026")

run_year <- function(parts, yr = 2036L) {
  # NewPath Phase 1: proj_parts is a cm_params() field now (was HISIM_PROJ_PARTS read inside proj_inputs()).
  inp <- proj_inputs(p26, utils::modifyList(prm, list(proj_parts = strsplit(parts, ",")[[1]])), sch, ix[year == yr], pop)
  ob <- proj_build(inp, S26, F26)
  e <- proj_baseline(yr, ob$S, ob$F, inp$prm, inp$sched$current_law, R0, b0)
  prog("%d parts=%s: premium factor %.4f; modeled OFF %.3f (2026 %.3f)", yr, parts, e$factors[["S"]],
       proj_modeled(e)[["OFF"]], proj_modeled(b26)[["OFF"]])
  list(tab = unit_tab(ob$S, ob$F, e, paste0("y", yr, "_", parts)), e = e, tot = proj_modeled(e), fac = e$factors)
}
res <- list(full = run_year("pop,price,income"), price = run_year("pop,price"))

# Strata: credit path 2026 -> 2036 (units are the same rows, same order), 2026 FPL band, age band
strat <- function(r, label) {
  t0 <- base_tab; t1 <- r$tab
  d <- data.table(kind = t0$kind, credit26 = t0$credit, credit36 = t1$credit,
                  fpl26 = cut(t0$fpl, c(-Inf, 138, 250, 400, Inf), c("<=138", "138-250", "250-400", ">400")),
                  age = t0$age,
                  ESI26 = t0$ESI, MCD26 = t0$MCD, UN26 = t0$UN, MKT26 = t0$MKT, OFF26 = t0$OFF,
                  ESI36 = t1$ESI, MCD36 = t1$MCD, UN36 = t1$UN, MKT36 = t1$MKT, OFF36 = t1$OFF)
  d[, credit_path := fifelse(credit26 & credit36, "credit both", fifelse(credit26 & !credit36, "credit lost",
                      fifelse(!credit26 & credit36, "credit gained", "no credit")))]
  agg <- function(by) d[, .(OFF26 = sum(OFF26), dOFF = sum(OFF36 - OFF26), dMKT = sum(MKT36 - MKT26), dUN = sum(UN36 - UN26),
                            dESI = sum(ESI36 - ESI26), dMCD = sum(MCD36 - MCD26)), by = by]
  out <- rbind(cbind(dim = "all", level = "all", agg(NULL)),
               cbind(dim = "credit_path", agg("credit_path")[, .(level = credit_path, OFF26, dOFF, dMKT, dUN, dESI, dMCD)]),
               cbind(dim = "fpl26", agg("fpl26")[, .(level = as.character(fpl26), OFF26, dOFF, dMKT, dUN, dESI, dMCD)]),
               cbind(dim = "age", agg("age")[, .(level = age, OFF26, dOFF, dMKT, dUN, dESI, dMCD)]),
               cbind(dim = "kind", agg("kind")[, .(level = kind, OFF26, dOFF, dMKT, dUN, dESI, dMCD)]),
               cbind(dim = "credit_path_x_fpl", agg(c("credit_path", "fpl26"))[, .(level = paste(credit_path, fpl26), OFF26, dOFF, dMKT, dUN, dESI, dMCD)]),
               fill = TRUE)
  out[, run := label][]
}
out <- rbind(strat(res$full, "drift_full_2036"), strat(res$price, "drift_pop_price_2036"))
fwrite(out, file.path(root, "choice_model/output/s15_t7d_who_leaves.csv"))
print(out[dim %in% c("all", "credit_path", "fpl26", "age", "kind")], digits = 3)
print(out[dim == "credit_path_x_fpl"][order(run, dOFF)], digits = 3)
tots <- rbind(data.table(run = "2026", t(proj_modeled(b26))), data.table(run = "full", t(res$full$tot)), data.table(run = "price", t(res$price$tot)))
print(tots)
prog("done")
