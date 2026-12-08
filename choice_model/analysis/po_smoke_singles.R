# EXPLORATORY smoke run (not a reported score): public option, SINGLES ONLY (families carry no public plan yet), enhanced credits, d72 static 2026.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_smoke_singles.R
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
cache <- "/private/tmp/claude-501/s/967174191150/scratchpad/bc.rds"
prm <- cm_params(); root <- normalizePath("."); sch <- applicable_pct_schedules()
bc <- if (file.exists(cache)) readRDS(cache) else calibrate_baseline(readRDS(cm_base_file(root)), prm, sch$current_law_2026)
S <- bc$S; F <- bc$F; be <- bc$base_eval; L0 <- bc$b0$L; sw <- S$d$wgt / 1e6
e0 <- solve_premiums(S, F, prm, sch$enhanced, bc$R0, verbose = FALSE, base = be, b0 = bc$b0)
grp <- function(e) c(UN = sum(sw * e$sP[, "UN"]), MKT = sum(sw * rowSums(e$sP[, c("mB", "mS", "mG")])), OFF = sum(sw * rowSums(e$sP[, c("oB", "oS", "oG")])))
ptc_s <- function(e) { cred <- sapply(c("B", "S", "G"), function(t) pmin(e$sp$ptc, e$sp$gross[, t])); sum(S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG")] * (1 - if (is.null(e$po)) 0 else e$po$Pi[, 1:3]) * cred)) / 1e9 }
rows <- list()
add <- function(lab, e) { g <- grp(e); rows[[length(rows) + 1]] <<- data.table(arm = lab, phi_S = e$phi, L = e$csr_load, L_po = if (is.null(e$po)) NA else e$po$L_po, UN = g[["UN"]], MKT = g[["MKT"]], OFF = g[["OFF"]],
  pub_MKT = if (is.null(e$po)) 0 else sum(sw * rowSums(e$po$wpub[, 1:3])), pub_OFF = if (is.null(e$po)) 0 else sum(sw * rowSums(e$po$wpub[, 4:6])),
  bench_chg_pct = if (is.null(e$po)) 0 else 100 * (sum(S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG")]) * e$po$bench) / sum(S$d$wgt * rowSums(e$sP[, c("mB", "mS", "mG")]) * (S$d$bench_own * e$phi)) - 1),
  conv = if (is.null(e$po)) NA else e$po$converged) }
add("no option", e0)
for (st in c("current_law", "po_benchmark")) for (rho in c(0, 0.25, 0.5)) {
  cfg <- po_config(rho = rho, statute = st); Sx <- po_attach_singles(S, cfg, L0)
  e <- solve_premiums_silver_po(Sx, F, prm, sch$enhanced, b0 = bc$b0, verbose = FALSE)
  add(sprintf("%s rho=%.2f", st, rho), e)
  cat(sprintf("%s rho %.2f: q %.3f r %.3f m %.3f\n", st, rho, cfg$q, cfg$r, cfg$m))
}
out <- rbindlist(rows); print(out[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)])
fwrite(out, "choice_model/output/po_smoke_singles_exploratory.csv")
